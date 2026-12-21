defmodule Trilha.Projects.Repository do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "repositories" do
    field :full_name, :string
    field :default_branch, :string
    field :github_id, :integer
    field :last_synced_at, :utc_datetime

    belongs_to :project, Trilha.Projects.Project
    has_many :deployments, Trilha.Projects.Deployment

    timestamps(type: :utc_datetime)
  end

  def changeset(repository, params \\ %{}) do
    repository
    |> cast(params, [:full_name, :github_id, :default_branch])
    |> validate_required([:project_id, :full_name])
    |> validate_format(:full_name, ~r/^[^\/\s]+\/[^\/\s]+$/,
      message: "use o formato dono/repositório"
    )
    |> unique_constraint(:github_id)
    |> unique_constraint([:project_id, :full_name], error_key: :full_name)
    |> assoc_constraint(:project)
  end
end
