defmodule Trilha.Repo do
  use Ecto.Repo,
    otp_app: :trilha,
    adapter: Ecto.Adapters.Postgres
end
