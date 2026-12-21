defmodule TrilhaWeb.ProjectLiveTest do
  use TrilhaWeb.ConnCase

  import Phoenix.LiveViewTest
  import Trilha.ProjectsFixtures

  alias Trilha.Activities
  alias Trilha.Projects

  test "salva a edição de um projeto", %{conn: conn} do
    project = project_fixture()
    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element(~s{[phx-click="edit_project"][phx-value-id="#{project.id}"]})
    |> render_click()

    view |> form("#project-form", project: %{name: "Novo nome"}) |> render_submit()

    refute has_element?(view, "#project-form")
    assert Projects.get_project!(project.id).name == "Novo nome"
  end

  test "cria um projeto e mostra erro sem sigla", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")
    view |> element("#new-project") |> render_click()

    view |> form("#project-form", project: %{name: "Sem sigla"}) |> render_submit()
    assert has_element?(view, "#project-form")

    view |> form("#project-form", project: %{slug: "NOVO", name: "Novo"}) |> render_submit()
    refute has_element?(view, "#project-form")
    assert [%{slug: "NOVO"}] = Projects.list_projects()
  end

  test "registra no histórico o nome que veio do Tailscale", %{conn: conn} do
    conn = put_req_header(conn, "tailscale-user-name", "Eric Freitas")
    {:ok, view, _html} = live(conn, ~p"/")
    view |> element("#new-project") |> render_click()

    view |> form("#project-form", project: %{slug: "NOVO", name: "Novo"}) |> render_submit()

    [project] = Projects.list_projects()
    assert [%{actor_name: "Eric Freitas", source: :web}] = Activities.list_activities(project)
  end

  test "as duas buscas filtram os projetos, ignorando acentos", %{conn: conn} do
    project_fixture(%{name: "Gestão", slug: "GEST"})
    project_fixture(%{name: "Outro", slug: "OUTR"})
    {:ok, view, _html} = live(conn, ~p"/")

    for form <- ["#titlebar-search", "#sidebar-search"] do
      view |> form(form, %{q: "gestao"}) |> render_change()
      assert has_element?(view, "article", "Gestão")
      refute has_element?(view, "article", "Outro")

      view |> form(form, %{q: ""}) |> render_change()
      assert has_element?(view, "article", "Outro")
    end

    view |> element("#titlebar-new-project") |> render_click()
    assert has_element?(view, "#project-form")
  end

  test "só exclui depois de confirmar", %{conn: conn} do
    project = project_fixture()
    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> element(~s{[phx-click="confirm_delete"][phx-value-id="#{project.id}"]})
    |> render_click()

    assert has_element?(view, "#delete-modal")
    assert Projects.get_project!(project.id)

    view |> element(~s{#delete-modal [phx-click="delete_project"]}) |> render_click()
    assert Projects.list_projects() == []
  end
end
