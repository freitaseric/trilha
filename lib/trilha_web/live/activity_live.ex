defmodule TrilhaWeb.ActivityLive do
  use TrilhaWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :page_title, "Atividade")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} active={:activity}>
      <h1 id="activity-title" class="text-2xl font-semibold">Atividade recente</h1>
    </Layouts.app>
    """
  end
end
