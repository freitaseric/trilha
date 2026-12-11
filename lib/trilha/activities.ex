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

  def list_all_activities() do
    Activity
    |> order_by(desc: :occurred_at, desc: :inserted_at, desc: :id)
    |> Repo.all()
  end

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
