defmodule TrilhaWeb.Api.DeploymentController do
  use TrilhaWeb, :controller

  alias Trilha.Projects

  action_fallback TrilhaWeb.Api.FallbackController

  def create(conn, %{"repository_id" => repository_id, "deployment" => params}) do
    repository = Projects.get_repository!(repository_id)

    with {:ok, deployment} <-
           Projects.create_deployment(repository, params, conn.assigns.execution_context) do
      conn
      |> put_status(:created)
      |> render(:show, deployment: deployment)
    end
  end

  def update(conn, %{"id" => id, "deployment" => params}) do
    deployment = Projects.get_deployment!(id)

    with {:ok, updated} <-
           Projects.update_deployment(deployment, params, conn.assigns.execution_context) do
      conn
      |> render(:show, deployment: updated)
    end
  end

  def delete(conn, %{"id" => id}) do
    deployment = Projects.get_deployment!(id)

    with {:ok, _} <- Projects.delete_deployment(deployment) do
      conn
      |> send_resp(:no_content, "")
    end
  end
end
