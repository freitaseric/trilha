defmodule TrilhaWeb.CategoryLive do
  use TrilhaWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :page_title, "Categorias")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} active={:categories}>
      <h1 id="categories-title" class="text-2xl font-semibold">Categorias</h1>
    </Layouts.app>
    """
  end
end
