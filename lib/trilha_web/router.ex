defmodule TrilhaWeb.Router do
  use TrilhaWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {TrilhaWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug TrilhaWeb.TailscaleAuth
  end

  pipeline :api do
    plug :accepts, ["json"]
    plug TrilhaWeb.TailscaleAuth, :api
  end

  pipeline :actor do
    plug TrilhaWeb.Plugs.ExecutionContext
  end

  scope "/", TrilhaWeb do
    pipe_through :browser

    live_session :authenticated, on_mount: {TrilhaWeb.TailscaleAuth, :require_login} do
      live "/", ProjectLive
      live "/projetos/:slug", ProjectDetailLive
      live "/activity", ActivityLive
      live "/categories", CategoryLive
    end
  end

  # Rotas que não gravam histórico: não pedem identificação de quem chama.
  scope "/api", TrilhaWeb.Api do
    pipe_through :api

    get "/data", DataController, :show

    resources "/categories", CategoryController, only: [:create, :update, :delete]
    resources "/projects", ProjectController, only: [:delete]
    resources "/repositories", RepositoryController, only: [:update, :delete]
    resources "/deployments", DeploymentController, only: [:delete]
    resources "/items", ItemController, only: [:delete]
  end

  # Rotas que gravam histórico: exigem os headers de autoria.
  scope "/api", TrilhaWeb.Api do
    pipe_through [:api, :actor]

    resources "/projects", ProjectController, only: [:create, :update] do
      resources "/repositories", RepositoryController, only: [:create]
    end

    resources "/repositories", RepositoryController, only: [] do
      resources "/deployments", DeploymentController, only: [:create]
      resources "/items", ItemController, only: [:create]
    end

    resources "/deployments", DeploymentController, only: [:update]
  end

  if Application.compile_env(:trilha, :dev_routes) do
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: TrilhaWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
