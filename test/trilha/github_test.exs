defmodule Trilha.GithubTest do
  use Trilha.DataCase

  import Trilha.ProjectsFixtures

  alias Trilha.Activities
  alias Trilha.Github
  alias Trilha.Github.Item
  alias Trilha.Projects
  alias Trilha.Projects.Project

  @attrs %{
    kind: :pull_request,
    external_id: "1",
    state: "open",
    occurred_at: ~U[2026-12-07 10:00:00Z]
  }

  setup do
    {:ok, repository} =
      Projects.create_repository(
        project_fixture(),
        %{full_name: "eu/api"},
        test_execution_context()
      )

    %{repository: repository}
  end

  defp upsert(repository, attrs),
    do: Github.upsert_item(repository, attrs, test_execution_context())

  defp github_activities(repository) do
    Project
    |> Repo.get!(repository.project_id)
    |> Activities.list_activities()
    |> Enum.filter(&(&1.subject_type == "github_item"))
  end

  defp processed_item(repository) do
    {:ok, item} = upsert(repository, @attrs)

    item
    |> Ecto.Changeset.change(processed_at: DateTime.utc_now(:second))
    |> Repo.update!()
  end

  test "item novo é criado", %{repository: repository} do
    assert {:ok, item} = upsert(repository, @attrs)
    assert item.state == "open"
  end

  test "o mesmo item atualizado continua um só", %{repository: repository} do
    {:ok, _} = upsert(repository, @attrs)
    {:ok, _} = upsert(repository, %{@attrs | state: "merged"})

    assert [item] = Github.list_items(repository)
    assert item.state == "merged"
  end

  test "item que mudou volta para a fila", %{repository: repository} do
    processed_item(repository)

    assert {:ok, item} = upsert(repository, %{@attrs | state: "merged"})
    assert item.processed_at == nil
  end

  test "item que não mudou continua processado", %{repository: repository} do
    processed_item(repository)

    assert {:ok, item} = upsert(repository, @attrs)
    assert item.processed_at != nil
  end

  test "outro item do mesmo repositório não sobrescreve o primeiro", %{repository: repository} do
    {:ok, _} = upsert(repository, @attrs)
    {:ok, _} = upsert(repository, %{@attrs | external_id: "2"})

    assert length(Github.list_items(repository)) == 2
  end

  describe "atividades" do
    test "issue aberta gera atividade com a data do item", %{repository: repository} do
      attrs = %{@attrs | kind: :issue} |> Map.put(:title, "Erro no login")

      assert {:ok, item} = upsert(repository, attrs)

      assert [activity] = github_activities(repository)
      assert activity.event == :github_issue_opened
      assert activity.title == "Issue aberta: Erro no login"
      assert activity.subject_id == item.id
      assert activity.occurred_at == attrs.occurred_at
    end

    test "pull request gera atividade só quando é mesclado", %{repository: repository} do
      {:ok, _} = upsert(repository, @attrs)
      assert github_activities(repository) == []

      {:ok, _} = upsert(repository, %{@attrs | state: "merged"})

      assert [activity] = github_activities(repository)
      assert activity.event == :github_pull_request_merged
    end

    test "sincronizar ou editar de novo não repete a atividade", %{repository: repository} do
      attrs = %{@attrs | state: "merged"}

      {:ok, _} = upsert(repository, attrs)
      {:ok, _} = upsert(repository, attrs)
      {:ok, _} = upsert(repository, Map.put(attrs, :title, "Novo título"))

      assert [_only_one] = github_activities(repository)
    end

    test "falha na atividade desfaz o item", %{repository: repository} do
      context = %{test_execution_context() | actor_name: nil}

      assert {:error, changeset} =
               Github.upsert_item(repository, %{@attrs | state: "merged"}, context)

      assert "can't be blank" in errors_on(changeset).actor_name
      assert Github.list_items(repository) == []
    end
  end

  describe "tipos e CRUD de itens" do
    test "aceita issue, release e milestone", %{repository: repository} do
      for kind <- [:issue, :release, :milestone] do
        assert {:ok, %Item{kind: ^kind}} = upsert(repository, %{@attrs | kind: kind})
      end

      assert length(Github.list_items(repository)) == 3
    end

    test "criar, buscar, editar e excluir um item", %{repository: repository} do
      assert {:ok, item} = Github.create_item(repository, @attrs)
      assert Github.get_item!(item.id).external_id == "1"

      assert {:ok, updated} = Github.update_item(item, %{state: "closed"})
      assert updated.state == "closed"

      assert {:ok, _} = Github.delete_item(updated)
      assert_raise Ecto.NoResultsError, fn -> Github.get_item!(item.id) end
    end
  end
end
