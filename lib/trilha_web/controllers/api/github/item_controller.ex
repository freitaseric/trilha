defmodule TrilhaWeb.Api.ItemController do
  use TrilhaWeb, :controller

  alias Trilha.Projects
  alias Trilha.Github

  action_fallback TrilhaWeb.Api.FallbackController

  def create(conn, %{"repository_id" => repository_id, "item" => params}) do
    repository = Projects.get_repository!(repository_id)

    with {:ok, item} <- Github.upsert_item(repository, params, conn.assigns.execution_context) do
      conn
      |> render(:show, item: item)
    end
  end

  def delete(conn, %{"id" => id}) do
    item = Github.get_item!(id)

    with {:ok, _} <- Github.delete_item(item) do
      conn
      |> send_resp(:no_content, "")
    end
  end
end
