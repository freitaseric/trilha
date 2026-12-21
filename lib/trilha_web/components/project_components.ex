defmodule TrilhaWeb.ProjectComponents do
  @moduledoc "Partes de projeto usadas em mais de uma tela."
  use TrilhaWeb, :html

  attr :form, :any, required: true
  attr :editing, :any, required: true
  attr :categories, :list, required: true

  @doc "A tela trata os eventos `validate_project`, `save_project` e `close_modal`."
  def project_form_modal(assigns) do
    ~H"""
    <dialog
      id="project-modal"
      class="modal"
      open
      phx-window-keydown="close_modal"
      phx-key="escape"
    >
      <.focus_wrap id="project-modal-box" class="modal-box">
        <h2 class="text-lg font-bold mb-3">
          {if @editing.id, do: "Editar #{@editing.name}", else: "Novo projeto"}
        </h2>
        <.form
          for={@form}
          id="project-form"
          phx-change="validate_project"
          phx-submit="save_project"
        >
          <.input field={@form[:slug]} label="Sigla" maxlength="4" phx-mounted={JS.focus()} />
          <.input field={@form[:name]} label="Nome" />
          <.input field={@form[:description]} type="textarea" label="Descrição" />
          <.input
            field={@form[:category_id]}
            type="select"
            label="Categoria"
            prompt="Sem categoria"
            options={Enum.map(@categories, &{&1.name, &1.id})}
          />
          <.input
            field={@form[:status]}
            type="select"
            label="Status"
            options={[
              Planejado: :planned,
              "Em andamento": :in_progress,
              Pausado: :paused,
              Encerrado: :closed
            ]}
          />
          <div class="grid grid-cols-2 gap-3">
            <.input field={@form[:starts_at]} type="date" label="Início" />
            <.input field={@form[:scheduled_end]} type="date" label="Fim previsto" />
          </div>
          <div class="modal-action">
            <.button type="button" phx-click="close_modal">Cancelar</.button>
            <.button type="submit" variant="primary" phx-disable-with="Salvando...">
              Salvar
            </.button>
          </div>
        </.form>
      </.focus_wrap>
    </dialog>
    """
  end

  attr :deployment, :any, required: true

  def deployment_status(%{deployment: nil} = assigns) do
    ~H"""
    <span class="text-xs text-base-content/45">Sem deploy</span>
    """
  end

  def deployment_status(assigns) do
    {label, text, dot} = deployment_style(assigns.deployment.status)
    assigns = assign(assigns, label: label, text: text, dot: dot)

    ~H"""
    <span class={["inline-flex items-center gap-1.5 text-[0.8125rem] font-semibold", @text]}>
      <span class={["status status-xs", @dot]} aria-hidden="true" />
      <span class="truncate">{@label}</span>
    </span>
    """
  end

  defp deployment_style(:success), do: {"Sucesso", "text-success", "status-success"}
  defp deployment_style(:failure), do: {"Falha", "text-error", "status-error"}
  defp deployment_style(:pending), do: {"Pendente", "text-warning", "status-warning"}
end
