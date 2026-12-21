defmodule TrilhaWeb.ActivityLiveTest do
  use TrilhaWeb.ConnCase

  import Phoenix.LiveViewTest
  import Trilha.ProjectsFixtures

  alias Trilha.Activities

  @execution_context %{actor_type: :user, actor_name: "Eric", source: :web}

  test "mostra o subject a partir do metadata, sem consultá-lo", %{conn: conn} do
    project = project_fixture()

    {:ok, _} =
      Activities.create_activity(
        project,
        %{
          event: :deployment_succeeded,
          title: "Deploy",
          subject_type: "deployment",
          subject_id: Ecto.UUID.generate(),
          metadata: %{"environment" => "prod", "commit_sha" => "abcdef1234567"}
        },
        @execution_context
      )

    {:ok, view, _html} = live(conn, ~p"/activity")

    assert has_element?(view, "#activities span", "Sobre: Deploy em prod (abcdef1)")
  end

  test "filtra por canal e por busca", %{conn: conn} do
    project = project_fixture()

    for {title, source} <- [{"Veio da web", :web}, {"Veio do mcp", :mcp}] do
      {:ok, _} =
        Activities.create_activity(
          project,
          %{event: :note_created, title: title},
          %{@execution_context | source: source}
        )
    end

    {:ok, view, _html} = live(conn, ~p"/activity")
    assert has_element?(view, "#activities", "Veio da web")
    assert has_element?(view, "#activities", "Veio do mcp")

    view |> form("#filter-form", filters: %{source: "mcp"}) |> render_change()
    refute has_element?(view, "#activities", "Veio da web")
    assert has_element?(view, "#activities", "Veio do mcp")

    view |> element("button[phx-click=clear]") |> render_click()
    assert has_element?(view, "#activities", "Veio da web")

    view |> form("#filter-form", filters: %{q: "web"}) |> render_change()
    refute has_element?(view, "#activities", "Veio do mcp")

    view |> form("#titlebar-search", %{q: "do mcp"}) |> render_change()
    refute has_element?(view, "#activities", "Veio da web")
    assert has_element?(view, "#activities", "Veio do mcp")
  end
end
