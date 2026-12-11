defmodule TrilhaWeb.Api.RepositoryController do
  use TrilhaWeb, :controller

  alias Trilha.Projects

  action_fallback TrilhaWeb.Api.FallbackController

  def create(conn, %{"project_id" => project_id, "repository" => params}) do
    project = Projects.get_project!(project_id)

    with {:ok, repository} <-
           Projects.create_repository(project, params, conn.assigns.execution_context) do
      conn
      |> put_status(:created)
      |> render(:show, repository: repository)
    end
  end

  def update(conn, %{"id" => id, "repository" => params}) do
    repository = Projects.get_repository!(id)

    with {:ok, updated} <-
           Projects.update_repository(repository, params) do
      conn
      |> render(:show, repository: updated)
    end
  end

  def delete(conn, %{"id" => id}) do
    repository = Projects.get_repository!(id)

    with {:ok, _} <- Projects.delete_repository(repository) do
      conn
      |> send_resp(:no_content, "")
    end
  end
end
