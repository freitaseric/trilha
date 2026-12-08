defmodule Trilha.Activities.Activity do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "activities" do
    field :actor_name, :string
    field :actor_type, Ecto.Enum, values: [user: 0, system: 1, integration: 2, agent: 3]

    field :event, Ecto.Enum,
      values: [
        project_created: 0,
        project_updated: 1,
        project_status_changed: 2,
        repository_connected: 3,
        deployment_succeeded: 4,
        deployment_failed: 5,
        github_issue_opened: 6,
        github_pull_request_merged: 7,
        note_created: 8
      ]

    field :title, :string
    field :description, :string

    field :source, Ecto.Enum,
      values: [
        web: 0,
        desktop: 1,
        mobile: 2,
        mcp: 3,
        github_actions: 4,
        internal: 5,
        github_webhook: 6,
        github_api: 7
      ]

    field :source_event_id, :string
    field :subject_type, :string
    field :subject_id, :binary_id
    field :metadata, :map, default: %{}
    field :occurred_at, :utc_datetime

    belongs_to :project, Trilha.Projects.Project

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(activity, attrs) do
    activity
    |> cast(attrs, [
      :event,
      :title,
      :description,
      :source_event_id,
      :subject_type,
      :subject_id,
      :metadata,
      :occurred_at
    ])
    |> validate_required([
      :project_id,
      :actor_name,
      :actor_type,
      :event,
      :title,
      :source,
      :occurred_at
    ])
    |> unique_constraint(
      [:project_id, :source, :source_event_id],
      name: :activities_source_event_unique_index,
      error_key: :source_event_id
    )
    |> assoc_constraint(:project)
  end
end
