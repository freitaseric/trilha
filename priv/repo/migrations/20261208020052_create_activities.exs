defmodule Trilha.Repo.Migrations.CreateActivities do
  use Ecto.Migration

  def change do
    create table(:activities, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :project_id, references(:projects, on_delete: :delete_all, type: :binary_id),
        null: false

      add :actor_name, :string, null: false
      add :actor_type, :integer, null: false
      add :event, :integer, null: false
      add :title, :text, null: false
      add :description, :text
      add :source, :integer, null: false
      add :source_event_id, :string
      add :subject_type, :string
      add :subject_id, :binary_id
      add :metadata, :jsonb, null: false
      add :occurred_at, :utc_datetime, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(
             :activities,
             [:project_id, :source, :source_event_id],
             name: :activities_source_event_unique_index,
             where: "source_event_id IS NOT NULL"
           )

    create index(:activities, [:actor_type, :actor_name])
    create index(:activities, [:project_id, :occurred_at])
    create index(:activities, [:subject_type, :subject_id])

    create constraint(:activities, :event_must_be_valid,
             check: "event IN (0, 1, 2, 3, 4, 5, 6, 7, 8)"
           )

    create constraint(:activities, :actor_type_must_be_valid, check: "actor_type IN (0, 1, 2, 3)")

    create constraint(:activities, :source_must_be_valid,
             check: "source IN (0, 1, 2, 3, 4, 5, 6, 7)"
           )
  end
end
