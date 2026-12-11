defmodule TrilhaWeb.Api.DataControllerTest do
  use TrilhaWeb.ConnCase

  import Trilha.ProjectsFixtures

  alias Trilha.Activities
  alias Trilha.Github
  alias Trilha.Projects

  @keys ["categories", "projects", "repositories", "deployments", "items", "activities"]

  defp repository_fixture(project, full_name) do
    {:ok, repository} =
      Projects.create_repository(project, %{full_name: full_name}, test_execution_context())

    repository
  end

  defp deployment_fixture(repository) do
    {:ok, deployment} =
      Projects.create_deployment(
        repository,
        %{commit_sha: "abc123", source: :manual, deployed_at: ~U[2026-12-07 10:00:00Z]},
        test_execution_context()
      )

    deployment
  end

  defp item_fixture(repository, attrs \\ %{}) do
    {:ok, item} =
      Github.upsert_item(
        repository,
        Map.merge(
          %{
            kind: :issue,
            external_id: "1",
            title: "Erro no login",
            state: "open",
            payload: %{"labels" => ["bug"]},
            occurred_at: ~U[2026-12-07 10:00:00Z]
          },
          attrs
        ),
        test_execution_context()
      )

    item
  end

  defp read(conn), do: conn |> get(~p"/api/data") |> json_response(200)

  test "banco vazio devolve as seis chaves com listas vazias", %{conn: conn} do
    assert %{"data" => data} = read(conn)

    assert Enum.sort(Map.keys(data)) == Enum.sort(@keys)
    assert Enum.all?(data, fn {_key, list} -> list == [] end)
  end

  test "funciona sem os headers de autoria", %{conn: conn} do
    assert conn |> get(~p"/api/data") |> json_response(200)
  end

  test "devolve o que existe, de todos os projetos", %{conn: conn} do
    category = category_fixture()
    project = project_fixture(%{category_id: category.id})
    other_project = project_fixture()
    repository = repository_fixture(project, "eu/api")
    other_repository = repository_fixture(other_project, "eu/web")
    deployment = deployment_fixture(repository)
    item = item_fixture(other_repository)

    %{"data" => data} = read(conn)

    assert [%{"id" => category_id}] = data["categories"]
    assert category_id == category.id

    assert Enum.sort(Enum.map(data["projects"], & &1["id"])) ==
             Enum.sort([project.id, other_project.id])

    assert Enum.map(data["repositories"], & &1["full_name"]) == ["eu/api", "eu/web"]
    assert [%{"id" => deployment_id}] = data["deployments"]
    assert deployment_id == deployment.id
    assert [%{"id" => item_id}] = data["items"]
    assert item_id == item.id
    assert data["activities"] != []
  end

  test "repositório, deployment e item trazem o pai", %{conn: conn} do
    project = project_fixture()
    repository = repository_fixture(project, "eu/api")
    deployment_fixture(repository)
    item_fixture(repository)

    %{"data" => data} = read(conn)

    project_id = project.id
    repository_id = repository.id

    assert [%{"project_id" => ^project_id}] = data["repositories"]
    assert [%{"repository_id" => ^repository_id}] = data["deployments"]
    assert [%{"repository_id" => ^repository_id}] = data["items"]
  end

  test "os itens da lista não trazem o payload", %{conn: conn} do
    repository = repository_fixture(project_fixture(), "eu/api")
    item_fixture(repository)

    assert %{"data" => %{"items" => [item]}} = read(conn)

    refute Map.has_key?(item, "payload")
    assert item["external_id"] == "1"
  end

  test "deployments vêm do mais recente para o mais antigo", %{conn: conn} do
    repository = repository_fixture(project_fixture(), "eu/api")

    for {sha, deployed_at} <- [
          {"antigo", ~U[2026-12-01 10:00:00Z]},
          {"recente", ~U[2026-12-09 10:00:00Z]},
          {"meio", ~U[2026-12-05 10:00:00Z]}
        ] do
      {:ok, _} =
        Projects.create_deployment(
          repository,
          %{commit_sha: sha, source: :manual, deployed_at: deployed_at},
          test_execution_context()
        )
    end

    %{"data" => %{"deployments" => deployments}} = read(conn)

    assert Enum.map(deployments, & &1["commit_sha"]) == ["recente", "meio", "antigo"]
  end

  test "as atividades não são limitadas a 50", %{conn: conn} do
    project = project_fixture()

    for n <- 1..51 do
      {:ok, _} =
        Activities.create_activity(
          project,
          %{event: :note_created, title: "Nota #{n}"},
          test_execution_context()
        )
    end

    %{"data" => %{"activities" => activities}} = read(conn)

    # 51 notas mais a atividade de criação do projeto
    assert length(activities) > 50
    assert length(Enum.filter(activities, &(&1["event"] == "note_created"))) == 51
  end
end
