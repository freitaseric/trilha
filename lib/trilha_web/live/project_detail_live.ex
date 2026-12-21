defmodule TrilhaWeb.ProjectDetailLive do
  use TrilhaWeb, :live_view

  import TrilhaWeb.ActivityComponents
  import TrilhaWeb.ProjectComponents

  alias Trilha.{Activities, Github, Projects}
  alias Trilha.Projects.{Deployment, Project, Repository}

  @environments [dev: "Dev", stage: "Homologação", prod: "Produção"]
  @statuses [
    planned: "Planejado",
    in_progress: "Em andamento",
    paused: "Pausado",
    closed: "Encerrado"
  ]
  @deployment_statuses [pending: "Pendente", success: "Sucesso", failure: "Falha"]
  @deployment_sources [
    manual: "Manual",
    github: "GitHub",
    action: "GitHub Actions",
    agent: "Agente"
  ]
  @kinds [
    commit: "Commit",
    pull_request: "Pull request",
    push: "Push",
    workflow_run: "Execução de workflow",
    issue: "Issue",
    release: "Release",
    milestone: "Milestone"
  ]
  @tabs ~w(deployments github historico)
  @history_limit 100

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Activities.subscribe()

    {:ok,
     socket
     |> assign(categories: Projects.list_categories(), environments: @environments)
     |> assign(modal: nil, form: nil, editing: nil, confirm: nil, pending_status: nil)}
  end

  @impl true
  def handle_params(%{"slug" => slug} = params, _uri, socket) do
    case Projects.get_project_by_slug(slug) do
      nil ->
        {:noreply, assign(socket, project: nil, page_title: "Projeto não encontrado")}

      project ->
        {:noreply,
         socket
         |> assign(:tab, if(params["aba"] in @tabs, do: params["aba"], else: "deployments"))
         |> assign(:filters, to_form(%{}, as: :filters))
         |> load(project)
         |> highlight(params["item"])}
    end
  end

  # shortcut: recarrega tudo a cada aviso, agrupar os avisos se a sincronização gravar em lote
  @impl true
  def handle_info(
        {:activity_created, %{project_id: id}},
        %{assigns: %{project: %{id: id}}} = socket
      ),
      do: {:noreply, reload(socket)}

  def handle_info({:activity_created, _activity}, socket), do: {:noreply, socket}

  # Filtros

  @impl true
  def handle_event("filter", %{"filters" => params}, socket),
    do: {:noreply, filter(socket, params)}

  def handle_event("clear", _params, socket), do: {:noreply, filter(socket, %{})}

  def handle_event("clear_search", _params, socket),
    do: {:noreply, filter(socket, Map.put(socket.assigns.filters.params, "q", ""))}

  def handle_event("copied", %{"message" => message}, socket),
    do: {:noreply, put_flash(socket, :info, message)}

  # Projeto

  def handle_event("edit_project", _params, socket) do
    project = socket.assigns.project
    {:noreply, open_form(socket, :project, project, Project.changeset(project))}
  end

  def handle_event("validate_project", %{"project" => params}, socket),
    do: {:noreply, validate(socket, Project.changeset(socket.assigns.editing, params))}

  def handle_event("save_project", %{"project" => params}, socket),
    do:
      {:noreply,
       saved(socket, Projects.update_project(socket.assigns.editing, params, context(socket)))}

  def handle_event("pick_status", %{"status" => status}, socket) do
    project = socket.assigns.project

    case Enum.find(@statuses, fn {value, _label} -> to_string(value) == status end) do
      {value, label} when value != project.status ->
        {:noreply,
         assign(socket,
           pending_status: value,
           confirm: %{
             title: "Confirmar alteração de status",
             message: ~s(Deseja alterar o status de "#{project.name}"?),
             impact:
               "Status atual: #{@statuses[project.status]} → Novo status: #{label}. " <>
                 "Essa mudança grava uma entrada permanente no histórico.",
             label: "Confirmar alteração",
             variant: "primary",
             action: {:set_status, value}
           }
         )}

      _ ->
        {:noreply, socket}
    end
  end

  def handle_event("delete_project", _params, socket) do
    %{project: project, counts: counts} = socket.assigns

    {:noreply,
     assign(socket, :confirm, %{
       title: "Excluir projeto",
       message: ~s[Tem certeza que deseja excluir "#{project.name}" (#{project.slug})?],
       impact:
         "Serão apagados permanentemente: #{counts.repositories} repositório(s), " <>
           "#{counts.deployments} deployment(s), #{counts.github_items} item(ns) do GitHub " <>
           "e #{counts.activities} entrada(s) do histórico.",
       label: "Excluir",
       variant: "error",
       action: :delete_project
     })}
  end

  # Repositórios

  def handle_event("new_repository", _params, socket) do
    repository = %Repository{project_id: socket.assigns.project.id}
    {:noreply, open_form(socket, :repository, repository, Repository.changeset(repository))}
  end

  def handle_event("edit_repository", %{"id" => id}, socket) do
    repository = Projects.get_repository!(id)
    {:noreply, open_form(socket, :repository, repository, Repository.changeset(repository))}
  end

  def handle_event("validate_repository", %{"repository" => params}, socket),
    do: {:noreply, validate(socket, Repository.changeset(socket.assigns.editing, params))}

  def handle_event("save_repository", %{"repository" => params}, socket) do
    result =
      case socket.assigns.editing do
        %Repository{id: nil} ->
          Projects.create_repository(socket.assigns.project, params, context(socket))

        repository ->
          Projects.update_repository(repository, params)
      end

    {:noreply, saved(socket, result)}
  end

  def handle_event("delete_repository", %{"id" => id}, socket) do
    repository = Projects.get_repository!(id)
    impact = Projects.delete_impact(repository)

    {:noreply,
     assign(socket, :confirm, %{
       title: "Remover repositório",
       message: ~s(Deseja remover o repositório "#{repository.full_name}" deste projeto?),
       impact:
         "Serão apagados #{impact.deployments} deployment(s) e #{impact.github_items} " <>
           "item(ns) do GitHub vinculados a ele. O histórico permanece.",
       label: "Remover",
       variant: "error",
       action: {:delete_repository, repository}
     })}
  end

  # Deployments

  def handle_event("new_deployment", params, socket) do
    deployment = %Deployment{
      repository_id: params["repository"] || hd(socket.assigns.repositories).id,
      environment: String.to_existing_atom(params["environment"] || "dev"),
      source: :manual,
      deployed_at: DateTime.utc_now(:second)
    }

    {:noreply, open_form(socket, :deployment, deployment, Deployment.changeset(deployment))}
  end

  def handle_event("edit_deployment", %{"id" => id}, socket) do
    deployment = Projects.get_deployment!(id)
    {:noreply, open_form(socket, :deployment, deployment, Deployment.changeset(deployment))}
  end

  def handle_event("validate_deployment", %{"deployment" => params}, socket) do
    changeset = Deployment.changeset(socket.assigns.editing, deployment_params(params))
    {:noreply, validate(socket, changeset)}
  end

  def handle_event("save_deployment", %{"deployment" => params}, socket) do
    attrs = deployment_params(params)

    result =
      case socket.assigns.editing do
        %Deployment{id: nil} ->
          # Só aceita repositório deste projeto.
          %Repository{} =
            repository =
            Enum.find(socket.assigns.repositories, &(&1.id == params["repository_id"]))

          Projects.create_deployment(repository, attrs, context(socket))

        deployment ->
          Projects.update_deployment(deployment, attrs, context(socket))
      end

    {:noreply, saved(socket, result)}
  end

  def handle_event("resolve_deployment", %{"id" => id, "status" => status}, socket)
      when status in ~w(success failure) do
    deployment = Projects.get_deployment!(id)
    status = String.to_existing_atom(status)
    label = @deployment_statuses[status]

    {:noreply,
     assign(socket, :confirm, %{
       title: "Confirmar conclusão do deployment",
       message:
         "Deseja marcar o deployment #{deployment.commit_sha} " <>
           ~s[(#{@environments[deployment.environment]}) como "#{label}"?],
       impact:
         "Situação atual: #{@deployment_statuses[deployment.status]} → Nova situação: #{label}. " <>
           "Essa mudança grava uma entrada permanente no histórico.",
       label: "Marcar como #{label}",
       variant: if(status == :failure, do: "error", else: "primary"),
       action: {:resolve_deployment, deployment, status}
     })}
  end

  def handle_event("delete_deployment", %{"id" => id}, socket) do
    deployment = Projects.get_deployment!(id)

    {:noreply,
     assign(socket, :confirm, %{
       title: "Excluir deployment",
       message:
         "Deseja excluir o deployment #{deployment.commit_sha} " <>
           "(#{@environments[deployment.environment]})?",
       impact: "Apenas este registro será removido. O histórico permanece.",
       label: "Excluir",
       variant: "error",
       action: {:delete_deployment, deployment}
     })}
  end

  # Itens do GitHub

  def handle_event("delete_item", %{"id" => id}, socket) do
    item = Github.get_item!(id)

    {:noreply,
     assign(socket, :confirm, %{
       title: "Remover item do GitHub",
       message: ~s(Deseja remover "#{item.title || item.external_id}"?),
       impact: "O item sai da lista do projeto. O histórico permanece.",
       label: "Remover",
       variant: "error",
       action: {:delete_item, item}
     })}
  end

  # Janelas

  def handle_event("confirm", _params, socket) do
    action = socket.assigns.confirm.action
    {:noreply, socket |> close() |> run(action)}
  end

  def handle_event("close_modal", _params, socket), do: {:noreply, close(socket)}

  defp run(socket, :delete_project) do
    {:ok, _} = Projects.delete_project(socket.assigns.project)
    push_navigate(socket, to: ~p"/")
  end

  defp run(socket, {:set_status, status}) do
    {:ok, _} =
      Projects.update_project(socket.assigns.project, %{status: status}, context(socket))

    reload(socket)
  end

  defp run(socket, {:delete_repository, repository}) do
    {:ok, _} = Projects.delete_repository(repository)
    reload(socket)
  end

  defp run(socket, {:resolve_deployment, deployment, status}) do
    {:ok, _} = Projects.update_deployment(deployment, %{status: status}, context(socket))
    reload(socket)
  end

  defp run(socket, {:delete_deployment, deployment}) do
    {:ok, _} = Projects.delete_deployment(deployment)
    reload(socket)
  end

  defp run(socket, {:delete_item, item}) do
    {:ok, _} = Github.delete_item(item)
    reload(socket)
  end

  defp open_form(socket, modal, editing, changeset),
    do: assign(socket, modal: modal, editing: editing, form: to_form(changeset))

  defp validate(socket, changeset),
    do: assign(socket, :form, to_form(changeset, action: :validate))

  # A sigla pode ter mudado, e o endereço muda junto.
  defp saved(socket, {:ok, %Project{slug: slug}}) when slug != socket.assigns.project.slug,
    do: socket |> close() |> push_patch(to: tab_path(slug, socket.assigns.tab), replace: true)

  defp saved(socket, {:ok, _record}), do: socket |> close() |> reload()
  defp saved(socket, {:error, changeset}), do: assign(socket, :form, to_form(changeset))

  defp close(socket),
    do: assign(socket, modal: nil, form: nil, editing: nil, confirm: nil, pending_status: nil)

  # O campo traz a hora local; o banco guarda UTC.
  defp deployment_params(params),
    do: Map.update(params, "deployed_at", nil, &LocalTime.parse_input/1)

  defp context(socket),
    do: %{actor_type: :user, actor_name: socket.assigns.current_scope.name, source: :web}

  # Carga

  defp filter(socket, params),
    do: socket |> assign(:filters, to_form(params, as: :filters)) |> reload()

  defp reload(socket), do: load(socket, Projects.get_project!(socket.assigns.project.id))

  defp load(socket, project) do
    deployments = Projects.list_deployments(project)

    socket
    |> assign(:project, project)
    |> assign(:page_title, project.name)
    |> assign(:category, Enum.find(socket.assigns.categories, &(&1.id == project.category_id)))
    |> assign(:repositories, Projects.list_repositories(project))
    |> assign(:counts, Projects.delete_impact(project))
    # A lista vem do mais novo ao mais antigo; invertida, o mais novo é o que fica no mapa.
    |> assign(
      :latest,
      deployments |> Enum.reverse() |> Map.new(&{{&1.repository_id, &1.environment}, &1})
    )
    |> load_tab(socket.assigns.tab, deployments)
  end

  defp load_tab(socket, "deployments", deployments) do
    params = socket.assigns.filters.params

    shown =
      Enum.filter(deployments, fn deployment ->
        same?(params["repository"], deployment.repository_id) and
          same?(params["environment"], deployment.environment) and
          same?(params["status"], deployment.status) and
          matches_search?(
            [
              deployment.commit_sha,
              deployment.external_id,
              deployment.url,
              deployment.repository.full_name
            ],
            params["q"] || ""
          )
      end)

    socket |> assign(:empty?, shown == []) |> stream(:deployments, shown, reset: true)
  end

  defp load_tab(socket, "github", _deployments) do
    params = socket.assigns.filters.params
    items = Github.list_project_items(socket.assigns.project)

    shown =
      Enum.filter(items, fn item ->
        same?(params["repository"], item.repository_id) and
          same?(params["kind"], item.kind) and
          same?(params["state"], item.state) and
          matches_search?(
            [item.title, item.external_id, item.author, item.repository.full_name],
            params["q"] || ""
          )
      end)

    states = items |> Enum.map(& &1.state) |> Enum.reject(&is_nil/1) |> Enum.uniq() |> Enum.sort()

    socket
    |> assign(empty?: shown == [], states: Enum.map(states, &{state_label(&1), &1}))
    |> stream(:items, shown, reset: true)
  end

  defp load_tab(socket, "historico", _deployments) do
    project = socket.assigns.project

    activities =
      project
      |> Activities.list_activities(limit: @history_limit)
      |> Enum.map(&%{&1 | project: project})

    socket
    |> assign(:existing, Activities.existing_subject_ids(activities))
    |> stream(:days, by_day(activities), dom_id: &day_dom_id/1, reset: true)
  end

  defp same?(filter, _value) when filter in [nil, ""], do: true
  defp same?(filter, value), do: filter == to_string(value)

  defp highlight(socket, nil), do: socket
  defp highlight(socket, id), do: push_event(socket, "highlight", %{id: id})

  @impl true
  def render(%{project: nil} = assigns) do
    ~H"""
    <Layouts.app flash={@flash} active={:projects}>
      <.empty_view
        id="project-not-found"
        art_kind={:not_found}
        title="Projeto não encontrado"
        description="Nenhum projeto usa esta sigla. Ele pode ter sido excluído ou ter mudado de sigla."
      >
        <:action>
          <.button navigate={~p"/"} variant="primary" class="btn-sm">Ver projetos</.button>
        </:action>
      </.empty_view>
    </Layouts.app>
    """
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} active={:projects}>
      <:titlebar_action>
        <.primary_action id="titlebar-action" repositories={@repositories} class="btn-sm" />
      </:titlebar_action>

      <.link
        navigate={~p"/"}
        class="inline-flex items-center gap-1.5 mb-3.5 text-[0.8125rem] font-semibold text-base-content/70 hover:text-primary transition-colors"
      >
        <.icon name="hero-arrow-left" class="size-4" />
        <span>Projetos</span>
      </.link>

      <section
        id="project-header"
        class="bg-base-100 border border-base-300 rounded-box p-5 mb-7"
        style={"border-top: 3px solid #{if(@category, do: @category.color, else: "var(--color-primary)")}"}
        aria-label="Dados do projeto"
      >
        <div class="flex flex-col md:flex-row md:items-start justify-between gap-4">
          <div class="min-w-0 flex-1">
            <div class="flex flex-wrap items-center gap-2.5">
              <span class="font-mono text-[0.8125rem] font-semibold tracking-wider px-2 py-0.5 rounded-field bg-base-200 border border-base-300">{@project.slug}</span>
              <h1 class="text-[clamp(1.6rem,2.4vw,2.1rem)] font-bold tracking-[-0.03em] leading-tight text-primary m-0">
                {@project.name}
              </h1>
              <.project_status status={@project.status} />
            </div>

            <p
              :if={@project.description}
              class="mt-2 mb-0 text-sm text-base-content/75 max-w-[65ch] text-pretty"
            >
              {@project.description}
            </p>

            <div class="mt-3 flex flex-wrap items-center gap-x-4 gap-y-1.5 text-[0.8125rem] text-base-content/60">
              <span
                :if={@category}
                class="inline-flex items-center gap-1.5 text-base-content font-medium"
              >
                <.icon name={@category.icon_name} color={@category.color} />
                <span>{@category.name}</span>
              </span>
              <span :if={!@category}>Sem categoria</span>
              <span class="tabular-nums">Início: {date_label(@project.starts_at)}</span>
              <span class="tabular-nums">Fim previsto: {date_label(@project.scheduled_end)}</span>
            </div>
          </div>

          <div class="flex flex-wrap items-center gap-2">
            <form id="status-form" phx-change="pick_status">
              <.input
                id="status-select"
                name="status"
                type="select"
                aria-label="Alterar status do projeto"
                options={options(statuses())}
                value={@pending_status || @project.status}
                class="select-sm w-auto font-semibold"
                wrapper_class="p-0"
              />
            </form>
            <.button id="edit-project" class="btn-sm gap-1.5" phx-click="edit_project">
              <.icon name="hero-pencil" class="size-3.5" />
              <span>Editar</span>
            </.button>
            <.button
              id="delete-project"
              ghost
              class="btn-sm text-error hover:bg-error/12 gap-1.5"
              phx-click="delete_project"
            >
              <.icon name="hero-trash" class="size-3.5" />
              <span>Excluir</span>
            </.button>
          </div>
        </div>
      </section>

      <section class="mb-7 min-w-0 max-w-full" aria-label="Estado atual por ambiente">
        <div class="flex flex-col sm:flex-row sm:items-end justify-between gap-3 mb-3.5">
          <div>
            <h2 class="text-[1.0625rem] font-bold tracking-tight m-0">Estado atual por ambiente</h2>
            <p class="mt-0.5 mb-0 text-sm text-base-content/70">
              Último deployment de cada repositório em Dev, Homologação e Produção.
            </p>
          </div>
          <div class="flex flex-wrap items-center gap-2">
            <.button
              :if={@repositories != []}
              id="new-repository"
              class="btn-sm gap-1.5"
              phx-click="new_repository"
            >
              <.icon name="hero-plus" />
              <span>Conectar repositório</span>
            </.button>
            <.primary_action
              id="primary-action"
              repositories={@repositories}
              class="btn-sm gap-1.5 wco:hidden"
              kbd
            />
          </div>
        </div>

        <.empty_view
          :if={@repositories == []}
          id="repositories-empty"
          title="Nenhum repositório conectado"
          description="Conecte um repositório para registrar deployments por ambiente e acompanhar eventos do GitHub."
        />

        <div :if={@repositories != []} id="matrix" class="matrix-container min-w-0 max-w-full">
          <div class="bg-base-100 border border-base-300 rounded-box overflow-hidden">
            <div class="matrix-table-wrap overflow-x-auto">
              <table class="table w-full table-fixed">
                <thead>
                  <tr class="bg-base-200/70 text-base-content/70">
                    <th class="w-[26%]">Repositório</th>
                    <th :for={{_env, label} <- @environments} class="border-l border-base-300">
                      {label}
                    </th>
                  </tr>
                </thead>
                <tbody>
                  <tr
                    :for={repository <- @repositories}
                    id={"repository-#{repository.id}"}
                    data-target-id={repository.id}
                    class="align-top"
                  >
                    <td class="align-top">
                      <.repository_info id="table" repository={repository} />
                    </td>
                    <td
                      :for={{env, _label} <- @environments}
                      class="border-l border-base-300 align-top"
                    >
                      <.deployment_cell
                        id="table"
                        repository={repository}
                        environment={env}
                        deployment={@latest[{repository.id, env}]}
                      />
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>

            <div class="matrix-mobile-list divide-y divide-base-300">
              <div
                :for={repository <- @repositories}
                id={"mobile-repository-#{repository.id}"}
                data-target-id={repository.id}
                class="p-4"
              >
                <.repository_info id="mobile" repository={repository} />
                <div class="mt-3 flex flex-col gap-2">
                  <div
                    :for={{env, label} <- @environments}
                    class="p-3 rounded-field border border-base-300 bg-base-200/60"
                  >
                    <strong class="block mb-2 text-sm">{label}</strong>
                    <.deployment_cell
                      id="mobile"
                      repository={repository}
                      environment={env}
                      deployment={@latest[{repository.id, env}]}
                    />
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </section>

      <section id="records" phx-hook=".Highlight" aria-label="Registros do projeto">
        <div class="mb-5 border-b border-base-300 overflow-x-auto max-w-full">
          <div
            class="tabs tabs-border flex-nowrap w-max min-w-full"
            role="tablist"
            aria-label="Seções do projeto"
          >
            <.link
              :for={
                {tab, label, count} <- [
                  {"deployments", "Deployments", @counts.deployments},
                  {"github", "Itens do GitHub", @counts.github_items},
                  {"historico", "Histórico", @counts.activities}
                ]
              }
              id={"tab-#{tab}"}
              patch={tab_path(@project.slug, tab)}
              role="tab"
              aria-selected={to_string(@tab == tab)}
              class={[
                "tab gap-1.5 whitespace-nowrap",
                @tab == tab && "tab-active font-semibold text-primary"
              ]}
            >
              <span>{label}</span>
              <span class="text-xs opacity-60 tabular-nums">{count}</span>
            </.link>
          </div>
        </div>

        <%= case @tab do %>
          <% "deployments" -> %>
            <.deployments_tab
              rows={@streams.deployments}
              filters={@filters}
              repositories={@repositories}
              total={@counts.deployments}
              empty?={@empty?}
            />
          <% "github" -> %>
            <.items_tab
              rows={@streams.items}
              filters={@filters}
              repositories={@repositories}
              states={@states}
              total={@counts.github_items}
              empty?={@empty?}
            />
          <% "historico" -> %>
            <div class="editorial-enter">
              <div id="activities" class="border-t border-base-300" phx-update="stream">
                <.activity_day
                  :for={{dom_id, {day, activities}} <- @streams.days}
                  id={dom_id}
                  day={day}
                  activities={activities}
                  existing={@existing}
                />
              </div>
              <p
                :if={@counts.activities > history_limit()}
                class="mt-3 text-sm text-base-content/70"
              >
                Mostrando as {history_limit()} entradas mais recentes.
              </p>
            </div>
        <% end %>
      </section>
      <script :type={Phoenix.LiveView.ColocatedHook} name=".Highlight">
        export default {
          mounted() {
            this.handleEvent("highlight", ({id}) => {
              // espera a rolagem que o LiveView faz ao trocar de página
              requestAnimationFrame(() => requestAnimationFrame(() => {
                const targets = [...document.querySelectorAll(`[data-target-id="${CSS.escape(id)}"]`)]
                const target = targets.find((el) => el.checkVisibility())
                if (!target) return
                target.scrollIntoView({block: "center"})
                target.classList.add("is-highlighted")
                target.addEventListener("animationend", () => target.classList.remove("is-highlighted"), {once: true})
              }))
            })
          },
        }
      </script>

      <.project_form_modal
        :if={@modal == :project}
        form={@form}
        editing={@editing}
        categories={@categories}
      />

      <.form_modal
        :if={@modal == :repository}
        id="repository"
        title={if(@editing.id, do: "Editar repositório", else: "Conectar repositório")}
        form={@form}
      >
        <.input
          field={@form[:full_name]}
          label="Nome completo"
          placeholder="dono/repositório"
          class="w-full font-mono"
          phx-mounted={JS.focus()}
        />
        <.input
          field={@form[:default_branch]}
          label="Branch principal"
          placeholder="Ex.: main (opcional)"
          class="w-full font-mono"
        />
      </.form_modal>

      <.form_modal
        :if={@modal == :deployment}
        id="deployment"
        title={if(@editing.id, do: "Corrigir deployment", else: "Registrar deployment")}
        form={@form}
      >
        <.input
          field={@form[:repository_id]}
          type="select"
          label="Repositório"
          options={Enum.map(@repositories, &{&1.full_name, &1.id})}
          disabled={@editing.id != nil}
        />
        <div class="grid grid-cols-1 sm:grid-cols-2 gap-x-3">
          <.input
            field={@form[:commit_sha]}
            label="Commit (hash)"
            placeholder="Ex.: a1f3c9d"
            class="w-full font-mono"
            phx-mounted={JS.focus()}
          />
          <.input
            field={@form[:environment]}
            type="select"
            label="Ambiente"
            options={options(@environments)}
          />
          <.input
            field={@form[:status]}
            type="select"
            label="Situação"
            options={options(deployment_statuses())}
          />
          <.input
            field={@form[:source]}
            type="select"
            label="Origem"
            options={options(deployment_sources())}
          />
        </div>
        <.input
          field={@form[:deployed_at]}
          type="datetime-local"
          step="1"
          label="Momento da publicação"
          value={LocalTime.to_input(@form[:deployed_at].value)}
        />
        <.input field={@form[:url]} type="url" label="URL" placeholder="https://... (opcional)" />
        <.input
          field={@form[:external_id]}
          label="Identificador externo"
          placeholder="Opcional, único no repositório"
          class="w-full font-mono"
        />
      </.form_modal>

      <dialog
        :if={@confirm}
        id="confirm-modal"
        class="modal"
        open
        role="alertdialog"
        aria-labelledby="confirm-title"
        phx-window-keydown="close_modal"
        phx-key="escape"
      >
        <.focus_wrap id="confirm-modal-box" class="modal-box">
          <h2 id="confirm-title" class="text-lg font-bold">{@confirm.title}</h2>
          <p class="mt-2 wrap-anywhere">{@confirm.message}</p>
          <p class="mt-2 text-sm text-base-content/70">{@confirm.impact}</p>
          <div class="modal-action">
            <.button type="button" phx-click="close_modal">Cancelar</.button>
            <.button
              id="confirm-action"
              type="button"
              variant={@confirm.variant}
              phx-click="confirm"
            >
              {@confirm.label}
            </.button>
          </div>
        </.focus_wrap>
      </dialog>
    </Layouts.app>
    """
  end

  attr :id, :string, required: true
  attr :repositories, :list, required: true
  attr :class, :string, required: true
  attr :kbd, :boolean, default: false

  # Sem repositório não há onde registrar deployment.
  defp primary_action(assigns) do
    ~H"""
    <.button
      id={@id}
      variant="primary"
      class={@class}
      phx-click={if(@repositories == [], do: "new_repository", else: "new_deployment")}
      data-shortcut="n"
    >
      <.icon name={if(@repositories == [], do: "hero-plus", else: "hero-rocket-launch")} />
      <span>
        {if(@repositories == [], do: "Conectar repositório", else: "Registrar deployment")}
      </span>
      <.shortcut_kbd
        :if={@kbd}
        shortcut="n"
        class="kbd-sm hidden shrink-0 text-base-content lg:inline-flex"
      />
    </.button>
    """
  end

  attr :id, :string, required: true, doc: "prefixo: a tabela e a lista móvel mostram o mesmo dado"
  attr :repository, :any, required: true

  defp repository_info(assigns) do
    ~H"""
    <div class="flex flex-col items-start gap-1.5">
      <.copyable_mono
        id={"#{@id}-repo-#{@repository.id}"}
        kind={:repository}
        value={@repository.full_name}
        class="font-semibold"
        notify
      />
      <span
        :if={@repository.default_branch}
        class="inline-flex items-center gap-1.5 font-mono text-[0.8125rem] text-base-content/55"
      >
        <.icon name="lucide-git-branch" class="size-3.5" />
        <span>{@repository.default_branch}</span>
      </span>
      <div class="flex flex-wrap gap-1">
        <.button
          ghost
          class="btn-xs"
          phx-click="edit_repository"
          phx-value-id={@repository.id}
          aria-label={"Editar #{@repository.full_name}"}
        >
          Editar
        </.button>
        <.button
          ghost
          class="btn-xs text-error hover:bg-error/12"
          phx-click="delete_repository"
          phx-value-id={@repository.id}
          aria-label={"Remover #{@repository.full_name}"}
        >
          Remover
        </.button>
      </div>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :repository, :any, required: true
  attr :environment, :atom, required: true
  attr :deployment, :any, required: true

  defp deployment_cell(%{deployment: nil} = assigns) do
    ~H"""
    <div class="flex flex-col items-start gap-2 text-[0.8125rem] text-base-content/55">
      <span>Não publicado</span>
      <.button
        ghost
        class="btn-xs"
        phx-click="new_deployment"
        phx-value-repository={@repository.id}
        phx-value-environment={@environment}
      >
        + Registrar
      </.button>
    </div>
    """
  end

  defp deployment_cell(assigns) do
    ~H"""
    <div class="flex flex-col items-start gap-2">
      <div class="flex w-full flex-wrap items-center justify-between gap-2">
        <.deployment_status deployment={@deployment} />
        <.button ghost class="btn-xs" phx-click="edit_deployment" phx-value-id={@deployment.id}>
          Corrigir
        </.button>
      </div>
      <.copyable_mono
        id={"#{@id}-commit-#{@deployment.id}"}
        kind={:commit}
        value={@deployment.commit_sha}
        notify
      />
      <div class="flex flex-col gap-0.5 text-[0.8125rem] text-base-content/70">
        <span class="tabular-nums">{format_datetime(@deployment.deployed_at)}</span>
        <span>Origem: {deployment_sources()[@deployment.source]}</span>
      </div>
      <div :if={@deployment.status == :pending} class="flex flex-wrap gap-1.5">
        <.button
          soft
          variant="success"
          class="btn-xs gap-1"
          phx-click="resolve_deployment"
          phx-value-id={@deployment.id}
          phx-value-status="success"
        >
          <.icon name="hero-check" class="size-3" /> Sucesso
        </.button>
        <.button
          soft
          variant="error"
          class="btn-xs gap-1"
          phx-click="resolve_deployment"
          phx-value-id={@deployment.id}
          phx-value-status="failure"
        >
          <.icon name="hero-x-mark" class="size-3" /> Falha
        </.button>
      </div>
      <.link
        :if={http_url?(@deployment.url)}
        href={@deployment.url}
        target="_blank"
        rel="noopener noreferrer"
        class="link link-hover text-[0.8125rem] font-semibold text-primary"
      >
        Abrir ambiente
      </.link>
    </div>
    """
  end

  attr :rows, :any, required: true
  attr :filters, :any, required: true
  attr :repositories, :list, required: true
  attr :total, :integer, required: true
  attr :empty?, :boolean, required: true

  defp deployments_tab(assigns) do
    ~H"""
    <div class="editorial-enter">
      <.form
        :if={@total > 0}
        for={@filters}
        id="deployment-filters"
        phx-change="filter"
        phx-submit="filter"
      >
        <.filter_toolbar active={filtering?(@filters)} on_reset="clear">
          <.filter_select_chip
            label="Repositório"
            field={@filters[:repository]}
            options={Enum.map(@repositories, &{&1.full_name, &1.id})}
          />
          <.filter_select_chip
            label="Ambiente"
            field={@filters[:environment]}
            options={options(environments())}
          />
          <.filter_select_chip
            label="Situação"
            field={@filters[:status]}
            options={options(deployment_statuses())}
            prompt="Todas"
          />
          <:search>
            <.filter_search_field
              field={@filters[:q]}
              placeholder="Buscar commit, repo, ID..."
              aria_label="Buscar deployments"
            />
          </:search>
        </.filter_toolbar>
      </.form>

      <.empty_view
        :if={@empty?}
        id="deployments-empty"
        title="Nenhum deployment aqui"
        description={
          if(@total == 0,
            do: "Os deployments registrados nos repositórios do projeto aparecem aqui.",
            else: "Nenhum deployment corresponde aos filtros."
          )
        }
      />

      <div
        :if={!@empty?}
        class="bg-base-100 border border-base-300 rounded-box overflow-x-auto max-w-full"
      >
        <table class="table table-sm min-w-[680px]">
          <thead>
            <tr class="bg-base-200/70 text-base-content/70">
              <th>Momento</th>
              <th>Repositório</th>
              <th>Ambiente</th>
              <th>Situação</th>
              <th>Commit</th>
              <th>Origem</th>
              <th>URL</th>
              <th class="text-right">Ações</th>
            </tr>
          </thead>
          <tbody id="deployments" phx-update="stream">
            <tr
              :for={{dom_id, deployment} <- @rows}
              id={dom_id}
              data-target-id={deployment.id}
              class="hover:bg-base-200/50"
            >
              <td class="tabular-nums whitespace-nowrap">
                {format_datetime(deployment.deployed_at)}
              </td>
              <td>
                <span class="font-mono text-[0.8125rem]">{deployment.repository.full_name}</span>
                <span
                  :if={deployment.external_id}
                  class="block mt-0.5 text-xs font-mono text-base-content/55"
                >
                  {deployment.external_id}
                </span>
              </td>
              <td>{environments()[deployment.environment]}</td>
              <td><.deployment_status deployment={deployment} /></td>
              <td>
                <.copyable_mono
                  id={"commit-#{deployment.id}"}
                  kind={:commit}
                  value={deployment.commit_sha}
                  class="min-w-max"
                  notify
                />
              </td>
              <td>{deployment_sources()[deployment.source]}</td>
              <td>
                <.link
                  :if={http_url?(deployment.url)}
                  href={deployment.url}
                  target="_blank"
                  rel="noopener noreferrer"
                  class="link link-hover inline-flex items-center gap-1 text-primary font-medium"
                >
                  <span>Abrir</span>
                  <.icon name="hero-arrow-top-right-on-square" class="size-3.5" />
                </.link>
                <span :if={!http_url?(deployment.url)} class="text-xs text-base-content/50">
                  Sem URL
                </span>
              </td>
              <td class="text-right whitespace-nowrap">
                <.button
                  ghost
                  class="btn-xs"
                  phx-click="edit_deployment"
                  phx-value-id={deployment.id}
                >
                  Corrigir
                </.button>
                <.icon_button
                  ghost
                  label={"Excluir deployment #{deployment.commit_sha}"}
                  icon_name="hero-trash"
                  class="btn-xs text-error hover:bg-error/12"
                  phx-click="delete_deployment"
                  phx-value-id={deployment.id}
                />
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
    """
  end

  attr :rows, :any, required: true
  attr :filters, :any, required: true
  attr :repositories, :list, required: true
  attr :states, :list, required: true
  attr :total, :integer, required: true
  attr :empty?, :boolean, required: true

  defp items_tab(assigns) do
    ~H"""
    <div class="editorial-enter">
      <.form :if={@total > 0} for={@filters} id="item-filters" phx-change="filter" phx-submit="filter">
        <.filter_toolbar active={filtering?(@filters)} on_reset="clear">
          <.filter_select_chip
            label="Repositório"
            field={@filters[:repository]}
            options={Enum.map(@repositories, &{&1.full_name, &1.id})}
          />
          <.filter_select_chip label="Tipo" field={@filters[:kind]} options={options(kinds())} />
          <.filter_select_chip label="Estado" field={@filters[:state]} options={@states} />
          <:search>
            <.filter_search_field
              field={@filters[:q]}
              placeholder="Buscar título, autor, ID..."
              aria_label="Buscar itens do GitHub"
            />
          </:search>
        </.filter_toolbar>
      </.form>

      <.empty_view
        :if={@empty?}
        id="items-empty"
        title="Nenhum item do GitHub aqui"
        description={
          if(@total == 0,
            do:
              "Commits, pull requests, issues e releases dos repositórios conectados aparecem aqui.",
            else: "Nenhum item corresponde aos filtros."
          )
        }
      />

      <div
        :if={!@empty?}
        class="bg-base-100 border border-base-300 rounded-box overflow-x-auto max-w-full"
      >
        <table class="table table-sm min-w-[680px]">
          <thead>
            <tr class="bg-base-200/70 text-base-content/70">
              <th>Tipo</th>
              <th>Item</th>
              <th>Repositório</th>
              <th>Autor</th>
              <th>Estado</th>
              <th>Acontecimento</th>
              <th class="text-right">Ação</th>
            </tr>
          </thead>
          <tbody id="items" phx-update="stream">
            <tr
              :for={{dom_id, item} <- @rows}
              id={dom_id}
              data-target-id={item.id}
              class="hover:bg-base-200/50"
            >
              <td class="whitespace-nowrap">{kinds()[item.kind]}</td>
              <td>
                <.link
                  :if={http_url?(item.url)}
                  href={item.url}
                  target="_blank"
                  rel="noopener noreferrer"
                  class="link link-hover font-semibold"
                >
                  {item.title || "Sem título"}
                </.link>
                <span :if={!http_url?(item.url)} class="font-semibold">
                  {item.title || "Sem título"}
                </span>
                <span class="block mt-0.5 text-xs font-mono text-base-content/55">
                  {item.external_id}
                </span>
              </td>
              <td class="font-mono text-[0.8125rem]">{item.repository.full_name}</td>
              <td>{item.author || "Desconhecido"}</td>
              <td>{state_label(item.state)}</td>
              <td class="tabular-nums whitespace-nowrap">{format_datetime(item.occurred_at)}</td>
              <td class="text-right">
                <.button
                  ghost
                  class="btn-xs text-error hover:bg-error/12"
                  phx-click="delete_item"
                  phx-value-id={item.id}
                >
                  Remover
                </.button>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
    """
  end

  attr :id, :string, required: true, doc: "nome do formulário e dos eventos validate_/save_"
  attr :title, :string, required: true
  attr :form, :any, required: true
  slot :inner_block, required: true

  defp form_modal(assigns) do
    ~H"""
    <dialog
      id={"#{@id}-modal"}
      class="modal"
      open
      aria-labelledby={"#{@id}-modal-title"}
      phx-window-keydown="close_modal"
      phx-key="escape"
    >
      <.focus_wrap id={"#{@id}-modal-box"} class="modal-box">
        <h2 id={"#{@id}-modal-title"} class="text-lg font-bold mb-3">{@title}</h2>
        <.form
          for={@form}
          id={"#{@id}-form"}
          phx-change={"validate_#{@id}"}
          phx-submit={"save_#{@id}"}
        >
          {render_slot(@inner_block)}
          <div class="modal-action">
            <.button type="button" phx-click="close_modal">Cancelar</.button>
            <.button type="submit" variant="primary" phx-disable-with="Salvando...">Salvar</.button>
          </div>
        </.form>
      </.focus_wrap>
    </dialog>
    """
  end

  defp tab_path(slug, tab), do: ~p"/projetos/#{slug}?#{[aba: tab]}"

  defp environments, do: @environments
  defp statuses, do: @statuses
  defp deployment_statuses, do: @deployment_statuses
  defp deployment_sources, do: @deployment_sources
  defp kinds, do: @kinds
  defp history_limit, do: @history_limit

  defp options(labels), do: Enum.map(labels, fn {value, label} -> {label, value} end)

  defp filtering?(filters), do: Enum.any?(filters.params, fn {_k, v} -> v not in [nil, ""] end)

  defp date_label(nil), do: "Sem data"
  defp date_label(date), do: format_date(date)

  # O GitHub manda o estado em inglês; o que não está aqui aparece como veio.
  defp state_label(nil), do: "Sem estado"
  defp state_label("open"), do: "Aberto"
  defp state_label("closed"), do: "Fechado"
  defp state_label("merged"), do: "Mesclado"
  defp state_label("success"), do: "Sucesso"
  defp state_label("failure"), do: "Falha"
  defp state_label(state), do: state
end
