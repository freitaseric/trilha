defmodule TrilhaWeb.ActivityLive do
  use TrilhaWeb, :live_view

  alias Trilha.Activities

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Atividade")
     |> assign(:sources, Enum.map(Activities.sources(), &{source_label(&1), &1}))
     |> load(%{})}
  end

  @impl true
  def handle_event("filter", %{"filters" => params}, socket), do: {:noreply, load(socket, params)}

  def handle_event("search", %{"q" => q}, socket),
    do: {:noreply, load(socket, Map.put(socket.assigns.form.params, "q", q))}

  def handle_event("clear", _params, socket), do: {:noreply, load(socket, %{})}

  def handle_event("clear_search", _params, socket),
    do: {:noreply, load(socket, Map.put(socket.assigns.form.params, "q", ""))}

  defp load(socket, params) do
    groups =
      params
      |> Activities.list_all_activities()
      |> Enum.chunk_by(&LocalTime.to_date(&1.occurred_at))
      |> Enum.map(fn [first | _] = group -> {LocalTime.to_date(first.occurred_at), group} end)

    socket
    |> assign(:form, to_form(params, as: :filters))
    |> assign(:active?, Enum.any?(params, fn {_k, v} -> v not in [nil, ""] end))
    |> stream(:days, groups, dom_id: fn {date, _} -> "day-#{date}" end, reset: true)
  end

  defp source_label(source), do: source |> Atom.to_string() |> String.replace("_", " ")

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} active={:activity} search={@form.params["q"] || ""}>
      <.header
        title="Atividade recente"
        subtitle="Linha do tempo somente leitura com quem agiu e por qual canal."
      />
      <.form for={@form} id="filter-form" phx-change="filter" phx-submit="filter">
        <.filter_toolbar active={@active?} on_reset="clear">
          <.filter_select_chip label="Canal" field={@form[:source]} options={@sources} />
          <:search>
            <.filter_search_field
              field={@form[:q]}
              placeholder="Buscar atividade"
              aria_label="Buscar atividade"
            />
          </:search>
        </.filter_toolbar>
      </.form>
      <div class="flex flex-col border-t border-base-300" id="activities" phx-update="stream">
        <section
          :for={{dom_id, {day, activities}} <- @streams.days}
          id={dom_id}
          class="editorial-enter grid grid-cols-1 md:grid-cols-[128px_minmax(0,1fr)] border-b border-base-300"
        >
          <div class="py-3 md:py-4 md:pr-4 border-b md:border-b-0 md:border-r border-base-300">
            <span class="md:sticky md:top-5 inline-block font-mono text-[0.8125rem] font-semibold text-base-content/70 tabular-nums">
              {Calendar.strftime(day, "%d/%m/%Y")}
            </span>
          </div>

          <div class="min-w-0 divide-y divide-base-300">
            <article
              :for={activity <- activities}
              class="ledger-row grid grid-cols-1 md:grid-cols-[74px_minmax(0,1fr)] gap-1 md:gap-3 py-3.5 md:pl-5"
            >
              <div class="inline-flex items-center gap-2 self-start pt-0.5">
                <span class={["status status-xs", event_dot_class(activity)]} aria-hidden />
                <time
                  datetime={activity.occurred_at}
                  title=""
                  class="font-mono text-[0.8125rem] text-base-content/60 tabular-nums"
                >
                  {format_time(LocalTime.shift(activity.occurred_at))}
                </time>
              </div>

              <div class="min-w-0">
                <div class="flex flex-wrap items-center gap-2">
                  <.link :if={activity.project} navigate={~p"/projects/#{activity.project.slug}"}>
                    <.badge outline class="badge-sm font-mono">{activity.project.slug}</.badge>
                  </.link>
                  <span class="font-semibold text-sm text-base-content">{activity.title}</span>
                </div>

                <div
                  :if={activity.description}
                  class="mt-1 text-sm text-base-content/75 wrap-break-word max-w-[65ch]"
                >
                  <.link
                    :if={http_url?(activity.description)}
                    target="_blank"
                    rel="noopener noreferrer"
                    class="link link-hover inline-flex items-center gap-1"
                  >
                    <span>{activity.description}</span>
                    <.icon name="hero-arrow-top-right-on-square" class="size-4" />
                  </.link>
                  <p :if={!http_url?(activity.description)}>
                    {activity.description}
                  </p>
                </div>

                <div class="mt-1.5 flex flex-wrap gap-x-4 gap-y-1 text-[0.8125rem] text-base-content/60">
                  <span>Quem:
                  <strong class="font-semibold text-base-content/80">{activity.actor_name}</strong>
                  ({activity.actor_type})</span>
                  <span>Por onde: {activity.source}</span>
                  <span :if={label = subject_label(activity)}>Sobre: {label}</span>
                </div>
              </div>
            </article>
          </div>
        </section>
      </div>
    </Layouts.app>
    """
  end

  # Lê o metadata gravado no evento: não consulta o subject, que pode ter sido apagado.
  defp subject_label(%{subject_type: "project", project: %{name: name}}), do: name

  defp subject_label(%{subject_type: "repository", metadata: %{"full_name" => name}}), do: name

  defp subject_label(%{
         subject_type: "deployment",
         metadata: %{"environment" => environment, "commit_sha" => sha}
       })
       when is_binary(sha),
       do: "Deploy em #{environment} (#{String.slice(sha, 0, 7)})"

  defp subject_label(%{
         subject_type: "github_item",
         metadata: %{"repository" => repository, "external_id" => external_id}
       }),
       do: "#{repository} · #{external_id}"

  defp subject_label(_activity), do: nil

  defp event_dot_class(activity) do
    title = String.downcase(activity.title)

    cond do
      String.contains?(title, ["falhou", "falha"]) -> "status-error"
      String.contains?(title, "sucesso") -> "status-success"
      String.contains?(title, "feat") -> "status-accent"
      true -> "status-primary"
    end
  end

  defp http_url?(value) when is_binary(value) do
    case URI.new(String.trim(value)) do
      {:ok, %URI{scheme: scheme, host: host}}
      when scheme in ["http", "https"] and host not in [nil, ""] ->
        true

      _ ->
        false
    end
  end

  defp http_url?(_), do: false
end
