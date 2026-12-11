defmodule TrilhaWeb.Api.ProjectController do
  use TrilhaWeb, :controller

  alias Trilha.Projects

  action_fallback TrilhaWeb.Api.FallbackController

  def create(conn, %{"project" => params}) do
    with {:ok, project} <- Projects.create_project(params, conn.assigns.execution_context) do
      conn
      |> put_status(:created)
      |> render(:show, project: project)
    end
  end

  def update(conn, %{"id" => id, "project" => params}) do
    project = Projects.get_project!(id)

    with {:ok, updated} <-
           Projects.update_project(project, params, conn.assigns.execution_context) do
      conn
      |> render(:show, project: updated)
    end
  end

  def delete(conn, %{"id" => id}) do
    project = Projects.get_project!(id)

    with {:ok, _} <- Projects.delete_project(project) do
      conn
      |> send_resp(:no_content, "")
    end
  end
end
