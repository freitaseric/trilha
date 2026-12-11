defmodule TrilhaWeb.Api.FallbackController do
  use TrilhaWeb, :controller

  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    conn
    |> put_status(:unprocessable_entity)
    |> put_view(json: TrilhaWeb.Api.ChangesetJSON)
    |> render(:error, changeset: changeset)
  end
end
