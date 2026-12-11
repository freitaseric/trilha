defmodule TrilhaWeb.Router do
  use TrilhaWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {TrilhaWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
    plug TrilhaWeb.Plugs.ExecutionContext
  end

  scope "/", TrilhaWeb do
    pipe_through :browser

    get "/", PageController, :home
  end

  scope "/api", TrilhaWeb.Api do
    pipe_through :api

    resources "/categories", CategoryController, only: [:create, :update, :delete]

    resources "/projects", ProjectController, only: [:create, :update, :delete] do
      resources "/repositories", RepositoryController, only: [:create]
    end

    resources "/repositories", RepositoryController, only: [:update, :delete] do
      resources "/deployments", DeploymentController, only: [:create]
      resources "/items", ItemController, only: [:create]
    end

    resources "/deployments", DeploymentController, only: [:update, :delete]

    resources "/items", ItemController, only: [:delete]
  end

  if Application.compile_env(:trilha, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: TrilhaWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
