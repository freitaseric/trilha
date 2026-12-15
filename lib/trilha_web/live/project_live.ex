defmodule TrilhaWeb.ProjectLive do
  use TrilhaWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :page_title, "Projetos")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} active={:projects}>
      <h1 id="projects-title" class="text-2xl font-semibold">Projetos</h1>
    </Layouts.app>
    """
  end
end
