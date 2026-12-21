defmodule Trilha.Application do
  # See https://elixir.hexdocs.pm/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    Trilha.LocalTime.validate_timezone!()

    children = [
      TrilhaWeb.Telemetry,
      Trilha.Repo,
      {DNSCluster, query: Application.get_env(:trilha, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Trilha.PubSub},
      # Start a worker by calling: Trilha.Worker.start_link(arg)
      # {Trilha.Worker, arg},
      # Start to serve requests, typically the last entry
      TrilhaWeb.Endpoint
    ]

    # See https://elixir.hexdocs.pm/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Trilha.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    TrilhaWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
