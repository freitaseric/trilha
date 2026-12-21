defmodule TrilhaWeb.CategoryLive do
  use TrilhaWeb, :live_view

  alias Trilha.Projects
  alias Trilha.Projects.Category

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Categorias")
     |> assign(form: nil, editing: nil, deleting: nil, impact: nil)
     |> assign(:search, "")
     |> assign(:icon_options, Enum.map(Category.icons(), &{&1, icon_label(&1)}))
     |> assign(
       :color_presets,
       ~w(#0055AA #3B82F6 #0EA5E9 #10B981 #84CC16 #D97706 #EF4444 #EC4899 #8B5CF6 #64748B)
     )
     |> load_categories()}
  end

  @impl true
  def handle_event("search", %{"q" => q}, socket),
    do: {:noreply, socket |> assign(:search, q) |> load_categories()}

  @impl true
  def handle_event("new_category", _params, socket),
    do: {:noreply, open_form(socket, %Category{})}

  @impl true
  def handle_event("edit_category", %{"id" => id}, socket),
    do: {:noreply, open_form(socket, Projects.get_category!(id))}

  @impl true
  def handle_event("validate_category", %{"_target" => ["color_picker"]} = params, socket) do
    params = Map.put(params["category"], "color", String.upcase(params["color_picker"]))
    {:noreply, validate(socket, params)}
  end

  def handle_event("validate_category", %{"category" => params}, socket),
    do: {:noreply, validate(socket, params)}

  @impl true
  def handle_event("pick_color", %{"color" => color}, socket),
    do: {:noreply, validate(socket, Map.put(socket.assigns.form.params, "color", color))}

  @impl true
  def handle_event("save_category", %{"category" => params}, socket) do
    case save_category(socket.assigns.editing, params) do
      {:ok, _} -> {:noreply, socket |> assign(:form, nil) |> load_categories()}
      {:error, changeset} -> {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  @impl true
  def handle_event("confirm_delete", %{"id" => id}, socket) do
    category = Projects.get_category!(id)
    impact = delete_impact(Map.get(socket.assigns.counts, category.id, 0))
    {:noreply, assign(socket, deleting: category, impact: impact)}
  end

  @impl true
  def handle_event("delete_category", _params, socket) do
    {:ok, _} = Projects.delete_category(socket.assigns.deleting)
    {:noreply, socket |> assign(:deleting, nil) |> load_categories()}
  end

  @impl true
  def handle_event("close_modal", _params, socket),
    do: {:noreply, assign(socket, form: nil, deleting: nil)}

  defp open_form(socket, category),
    do: assign(socket, editing: category, form: to_form(Category.changeset(category)))

  defp save_category(%Category{id: nil}, params),
    do: Projects.create_category(params)

  defp save_category(category, params),
    do: Projects.update_category(category, params)

  defp load_categories(socket) do
    all = Projects.list_categories()
    projects = Projects.list_projects()

    shown =
      Enum.filter(
        all,
        &matches_search?([&1.name, &1.description, &1.icon_name], socket.assigns.search)
      )

    socket
    |> assign(:categories, shown)
    |> assign(:counts, Enum.frequencies_by(projects, & &1.category_id))
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} active={:categories} search={@search}>
      <:titlebar_action>
        <.button
          id="titlebar-new-category"
          variant="primary"
          class="btn-sm"
          phx-click="new_category"
          data-shortcut="n"
        >
          <.icon name="hero-plus" />
          <span>Nova categoria</span>
        </.button>
      </:titlebar_action>

      <.header
        title="Categorias"
        subtitle="Organize os projetos por área com cor e ícone próprios."
      >
        <:action>
          <.button
            id="new-category"
            variant="primary"
            class="btn-sm inline-flex items-center justify-center gap-1.5 wco:hidden"
            phx-click="new_category"
            data-shortcut="n"
          >
            <.icon name="hero-plus" />
            <span>Nova categoria</span>
            <.shortcut_kbd
              shortcut="n"
              class="kbd-sm hidden shrink-0 text-base-content lg:inline-flex"
            />
          </.button>
        </:action>
      </.header>

      <.empty_view
        :if={@categories == []}
        id="categories-empty"
        title="Nenhuma categoria aqui"
        description={
          if @search == "",
            do: "Crie a primeira categoria para organizar os projetos.",
            else: "Nenhuma categoria corresponde à busca."
        }
      />

      <div class="grid grid-cols-1 md:grid-cols-2 gap-3.5">
        <article
          :for={category <- @categories}
          class="editorial-enter flex items-start justify-between gap-3.5 p-4 bg-base-100 border border-base-300 rounded-box"
          style={"border-top: 3px solid #{category.color}"}
        >
          <div class="flex items-start gap-3 min-w-0 flex-1">
            <div
              class="w-9 h-9 rounded-field flex items-center justify-center shrink-0 bg-base-200 border border-base-300"
              aria-hidden
            >
              <.icon name={category.icon_name} color={category.color} class="size-4.5" />
            </div>
            <div class="min-w-0">
              <h2 class="text-[1.0625rem] font-bold text-base-content m-0">{category.name}</h2>
              <p
                :if={category.description}
                class="mt-1 mb-0 text-sm text-base-content/75 max-w-[65ch] text-pretty"
              >
                {category.description}
              </p>
              <div class="mt-2.5 flex flex-wrap gap-x-3.5 gap-y-1 text-[0.8125rem] text-base-content/60">
                <span class="font-mono">{category.color}</span>
                <span>Ícone: {category.icon_name}</span>
                <span>{count_label(Map.get(@counts, category.id, 0))}</span>
              </div>
            </div>
          </div>

          <div class="inline-flex flex-nowrap items-center gap-1 shrink-0">
            <.icon_button
              ghost
              label={"Editar #{category.name}"}
              icon_name="hero-pencil"
              class="btn-xs btn-square text-base-content/65 hover:text-base-content"
              phx-click="edit_category"
              phx-value-id={category.id}
            />
            <.icon_button
              ghost
              label={"Excluir #{category.name}"}
              icon_name="hero-trash"
              class="btn-xs btn-square text-error hover:bg-error/12"
              phx-click="confirm_delete"
              phx-value-id={category.id}
            />
          </div>
        </article>
      </div>

      <dialog
        :if={@form}
        id="category-modal"
        class="modal"
        open
        phx-window-keydown="close_modal"
        phx-key="escape"
      >
        <.focus_wrap id="category-modal-box" class="modal-box">
          <h2 class="text-lg font-bold mb-3">
            {if @editing.id, do: "Editar categoria", else: "Nova categoria"}
          </h2>
          <.form
            for={@form}
            id="category-form"
            class="flex flex-col gap-3"
            phx-change="validate_category"
            phx-submit="save_category"
          >
            <fieldset class="fieldset p-0">
              <legend class="fieldset-legend text-[0.8125rem] font-semibold">Nome *</legend>
              <.input
                field={@form[:name]}
                aria-label="Nome"
                placeholder="Ex.: Profissional"
                class="input-sm w-full"
                wrapper_class="p-0"
                phx-mounted={JS.focus()}
              />
            </fieldset>
            <fieldset class="fieldset p-0">
              <legend class="fieldset-legend text-[0.8125rem] font-semibold">Descrição</legend>
              <.input
                field={@form[:description]}
                type="textarea"
                aria-label="Descrição"
                placeholder="Opcional"
                class="textarea-sm w-full min-h-20"
                wrapper_class="p-0"
              />
            </fieldset>
            <fieldset class="fieldset p-0">
              <legend class="fieldset-legend text-[0.8125rem] font-semibold">Cor</legend>
              <div class="flex items-start gap-2.5">
                <%!-- Fora do namespace "category": quem vale é o campo de texto; validate_category copia daqui --%>
                <input
                  type="color"
                  name="color_picker"
                  aria-label="Selecionar cor"
                  value={picker_value(@form[:color].value)}
                  class="w-10 h-8 p-0.5 rounded-field border border-base-300 bg-base-100 cursor-pointer shrink-0"
                />
                <.input
                  field={@form[:color]}
                  aria-label="Cor em hexadecimal"
                  maxlength="7"
                  placeholder="#0055AA"
                  class="input-sm font-mono w-full"
                  wrapper_class="flex-1 min-w-0 p-0"
                />
              </div>
              <div class="flex flex-wrap gap-1.5 mt-2" role="group" aria-label="Cores sugeridas">
                <button
                  :for={preset <- @color_presets}
                  type="button"
                  phx-click="pick_color"
                  phx-value-color={preset}
                  aria-label={"Cor #{preset}"}
                  style={"background-color: #{preset}"}
                  class={[
                    "w-6 h-6 rounded-field border-2 border-transparent cursor-pointer transition-transform hover:scale-110",
                    String.upcase(@form[:color].value || "") == preset &&
                      "outline-2 outline-offset-2 outline-primary"
                  ]}
                />
              </div>
            </fieldset>
            <fieldset class="fieldset p-0">
              <legend class="fieldset-legend text-[0.8125rem] font-semibold">Ícone</legend>
              <div class="grid grid-cols-4 sm:grid-cols-6 gap-1.5">
                <%!-- Radio escondido dentro do label: o card inteiro é clicável e has-checked pinta o escolhido --%>
                <label
                  :for={{name, label} <- @icon_options}
                  class={[
                    "flex flex-col items-center justify-center gap-1 py-2 px-1 rounded-field border text-xs cursor-pointer transition-colors",
                    "border-base-300 bg-base-100 text-base-content/70 hover:border-base-content/30 hover:text-base-content",
                    "has-checked:border-primary has-checked:bg-primary/8 has-checked:text-primary has-checked:font-semibold",
                    "has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-primary"
                  ]}
                >
                  <input
                    type="radio"
                    name={@form[:icon_name].name}
                    value={name}
                    checked={@form[:icon_name].value == name}
                    class="sr-only"
                  />
                  <.icon name={name} class="size-[17px]" />
                  <span class="truncate max-w-full">{label}</span>
                </label>
              </div>
            </fieldset>
            <div class="modal-action mt-3">
              <.button type="button" class="btn-sm" phx-click="close_modal">Cancelar</.button>
              <.button type="submit" variant="primary" class="btn-sm" phx-disable-with="Salvando...">
                {if @editing.id, do: "Salvar alterações", else: "Criar categoria"}
              </.button>
            </div>
          </.form>
        </.focus_wrap>
      </dialog>

      <dialog
        :if={@deleting}
        id="delete-modal"
        class="modal"
        open
        role="alertdialog"
        aria-labelledby="delete-title"
        phx-window-keydown="close_modal"
        phx-key="escape"
      >
        <.focus_wrap id="delete-modal-box" class="modal-box">
          <h2 id="delete-title" class="text-lg font-bold mb-3">Excluir categoria</h2>
          <div class="flex flex-col gap-3">
            <p class="text-sm text-base-content/75 m-0">
              Tem certeza que deseja excluir a categoria "{@deleting.name}"?
            </p>
            <div class="alert alert-soft text-sm border border-base-300 bg-base-200 text-base-content">
              <span>{@impact}</span>
            </div>
          </div>
          <div class="modal-action">
            <.button type="button" class="btn-sm" phx-click="close_modal">Cancelar</.button>
            <.button type="button" variant="error" class="btn-sm" phx-click="delete_category">
              Excluir
            </.button>
          </div>
        </.focus_wrap>
      </dialog>
    </Layouts.app>
    """
  end

  defp validate(socket, params) do
    changeset = Category.changeset(socket.assigns.editing, params)
    assign(socket, :form, to_form(changeset, action: :validate))
  end

  # input type="color" só aceita #rrggbb; enquanto o texto está pela metade, mostra o padrão
  defp picker_value(color) when is_binary(color) do
    if Regex.match?(Category.color_format(), color), do: color, else: "#0055AA"
  end

  defp picker_value(_color), do: "#0055AA"

  defp icon_label("hero-home"), do: "Casa"
  defp icon_label("hero-briefcase"), do: "Trabalho"
  defp icon_label("hero-user"), do: "Pessoal"
  defp icon_label("hero-beaker"), do: "Estudo"
  defp icon_label("hero-code-bracket"), do: "Código"
  defp icon_label(name), do: name

  defp count_label(0), do: "Nenhum projeto vinculado"
  defp count_label(1), do: "1 projeto"
  defp count_label(n), do: "#{n} projetos"

  # A FK é on_delete: :nilify_all, então os projetos ficam sem categoria.
  defp delete_impact(0), do: "Nenhum projeto está vinculado a esta categoria."

  defp delete_impact(n),
    do: "#{n} projeto(s) vinculado(s) não serão excluídos e passarão a ficar sem categoria."
end
