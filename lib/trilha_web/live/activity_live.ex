defmodule TrilhaWeb.ActivityLive do
  use TrilhaWeb, :live_view

  import TrilhaWeb.ActivityComponents

  alias Trilha.Activities

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Activities.subscribe()

    {:ok,
     socket
     |> assign(:page_title, "Atividade")
     |> assign(:sources, Enum.map(Activities.sources(), &{source_label(&1), &1}))
     |> load(%{})}
  end

  @impl true
  def handle_event("filter", %{"filters" => params}, socket), do: {:noreply, load(socket, params)}

  def handle_event("search", %{"q" => q}, socket),
    do: {:noreply, load(socket, Map.put(socket.assigns.form.params, "q", q))}

  def handle_event("clear", _params, socket), do: {:noreply, load(socket, %{})}

  def handle_event("clear_search", _params, socket),
    do: {:noreply, load(socket, Map.put(socket.assigns.form.params, "q", ""))}

  # shortcut: recarrega tudo a cada aviso, agrupar os avisos se a sincronização gravar em lote
  @impl true
  def handle_info({:activity_created, _activity}, socket),
    do: {:noreply, load(socket, socket.assigns.form.params)}

  defp load(socket, params) do
    activities = Activities.list_all_activities(params)

    socket
    |> assign(:existing, Activities.existing_subject_ids(activities))
    |> assign(:form, to_form(params, as: :filters))
    |> assign(:active?, Enum.any?(params, fn {_k, v} -> v not in [nil, ""] end))
    |> stream(:days, by_day(activities), dom_id: &day_dom_id/1, reset: true)
  end

  defp source_label(source), do: source |> Atom.to_string() |> String.replace("_", " ")

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} active={:activity} search={@form.params["q"] || ""}>
      <.header
        title="Atividade recente"
        subtitle="Linha do tempo somente leitura com quem agiu e por qual canal."
      />
      <.form for={@form} id="filter-form" phx-change="filter" phx-submit="filter">
        <.filter_toolbar active={@active?} on_reset="clear">
          <.filter_select_chip label="Canal" field={@form[:source]} options={@sources} />
          <:search>
            <.filter_search_field
              field={@form[:q]}
              placeholder="Buscar atividade"
              aria_label="Buscar atividade"
            />
          </:search>
        </.filter_toolbar>
      </.form>
      <div class="flex flex-col border-t border-base-300" id="activities" phx-update="stream">
        <.activity_day
          :for={{dom_id, {day, activities}} <- @streams.days}
          id={dom_id}
          day={day}
          activities={activities}
          existing={@existing}
          show_project
        />
      </div>
    </Layouts.app>
    """
  end
end
