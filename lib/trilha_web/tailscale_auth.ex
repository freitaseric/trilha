defmodule TrilhaWeb.TailscaleAuth do
  @moduledoc """
  Login pelo `tailscale serve`, que envia `Tailscale-User-Login` e apaga o
  valor que o cliente mandar. Só é seguro com o Phoenix escutando em
  127.0.0.1: quem chega direto na porta consegue forjar o cabeçalho.

  `plug TrilhaWeb.TailscaleAuth` protege o navegador (sessão + 403).
  `plug TrilhaWeb.TailscaleAuth, :api` protege a API e também aceita
  `Authorization: Bearer <token>`, para o agente que chama 127.0.0.1 direto.
  """
  import Plug.Conn

  def init(opts), do: opts

  def call(conn, :api) do
    if allowed?(login(conn)) or valid_token?(conn) do
      conn
    else
      conn
      |> put_status(:unauthorized)
      |> Phoenix.Controller.json(%{message: "Não autorizado"})
      |> halt()
    end
  end

  def call(conn, _opts) do
    login = login(conn)

    if allowed?(login) do
      conn
      |> put_session(:tailscale_login, login)
      |> assign(:current_scope, %{login: login})
    else
      conn |> send_resp(:forbidden, "Acesso negado") |> halt()
    end
  end

  def on_mount(:require_login, _params, session, socket) do
    login = session["tailscale_login"]

    if allowed?(login) do
      {:cont, Phoenix.Component.assign(socket, :current_scope, %{login: login})}
    else
      {:halt, Phoenix.LiveView.redirect(socket, to: "/")}
    end
  end

  defp allowed?(nil), do: false
  defp allowed?(login), do: login in Application.get_env(:trilha, :allowed_logins, [])

  defp login(conn) do
    List.first(get_req_header(conn, "tailscale-user-login")) || dev_login()
  end

  defp dev_login, do: Application.get_env(:trilha, :dev_tailscale_login)

  defp valid_token?(conn) do
    with token when is_binary(token) and token != "" <- Application.get_env(:trilha, :api_token),
         ["Bearer " <> given] <- get_req_header(conn, "authorization") do
      Plug.Crypto.secure_compare(given, token)
    else
      _ -> false
    end
  end
end
