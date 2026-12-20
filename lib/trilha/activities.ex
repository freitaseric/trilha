defmodule Trilha.Activities do
  import Ecto.Query

  alias Trilha.Repo
  alias Trilha.Activities.Activity
  alias Trilha.Projects.Project

  @default_limit 50
  @max_limit 100

  def activity_changeset(%Project{} = project, attrs, %{
        actor_type: actor_type,
        actor_name: actor_name,
        source: source
      }) do
    %Activity{
      project_id: project.id,
      actor_type: actor_type,
      actor_name: actor_name,
      source: source,
      occurred_at: DateTime.utc_now(:second)
    }
    |> Activity.changeset(attrs)
  end

  def create_activity(%Project{} = project, attrs, execution_context) do
    project
    |> activity_changeset(attrs, execution_context)
    |> Repo.insert()
  end

  def list_activities(%Project{} = project, opts \\ []) when is_list(opts) do
    limit =
      opts
      |> Keyword.get(:limit, @default_limit)
      |> normalize_limit()

    Activity
    |> where(project_id: ^project.id)
    |> order_by(desc: :occurred_at, desc: :inserted_at, desc: :id)
    |> limit(^limit)
    |> Repo.all()
  end

  def list_all_activities(filters \\ %{}) do
    Activity
    |> filter_source(filters["source"])
    |> filter_search(filters["q"])
    |> order_by(desc: :occurred_at, desc: :inserted_at, desc: :id)
    |> preload(:project)
    |> Repo.all()
  end

  def sources, do: Ecto.Enum.values(Activity, :source)

  # Valor fora do enum (querystring forjada) é ignorado em vez de estourar o cast.
  defp filter_source(query, source) when is_binary(source) and source != "" do
    case Enum.find(sources(), &(Atom.to_string(&1) == source)) do
      nil -> query
      source -> where(query, source: ^source)
    end
  end

  defp filter_source(query, _), do: query

  defp filter_search(query, q) when is_binary(q) do
    case String.trim(q) do
      "" ->
        query

      term ->
        like = "%" <> String.replace(term, ["\\", "%", "_"], &"\\#{&1}") <> "%"
        where(query, [a], ilike(a.title, ^like) or ilike(a.description, ^like))
    end
  end

  defp filter_search(query, _), do: query

  def recorded?(subject_type, subject_id, event) do
    Activity
    |> where(subject_type: ^subject_type, subject_id: ^subject_id, event: ^event)
    |> Repo.exists?()
  end

  def get_activity!(%Project{} = project, id) do
    Activity
    |> where(project_id: ^project.id)
    |> Repo.get_by!(id: id)
  end

  defp normalize_limit(limit) when is_integer(limit) and limit > 0, do: min(limit, @max_limit)

  defp normalize_limit(_), do: @default_limit
end
