defmodule Trilha.Repo.Migrations.CreateCategories do
  use Ecto.Migration

  def change do
    create table(:categories, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :name, :string, null: false
      add :description, :text
      add :color, :string, default: "#0055AA"
      add :icon_name, :string, default: "hero-home"

      timestamps(type: :utc_datetime)
    end

    create unique_index(:categories, [:name])
  end
end
