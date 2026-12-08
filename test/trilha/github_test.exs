defmodule Trilha.GithubTest do
  use Trilha.DataCase

  import Trilha.ProjectsFixtures

  alias Trilha.Github
  alias Trilha.Projects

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

  defp processed_item(repository) do
    {:ok, item} = Github.upsert_item(repository, @attrs)

    item
    |> Ecto.Changeset.change(processed_at: DateTime.utc_now(:second))
    |> Repo.update!()
  end

  test "item novo é criado", %{repository: repository} do
    assert {:ok, item} = Github.upsert_item(repository, @attrs)
    assert item.state == "open"
  end

  test "o mesmo item atualizado continua um só", %{repository: repository} do
    {:ok, _} = Github.upsert_item(repository, @attrs)
    {:ok, _} = Github.upsert_item(repository, %{@attrs | state: "merged"})

    assert [item] = Github.list_items(repository)
    assert item.state == "merged"
  end

  test "item que mudou volta para a fila", %{repository: repository} do
    processed_item(repository)

    assert {:ok, item} = Github.upsert_item(repository, %{@attrs | state: "merged"})
    assert item.processed_at == nil
  end

  test "item que não mudou continua processado", %{repository: repository} do
    processed_item(repository)

    assert {:ok, item} = Github.upsert_item(repository, @attrs)
    assert item.processed_at != nil
  end

  test "outro item do mesmo repositório não sobrescreve o primeiro", %{repository: repository} do
    {:ok, _} = Github.upsert_item(repository, @attrs)
    {:ok, _} = Github.upsert_item(repository, %{@attrs | external_id: "2"})

    assert length(Github.list_items(repository)) == 2
  end
end
