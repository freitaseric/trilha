defmodule TrilhaWeb.CategoryLiveTest do
  use TrilhaWeb.ConnCase

  import Phoenix.LiveViewTest
  import Trilha.ProjectsFixtures

  alias Trilha.Projects

  test "cria uma categoria com a cor sugerida e mostra erro sem nome", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/categories")
    view |> element("#new-category") |> render_click()

    view |> form("#category-form", category: %{name: ""}) |> render_submit()
    assert has_element?(view, "#category-form")

    view |> element(~s{[phx-click="pick_color"][phx-value-color="#EF4444"]}) |> render_click()
    view |> form("#category-form", category: %{name: "Estudos"}) |> render_submit()

    refute has_element?(view, "#category-form")
    assert [%{name: "Estudos", color: "#EF4444"}] = Projects.list_categories()
  end

  test "edita uma categoria", %{conn: conn} do
    category = category_fixture()
    {:ok, view, _html} = live(conn, ~p"/categories")

    view
    |> element(~s{[phx-click="edit_category"][phx-value-id="#{category.id}"]})
    |> render_click()

    view |> form("#category-form", category: %{name: "Novo nome"}) |> render_submit()
    assert has_element?(view, "article", "Novo nome")
  end

  test "ao excluir, solta os projetos", %{conn: conn} do
    category = category_fixture()
    project = project_fixture(%{category_id: category.id})
    {:ok, view, _html} = live(conn, ~p"/categories")

    view
    |> element(~s{[phx-click="confirm_delete"][phx-value-id="#{category.id}"]})
    |> render_click()

    assert has_element?(view, "#delete-modal", "1 projeto")
    view |> element(~s{#delete-modal [phx-click="delete_category"]}) |> render_click()

    assert has_element?(view, "#categories-empty")
    assert Projects.get_project!(project.id).category_id == nil
  end

  test "as duas buscas filtram as categorias, ignorando acentos", %{conn: conn} do
    category_fixture(%{name: "Gestão"})
    category_fixture(%{name: "Outra"})
    {:ok, view, _html} = live(conn, ~p"/categories")

    for form <- ["#titlebar-search", "#sidebar-search"] do
      view |> form(form, %{q: "gestao"}) |> render_change()
      assert has_element?(view, "article", "Gestão")
      refute has_element?(view, "article", "Outra")

      view |> form(form, %{q: "nada disso"}) |> render_change()
      assert has_element?(view, "#categories-empty")
    end
  end
end
