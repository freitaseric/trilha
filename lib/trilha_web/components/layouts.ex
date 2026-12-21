defmodule TrilhaWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use TrilhaWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://phoenix.hexdocs.pm/scopes.html)"

  attr :active, :atom, required: true

  attr :search, :string,
    default: nil,
    doc:
      "current search term; `nil` hides the search boxes. The page handles the \"search\" event"

  slot :titlebar_action,
    doc: "the page's main action, shown in the window-controls-overlay titlebar"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <header
      id="titlebar"
      class="hidden wco:flex fixed z-50 items-center justify-between gap-3 px-3 left-[env(titlebar-area-x,0)] top-[env(titlebar-area-y,0)] w-[env(titlebar-area-width,100%)] h-[env(titlebar-area-height,40px)] bg-base-300 text-base-content app-drag"
    >
      <div class="inline-flex items-center gap-2.5">
        <.logo />
        <span class="font-bold">Trilha</span>
      </div>
      <.search_form
        :if={@search}
        id="titlebar-search"
        value={@search}
        class="app-no-drag flex-1 min-w-0 max-w-sm"
        input_class="input-sm w-full"
        wrapper_class="mb-0"
      />
      <div class="app-no-drag shrink-0">{render_slot(@titlebar_action)}</div>
    </header>

    <div class="min-h-screen flex bg-base-200 text-base-content">
      <aside
        class="sidebar-rail hidden lg:flex fixed inset-y-0 left-0 w-59 bg-base-300/60 border-r border-base-300 flex-col px-4 py-5 z-30 wco:pt-[env(titlebar-area-height,40px)]"
        aria-label="Navegação lateral"
      >
        <div class="px-2 pb-2 border-b border-base-300 wco:hidden">
          <.link
            navigate={~p"/"}
            class="inline-flex items-center gap-2.5 text-xl font-bold tracking-[-0.04em] text-primary no-underline"
          >
            <.logo />
            <span>Trilha</span>
          </.link>
        </div>

        <.search_form
          :if={@search}
          id="sidebar-search"
          value={@search}
          class="mt-3 mb-5 wco:hidden"
          wrapper_class="mb-0"
        />

        <nav class="flex-1 flex flex-col gap-2.5 wco:pt-2" aria-label="Navegação principal">
          <h2 class="text-base-content/35 font-light font-mono text-sm">Navegação</h2>
          <ul class="menu menu-sm p-0 gap-1 w-full">
            <.nav_item
              navigate={~p"/"}
              icon="hero-folder"
              label="Projetos"
              shortcut="1"
              active={@active == :projects}
            />
            <.nav_item
              navigate={~p"/activity"}
              icon="hero-clock"
              label="Atividade"
              shortcut="2"
              active={@active == :activity}
            />
            <.nav_item
              navigate={~p"/categories"}
              icon="hero-tag"
              label="Categorias"
              shortcut="3"
              active={@active == :categories}
            />
          </ul>
        </nav>
      </aside>

      <header class="mobile-topbar navbar lg:hidden fixed top-0 inset-x-0 min-h-13 h-13 px-4 bg-base-200 border-b border-base-300 z-30 justify-between wco:hidden">
        <.link
          navigate={~p"/"}
          class="inline-flex items-center gap-2 text-lg font-bold tracking-[-0.04em] text-primary"
        >
          <.logo />
          <span>Trilha</span>
        </.link>
      </header>

      <main class="flex-1 min-w-0 lg:ml-59 wco:pt-[env(titlebar-area-height,40px)]">
        <div class="w-full max-w-300 mx-auto px-4 pt-18 wco:pt-8 pb-24 lg:pt-8 lg:pb-16 min-w-0">
          {render_slot(@inner_block)}
        </div>
      </main>
    </div>

    <nav
      class="mobile-dock dock dock-sm lg:hidden bg-base-100 border-t border-base-300 z-40"
      aria-label="Navegação móvel"
    >
      <.dock_item navigate={~p"/"} active={@active == :projects} icon="hero-folder" label="Projetos" />
      <.dock_item
        navigate={~p"/activity"}
        active={@active == :activity}
        icon="hero-clock"
        label="Atividade"
      />
      <.dock_item
        navigate={~p"/categories"}
        active={@active == :categories}
        icon="hero-tag"
        label="Categorias"
      />
    </nav>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={
          show(".phx-client-error #client-error")
          |> JS.remove_attribute("hidden", to: ".phx-client-error #client-error")
        }
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={
          show(".phx-server-error #server-error")
          |> JS.remove_attribute("hidden", to: ".phx-server-error #server-error")
        }
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  defp logo(assigns) do
    ~H"""
    <svg
      width="22"
      height="22"
      viewBox="0 0 24 24"
      fill="none"
      aria-hidden="true"
    >
      <rect x="2" y="2" width="20" height="20" rx="3" fill="currentColor" />
      <path
        d="M7 8.5H17M12 8.5V16.5"
        stroke="var(--color-primary-content)"
        stroke-width="2.2"
      />
      <circle cx="16.5" cy="15.5" r="2" fill="var(--color-success)" />
    </svg>
    """
  end

  attr :id, :string, required: true
  attr :value, :string, required: true
  attr :class, :string, required: true
  attr :input_class, :string, default: nil
  attr :wrapper_class, :string, default: nil

  defp search_form(assigns) do
    ~H"""
    <form id={@id} class={@class} role="search" phx-change="search" phx-submit="search">
      <.input
        id={"#{@id}-input"}
        name="q"
        value={@value}
        type="search"
        icon_name="hero-magnifying-glass"
        placeholder="Buscar..."
        aria-label="Buscar"
        shortcut="mod+k"
        phx-debounce="200"
        class={@input_class}
        wrapper_class={@wrapper_class}
      />
    </form>
    """
  end

  attr :navigate, :string, required: true
  attr :icon, :string, required: true
  attr :label, :string, required: true
  attr :shortcut, :string, required: true
  attr :active, :boolean, required: true

  defp nav_item(assigns) do
    ~H"""
    <li>
      <.link
        navigate={@navigate}
        class={[
          "flex items-center justify-between py-2 px-2.5 rounded-field border-l-2 transition-colors",
          if(@active,
            do: "menu-active bg-base-100 text-primary border-primary font-semibold",
            else:
              "border-transparent text-base-content/75 hover:text-base-content hover:bg-base-300/80 font-medium"
          )
        ]}
        data-shortcut={@shortcut}
        aria-current={@active && "page"}
        title={@label}
      >
        <span class="inline-flex items-center gap-2.5 text-sm">
          <.icon name={@icon} class="size-4" />
          <span>{@label}</span>
        </span>
        <.shortcut_kbd shortcut={@shortcut} class="kbd-xs font-mono opacity-65" />
      </.link>
    </li>
    """
  end

  attr :navigate, :string, required: true
  attr :icon, :string, required: true
  attr :label, :string, required: true
  attr :active, :boolean, required: true

  defp dock_item(assigns) do
    ~H"""
    <.link
      navigate={@navigate}
      class={
        if @active,
          do: "dock-active text-primary font-semibold",
          else: "text-base-content/65"
      }
    >
      <.icon name={@icon} class="size-5" />
      <span class="dock-label text-xs">{@label}</span>
    </.link>
    """
  end
end
