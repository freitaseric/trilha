defmodule Trilha.Github.Item do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "github_items" do
    field :external_id, :string
    field :title, :string
    field :author, :string
    field :state, :string
    field :url, :string

    field :kind, Ecto.Enum,
      values: [
        commit: 0,
        pull_request: 1,
        push: 2,
        workflow_run: 3,
        issues: 4,
        release: 5,
        milestone: 6
      ]

    field :payload, :map
    field :occurred_at, :utc_datetime
    field :processed_at, :utc_datetime

    belongs_to :repository, Trilha.Projects.Repository

    timestamps(type: :utc_datetime)
  end

  def changeset(github_item, params \\ %{}) do
    github_item
    |> cast(params, [:kind, :external_id, :title, :author, :state, :url, :payload, :occurred_at])
    |> validate_required([:repository_id, :kind, :external_id, :occurred_at])
    |> unique_constraint([:repository_id, :kind, :external_id])
    |> assoc_constraint(:repository)
  end
end
