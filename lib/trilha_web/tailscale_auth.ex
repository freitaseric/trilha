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
      name = header(conn, "tailscale-user-name") || login

      conn
      |> put_session(:tailscale_login, login)
      |> put_session(:tailscale_name, name)
      |> assign(:current_scope, %{login: login, name: name})
    else
      conn |> send_resp(:forbidden, "Acesso negado") |> halt()
    end
  end

  def on_mount(:require_login, _params, session, socket) do
    login = session["tailscale_login"]

    if allowed?(login) do
      scope = %{login: login, name: session["tailscale_name"] || login}
      {:cont, Phoenix.Component.assign(socket, :current_scope, scope)}
    else
      {:halt, Phoenix.LiveView.redirect(socket, to: "/")}
    end
  end

  defp allowed?(nil), do: false
  defp allowed?(login), do: login in Application.get_env(:trilha, :allowed_logins, [])

  defp login(conn), do: header(conn, "tailscale-user-login") || dev_login()

  defp header(conn, key) do
    case get_req_header(conn, key) do
      [value | _] when value != "" -> decode_q(value)
      _ -> nil
    end
  end

  # O serve codifica valores com acento em RFC 2047 ("=?utf-8?q?=C3=89ric?="),
  # às vezes em várias palavras separadas por espaço. ASCII puro vem como está.
  defp decode_q("=?" <> _ = value) do
    decoded =
      ~r/=\?utf-8\?q\?(.*?)\?=/i
      |> Regex.scan(value, capture: :all_but_first)
      |> Enum.map_join(fn [text] ->
        text
        |> String.replace("_", " ")
        |> then(
          &Regex.replace(~r/=([0-9A-F]{2})/i, &1, fn _, hex -> <<String.to_integer(hex, 16)>> end)
        )
      end)

    if decoded != "" and String.valid?(decoded), do: decoded, else: value
  end

  defp decode_q(value), do: value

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
