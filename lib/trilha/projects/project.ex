defmodule Trilha.Projects.Project do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "projects" do
    field :slug, :string
    field :name, :string
    field :description, :string

    field :status, Ecto.Enum,
      values: [planned: 0, in_progress: 1, paused: 2, closed: 3],
      default: :planned

    field :starts_at, :date
    field :scheduled_end, :date

    belongs_to :category, Trilha.Projects.Category
    has_many :repositories, Trilha.Projects.Repository
    has_many :deployments, through: [:repositories, :deployments]

    timestamps(type: :utc_datetime)
  end

  def changeset(project, params \\ %{}) do
    project
    |> cast(params, [
      :category_id,
      :slug,
      :name,
      :description,
      :status,
      :starts_at,
      :scheduled_end
    ])
    |> validate_required([:slug, :name, :status])
    |> validate_length(:slug, max: 4)
    |> unique_constraint(:slug)
    |> assoc_constraint(:category)
  end
end
