defmodule Trilha.Repo.Migrations.CreateProjects do
  use Ecto.Migration

  def change do
    create table(:projects, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :category_id, references(:categories, on_delete: :nilify_all, type: :binary_id)

      add :slug, :string, size: 4, null: false
      add :name, :string, null: false
      add :description, :text
      add :status, :integer, null: false, default: 0
      add :starts_at, :date
      add :scheduled_end, :date

      timestamps(type: :utc_datetime)
    end

    create index(:projects, [:category_id])
    create unique_index(:projects, [:slug])

    create constraint(:projects, :status_must_be_valid, check: "status IN (0, 1, 2, 3)")
  end
end
