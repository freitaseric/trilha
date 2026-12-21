defmodule TrilhaWeb.Api.ItemControllerTest do
  use TrilhaWeb.ConnCase

  import Trilha.ProjectsFixtures

  alias Trilha.Activities
  alias Trilha.Github
  alias Trilha.Projects

  @issue %{
    kind: "issue",
    external_id: "1",
    title: "Erro no login",
    author: "eric",
    state: "open",
    url: "https://github.com/eu/api/issues/1",
    occurred_at: "2026-12-07T10:00:00Z"
  }

  setup %{conn: conn} do
    conn =
      conn
      |> put_req_header("x-actor-name", "Test Runner")
      |> put_req_header("x-actor-type", "system")
      |> put_req_header("x-source", "internal")

    project = project_fixture()

    %{conn: conn, project: project, repository: repository_fixture(project)}
  end

  defp repository_fixture(project) do
    {:ok, repository} =
      Projects.create_repository(
        project,
        %{full_name: "eu/api-#{System.unique_integer([:positive])}"},
        test_execution_context()
      )

    repository
  end

  defp item_fixture(repository, attrs \\ %{}) do
    {:ok, item} =
      Github.upsert_item(
        repository,
        Map.merge(
          %{kind: :issue, external_id: "1", state: "open", occurred_at: ~U[2026-12-07 10:00:00Z]},
          attrs
        ),
        test_execution_context()
      )

    item
  end

  defp upsert(conn, repository, item),
    do: post(conn, ~p"/api/repositories/#{repository}/items", item: item)

  defp item_activities(project) do
    project
    |> Activities.list_activities()
    |> Enum.filter(&(&1.subject_type == "github_item"))
  end

  describe "upsert" do
    test "cria o item no repositório da URL e responde 200", %{
      conn: conn,
      repository: repository
    } do
      conn = upsert(conn, repository, @issue)

      repository_id = repository.id

      assert %{
               "id" => id,
               "repository_id" => ^repository_id,
               "kind" => "issue",
               "title" => "Erro no login",
               "author" => "eric",
               "state" => "open",
               "occurred_at" => "2026-12-07T10:00:00Z",
               "processed_at" => nil
             } = json_response(conn, 200)["data"]

      assert Github.get_item!(id).repository_id == repository.id
    end

    test "o mesmo item mandado de novo continua um só", %{conn: conn, repository: repository} do
      first = conn |> upsert(repository, @issue) |> json_response(200)
      again = conn |> upsert(repository, @issue) |> json_response(200)

      assert first["data"]["id"] == again["data"]["id"]
      assert [_] = Github.list_items(repository)
    end

    test "o item que mudou é atualizado, não duplicado", %{conn: conn, repository: repository} do
      first = conn |> upsert(repository, @issue) |> json_response(200)
      again = conn |> upsert(repository, %{@issue | state: "closed"}) |> json_response(200)

      assert first["data"]["id"] == again["data"]["id"]
      assert again["data"]["state"] == "closed"
      assert [%{state: "closed"}] = Github.list_items(repository)
    end

    test "o mesmo external_id com outro kind é outro item", %{conn: conn, repository: repository} do
      conn |> upsert(repository, @issue) |> json_response(200)
      conn |> upsert(repository, %{@issue | kind: "pull_request"}) |> json_response(200)

      assert length(Github.list_items(repository)) == 2
    end

    test "o mesmo external_id em outro repositório é outro item", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      other = repository_fixture(project)

      conn |> upsert(repository, @issue) |> json_response(200)
      conn |> upsert(other, @issue) |> json_response(200)

      assert [_] = Github.list_items(repository)
      assert [_] = Github.list_items(other)
    end

    test "guarda o payload", %{conn: conn, repository: repository} do
      payload = %{"labels" => ["bug"], "number" => 1}

      conn = upsert(conn, repository, Map.put(@issue, :payload, payload))

      assert %{"payload" => ^payload} = json_response(conn, 200)["data"]
    end

    test "ignora um repository_id mandado no corpo", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      other = repository_fixture(project)

      conn = upsert(conn, repository, Map.put(@issue, :repository_id, other.id))

      assert json_response(conn, 200)
      assert [_] = Github.list_items(repository)
      assert Github.list_items(other) == []
    end

    test "sem os campos obrigatórios dá 422 e não grava nada", %{
      conn: conn,
      repository: repository
    } do
      conn = upsert(conn, repository, %{})

      assert %{"errors" => errors} = json_response(conn, 422)

      for field <- ["kind", "external_id", "occurred_at"] do
        assert %{"field" => field, "message" => "can't be blank"} in errors
      end

      assert Github.list_items(repository) == []
    end

    test "kind fora do enum dá 422", %{conn: conn, repository: repository} do
      conn = upsert(conn, repository, %{@issue | kind: "pombo"})

      assert %{"field" => "kind", "message" => "is invalid"} in json_response(conn, 422)["errors"]
    end

    test "repositório inexistente dá 404", %{conn: conn} do
      assert_error_sent 404, fn ->
        post(conn, ~p"/api/repositories/#{Ecto.UUID.generate()}/items", item: @issue)
      end
    end

    test "sem a chave item dá 400", %{conn: conn, repository: repository} do
      assert_error_sent 400, fn ->
        post(conn, ~p"/api/repositories/#{repository}/items", @issue)
      end
    end
  end

  describe "atividades" do
    test "issue aberta grava a atividade com quem fez e a data do item", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      conn =
        conn
        |> put_req_header("x-actor-name", "Claude")
        |> put_req_header("x-actor-type", "agent")
        |> put_req_header("x-source", "mcp")
        |> upsert(repository, @issue)

      assert %{"id" => id} = json_response(conn, 200)["data"]

      assert [activity] = item_activities(project)
      assert activity.event == :github_issue_opened
      assert activity.title == "Issue aberta: Erro no login"
      assert activity.subject_id == Ecto.UUID.cast!(id)
      assert activity.occurred_at == ~U[2026-12-07 10:00:00Z]

      assert {activity.actor_name, activity.actor_type, activity.source} ==
               {"Claude", :agent, :mcp}
    end

    test "mandar a mesma issue de novo não repete a atividade", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      conn |> upsert(repository, @issue) |> json_response(200)
      conn |> upsert(repository, @issue) |> json_response(200)
      conn |> upsert(repository, %{@issue | title: "Outro título"}) |> json_response(200)

      assert [_only_one] = item_activities(project)
    end

    test "issue fechada não grava atividade", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      conn |> upsert(repository, %{@issue | state: "closed"}) |> json_response(200)

      assert item_activities(project) == []
    end

    test "pull request só grava atividade quando é mesclado", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      pull_request = %{@issue | kind: "pull_request", external_id: "7", title: "Corrige o login"}

      conn |> upsert(repository, %{pull_request | state: "open"}) |> json_response(200)
      assert item_activities(project) == []

      conn |> upsert(repository, %{pull_request | state: "merged"}) |> json_response(200)

      assert [activity] = item_activities(project)
      assert activity.event == :github_pull_request_merged
      assert activity.title == "Pull request mesclado: Corrige o login"
    end

    test "kinds sem atividade não gravam nada", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      for kind <- ["commit", "push", "workflow_run", "release", "milestone"] do
        conn
        |> upsert(repository, %{@issue | kind: kind, external_id: kind})
        |> json_response(200)
      end

      assert item_activities(project) == []
    end
  end

  describe "excluir" do
    test "dá 204 e remove o item", %{conn: conn, repository: repository} do
      item = item_fixture(repository)

      assert conn |> delete(~p"/api/items/#{item}") |> response(204)
      assert Github.list_items(repository) == []
    end

    test "mantém a atividade do item", %{conn: conn, project: project, repository: repository} do
      item = item_fixture(repository)
      assert [_] = item_activities(project)

      assert conn |> delete(~p"/api/items/#{item}") |> response(204)
      assert [_] = item_activities(project)
    end

    test "id inexistente dá 404", %{conn: conn} do
      assert_error_sent 404, fn -> delete(conn, ~p"/api/items/#{Ecto.UUID.generate()}") end
    end

    test "excluir de novo dá 404", %{conn: conn, repository: repository} do
      item = item_fixture(repository)

      assert conn |> delete(~p"/api/items/#{item}") |> response(204)
      assert_error_sent 404, fn -> delete(conn, ~p"/api/items/#{item}") end
    end
  end

  describe "identificação de quem chama" do
    test "o upsert, que grava histórico, exige os headers de autoria", %{repository: repository} do
      assert build_authed_conn() |> upsert(repository, @issue) |> json_response(400)
      assert Github.list_items(repository) == []
    end

    test "excluir funciona sem os headers", %{repository: repository} do
      item = item_fixture(repository)

      assert build_authed_conn() |> delete(~p"/api/items/#{item}") |> response(204)
      assert Github.list_items(repository) == []
    end
  end
end
