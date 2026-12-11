defmodule TrilhaWeb.Api.CategoryController do
  use TrilhaWeb, :controller

  alias Trilha.Projects

  action_fallback TrilhaWeb.Api.FallbackController

  def create(conn, %{"category" => params}) do
    with {:ok, category} <- Projects.create_category(params) do
      conn
      |> put_status(:created)
      |> render(:show, category: category)
    end
  end

  def update(conn, %{"id" => id, "category" => params}) do
    category = Projects.get_category!(id)

    with {:ok, updated} <- Projects.update_category(category, params) do
      conn
      |> render(:show, category: updated)
    end
  end

  def delete(conn, %{"id" => id}) do
    category = Projects.get_category!(id)

    with {:ok, _} <- Projects.delete_category(category) do
      conn
      |> send_resp(:no_content, "")
    end
  end
end
