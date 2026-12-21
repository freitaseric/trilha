defmodule TrilhaWeb.CoreComponents do
  @moduledoc """
  Provides core UI components.

  At first glance, this module may seem daunting, but its goal is to provide
  core building blocks for your application, such as tables, forms, and
  inputs. The components consist mostly of markup and are well-documented
  with doc strings and declarative assigns. You may customize and style
  them in any way you want, based on your application growth and needs.

  The foundation for styling is Tailwind CSS, a utility-first CSS framework,
  augmented with daisyUI, a Tailwind CSS plugin that provides UI components
  and themes. Here are useful references:

    * [daisyUI](https://daisyui.com/docs/intro/) - a good place to get
      started and see the available components.

    * [Tailwind CSS](https://tailwindcss.com) - the foundational framework
      we build on. You will use it for layout, sizing, flexbox, grid, and
      spacing.

    * [Heroicons](https://heroicons.com) - see `icon/1` for usage.

    * [Phoenix.Component](https://phoenix-live-view.hexdocs.pm/Phoenix.Component.html) -
      the component system used by Phoenix. Some components, such as `<.link>`
      and `<.form>`, are defined there.

  """
  use Phoenix.Component
  use Gettext, backend: TrilhaWeb.Gettext

  alias Phoenix.LiveView.JS

  @button_variants %{
    "primary" => "btn-primary",
    "secondary" => "btn-secondary",
    "accent" => "btn-accent",
    "neutral" => "btn-neutral",
    "info" => "btn-info",
    "success" => "btn-success",
    "warning" => "btn-warning",
    "error" => "btn-error"
  }

  @badge_variants %{
    "primary" => "badge-primary",
    "secondary" => "badge-secondary",
    "accent" => "badge-accent",
    "neutral" => "badge-neutral",
    "info" => "badge-info",
    "success" => "badge-success",
    "warning" => "badge-warning",
    "error" => "badge-error"
  }

  @input_variants %{
    "primary" => "input-primary",
    "secondary" => "input-secondary",
    "accent" => "input-accent",
    "neutral" => "input-neutral",
    "info" => "input-info",
    "success" => "input-success",
    "warning" => "input-warning",
    "error" => "input-error"
  }

  @select_variants %{
    "primary" => "select-primary",
    "secondary" => "select-secondary",
    "accent" => "select-accent",
    "neutral" => "select-neutral",
    "info" => "select-info",
    "success" => "select-success",
    "warning" => "select-warning",
    "error" => "select-error"
  }

  @textarea_variants %{
    "primary" => "textarea-primary",
    "secondary" => "textarea-secondary",
    "accent" => "textarea-accent",
    "neutral" => "textarea-neutral",
    "info" => "textarea-info",
    "success" => "textarea-success",
    "warning" => "textarea-warning",
    "error" => "textarea-error"
  }

  @checkbox_variants %{
    "primary" => "checkbox-primary",
    "secondary" => "checkbox-secondary",
    "accent" => "checkbox-accent",
    "neutral" => "checkbox-neutral",
    "info" => "checkbox-info",
    "success" => "checkbox-success",
    "warning" => "checkbox-warning",
    "error" => "checkbox-error"
  }

  @color_variants ~w(primary secondary accent neutral info success warning error)

  @doc """
  Renders flash notices.

  ## Examples

      <.flash kind={:info} flash={@flash} />
      <.flash
        id="welcome-back"
        kind={:info}
        phx-mounted={show("#welcome-back") |> JS.remove_attribute("hidden")}
        hidden
      >
        Welcome Back!
      </.flash>
  """
  attr :id, :string, doc: "the optional id of flash container"
  attr :flash, :map, default: %{}, doc: "the map of flash messages to display"
  attr :title, :string, default: nil
  attr :kind, :atom, values: [:info, :error], doc: "used for styling and flash lookup"
  attr :soft, :boolean, default: false
  attr :outline, :boolean, default: false
  attr :dash, :boolean, default: false
  attr :rest, :global, doc: "the arbitrary HTML attributes to add to the flash container"

  slot :inner_block, doc: "the optional inner block that renders the flash message"

  def flash(assigns) do
    assigns = assign_new(assigns, :id, fn -> "flash-#{assigns.kind}" end)

    ~H"""
    <div
      :if={msg = render_slot(@inner_block) || Phoenix.Flash.get(@flash, @kind)}
      id={@id}
      phx-click={JS.push("lv:clear-flash", value: %{key: @kind}) |> hide("##{@id}")}
      role="alert"
      class="toast toast-top toast-end z-50"
      {@rest}
    >
      <div class={[
        "alert w-80 sm:w-96 max-w-80 sm:max-w-96 text-wrap",
        @kind == :info && "alert-info",
        @kind == :error && "alert-error",
        @soft && "alert-soft",
        @outline && "alert-outline",
        @dash && "alert-dash"
      ]}>
        <.icon :if={@kind == :info} name="hero-information-circle" class="size-5 shrink-0" />
        <.icon :if={@kind == :error} name="hero-exclamation-circle" class="size-5 shrink-0" />
        <div>
          <p :if={@title} class="font-semibold">{@title}</p>
          <p>{msg}</p>
        </div>
        <div class="flex-1" />
        <button type="button" class="group self-start cursor-pointer" aria-label={gettext("close")}>
          <.icon name="hero-x-mark" class="size-5 opacity-40 group-hover:opacity-70" />
        </button>
      </div>
    </div>
    """
  end

  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  slot :action, required: false

  def header(assigns) do
    ~H"""
    <header class="flex flex-wrap items-end justify-between gap-4 pb-5 mb-6 border-b border-base-300">
      <div class="min-w-0 flex-1 basis-70">
        <h1 class="text-[clamp(1.85rem,2.8vw,2.35rem)] font-bold tracking-[-0.035em] leading-[1.08] text-primary text-balance m-0">
          {@title}
        </h1>
        <p :if={@subtitle} class="mt-1.5 mb-0 text-sm text-base-content/70 max-w-[65ch] text-pretty">
          {@subtitle}
        </p>
      </div>

      {render_slot(@action)}
    </header>
    """
  end

  @doc """
  Renders a button with navigation support.

  ## Examples

      <.button>Send!</.button>
      <.button phx-click="go" variant="primary">Send!</.button>
      <.button navigate={~p"/"}>Home</.button>
  """
  attr :rest, :global, include: ~w(href navigate patch method download name value disabled type)
  attr :class, :any

  attr :variant, :string, values: ~w(primary secondary accent neutral info success warning error)

  attr :soft, :boolean, default: false
  attr :outline, :boolean, default: false
  attr :dash, :boolean, default: false
  attr :ghost, :boolean, default: false

  slot :inner_block, required: true

  def button(%{rest: rest} = assigns) do
    assigns =
      assign(assigns, :class, [
        "btn",
        Map.get(@button_variants, assigns[:variant]),
        assigns.soft && "btn-soft",
        assigns.outline && "btn-outline",
        assigns.dash && "btn-dash",
        assigns.ghost && "btn-ghost",
        assigns[:class]
      ])

    if rest[:href] || rest[:navigate] || rest[:patch] do
      ~H"""
      <.link class={@class} {@rest}>
        {render_slot(@inner_block)}
      </.link>
      """
    else
      ~H"""
      <button class={@class} {@rest}>
        {render_slot(@inner_block)}
      </button>
      """
    end
  end

  attr :rest, :global,
    include:
      ~w(href navigate patch method download name value disabled type variant soft outline dash ghost)

  attr :icon_name, :string, required: true
  attr :label, :string, required: true
  attr :class, :any, default: nil

  def icon_button(assigns) do
    ~H"""
    <.button class={["btn-square", @class]} aria-label={@label} title={@label} {@rest}>
      <.icon name={@icon_name} class="size-4" />
    </.button>
    """
  end

  @doc """
  Renders a monospaced value that is copied to the clipboard on click.

  ## Examples

      <.copyable_mono id="repo-1" kind={:repository} value="acme/loja-web" />
  """
  attr :id, :string, required: true
  attr :value, :string, required: true
  attr :kind, :atom, required: true, values: [:commit, :repository]
  attr :notify, :boolean, default: false, doc: "envia o evento \"copied\" ao LiveView"
  attr :class, :any, default: nil

  def copyable_mono(assigns) do
    {label, message} = copy_texts(assigns.kind, assigns.value)
    assigns = assign(assigns, label: label, message: message)

    ~H"""
    <button
      type="button"
      id={@id}
      phx-hook=".CopyableMono"
      data-value={@value}
      data-message={@message}
      data-notify={@notify}
      aria-label={@label}
      title={@label}
      class={[
        "group dossier-interactive inline-flex items-center gap-1.5 px-1.5 py-0.5 rounded-field",
        "font-mono text-[0.8125rem] max-w-full text-left border transition-colors cursor-pointer",
        "bg-base-300/60 border-transparent text-base-content hover:bg-base-100 hover:border-base-300",
        "data-copied:bg-success/15 data-copied:border-success/30 data-copied:text-success",
        @class
      ]}
    >
      <span class="break-all">{@value}</span>
      <.icon name="hero-clipboard" class="size-3 shrink-0 opacity-65 group-data-copied:hidden" />
      <.icon name="hero-check" class="size-3 shrink-0 hidden group-data-copied:inline-block" />
      <span id={"#{@id}-status"} class="sr-only" role="status" phx-update="ignore"></span>
    </button>
    <script :type={Phoenix.LiveView.ColocatedHook} name=".CopyableMono">
      // Used when navigator.clipboard is missing (plain http) or refuses.
      function legacyCopy(text) {
        const textarea = document.createElement("textarea")
        textarea.value = text
        textarea.setAttribute("readonly", "")
        textarea.style.position = "fixed"
        textarea.style.opacity = "0"
        document.body.appendChild(textarea)
        textarea.select()
        const ok = document.execCommand("copy")
        textarea.remove()
        return ok
      }

      export default {
        mounted() {
          this.el.addEventListener("click", async (event) => {
            event.stopPropagation()
            const {value, message} = this.el.dataset
            try {
              await navigator.clipboard.writeText(value)
            } catch {
              if (!legacyCopy(value)) return
            }
            const status = this.el.querySelector("[role=status]")
            this.el.setAttribute("data-copied", "")
            // com toast, o próprio flash é anunciado ao leitor de tela
            if (this.el.hasAttribute("data-notify")) this.pushEvent("copied", {message})
            else status.textContent = message
            clearTimeout(this.timer)
            this.timer = setTimeout(() => {
              this.el.removeAttribute("data-copied")
              status.textContent = ""
            }, 1500)
          })
        },
        destroyed() {
          clearTimeout(this.timer)
        },
      }
    </script>
    """
  end

  defp copy_texts(:commit, value), do: {"Copiar hash #{value}", "Hash #{value} copiado."}

  defp copy_texts(:repository, value),
    do: {"Copiar repositório #{value}", "Repositório #{value} copiado."}

  @doc """
  Renders the placeholder shown when there is nothing to list or find.

  ## Examples

      <.empty_view title="Nenhum projeto" description="Crie o primeiro projeto.">
        <:action><.button variant="primary">Novo projeto</.button></:action>
      </.empty_view>
  """
  attr :title, :string, required: true
  attr :description, :string, required: true
  attr :art_kind, :atom, default: :empty, values: [:empty, :not_found]
  attr :rest, :global

  slot :action

  def empty_view(assigns) do
    ~H"""
    <div
      class="bg-base-100 border border-base-300 rounded-box px-6 py-10 flex flex-col items-center text-center gap-2.5"
      {@rest}
    >
      <div
        class="w-11 h-11 rounded-field flex items-center justify-center bg-base-200 text-base-content/65"
        aria-hidden="true"
      >
        <.icon :if={@art_kind == :empty} name="hero-folder-open" class="size-5.5" />
        <.icon :if={@art_kind == :not_found} name="hero-magnifying-glass" class="size-5.5" />
      </div>
      <h2 class="text-[1.0625rem] font-bold text-base-content m-0">{@title}</h2>
      <p class="text-sm text-base-content/70 max-w-[48ch] text-pretty m-0">{@description}</p>
      <div :if={@action != []} class="mt-2">{render_slot(@action)}</div>
    </div>
    """
  end

  @doc """
  Renders a badge to show a status, type or short code.

  Sizes go through `class`, as in the button.

  ## Examples

      <.badge>LOJA</.badge>
      <.badge variant="success" soft>Sucesso</.badge>
      <.badge variant="error" outline class="badge-sm">Falha</.badge>
  """
  attr :variant, :string, values: @color_variants
  attr :soft, :boolean, default: false
  attr :outline, :boolean, default: false
  attr :dash, :boolean, default: false
  attr :ghost, :boolean, default: false
  attr :class, :any, default: nil
  attr :rest, :global

  slot :inner_block, required: true

  def badge(assigns) do
    assigns = assign(assigns, :color_class, Map.get(@badge_variants, assigns[:variant]))

    ~H"""
    <span
      class={[
        "badge",
        @color_class,
        @soft && "badge-soft",
        @outline && "badge-outline",
        @dash && "badge-dash",
        @ghost && "badge-ghost",
        @class
      ]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </span>
    """
  end

  @mac_modifiers %{"mod" => "⌘", "meta" => "⌘", "ctrl" => "⌃", "alt" => "⌥", "shift" => "⇧"}
  @other_modifiers %{
    "mod" => "Ctrl",
    "meta" => "Win",
    "ctrl" => "Ctrl",
    "alt" => "Alt",
    "shift" => "Shift"
  }

  @doc """
  Renders the key hint of a shortcut, with the key names of the user's platform.

  A shortcut is a key, optionally preceded by modifiers joined with `+`:
  `mod`, `ctrl`, `alt`, `shift` and `meta`. Prefer `mod`, which is ⌘ on macOS
  and Ctrl elsewhere. The listener in `assets/js/shortcuts.js` reads the same
  format from `data-shortcut`.

  ## Examples

      <.shortcut_kbd shortcut="mod+k" />
      <.shortcut_kbd shortcut="alt+n" class="kbd-xs" />
  """
  attr :shortcut, :string, required: true
  attr :class, :any, default: nil

  def shortcut_kbd(assigns) do
    assigns =
      assign(assigns,
        other_label: shortcut_label(assigns.shortcut, @other_modifiers),
        mac_label: shortcut_label(assigns.shortcut, @mac_modifiers)
      )

    ~H"""
    <kbd class={["kbd", @class]} aria-hidden="true">
      <span class="mac:hidden">{@other_label}</span>
      <span class="hidden mac:inline">{@mac_label}</span>
    </kbd>
    """
  end

  @doc """
  Renders an input with label and error messages.

  A `Phoenix.HTML.FormField` may be passed as argument,
  which is used to retrieve the input name, id, and values.
  Otherwise all attributes may be passed explicitly.

  ## Types

  This function accepts all HTML input types, considering that:

    * You may also set `type="select"` to render a `<select>` tag

    * `type="checkbox"` is used exclusively to render boolean values

    * For live file uploads, see `Phoenix.Component.live_file_input/1`

  See https://developer.mozilla.org/en-US/docs/Web/HTML/Element/input
  for more information. Unsupported types, such as radio, are best
  written directly in your templates.

  ## Examples

  ```heex
  <.input field={@form[:email]} type="email" />
  <.input name="my-input" errors={["oh no!"]} />
  ```

  ## Styles

  `variant` sets the daisyUI color and `ghost` removes the background. When the
  field has errors, the error class takes the place of the variant color.

  `class` is added to the daisyUI base class and replaces only the default
  `w-full` (`checkbox-sm` for checkboxes).

  ```heex
  <.input field={@form[:email]} variant="primary" class="w-full input-sm" />
  <.input field={@form[:notes]} type="textarea" ghost />
  ```

  `icon_name` puts an icon at the start of the field. It works on text-like
  inputs only, not on checkbox, select or textarea.

  ```heex
  <.input name="q" value="" type="search" icon_name="hero-magnifying-glass" />
  ```

  `shortcut` binds a keyboard shortcut to the same kind of inputs, which gets
  the focus when it is pressed. A key hint is shown at the end of the field on
  desktop. See `shortcut_kbd/1` for the format.

  ```heex
  <.input name="q" value="" type="search" shortcut="mod+k" />
  ```

  ## Select type

  When using `type="select"`, you must pass the `options` and optionally
  a `value` to mark which option should be preselected.

  ```heex
  <.input field={@form[:user_type]} type="select" options={["Admin": "admin", "User": "user"]} />
  ```

  For more information on what kind of data can be passed to `options` see
  [`options_for_select`](https://phoenix-html.hexdocs.pm/Phoenix.HTML.Form.html#options_for_select/2).
  """
  attr :id, :any, default: nil
  attr :name, :any
  attr :label, :string, default: nil
  attr :value, :any

  attr :type, :string,
    default: "text",
    values: ~w(checkbox color date datetime-local email file month number password
               search select tel text textarea time url week hidden)

  attr :field, Phoenix.HTML.FormField,
    doc: "a form field struct retrieved from the form, for example: @form[:email]"

  attr :errors, :list, default: []
  attr :checked, :boolean, doc: "the checked flag for checkbox inputs"
  attr :prompt, :string, default: nil, doc: "the prompt for select inputs"
  attr :options, :list, doc: "the options to pass to Phoenix.HTML.Form.options_for_select/2"
  attr :multiple, :boolean, default: false, doc: "the multiple flag for select inputs"
  attr :variant, :string, values: @color_variants, doc: "the daisyUI color"
  attr :ghost, :boolean, default: false, doc: "ghost style, not available for checkboxes"
  attr :class, :any, default: nil, doc: "extra classes, replaces the default size or width"
  attr :error_class, :any, default: nil, doc: "the input error class to use over defaults"
  attr :icon_name, :string, default: nil, doc: "icon at the start of text-like inputs"
  attr :wrapper_class, :any, default: nil, doc: "replaces the wrapper's default mb-2"
  attr :shortcut, :string, default: nil, doc: "focuses a text-like input, such as mod+k"

  attr :rest, :global,
    include: ~w(accept autocomplete capture cols disabled form list max maxlength min minlength
                multiple pattern placeholder readonly required rows size step)

  def input(%{field: %Phoenix.HTML.FormField{} = field} = assigns) do
    errors = if Phoenix.Component.used_input?(field), do: field.errors, else: []

    assigns
    |> assign(field: nil, id: assigns.id || field.id)
    |> assign(:errors, Enum.map(errors, &translate_error(&1)))
    |> assign_new(:name, fn -> if assigns.multiple, do: field.name <> "[]", else: field.name end)
    |> assign_new(:value, fn -> field.value end)
    |> input()
  end

  def input(%{type: "hidden"} = assigns) do
    ~H"""
    <input type="hidden" id={@id} name={@name} value={@value} {@rest} />
    """
  end

  def input(%{type: "checkbox"} = assigns) do
    assigns =
      assigns
      |> assign_new(:checked, fn ->
        Phoenix.HTML.Form.normalize_value("checkbox", assigns[:value])
      end)
      |> assign(:color_class, Map.get(@checkbox_variants, assigns[:variant]))

    ~H"""
    <div class={["fieldset", @wrapper_class || "mb-2"]}>
      <label for={@id}>
        <input
          type="hidden"
          name={@name}
          value="false"
          disabled={@rest[:disabled]}
          form={@rest[:form]}
        />
        <span class="label">
          <input
            type="checkbox"
            id={@id}
            name={@name}
            value="true"
            checked={@checked}
            class={[
              "checkbox",
              @color_class,
              @class || "checkbox-sm"
            ]}
            {@rest}
          />{@label}
        </span>
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  def input(%{type: "select"} = assigns) do
    assigns =
      assign(assigns, :color_class, color_class(assigns, @select_variants, "select-error"))

    ~H"""
    <div class={["fieldset", @wrapper_class || "mb-2"]}>
      <label for={@id}>
        <span :if={@label} class="label mb-1">{@label}</span>
        <select
          id={@id}
          name={@name}
          class={["select", @color_class, @ghost && "select-ghost", @class || "w-full"]}
          multiple={@multiple}
          {@rest}
        >
          <option :if={@prompt} value="">{@prompt}</option>
          {Phoenix.HTML.Form.options_for_select(@options, @value)}
        </select>
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  def input(%{type: "textarea"} = assigns) do
    assigns =
      assign(assigns, :color_class, color_class(assigns, @textarea_variants, "textarea-error"))

    ~H"""
    <div class={["fieldset", @wrapper_class || "mb-2"]}>
      <label for={@id}>
        <span :if={@label} class="label mb-1">{@label}</span>
        <textarea
          id={@id}
          name={@name}
          class={["textarea", @color_class, @ghost && "textarea-ghost", @class || "w-full"]}
          {@rest}
        >{Phoenix.HTML.Form.normalize_value("textarea", @value)}</textarea>
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  # All other inputs text, datetime-local, url, password, etc. are handled here...
  def input(assigns) do
    color_class = color_class(assigns, @input_variants, "input-error")

    assigns =
      assign(assigns, :box_class, [
        "input",
        color_class,
        assigns.ghost && "input-ghost",
        assigns.class || "w-full"
      ])

    ~H"""
    <div class={["fieldset", @wrapper_class || "mb-2"]}>
      <label for={@id}>
        <span :if={@label} class="label mb-1">{@label}</span>
        <%!-- with extras inside, daisyUI styles the wrapper instead of the input --%>
        <span :if={@icon_name || @shortcut} class={@box_class}>
          <.icon :if={@icon_name} name={@icon_name} class="size-4 shrink-0 opacity-60" />
          <input
            type={@type}
            name={@name}
            id={@id}
            value={Phoenix.HTML.Form.normalize_value(@type, @value)}
            class="grow"
            data-shortcut={@shortcut}
            {@rest}
          />
          <.shortcut_kbd
            :if={@shortcut}
            shortcut={@shortcut}
            class="kbd-sm hidden shrink-0 lg:inline-flex"
          />
        </span>
        <input
          :if={!@icon_name && !@shortcut}
          type={@type}
          name={@name}
          id={@id}
          value={Phoenix.HTML.Form.normalize_value(@type, @value)}
          class={@box_class}
          {@rest}
        />
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
    </div>
    """
  end

  defp shortcut_label(shortcut, modifier_names) do
    {modifiers, [key]} = shortcut |> String.split("+") |> Enum.split(-1)

    Enum.map_join(modifiers, &(Map.fetch!(modifier_names, &1) <> " ")) <> String.capitalize(key)
  end

  # daisyUI takes one color per element, so errors win over the variant
  defp color_class(%{errors: []} = assigns, variants, _error_default) do
    Map.get(variants, assigns[:variant])
  end

  defp color_class(assigns, _variants, error_default), do: assigns.error_class || error_default

  # Helper used by inputs to generate form errors
  defp error(assigns) do
    ~H"""
    <p class="mt-1.5 flex gap-2 items-center text-sm text-error">
      <.icon name="hero-exclamation-circle" class="size-5" />
      {render_slot(@inner_block)}
    </p>
    """
  end

  @doc """
  Renders a table with generic styling.

  ## Examples

      <.table id="users" rows={@users}>
        <:col :let={user} label="id">{user.id}</:col>
        <:col :let={user} label="username">{user.username}</:col>
      </.table>
  """
  attr :id, :string, required: true
  attr :rows, :list, required: true
  attr :row_id, :any, default: nil, doc: "the function for generating the row id"
  attr :row_click, :any, default: nil, doc: "the function for handling phx-click on each row"

  attr :row_item, :any,
    default: &Function.identity/1,
    doc: "the function for mapping each row before calling the :col and :action slots"

  attr :zebra, :boolean, default: true
  attr :pin_rows, :boolean, default: false
  attr :pin_cols, :boolean, default: false
  attr :class, :any, default: nil

  slot :col, required: true do
    attr :label, :string
  end

  slot :action, doc: "the slot for showing user actions in the last table column"

  def table(assigns) do
    assigns =
      with %{rows: %Phoenix.LiveView.LiveStream{}} <- assigns do
        assign(assigns, row_id: assigns.row_id || fn {id, _item} -> id end)
      end

    ~H"""
    <table class={[
      "table",
      @zebra && "table-zebra",
      @pin_rows && "table-pin-rows",
      @pin_cols && "table-pin-cols",
      @class
    ]}>
      <thead>
        <tr>
          <th :for={col <- @col}>{col[:label]}</th>
          <th :if={@action != []}>
            <span class="sr-only">{gettext("Actions")}</span>
          </th>
        </tr>
      </thead>
      <tbody id={@id} phx-update={is_struct(@rows, Phoenix.LiveView.LiveStream) && "stream"}>
        <tr :for={row <- @rows} id={@row_id && @row_id.(row)}>
          <td
            :for={col <- @col}
            phx-click={@row_click && @row_click.(row)}
            class={@row_click && "hover:cursor-pointer"}
          >
            {render_slot(col, @row_item.(row))}
          </td>
          <td :if={@action != []} class="w-0 font-semibold">
            <div class="flex gap-4">
              <%= for action <- @action do %>
                {render_slot(action, @row_item.(row))}
              <% end %>
            </div>
          </td>
        </tr>
      </tbody>
    </table>
    """
  end

  @doc """
  Renders a data list.

  ## Examples

      <.list>
        <:item title="Title">{@post.title}</:item>
        <:item title="Views">{@post.views}</:item>
      </.list>
  """
  slot :item, required: true do
    attr :title, :string, required: true
  end

  def list(assigns) do
    ~H"""
    <ul class="list">
      <li :for={item <- @item} class="list-row">
        <div class="list-col-grow">
          <div class="font-bold">{item.title}</div>
          <div>{render_slot(item)}</div>
        </div>
      </li>
    </ul>
    """
  end

  @doc """
  Renders a [Heroicon](https://heroicons.com).

  Heroicons come in three styles – outline, solid, and mini.
  By default, the outline style is used, but solid and mini may
  be applied by using the `-solid` and `-mini` suffix.

  You can customize the size and colors of the icons by setting
  width, height, and background color classes.

  Icons are extracted from the `deps/heroicons` directory and bundled within
  your compiled app.css by the plugin in `assets/vendor/heroicons.js`.

  ## Examples

      <.icon name="hero-x-mark" />
      <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
  """
  attr :name, :string, required: true
  attr :class, :any, default: "size-4"
  attr :color, :string, default: nil

  def icon(%{name: "hero-" <> _} = assigns) do
    ~H"""
    <span class={[@name, @class]} style={@color && "color: #{@color}"} />
    """
  end

  def icon(%{name: "lucide-git-branch"} = assigns) do
    ~H"""
    <svg
      class={@class}
      style={@color && "color: #{@color}"}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      stroke-width="2"
      stroke-linecap="round"
      stroke-linejoin="round"
      aria-hidden="true"
    >
      <line x1="6" x2="6" y1="3" y2="15" />
      <circle cx="18" cy="6" r="3" />
      <circle cx="6" cy="18" r="3" />
      <path d="M18 9a9 9 0 0 1-9 9" />
    </svg>
    """
  end

  attr :status, :atom, required: true, values: [:planned, :in_progress, :paused, :closed]

  def project_status(assigns) do
    {label, text, dot} = status_style(assigns.status)
    assigns = assign(assigns, label: label, text: text, dot: dot)

    ~H"""
    <span class={[
      "inline-flex items-center gap-1.5 text-[0.8125rem] font-semibold whitespace-nowrap",
      @text
    ]}>
      <span class={["status status-xs", @dot]} aria-hidden="true" />
      <span>{@label}</span>
    </span>
    """
  end

  defp status_style(:planned), do: {"Planejado", "text-base-content/70", "status-neutral"}
  defp status_style(:in_progress), do: {"Em andamento", "text-primary", "status-primary"}
  defp status_style(:paused), do: {"Pausado", "text-warning", "status-warning"}
  defp status_style(:closed), do: {"Encerrado", "text-success", "status-success"}

  @doc """
  Barra de filtros. Sem estado: o `<.form>` fica na LiveView.

  ## Examples

      <.filter_toolbar active={@active?} on_reset="clear">
        <.filter_select_chip label="Canal" field={@form[:source]} options={@sources} />
        <:search><.filter_search_field field={@form[:q]} placeholder="Buscar" aria_label="Buscar" /></:search>
      </.filter_toolbar>
  """
  attr :active, :boolean, default: false
  attr :on_reset, :string, default: nil

  slot :inner_block, required: true
  slot :search

  def filter_toolbar(assigns) do
    ~H"""
    <div
      role="search"
      class="flex flex-wrap items-center justify-between gap-2.5 p-2.5 mb-5 bg-base-100 border border-base-300 rounded-box max-w-full min-w-0"
    >
      <div class="flex flex-wrap items-center gap-2 min-w-0 max-w-full w-full md:w-auto">
        {render_slot(@inner_block)}
        <.button
          :if={@active and @on_reset}
          type="button"
          ghost
          phx-click={@on_reset}
          title="Limpar todos os filtros"
          class="btn-sm gap-1 text-base-content/70 hover:text-base-content"
        >
          <.icon name="hero-x-mark" class="size-3.5" />
          <span>Limpar</span>
        </.button>
      </div>

      <div
        :if={@search != []}
        class="flex-1 basis-full md:basis-[220px] md:max-w-[300px] min-w-0"
      >
        {render_slot(@search)}
      </div>
    </div>
    """
  end

  attr :label, :string, required: true
  attr :field, Phoenix.HTML.FormField, required: true

  attr :options, :list,
    required: true,
    doc: "lista para options_for_select, ex: [{\"Web\", \"web\"}]"

  attr :prompt, :string, default: "Todos"

  def filter_select_chip(assigns) do
    assigns = assign(assigns, :active, assigns.field.value not in [nil, ""])

    ~H"""
    <label class={[
      "relative inline-flex items-center h-9 pl-2.5 rounded-field border text-[0.8125rem] max-w-full min-w-[140px] flex-1 basis-[calc(50%-4px)] md:flex-initial md:basis-auto cursor-pointer transition-colors focus-within:border-primary focus-within:bg-base-100",
      if(@active,
        do: "bg-primary/8 border-primary/30 text-primary",
        else:
          "bg-base-200/70 border-base-300 text-base-content hover:bg-base-100 hover:border-base-content/25"
      )
    ]}>
      <span class={[
        "whitespace-nowrap pr-2 select-none",
        if(@active, do: "font-semibold text-primary", else: "font-medium text-base-content/60")
      ]}>
        {@label}
      </span>
      <span
        class={["w-px h-3.5 shrink-0", if(@active, do: "bg-primary/25", else: "bg-base-300")]}
        aria-hidden
      />
      <select
        id={@field.id}
        name={@field.name}
        class="filter-chip-select appearance-none bg-transparent border-0 outline-none h-full pl-2 pr-7 font-semibold cursor-pointer min-w-0 flex-1 w-full text-ellipsis"
      >
        {Phoenix.HTML.Form.options_for_select([{@prompt, ""} | @options], @field.value)}
      </select>
      <.icon
        name="hero-chevron-down"
        class="size-3.5 absolute right-2 pointer-events-none opacity-60"
      />
    </label>
    """
  end

  attr :field, Phoenix.HTML.FormField, required: true
  attr :placeholder, :string, required: true
  attr :aria_label, :string, required: true
  attr :on_clear, :string, default: "clear_search"

  def filter_search_field(assigns) do
    assigns = assign(assigns, :filled, assigns.field.value not in [nil, ""])

    ~H"""
    <div class="relative flex items-center w-full min-w-0 group">
      <.icon
        name="hero-magnifying-glass"
        class="size-4 absolute left-2.5 text-base-content/50 group-focus-within:text-primary pointer-events-none transition-colors"
      />
      <input
        type="search"
        id={@field.id}
        name={@field.name}
        value={@field.value}
        data-shortcut="/"
        phx-debounce="300"
        placeholder={@placeholder}
        aria-label={@aria_label}
        class="filter-search-input w-full h-9 pl-8 pr-8 rounded-field border border-base-300 bg-base-200/70 text-[0.8125rem] text-base-content placeholder:text-base-content/50 hover:bg-base-100 hover:border-base-content/25 focus:outline-none focus:bg-base-100 focus:border-primary transition-colors"
      />
      <.button
        :if={@filled}
        type="button"
        ghost
        phx-click={@on_clear}
        aria-label="Limpar busca"
        class="btn-xs btn-circle absolute right-1.5"
      >
        <.icon name="hero-x-mark" class="size-3.5" />
      </.button>
      <.shortcut_kbd
        :if={!@filled}
        shortcut="/"
        class="kbd-xs font-mono absolute right-2 hidden md:inline-flex pointer-events-none group-focus-within:opacity-0 transition-opacity"
      />
    </div>
    """
  end

  ## JS Commands

  def show(js \\ %JS{}, selector) do
    JS.show(js,
      to: selector,
      time: 300,
      transition:
        {"transition-all ease-out duration-300",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95",
         "opacity-100 translate-y-0 sm:scale-100"}
    )
  end

  def hide(js \\ %JS{}, selector) do
    JS.hide(js,
      to: selector,
      time: 200,
      transition:
        {"transition-all ease-in duration-200", "opacity-100 translate-y-0 sm:scale-100",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95"}
    )
  end

  @doc """
  Translates an error message using gettext.
  """
  def translate_error({msg, opts}) do
    # When using gettext, we typically pass the strings we want
    # to translate as a static argument:
    #
    #     # Translate the number of files with plural rules
    #     dngettext("errors", "1 file", "%{count} files", count)
    #
    # However the error messages in our forms and APIs are generated
    # dynamically, so we need to translate them by calling Gettext
    # with our gettext backend as first argument. Translations are
    # available in the errors.po file (as we use the "errors" domain).
    if count = opts[:count] do
      Gettext.dngettext(TrilhaWeb.Gettext, "errors", msg, msg, count, opts)
    else
      Gettext.dgettext(TrilhaWeb.Gettext, "errors", msg, opts)
    end
  end

  @doc """
  Translates the errors for a field from a keyword list of errors.
  """
  def translate_errors(errors, field) when is_list(errors) do
    for {^field, {msg, opts}} <- errors, do: translate_error({msg, opts})
  end
end
