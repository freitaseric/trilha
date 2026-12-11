defmodule TrilhaWeb.Plugs.ExecutionContext do
  import Plug.Conn
  import Phoenix.Controller, only: [json: 2]

  def init(opts), do: opts

  def call(conn, _opts) do
    with {:ok, actor_name} <- fetch_req_header(conn, "x-actor-name"),
         {:ok, actor_type} <- fetch_enum(conn, "x-actor-type", :actor_type),
         {:ok, source} <- fetch_enum(conn, "x-source", :source) do
      assign(conn, :execution_context, %{
        actor_name: actor_name,
        actor_type: actor_type,
        source: source
      })
    else
      {:error, message} ->
        conn
        |> put_status(:bad_request)
        |> json(%{message: message})
        |> halt()
    end
  end

  defp fetch_req_header(conn, key) do
    case get_req_header(conn, key) do
      [value] ->
        {:ok, value}

      _ ->
        {:error, "Header #{key} inválido"}
    end
  end

  defp fetch_enum(conn, header_key, field) do
    with {:ok, value} <- fetch_req_header(conn, header_key) do
      case Ecto.Enum.values(Trilha.Activities.Activity, field)
           |> Enum.find(fn atom -> Atom.to_string(atom) == value end) do
        nil ->
          {:error, "Header #{header_key} inválido"}

        atom_value ->
          {:ok, atom_value}
      end
    end
  end
end
