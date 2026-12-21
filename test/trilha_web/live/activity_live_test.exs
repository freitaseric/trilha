defmodule TrilhaWeb.ActivityLiveTest do
  use TrilhaWeb.ConnCase

  import Phoenix.LiveViewTest
  import Trilha.ProjectsFixtures

  alias Trilha.{Activities, Github, Projects}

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

    assert has_element?(view, "#activities span", "Deploy em prod (abcdef1) (excluído)")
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

  test "liga cada atividade ao projeto, ao item e à URL", %{conn: conn} do
    project = project_fixture()
    context = test_execution_context()
    {:ok, repository} = Projects.create_repository(project, %{full_name: "eu/api"}, context)

    {:ok, item} =
      Github.upsert_item(
        repository,
        %{
          kind: :issue,
          external_id: "7",
          state: "open",
          url: "https://github.com/eu/api/issues/7",
          occurred_at: DateTime.utc_now(:second)
        },
        context
      )

    {:ok, view, _html} = live(conn, ~p"/activity")

    for href <- [
          ~p"/projetos/#{project.slug}",
          ~p"/projetos/#{project.slug}?item=#{repository.id}",
          ~p"/projetos/#{project.slug}?aba=github&item=#{item.id}",
          item.url
        ] do
      assert has_element?(view, ~s{#activities a[href="#{href}"]})
    end
  end

  test "mostra na hora o que foi gravado com a tela aberta, mantendo o filtro", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/activity")
    view |> form("#filter-form", filters: %{q: "loja"}) |> render_change()

    project_fixture(%{name: "Loja"})
    project_fixture(%{name: "Outro"})

    assert has_element?(view, "#activities", "Projeto criado: Loja")
    refute has_element?(view, "#activities", "Projeto criado: Outro")
  end
end
