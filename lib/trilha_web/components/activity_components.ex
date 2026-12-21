defmodule TrilhaWeb.ActivityComponents do
  @moduledoc "Linha do tempo, usada na tela de Atividade e no histórico do projeto."
  use TrilhaWeb, :html

  @doc "Agrupa atividades já ordenadas em `{dia, atividades}`, pronto para um stream."
  def by_day(activities) do
    activities
    |> Enum.chunk_by(&LocalTime.to_date(&1.occurred_at))
    |> Enum.map(fn [first | _] = group -> {LocalTime.to_date(first.occurred_at), group} end)
  end

  def day_dom_id({day, _activities}), do: "day-#{day}"

  attr :id, :string, required: true
  attr :day, Date, required: true
  attr :activities, :list, required: true, doc: "com `project` carregado"
  attr :existing, :any, required: true, doc: "MapSet de `Activities.existing_subject_ids/1`"
  attr :show_project, :boolean, default: false

  def activity_day(assigns) do
    ~H"""
    <section
      id={@id}
      class="editorial-enter grid grid-cols-1 md:grid-cols-[128px_minmax(0,1fr)] border-b border-base-300"
    >
      <div class="py-3 md:py-4 md:pr-4 border-b md:border-b-0 md:border-r border-base-300">
        <span class="md:sticky md:top-5 inline-block font-mono text-[0.8125rem] font-semibold text-base-content/70 tabular-nums">
          {format_date(@day)}
        </span>
      </div>

      <div class="min-w-0 divide-y divide-base-300">
        <article
          :for={activity <- @activities}
          class="ledger-row grid grid-cols-1 md:grid-cols-[74px_minmax(0,1fr)] gap-1 md:gap-3 py-3.5 md:pl-5"
        >
          <div class="inline-flex items-center gap-2 self-start pt-0.5">
            <span class={["status status-xs", event_dot_class(activity)]} aria-hidden />
            <time
              datetime={activity.occurred_at}
              title={format_datetime(activity.occurred_at)}
              class="font-mono text-[0.8125rem] text-base-content/60 tabular-nums"
            >
              {format_time(LocalTime.shift(activity.occurred_at))}
            </time>
          </div>

          <div class="min-w-0">
            <div class="flex flex-wrap items-center gap-2">
              <.link :if={@show_project} navigate={~p"/projetos/#{activity.project.slug}"}>
                <.badge outline class="badge-sm font-mono hover:border-primary transition-colors">
                  {activity.project.slug}
                </.badge>
              </.link>
              <span class="font-semibold text-sm text-base-content">{activity.title}</span>
            </div>

            <div
              :if={activity.description}
              class="mt-1 text-sm text-base-content/75 wrap-break-word max-w-[65ch]"
            >
              <.link
                :if={http_url?(activity.description)}
                href={String.trim(activity.description)}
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
              <span :if={label = subject_label(activity)}>
                Sobre:
                <.link
                  :if={activity.subject_id in @existing}
                  navigate={subject_path(activity)}
                  class="link link-hover text-base-content font-medium"
                >{label}</.link>
                <span
                  :if={activity.subject_id not in @existing}
                  class="italic text-base-content/50"
                >{label} (excluído)</span>
              </span>
            </div>
          </div>
        </article>
      </div>
    </section>
    """
  end

  defp subject_path(%{project: project} = activity) do
    case activity.subject_type do
      "deployment" ->
        ~p"/projetos/#{project.slug}?#{[aba: "deployments", item: activity.subject_id]}"

      "github_item" ->
        ~p"/projetos/#{project.slug}?#{[aba: "github", item: activity.subject_id]}"

      "repository" ->
        ~p"/projetos/#{project.slug}?#{[item: activity.subject_id]}"

      "project" ->
        ~p"/projetos/#{project.slug}"
    end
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
end
