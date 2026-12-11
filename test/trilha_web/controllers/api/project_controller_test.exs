defmodule TrilhaWeb.Api.ProjectControllerTest do
  use TrilhaWeb.ConnCase

  import Trilha.ProjectsFixtures

  alias Trilha.Projects

  setup %{conn: conn} do
    conn =
      conn
      |> put_req_header("x-actor-name", "Test Runner")
      |> put_req_header("x-actor-type", "system")
      |> put_req_header("x-source", "internal")

    %{conn: conn}
  end

  test "cria um projeto", %{conn: conn} do
    conn = post(conn, ~p"/api/projects", project: %{slug: "TRL", name: "Trilha"})

    assert %{"slug" => "TRL", "name" => "Trilha"} = json_response(conn, 201)["data"]
  end

  test "slug repetido dá 422", %{conn: conn} do
    project = project_fixture()

    conn = post(conn, ~p"/api/projects", project: %{slug: project.slug, name: project.name})

    assert %{"field" => "slug", "message" => "has already been taken"} in json_response(conn, 422)[
             "errors"
           ]
  end

  test "editar só muda o que foi enviado", %{conn: conn} do
    project = project_fixture()

    conn =
      patch(conn, ~p"/api/projects/#{project.id}", project: %{name: "Novo nome"})

    project_slug = project.slug

    assert %{"slug" => ^project_slug, "name" => "Novo nome"} =
             json_response(conn, 200)["data"]
  end

  test "excluir dá 204", %{conn: conn} do
    project = project_fixture()

    conn = delete(conn, ~p"/api/projects/#{project.id}")

    assert response(conn, 204)
    assert_raise Ecto.NoResultsError, fn -> Projects.get_project!(project.id) end
  end
end
