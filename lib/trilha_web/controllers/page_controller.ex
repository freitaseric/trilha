defmodule TrilhaWeb.PageController do
  use TrilhaWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
