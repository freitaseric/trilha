defmodule TrilhaWeb.Api.CategoryControllerTest do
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

  test "cria uma categoria", %{conn: conn} do
    conn = post(conn, ~p"/api/categories", category: %{name: "Pessoal"})

    assert %{"name" => "Pessoal"} = json_response(conn, 201)["data"]
  end

  test "nome repetido dá 422", %{conn: conn} do
    category = category_fixture()

    conn = post(conn, ~p"/api/categories", category: %{name: category.name})

    assert %{"field" => "name", "message" => "has already been taken"} in json_response(conn, 422)[
             "errors"
           ]
  end

  test "editar só muda o que foi enviado", %{conn: conn} do
    category = category_fixture()

    conn =
      patch(conn, ~p"/api/categories/#{category.id}", category: %{description: "Descrição nova"})

    category_name = category.name

    assert %{"name" => ^category_name, "description" => "Descrição nova"} =
             json_response(conn, 200)["data"]
  end

  test "excluir dá 204", %{conn: conn} do
    category = category_fixture()

    conn = delete(conn, ~p"/api/categories/#{category.id}")

    assert response(conn, 204)
    assert_raise Ecto.NoResultsError, fn -> Projects.get_category!(category.id) end
  end

  describe "criar" do
    test "usa os valores padrão de cor e ícone", %{conn: conn} do
      conn = post(conn, ~p"/api/categories", category: %{name: "Pessoal"})

      assert %{"id" => id, "color" => "#0055AA", "icon_name" => "hero-home", "description" => nil} =
               json_response(conn, 201)["data"]

      assert Projects.get_category!(id).name == "Pessoal"
    end

    test "sem nome dá 422 com o erro do campo", %{conn: conn} do
      conn = post(conn, ~p"/api/categories", category: %{description: "sem nome"})

      assert %{"message" => "Dados inválidos", "errors" => errors} = json_response(conn, 422)
      assert %{"field" => "name", "message" => "can't be blank"} in errors
      assert Projects.list_categories() == []
    end

    test "sem a chave category dá 400", %{conn: conn} do
      assert_error_sent 400, fn -> post(conn, ~p"/api/categories", %{name: "Pessoal"}) end
    end
  end

  describe "editar" do
    test "com nome vazio dá 422 e não altera", %{conn: conn} do
      category = category_fixture()

      conn = patch(conn, ~p"/api/categories/#{category}", category: %{name: ""})

      assert %{"field" => "name", "message" => "can't be blank"} in json_response(conn, 422)[
               "errors"
             ]

      assert Projects.get_category!(category.id).name == category.name
    end

    test "com nome de outra categoria dá 422", %{conn: conn} do
      category = category_fixture()
      other = category_fixture()

      conn = patch(conn, ~p"/api/categories/#{category}", category: %{name: other.name})

      assert %{"field" => "name", "message" => "has already been taken"} in json_response(
               conn,
               422
             )["errors"]
    end

    test "id inexistente dá 404", %{conn: conn} do
      assert_error_sent 404, fn ->
        patch(conn, ~p"/api/categories/#{Ecto.UUID.generate()}", category: %{color: "#FF0000"})
      end
    end

    test "sem a chave category dá 400", %{conn: conn} do
      category = category_fixture()

      assert_error_sent 400, fn ->
        patch(conn, ~p"/api/categories/#{category}", %{color: "#FF0000"})
      end
    end
  end

  describe "excluir" do
    test "id inexistente dá 404", %{conn: conn} do
      assert_error_sent 404, fn -> delete(conn, ~p"/api/categories/#{Ecto.UUID.generate()}") end
    end

    test "excluir de novo a mesma categoria dá 404", %{conn: conn} do
      category = category_fixture()

      assert conn |> delete(~p"/api/categories/#{category}") |> response(204)

      assert_error_sent 404, fn -> delete(conn, ~p"/api/categories/#{category}") end
    end

    test "deixa os projetos da categoria sem categoria", %{conn: conn} do
      category = category_fixture()
      project = project_fixture(%{category_id: category.id})

      assert conn |> delete(~p"/api/categories/#{category}") |> response(204)

      assert Projects.get_project!(project.id).category_id == nil
    end
  end
end
