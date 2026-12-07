defmodule Trilha.Repo.Migrations.CreateGithubItems do
  use Ecto.Migration

  def change do
    create table(:github_items, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :repository_id, references(:repositories, on_delete: :delete_all, type: :binary_id),
        null: false

      add :kind, :integer, null: false
      add :external_id, :string, null: false
      add :title, :text
      add :author, :text
      add :state, :string
      add :url, :text
      add :occurred_at, :utc_datetime, null: false
      add :payload, :jsonb
      add :processed_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:github_items, [:occurred_at], where: "processed_at IS NULL")
    create unique_index(:github_items, [:repository_id, :kind, :external_id])

    create constraint(:github_items, :kind_must_be_valid, check: "kind IN (0, 1, 2, 3)")
  end
end
