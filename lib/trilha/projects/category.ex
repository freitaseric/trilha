defmodule Trilha.Projects.Category do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "categories" do
    field :name, :string
    field :description, :string
    field :color, :string, default: "#0055AA"
    field :icon_name, :string, default: "home"

    has_many :projects, Trilha.Projects.Project

    timestamps(type: :utc_datetime)
  end

  def changeset(category, params \\ %{}) do
    category
    |> cast(params, [:name, :description, :color, :icon_name])
    |> validate_required([:name])
    |> unique_constraint([:name])
  end
end
