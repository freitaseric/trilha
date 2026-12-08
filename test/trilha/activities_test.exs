defmodule Trilha.ActivitiesTest do
  use Trilha.DataCase

  import Trilha.ProjectsFixtures

  alias Trilha.Activities
  alias Trilha.Activities.Activity

  @execution_context %{
    actor_type: :user,
    actor_name: "Eric",
    source: :web
  }

  defp create_activity!(project, attrs \\ %{}) do
    default_attrs = %{
      event: :note_created,
      title: "Nota adicionada",
      description: "Uma observação foi registrada.",
      subject_type: "project",
      subject_id: project.id,
      metadata: %{"category" => "test"}
    }

    {:ok, activity} =
      Activities.create_activity(
        project,
        Map.merge(default_attrs, attrs),
        @execution_context
      )

    activity
  end

  describe "create_activity/3" do
    test "cria atividade vinculada ao projeto" do
      project = project_fixture()

      assert {:ok, %Activity{} = activity} =
               Activities.create_activity(
                 project,
                 %{
                   event: :note_created,
                   title: "Nota adicionada"
                 },
                 @execution_context
               )

      assert activity.project_id == project.id
      assert activity.event == :note_created
      assert activity.title == "Nota adicionada"
    end

    test "registra corretamente o contexto de execução" do
      project = project_fixture()

      activity = create_activity!(project)

      assert activity.actor_type == :user
      assert activity.actor_name == "Eric"
      assert activity.source == :web
    end

    test "define occurred_at automaticamente" do
      project = project_fixture()

      activity = create_activity!(project)

      assert %DateTime{} = activity.occurred_at
    end

    test "permite informar occurred_at manualmente" do
      project = project_fixture()
      occurred_at = ~U[2026-12-01 10:00:00Z]

      activity =
        create_activity!(project, %{occurred_at: occurred_at})

      assert activity.occurred_at == occurred_at
    end

    test "não cria atividade sem os campos obrigatórios" do
      project = project_fixture()

      assert {:error, changeset} =
               Activities.create_activity(
                 project,
                 %{},
                 @execution_context
               )

      assert errors_on(changeset).event
      assert errors_on(changeset).title
    end
  end

  describe "list_activities/2" do
    test "lista somente atividades do projeto informado" do
      project_1 = project_fixture()
      project_2 = project_fixture()

      activity_1 = create_activity!(project_1)
      activity_2 = create_activity!(project_2)

      activities = Activities.list_activities(project_1)

      assert activity_1.id in Enum.map(activities, & &1.id)
      refute activity_2.id in Enum.map(activities, & &1.id)
    end

    test "ordena atividades da mais recente para a mais antiga" do
      project = project_fixture()

      older =
        create_activity!(project, %{
          occurred_at: ~U[2026-12-01 10:00:00Z]
        })

      newer =
        create_activity!(project, %{
          occurred_at: ~U[2026-12-03 10:00:00Z]
        })

      middle =
        create_activity!(project, %{
          occurred_at: ~U[2026-12-02 10:00:00Z]
        })

      activities =
        project
        |> Activities.list_activities()
        |> Enum.filter(&(&1.event == :note_created))

      assert Enum.map(activities, & &1.id) == [
               newer.id,
               middle.id,
               older.id
             ]
    end

    test "respeita o limite informado" do
      project = project_fixture()

      for index <- 1..5 do
        create_activity!(project, %{
          title: "Atividade #{index}",
          occurred_at: DateTime.add(~U[2026-12-01 10:00:00Z], index, :second)
        })
      end

      activities = Activities.list_activities(project, limit: 2)

      assert length(activities) == 2
    end

    test "utiliza limite padrão quando o limite é inválido" do
      project = project_fixture()

      for index <- 1..3 do
        create_activity!(project, %{
          title: "Atividade #{index}",
          occurred_at: DateTime.add(~U[2026-12-01 10:00:00Z], index, :second)
        })
      end

      activities = Activities.list_activities(project, limit: -1)

      # Inclui também a atividade project_created da fixture.
      assert length(activities) == 4
    end

    test "limita a quantidade máxima de registros" do
      project = project_fixture()

      for index <- 1..105 do
        create_activity!(project, %{
          title: "Atividade #{index}",
          occurred_at: DateTime.add(~U[2026-12-01 10:00:00Z], index, :second)
        })
      end

      activities = Activities.list_activities(project, limit: 500)

      assert length(activities) == 100
    end
  end

  describe "get_activity!/2" do
    test "busca atividade pertencente ao projeto" do
      project = project_fixture()
      activity = create_activity!(project)

      assert Activities.get_activity!(project, activity.id).id == activity.id
    end

    test "não encontra atividade pertencente a outro projeto" do
      project_1 = project_fixture()
      project_2 = project_fixture()

      activity = create_activity!(project_1)

      assert_raise Ecto.NoResultsError, fn ->
        Activities.get_activity!(project_2, activity.id)
      end
    end
  end

  describe "deduplicação" do
    test "não permite repetir source_event_id na mesma origem e projeto" do
      project = project_fixture()

      attrs = %{
        event: :github_issue_opened,
        title: "Issue aberta",
        source_event_id: "github-delivery-123"
      }

      assert {:ok, _activity} =
               Activities.create_activity(
                 project,
                 attrs,
                 %{actor_type: :integration, actor_name: "GitHub", source: :github_actions}
               )

      assert {:error, changeset} =
               Activities.create_activity(
                 project,
                 attrs,
                 %{actor_type: :integration, actor_name: "GitHub", source: :github_actions}
               )

      assert errors_on(changeset).source_event_id
    end

    test "permite o mesmo source_event_id em projetos diferentes" do
      project_1 = project_fixture()
      project_2 = project_fixture()

      attrs = %{
        event: :github_issue_opened,
        title: "Issue aberta",
        source_event_id: "github-delivery-123"
      }

      context = %{
        actor_type: :integration,
        actor_name: "GitHub",
        source: :github_actions
      }

      assert {:ok, _} =
               Activities.create_activity(project_1, attrs, context)

      assert {:ok, _} =
               Activities.create_activity(project_2, attrs, context)
    end

    test "permite o mesmo source_event_id em origens diferentes" do
      project = project_fixture()

      attrs = %{
        event: :github_issue_opened,
        title: "Issue aberta",
        source_event_id: "event-123"
      }

      assert {:ok, _} =
               Activities.create_activity(
                 project,
                 attrs,
                 %{actor_type: :integration, actor_name: "GitHub", source: :github_actions}
               )

      assert {:ok, _} =
               Activities.create_activity(
                 project,
                 attrs,
                 %{actor_type: :agent, actor_name: "Agent", source: :mcp}
               )
    end
  end
end
