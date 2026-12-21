defmodule TrilhaWeb.ProjectLive do
  use TrilhaWeb, :live_view

  alias Trilha.Projects
  alias Trilha.Projects.Project

  @impl true
  def mount(_params, _session, socket),
    do:
      {:ok,
       socket
       |> assign(:page_title, "Projetos")
       |> assign(form: nil, editing: nil, deleting: nil, impact: nil)
       |> assign(:categories, Projects.list_categories())
       |> assign(:selected_category, "todas")
       |> assign(:search, "")
       |> load_projects()}

  @impl true
  def handle_event("select_category", %{"id" => id}, socket),
    do:
      {:noreply,
       socket
       |> assign(:selected_category, id)
       |> load_projects()}

  @impl true
  def handle_event("search", %{"q" => q}, socket),
    do: {:noreply, socket |> assign(:search, q) |> load_projects()}

  @impl true
  def handle_event("new_project", _params, socket),
    do: {:noreply, open_form(socket, %Project{})}

  @impl true
  def handle_event("edit_project", %{"id" => id}, socket),
    do: {:noreply, open_form(socket, Projects.get_project!(id))}

  @impl true
  def handle_event("validate_project", %{"project" => params}, socket) do
    changeset = Project.changeset(socket.assigns.editing, params)
    {:noreply, assign(socket, :form, to_form(changeset, action: :validate))}
  end

  @impl true
  def handle_event("save_project", %{"project" => params}, socket) do
    case save_project(socket.assigns.editing, params, context(socket)) do
      {:ok, _} -> {:noreply, socket |> assign(:form, nil) |> load_projects()}
      {:error, changeset} -> {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  @impl true
  def handle_event("confirm_delete", %{"id" => id}, socket) do
    project = Projects.get_project!(id)
    {:noreply, assign(socket, deleting: project, impact: Projects.delete_impact(project))}
  end

  @impl true
  def handle_event("delete_project", _params, socket) do
    {:ok, _} = Projects.delete_project(socket.assigns.deleting)
    {:noreply, socket |> assign(:deleting, nil) |> load_projects()}
  end

  @impl true
  def handle_event("close_modal", _params, socket),
    do: {:noreply, assign(socket, form: nil, deleting: nil)}

  @impl true
  def handle_event("copied", %{"message" => message}, socket),
    do: {:noreply, put_flash(socket, :info, message)}

  defp open_form(socket, project),
    do: assign(socket, editing: project, form: to_form(Project.changeset(project)))

  defp save_project(%Project{id: nil}, params, context),
    do: Projects.create_project(params, context)

  defp save_project(project, params, context),
    do: Projects.update_project(project, params, context)

  # Quem fez a ação pela web: o nome que o Tailscale mandou (ou o login).
  defp context(socket),
    do: %{actor_type: :user, actor_name: socket.assigns.current_scope.name, source: :web}

  defp load_projects(socket) do
    all = Projects.list_projects()

    shown =
      case socket.assigns.selected_category do
        "todas" -> all
        "sem-categoria" -> Enum.filter(all, &is_nil(&1.category_id))
        id -> Enum.filter(all, &(&1.category_id == id))
      end

    term = normalize(String.trim(socket.assigns.search))
    shown = Enum.filter(shown, &matches?(&1, term))

    socket
    |> assign(:projects, shown)
    |> assign(:counts, Enum.frequencies_by(all, & &1.category_id))
    |> assign(:total, length(all))
    |> assign(:has_uncategorized, Enum.any?(all, &is_nil(&1.category_id)))
  end

  defp matches?(project, term) do
    [project.name, project.slug, project.description]
    |> Enum.concat(Enum.map(project.repositories, & &1.full_name))
    |> Enum.any?(&String.contains?(normalize(&1 || ""), term))
  end

  defp normalize(text),
    do: text |> String.normalize(:nfd) |> String.replace(~r/\p{Mn}/u, "") |> String.downcase()

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} active={:projects} search={@search}>
      <:titlebar_action>
        <.button
          id="titlebar-new-project"
          variant="primary"
          class="btn-sm"
          phx-click="new_project"
          data-shortcut="n"
        >
          <.icon name="hero-plus" />
          <span>Novo projeto</span>
        </.button>
      </:titlebar_action>

      <.header
        title="Projetos"
        subtitle="Repositórios, ambientes publicados e histórico de cada projeto."
      >
        <:action>
          <.button
            id="new-project"
            variant="primary"
            class="btn-sm inline-flex items-center justify-center gap-1.5 wco:hidden"
            phx-click="new_project"
            data-shortcut="n"
          >
            <.icon name="hero-plus" />
            <span>Novo projeto</span>
            <.shortcut_kbd
              shortcut="n"
              class="kbd-sm hidden shrink-0 text-base-content lg:inline-flex"
            />
          </.button>
        </:action>
      </.header>

      <div class="mb-6 border-b border-base-300 overflow-x-auto max-w-full">
        <div class="tabs tabs-border flex-nowrap w-max min-w-full" aria-label="Filtrar por categoria">
          <.button
            class={[
              "tab gap-1.5 whitespace-nowrap",
              @selected_category == "todas" && "tab-active font-semibold text-primary"
            ]}
            phx-click="select_category"
            phx-value-id="todas"
          >
            <span>Todas</span>
            <span>{@total}</span>
          </.button>

          <.button
            :for={category <- @categories}
            class={[
              "tab gap-1.5 whitespace-nowrap",
              @selected_category == category.id && "tab-active font-semibold text-primary"
            ]}
            phx-click="select_category"
            phx-value-id={category.id}
          >
            <.icon name={category.icon_name} color={category.color} />
            <span>{category.name}</span>
            <span class="text-xs opacity-60 tabular-nums">{Map.get(@counts, category.id, 0)}</span>
          </.button>

          <.button
            :if={@has_uncategorized}
            class={[
              "tab gap-1.5 whitespace-nowrap",
              @selected_category == "sem-categoria" && "tab-active font-semibold text-primary"
            ]}
            phx-click="select_category"
            phx-value-id="sem-categoria"
          >
            <span>Sem categoria</span>
            <span class="text-xs opacity-60 tabular-nums">{@counts[nil]}</span>
          </.button>
        </div>
      </div>

      <.empty_view
        :if={@projects == []}
        title="Nenhum projeto aqui"
        description={
          if @search == "",
            do: "Não há projetos nesta categoria.",
            else: "Nenhum projeto corresponde à busca."
        }
      >
        <:action>
          <.button variant="primary" class="btn-sm" phx-click="new_project">Novo projeto</.button>
        </:action>
      </.empty_view>

      <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
        <article
          :for={project <- @projects}
          class="dossier-card editorial-enter flex flex-col bg-base-100 border border-base-300 rounded-box hover:border-base-content/30"
          style={project.category && "--cat-color: #{project.category.color}"}
        >
          <div class="flex items-center justify-between gap-3 px-4 pt-3">
            <div class="inline-flex items-center gap-3 min-w-0">
              <span class="font-mono text-[0.8125rem] font-semibold tracking-wider px-2 py-0.5 rounded-field bg-base-200 border border-base-300 text-base-content">{project.slug}</span>
              <.project_status status={project.status} />
            </div>

            <div class="dossier-interactive inline-flex items-center gap-0.5 shrink-0">
              <.icon_button
                ghost
                label={"Editar #{project.name}"}
                icon_name="hero-pencil"
                class="btn-xs btn-square text-base-content/65 hover:text-base-content"
                phx-click="edit_project"
                phx-value-id={project.id}
              />
              <.icon_button
                ghost
                label={"Excluir #{project.name}"}
                icon_name="hero-trash"
                class="btn-xs btn-square text-error hover:bg-error/12"
                phx-click="confirm_delete"
                phx-value-id={project.id}
              />
            </div>
          </div>

          <div class="px-4 pt-3 pb-3.5 flex-1">
            <h2 class="text-[1.0625rem] font-bold tracking-tight leading-snug m-0">
              <span class="text-base-content">{project.name}</span>
            </h2>

            <p
              :if={project.description != nil}
              class="mt-1.5 mb-0 text-sm text-base-content/75 max-w-[65ch] text-pretty"
            >
              {project.description}
            </p>

            <div class="mt-3 flex flex-wrap items-center gap-x-3.5 gap-y-1.5 text-[0.8125rem] text-base-content/60">
              <span
                :if={project.category_id != nil}
                class="inline-flex items-center gap-1.5 text-base-content font-medium"
              >
                <.icon name={project.category.icon_name} color={project.category.color} />
                <span>{project.category.name}</span>
              </span>
              <span
                :if={project.category_id == nil}
                class="inline-flex items-center gap-1.5 text-base-content font-medium"
              >
                <span class="text-base-content/55 font-normal">Sem categoria</span>
              </span>

              <span class="tabular-nums">
                Início: {if(project.starts_at == nil,
                  do: "Sem data",
                  else: format_date(project.starts_at)
                )}
              </span>

              <span class="tabular-nums">
                Fim previsto: {if(project.scheduled_end == nil,
                  do: "Sem data",
                  else: format_date(project.scheduled_end)
                )}
              </span>
            </div>
          </div>

          <div class="border-t border-base-300 bg-base-200/60 px-4 py-3 rounded-b-box">
            <div
              :if={length(project.repositories) == 0}
              class="text-[0.8125rem] text-base-content/55"
            >
              Nenhum repositório conectado
            </div>
            <div class="flex flex-col gap-3">
              <div :for={repository <- project.repositories} class="flex flex-col gap-1.5">
                <div class="inline-flex items-center gap-1.5 text-[0.8125rem] font-medium text-base-content">
                  <.icon name="lucide-git-branch" class="size-4 opacity-65 shrink-0" />
                  <.copyable_mono
                    id={"repo-#{repository.id}"}
                    kind={:repository}
                    value={repository.full_name}
                    notify
                  />
                </div>
                <div
                  class="grid grid-cols-3 border border-base-300 rounded-field bg-base-100 overflow-hidden divide-x divide-base-300"
                  aria-label={"Ambientes de #{repository.full_name}"}
                >
                  <div
                    :for={env <- [:dev, :stage, :prod]}
                    class="flex flex-col items-start gap-0.5 px-2.5 py-2 min-w-0"
                  >
                    <span class="text-xs text-base-content/55">{env}</span>
                    <.deployment_status deployment={latest_deployment(repository, env)} />
                  </div>
                </div>
              </div>
            </div>
          </div>
        </article>
      </div>

      <dialog
        :if={@form}
        id="project-modal"
        class="modal"
        open
        phx-window-keydown="close_modal"
        phx-key="escape"
      >
        <.focus_wrap id="project-modal-box" class="modal-box">
          <h2 class="text-lg font-bold mb-3">
            {if @editing.id, do: "Editar #{@editing.name}", else: "Novo projeto"}
          </h2>
          <.form
            for={@form}
            id="project-form"
            phx-change="validate_project"
            phx-submit="save_project"
          >
            <.input field={@form[:slug]} label="Sigla" maxlength="4" phx-mounted={JS.focus()} />
            <.input field={@form[:name]} label="Nome" />
            <.input field={@form[:description]} type="textarea" label="Descrição" />
            <.input
              field={@form[:category_id]}
              type="select"
              label="Categoria"
              prompt="Sem categoria"
              options={Enum.map(@categories, &{&1.name, &1.id})}
            />
            <.input
              field={@form[:status]}
              type="select"
              label="Status"
              options={[
                Planejado: :planned,
                "Em andamento": :in_progress,
                Pausado: :paused,
                Encerrado: :closed
              ]}
            />
            <div class="grid grid-cols-2 gap-3">
              <.input field={@form[:starts_at]} type="date" label="Início" />
              <.input field={@form[:scheduled_end]} type="date" label="Fim previsto" />
            </div>
            <div class="modal-action">
              <.button type="button" phx-click="close_modal">Cancelar</.button>
              <.button type="submit" variant="primary" phx-disable-with="Salvando...">
                Salvar
              </.button>
            </div>
          </.form>
        </.focus_wrap>
      </dialog>

      <dialog
        :if={@deleting}
        id="delete-modal"
        class="modal"
        open
        role="alertdialog"
        aria-labelledby="delete-title"
        phx-window-keydown="close_modal"
        phx-key="escape"
      >
        <.focus_wrap id="delete-modal-box" class="modal-box">
          <h2 id="delete-title" class="text-lg font-bold">Excluir projeto</h2>
          <p class="mt-2">
            Tem certeza que deseja excluir o projeto "{@deleting.name}" ({@deleting.slug})?
          </p>
          <p class="mt-2 text-sm text-base-content/70">
            Serão apagados permanentemente: {@impact.repositories} repositório(s), {@impact.deployments} deployment(s), {@impact.github_items} item(ns) do GitHub e {@impact.activities} entrada(s) do histórico.
          </p>
          <div class="modal-action">
            <.button type="button" phx-click="close_modal">Cancelar</.button>
            <.button type="button" variant="error" phx-click="delete_project">Excluir</.button>
          </div>
        </.focus_wrap>
      </dialog>
    </Layouts.app>
    """
  end

  defp latest_deployment(repository, env) do
    repository.deployments
    |> Enum.filter(&(&1.environment == env))
    |> Enum.max_by(& &1.deployed_at, DateTime, fn -> nil end)
  end

  attr :deployment, :any, required: true

  defp deployment_status(%{deployment: nil} = assigns) do
    ~H"""
    <span class="text-xs text-base-content/45">Sem deploy</span>
    """
  end

  defp deployment_status(assigns) do
    {label, text, dot} = deployment_style(assigns.deployment.status)
    assigns = assign(assigns, label: label, text: text, dot: dot)

    ~H"""
    <span class={["inline-flex items-center gap-1.5 text-[0.8125rem] font-semibold", @text]}>
      <span class={["status status-xs", @dot]} aria-hidden="true" />
      <span class="truncate">{@label}</span>
    </span>
    """
  end

  defp deployment_style(:success), do: {"Sucesso", "text-success", "status-success"}
  defp deployment_style(:failure), do: {"Falha", "text-error", "status-error"}
  defp deployment_style(:pending), do: {"Pendente", "text-warning", "status-warning"}
end
