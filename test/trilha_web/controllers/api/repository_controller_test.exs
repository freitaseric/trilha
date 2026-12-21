defmodule TrilhaWeb.Api.RepositoryControllerTest do
  use TrilhaWeb.ConnCase

  import Trilha.ProjectsFixtures

  alias Trilha.Activities
  alias Trilha.Projects

  setup %{conn: conn} do
    conn =
      conn
      |> put_req_header("x-actor-name", "Test Runner")
      |> put_req_header("x-actor-type", "system")
      |> put_req_header("x-source", "internal")

    %{conn: conn, project: project_fixture()}
  end

  defp repository_fixture(project, attrs \\ %{}) do
    {:ok, repository} =
      Projects.create_repository(
        project,
        Enum.into(attrs, %{full_name: "eu/api-#{System.unique_integer([:positive])}"}),
        test_execution_context()
      )

    repository
  end

  describe "criar" do
    test "cria o repositório dentro do projeto da URL", %{conn: conn, project: project} do
      conn =
        post(conn, ~p"/api/projects/#{project}/repositories",
          repository: %{full_name: "eu/trilha", default_branch: "main"}
        )

      assert %{"id" => id, "full_name" => "eu/trilha", "default_branch" => "main"} =
               json_response(conn, 201)["data"]

      assert [%{id: ^id}] = Projects.list_repositories(project)
    end

    test "devolve o project_id do projeto da URL", %{conn: conn, project: project} do
      conn =
        post(conn, ~p"/api/projects/#{project}/repositories",
          repository: %{full_name: "eu/trilha"}
        )

      project_id = project.id

      assert %{"project_id" => ^project_id} = json_response(conn, 201)["data"]
    end

    test "grava a atividade com quem fez, vindo dos headers", %{conn: conn, project: project} do
      conn =
        conn
        |> put_req_header("x-actor-name", "Claude")
        |> put_req_header("x-actor-type", "agent")
        |> put_req_header("x-source", "mcp")
        |> post(~p"/api/projects/#{project}/repositories", repository: %{full_name: "eu/trilha"})

      assert %{"id" => id} = json_response(conn, 201)["data"]

      assert [activity] =
               project
               |> Activities.list_activities()
               |> Enum.filter(&(&1.event == :repository_connected))

      assert {activity.actor_name, activity.actor_type, activity.source} ==
               {"Claude", :agent, :mcp}

      assert activity.subject_id == Ecto.UUID.cast!(id)
    end

    test "ignora um project_id mandado no corpo", %{conn: conn, project: project} do
      other = project_fixture()

      conn =
        post(conn, ~p"/api/projects/#{project}/repositories",
          repository: %{full_name: "eu/trilha", project_id: other.id}
        )

      assert json_response(conn, 201)
      assert [_] = Projects.list_repositories(project)
      assert Projects.list_repositories(other) == []
    end

    test "sem full_name dá 422 e não grava nada", %{conn: conn, project: project} do
      conn = post(conn, ~p"/api/projects/#{project}/repositories", repository: %{})

      assert %{"field" => "full_name", "message" => "can't be blank"} in json_response(conn, 422)[
               "errors"
             ]

      assert Projects.list_repositories(project) == []
    end

    test "full_name repetido no mesmo projeto dá 422", %{conn: conn, project: project} do
      repository = repository_fixture(project)

      conn =
        post(conn, ~p"/api/projects/#{project}/repositories",
          repository: %{full_name: repository.full_name}
        )

      assert %{"field" => "full_name", "message" => "has already been taken"} in json_response(
               conn,
               422
             )["errors"]
    end

    test "o mesmo full_name é aceito em outro projeto", %{conn: conn, project: project} do
      repository = repository_fixture(project)
      other = project_fixture()

      conn =
        post(conn, ~p"/api/projects/#{other}/repositories",
          repository: %{full_name: repository.full_name}
        )

      assert json_response(conn, 201)
    end

    test "github_id repetido dá 422", %{conn: conn, project: project} do
      repository_fixture(project, %{github_id: 42})

      conn =
        post(conn, ~p"/api/projects/#{project}/repositories",
          repository: %{full_name: "eu/outro", github_id: 42}
        )

      assert %{"field" => "github_id", "message" => "has already been taken"} in json_response(
               conn,
               422
             )["errors"]
    end

    test "projeto inexistente dá 404", %{conn: conn} do
      assert_error_sent 404, fn ->
        post(conn, ~p"/api/projects/#{Ecto.UUID.generate()}/repositories",
          repository: %{full_name: "eu/trilha"}
        )
      end
    end

    test "sem a chave repository dá 400", %{conn: conn, project: project} do
      assert_error_sent 400, fn ->
        post(conn, ~p"/api/projects/#{project}/repositories", %{full_name: "eu/trilha"})
      end
    end
  end

  describe "editar" do
    test "só muda o que foi enviado", %{conn: conn, project: project} do
      repository = repository_fixture(project)

      conn =
        patch(conn, ~p"/api/repositories/#{repository}", repository: %{default_branch: "main"})

      full_name = repository.full_name

      assert %{"full_name" => ^full_name, "default_branch" => "main"} =
               json_response(conn, 200)["data"]
    end

    test "devolve o project_id do repositório, sem o projeto na URL", %{
      conn: conn,
      project: project
    } do
      repository = repository_fixture(project)

      conn =
        patch(conn, ~p"/api/repositories/#{repository}", repository: %{default_branch: "main"})

      project_id = project.id

      assert %{"project_id" => ^project_id} = json_response(conn, 200)["data"]
    end

    test "não troca o repositório de projeto", %{conn: conn, project: project} do
      repository = repository_fixture(project)
      other = project_fixture()

      conn = patch(conn, ~p"/api/repositories/#{repository}", repository: %{project_id: other.id})

      assert json_response(conn, 200)
      assert Projects.get_repository!(repository.id).project_id == project.id
    end

    test "com full_name vazio dá 422 e não altera", %{conn: conn, project: project} do
      repository = repository_fixture(project)

      conn = patch(conn, ~p"/api/repositories/#{repository}", repository: %{full_name: ""})

      assert %{"field" => "full_name", "message" => "can't be blank"} in json_response(conn, 422)[
               "errors"
             ]

      assert Projects.get_repository!(repository.id).full_name == repository.full_name
    end

    test "com full_name de outro repositório do projeto dá 422", %{conn: conn, project: project} do
      repository = repository_fixture(project)
      other = repository_fixture(project)

      conn =
        patch(conn, ~p"/api/repositories/#{repository}",
          repository: %{full_name: other.full_name}
        )

      assert %{"field" => "full_name", "message" => "has already been taken"} in json_response(
               conn,
               422
             )["errors"]
    end

    test "id inexistente dá 404", %{conn: conn} do
      assert_error_sent 404, fn ->
        patch(conn, ~p"/api/repositories/#{Ecto.UUID.generate()}",
          repository: %{default_branch: "main"}
        )
      end
    end

    test "sem a chave repository dá 400", %{conn: conn, project: project} do
      repository = repository_fixture(project)

      assert_error_sent 400, fn ->
        patch(conn, ~p"/api/repositories/#{repository}", %{default_branch: "main"})
      end
    end
  end

  describe "excluir" do
    test "dá 204 e remove o repositório", %{conn: conn, project: project} do
      repository = repository_fixture(project)

      assert conn |> delete(~p"/api/repositories/#{repository}") |> response(204)
      assert Projects.list_repositories(project) == []
    end

    test "id inexistente dá 404", %{conn: conn} do
      assert_error_sent 404, fn -> delete(conn, ~p"/api/repositories/#{Ecto.UUID.generate()}") end
    end

    test "excluir de novo dá 404", %{conn: conn, project: project} do
      repository = repository_fixture(project)

      assert conn |> delete(~p"/api/repositories/#{repository}") |> response(204)
      assert_error_sent 404, fn -> delete(conn, ~p"/api/repositories/#{repository}") end
    end
  end

  describe "identificação de quem chama" do
    test "criar, que grava histórico, exige os headers de autoria", %{project: project} do
      conn =
        post(build_authed_conn(), ~p"/api/projects/#{project}/repositories",
          repository: %{full_name: "eu/x"}
        )

      assert json_response(conn, 400)
      assert Projects.list_repositories(project) == []
    end

    test "editar e excluir funcionam sem os headers", %{project: project} do
      repository = repository_fixture(project)
      conn = build_authed_conn()

      assert conn
             |> patch(~p"/api/repositories/#{repository}", repository: %{default_branch: "main"})
             |> json_response(200)

      assert conn |> delete(~p"/api/repositories/#{repository}") |> response(204)
    end
  end
end
