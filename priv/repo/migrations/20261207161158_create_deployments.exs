defmodule Trilha.Repo.Migrations.CreateDeployments do
  use Ecto.Migration

  def change do
    create table(:deployments, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :repository_id, references(:repositories, on_delete: :delete_all, type: :binary_id),
        null: false

      add :url, :text
      add :external_id, :string
      add :commit_sha, :string, null: false
      add :environment, :integer, null: false, default: 0
      add :status, :integer, null: false, default: 0
      add :source, :integer, null: false
      add :deployed_at, :utc_datetime, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:deployments, [:repository_id, :environment, :deployed_at])
    create unique_index(:deployments, [:repository_id, :external_id])

    create constraint(:deployments, :environment_must_be_valid, check: "environment IN (0, 1, 2)")
    create constraint(:deployments, :status_must_be_valid, check: "status IN (0, 1, 2)")
    create constraint(:deployments, :source_must_be_valid, check: "source IN (0, 1, 2, 3)")
  end
end
