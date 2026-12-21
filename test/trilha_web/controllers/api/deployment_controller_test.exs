defmodule TrilhaWeb.Api.DeploymentControllerTest do
  use TrilhaWeb.ConnCase

  import Trilha.ProjectsFixtures

  alias Trilha.Activities
  alias Trilha.Projects

  @valid_attrs %{
    commit_sha: "abc123",
    source: "manual",
    deployed_at: "2026-12-07T10:00:00Z"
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

  defp deployment_fixture(repository, attrs \\ %{}) do
    {:ok, deployment} =
      Projects.create_deployment(
        repository,
        Enum.into(attrs, %{
          commit_sha: "abc123",
          source: :manual,
          deployed_at: ~U[2026-12-07 10:00:00Z]
        }),
        test_execution_context()
      )

    deployment
  end

  defp deployment_activities(project, event) do
    project
    |> Activities.list_activities()
    |> Enum.filter(&(&1.event == event))
  end

  describe "criar" do
    test "cria o deployment no repositório da URL com os valores padrão", %{
      conn: conn,
      repository: repository
    } do
      conn =
        post(conn, ~p"/api/repositories/#{repository}/deployments", deployment: @valid_attrs)

      repository_id = repository.id

      assert %{
               "id" => id,
               "repository_id" => ^repository_id,
               "commit_sha" => "abc123",
               "environment" => "dev",
               "status" => "pending",
               "source" => "manual",
               "deployed_at" => "2026-12-07T10:00:00Z"
             } = json_response(conn, 201)["data"]

      assert Projects.get_deployment!(id).repository_id == repository.id
    end

    test "pending não grava atividade", %{conn: conn, project: project, repository: repository} do
      conn =
        post(conn, ~p"/api/repositories/#{repository}/deployments", deployment: @valid_attrs)

      assert json_response(conn, 201)
      assert deployment_activities(project, :deployment_succeeded) == []
      assert deployment_activities(project, :deployment_failed) == []
    end

    test "success grava atividade com quem fez, vindo dos headers", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      conn =
        conn
        |> put_req_header("x-actor-name", "Claude")
        |> put_req_header("x-actor-type", "agent")
        |> put_req_header("x-source", "mcp")
        |> post(~p"/api/repositories/#{repository}/deployments",
          deployment: Map.put(@valid_attrs, :status, "success")
        )

      assert %{"id" => id} = json_response(conn, 201)["data"]

      assert [activity] = deployment_activities(project, :deployment_succeeded)

      assert {activity.actor_name, activity.actor_type, activity.source} ==
               {"Claude", :agent, :mcp}

      assert activity.subject_id == Ecto.UUID.cast!(id)
    end

    test "failure grava a atividade de falha", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      conn =
        post(conn, ~p"/api/repositories/#{repository}/deployments",
          deployment: Map.put(@valid_attrs, :status, "failure")
        )

      assert json_response(conn, 201)
      assert [_] = deployment_activities(project, :deployment_failed)
      assert deployment_activities(project, :deployment_succeeded) == []
    end

    test "o mesmo commit pode ir para stage e para prod", %{conn: conn, repository: repository} do
      for environment <- ["stage", "prod"] do
        conn =
          post(conn, ~p"/api/repositories/#{repository}/deployments",
            deployment: Map.put(@valid_attrs, :environment, environment)
          )

        assert %{"environment" => ^environment} = json_response(conn, 201)["data"]
      end

      assert length(Projects.list_deployments(Projects.get_project!(repository.project_id))) == 2
    end

    test "ignora um repository_id mandado no corpo", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      other = repository_fixture(project)

      conn =
        post(conn, ~p"/api/repositories/#{repository}/deployments",
          deployment: Map.put(@valid_attrs, :repository_id, other.id)
        )

      assert %{"id" => id} = json_response(conn, 201)["data"]
      assert Projects.get_deployment!(id).repository_id == repository.id
    end

    test "sem os campos obrigatórios dá 422 e não grava nada", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      conn = post(conn, ~p"/api/repositories/#{repository}/deployments", deployment: %{})

      assert %{"errors" => errors} = json_response(conn, 422)

      for field <- ["commit_sha", "source", "deployed_at"] do
        assert %{"field" => field, "message" => "can't be blank"} in errors
      end

      assert Projects.list_deployments(project) == []
    end

    for field <- ["environment", "status", "source"] do
      test "#{field} fora do enum dá 422", %{conn: conn, repository: repository} do
        conn =
          post(conn, ~p"/api/repositories/#{repository}/deployments",
            deployment: Map.put(@valid_attrs, String.to_existing_atom(unquote(field)), "pombo")
          )

        assert %{"field" => unquote(field), "message" => "is invalid"} in json_response(
                 conn,
                 422
               )["errors"]
      end
    end

    test "external_id repetido no mesmo repositório dá 422", %{
      conn: conn,
      repository: repository
    } do
      deployment_fixture(repository, %{external_id: "run-1"})

      conn =
        post(conn, ~p"/api/repositories/#{repository}/deployments",
          deployment: Map.put(@valid_attrs, :external_id, "run-1")
        )

      assert %{"message" => "Dados inválidos", "errors" => [_ | _]} = json_response(conn, 422)
    end

    test "o mesmo external_id é aceito em outro repositório", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      deployment_fixture(repository, %{external_id: "run-1"})
      other = repository_fixture(project)

      conn =
        post(conn, ~p"/api/repositories/#{other}/deployments",
          deployment: Map.put(@valid_attrs, :external_id, "run-1")
        )

      assert json_response(conn, 201)
    end

    test "repositório inexistente dá 404", %{conn: conn} do
      assert_error_sent 404, fn ->
        post(conn, ~p"/api/repositories/#{Ecto.UUID.generate()}/deployments",
          deployment: @valid_attrs
        )
      end
    end

    test "sem a chave deployment dá 400", %{conn: conn, repository: repository} do
      assert_error_sent 400, fn ->
        post(conn, ~p"/api/repositories/#{repository}/deployments", @valid_attrs)
      end
    end
  end

  describe "editar" do
    test "só muda o que foi enviado", %{conn: conn, repository: repository} do
      deployment = deployment_fixture(repository)

      conn =
        patch(conn, ~p"/api/deployments/#{deployment}",
          deployment: %{url: "https://trilha.example.com"}
        )

      assert %{
               "url" => "https://trilha.example.com",
               "commit_sha" => "abc123",
               "source" => "manual"
             } = json_response(conn, 200)["data"]
    end

    test "devolve o repository_id, sem o repositório na URL", %{
      conn: conn,
      repository: repository
    } do
      deployment = deployment_fixture(repository)

      conn = patch(conn, ~p"/api/deployments/#{deployment}", deployment: %{url: "https://a.b"})

      repository_id = repository.id

      assert %{"repository_id" => ^repository_id} = json_response(conn, 200)["data"]
    end

    test "de pending para success grava a atividade", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      deployment = deployment_fixture(repository)

      conn =
        conn
        |> put_req_header("x-actor-name", "Claude")
        |> put_req_header("x-actor-type", "agent")
        |> put_req_header("x-source", "mcp")
        |> patch(~p"/api/deployments/#{deployment}", deployment: %{status: "success"})

      assert %{"status" => "success"} = json_response(conn, 200)["data"]

      assert [activity] = deployment_activities(project, :deployment_succeeded)

      assert {activity.actor_name, activity.actor_type, activity.source} ==
               {"Claude", :agent, :mcp}
    end

    test "editar sem mudar o status não grava outra atividade", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      deployment = deployment_fixture(repository, %{status: :success})
      assert [_] = deployment_activities(project, :deployment_succeeded)

      conn = patch(conn, ~p"/api/deployments/#{deployment}", deployment: %{url: "https://a.b"})

      assert json_response(conn, 200)
      assert [_] = deployment_activities(project, :deployment_succeeded)
    end

    test "status fora do enum dá 422 e não altera", %{conn: conn, repository: repository} do
      deployment = deployment_fixture(repository)

      conn = patch(conn, ~p"/api/deployments/#{deployment}", deployment: %{status: "pombo"})

      assert %{"field" => "status", "message" => "is invalid"} in json_response(conn, 422)[
               "errors"
             ]

      assert Projects.get_deployment!(deployment.id).status == :pending
    end

    test "commit_sha vazio dá 422", %{conn: conn, repository: repository} do
      deployment = deployment_fixture(repository)

      conn = patch(conn, ~p"/api/deployments/#{deployment}", deployment: %{commit_sha: ""})

      assert %{"field" => "commit_sha", "message" => "can't be blank"} in json_response(
               conn,
               422
             )["errors"]
    end

    test "não troca o deployment de repositório", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      deployment = deployment_fixture(repository)
      other = repository_fixture(project)

      conn =
        patch(conn, ~p"/api/deployments/#{deployment}", deployment: %{repository_id: other.id})

      assert json_response(conn, 200)
      assert Projects.get_deployment!(deployment.id).repository_id == repository.id
    end

    test "id inexistente dá 404", %{conn: conn} do
      assert_error_sent 404, fn ->
        patch(conn, ~p"/api/deployments/#{Ecto.UUID.generate()}",
          deployment: %{url: "https://a.b"}
        )
      end
    end

    test "sem a chave deployment dá 400", %{conn: conn, repository: repository} do
      deployment = deployment_fixture(repository)

      assert_error_sent 400, fn ->
        patch(conn, ~p"/api/deployments/#{deployment}", %{url: "https://a.b"})
      end
    end
  end

  describe "excluir" do
    test "dá 204 e remove o deployment", %{conn: conn, project: project, repository: repository} do
      deployment = deployment_fixture(repository)

      assert conn |> delete(~p"/api/deployments/#{deployment}") |> response(204)
      assert Projects.list_deployments(project) == []
    end

    test "mantém a atividade do deployment", %{
      conn: conn,
      project: project,
      repository: repository
    } do
      deployment = deployment_fixture(repository, %{status: :success})

      assert conn |> delete(~p"/api/deployments/#{deployment}") |> response(204)
      assert [_] = deployment_activities(project, :deployment_succeeded)
    end

    test "id inexistente dá 404", %{conn: conn} do
      assert_error_sent 404, fn -> delete(conn, ~p"/api/deployments/#{Ecto.UUID.generate()}") end
    end

    test "excluir de novo dá 404", %{conn: conn, repository: repository} do
      deployment = deployment_fixture(repository)

      assert conn |> delete(~p"/api/deployments/#{deployment}") |> response(204)
      assert_error_sent 404, fn -> delete(conn, ~p"/api/deployments/#{deployment}") end
    end
  end

  describe "identificação de quem chama" do
    test "criar e editar, que podem gravar histórico, exigem os headers de autoria", %{
      project: project,
      repository: repository
    } do
      deployment = deployment_fixture(repository)
      conn = build_authed_conn()

      assert conn
             |> post(~p"/api/repositories/#{repository}/deployments", deployment: @valid_attrs)
             |> json_response(400)

      assert conn
             |> patch(~p"/api/deployments/#{deployment}", deployment: %{url: "https://a.b"})
             |> json_response(400)

      assert [_] = Projects.list_deployments(project)
    end

    test "excluir funciona sem os headers", %{project: project, repository: repository} do
      deployment = deployment_fixture(repository)

      assert build_authed_conn() |> delete(~p"/api/deployments/#{deployment}") |> response(204)
      assert Projects.list_deployments(project) == []
    end
  end
end
