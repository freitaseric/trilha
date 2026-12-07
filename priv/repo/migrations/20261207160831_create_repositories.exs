defmodule Trilha.Repo.Migrations.CreateRepositories do
  use Ecto.Migration

  def change do
    create table(:repositories, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :project_id, references(:projects, on_delete: :delete_all, type: :binary_id),
        null: false

      add :full_name, :string, null: false
      add :github_id, :bigint
      add :default_branch, :string
      add :last_synced_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:repositories, [:github_id])
    create unique_index(:repositories, [:project_id, :full_name])
  end
end
