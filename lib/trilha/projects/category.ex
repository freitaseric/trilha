defmodule Trilha.Projects.Category do
  use Ecto.Schema
  import Ecto.Changeset

  # Lido também pelo Tailwind (app.css): escreva cada nome por inteiro.
  @icons ~w(hero-home hero-briefcase hero-user hero-beaker hero-code-bracket)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "categories" do
    field :name, :string
    field :description, :string
    field :color, :string, default: "#0055AA"
    field :icon_name, :string, default: "hero-home"

    has_many :projects, Trilha.Projects.Project

    timestamps(type: :utc_datetime)
  end

  def icons, do: @icons

  # A cor vai direto para atributos style: aceite só #rrggbb.
  def color_format, do: ~r/^#[0-9A-Fa-f]{6}$/

  def changeset(category, params \\ %{}) do
    category
    |> cast(params, [:name, :description, :color, :icon_name])
    |> validate_required([:name])
    |> validate_inclusion(:icon_name, @icons)
    |> validate_format(:color, color_format(), message: "use o formato #RRGGBB")
    |> unique_constraint([:name])
  end
end
