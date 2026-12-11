defmodule TrilhaWeb.Plugs.ExecutionContextTest do
  use TrilhaWeb.ConnCase

  alias Trilha.Activities.Activity
  alias Trilha.Projects
  alias TrilhaWeb.Plugs.ExecutionContext

  @headers ~w(x-actor-name x-actor-type x-source)

  defp with_headers(conn, overrides \\ %{}) do
    %{"x-actor-name" => "Claude", "x-actor-type" => "agent", "x-source" => "mcp"}
    |> Map.merge(overrides)
    |> Enum.reduce(conn, fn {key, value}, conn -> put_req_header(conn, key, value) end)
  end

  defp run(conn), do: ExecutionContext.call(conn, ExecutionContext.init([]))

  defp assert_rejected(conn, header) do
    assert conn.halted
    assert conn.status == 400
    assert %{"message" => message} = Jason.decode!(conn.resp_body)
    assert message =~ header
  end

  describe "headers válidos" do
    test "guardam o contexto de execução no conn", %{conn: conn} do
      conn = conn |> with_headers() |> run()

      refute conn.halted

      assert conn.assigns.execution_context == %{
               actor_name: "Claude",
               actor_type: :agent,
               source: :mcp
             }
    end

    test "todo valor do enum de actor_type é aceito", %{conn: conn} do
      for actor_type <- Ecto.Enum.values(Activity, :actor_type) do
        conn = conn |> with_headers(%{"x-actor-type" => to_string(actor_type)}) |> run()

        refute conn.halted
        assert conn.assigns.execution_context.actor_type == actor_type
      end
    end

    test "todo valor do enum de source é aceito", %{conn: conn} do
      for source <- Ecto.Enum.values(Activity, :source) do
        conn = conn |> with_headers(%{"x-source" => to_string(source)}) |> run()

        refute conn.halted
        assert conn.assigns.execution_context.source == source
      end
    end
  end

  describe "headers recusados" do
    for header <- @headers do
      test "sem #{header} responde 400 e para o pedido", %{conn: conn} do
        conn = conn |> with_headers() |> delete_req_header(unquote(header)) |> run()

        assert_rejected(conn, unquote(header))
        refute Map.has_key?(conn.assigns, :execution_context)
      end

      test "#{header} repetido responde 400, não 500", %{conn: conn} do
        conn = with_headers(conn)
        conn = %{conn | req_headers: [{unquote(header), "web"} | conn.req_headers]}

        assert_rejected(run(conn), unquote(header))
      end
    end

    test "x-actor-type fora do enum responde 400", %{conn: conn} do
      conn = conn |> with_headers(%{"x-actor-type" => "pombo"}) |> run()

      assert_rejected(conn, "x-actor-type")
    end

    test "x-source fora do enum responde 400", %{conn: conn} do
      conn = conn |> with_headers(%{"x-source" => "pombo"}) |> run()

      assert_rejected(conn, "x-source")
    end

    test "o valor do enum diferencia maiúsculas de minúsculas", %{conn: conn} do
      conn = conn |> with_headers(%{"x-source" => "MCP"}) |> run()

      assert_rejected(conn, "x-source")
    end
  end

  describe "no pipeline da API" do
    test "rota que grava histórico, sem headers, não chega ao controller", %{conn: conn} do
      conn = post(conn, ~p"/api/projects", project: %{slug: "TRL", name: "Trilha"})

      assert %{"message" => _} = json_response(conn, 400)
      assert Projects.list_projects() == []
    end

    test "header inválido também barra a edição de projeto", %{conn: conn} do
      project = Trilha.ProjectsFixtures.project_fixture()
      conn = with_headers(conn, %{"x-source" => "pombo"})

      assert conn
             |> patch(~p"/api/projects/#{project}", project: %{name: "Outro nome"})
             |> json_response(400)

      assert Projects.get_project!(project.id).name == project.name
    end

    test "rotas que não gravam histórico funcionam sem headers", %{conn: conn} do
      category = category_fixture()

      assert conn
             |> post(~p"/api/categories", category: %{name: "Pessoal"})
             |> json_response(201)

      assert conn
             |> patch(~p"/api/categories/#{category}", category: %{color: "#FF0000"})
             |> json_response(200)

      assert conn |> delete(~p"/api/categories/#{category}") |> response(204)
    end
  end

  defp category_fixture, do: Trilha.ProjectsFixtures.category_fixture()
end
