defmodule TrilhaWeb.TailscaleAuthTest do
  use TrilhaWeb.ConnCase, async: true

  alias TrilhaWeb.TailscaleAuth

  describe "navegador" do
    test "sem o cabeçalho, recusa com 403" do
      assert build_conn() |> get(~p"/") |> response(403)
    end

    test "login fora da lista, recusa com 403" do
      conn =
        build_conn()
        |> put_req_header("tailscale-user-login", "intruso@github")
        |> get(~p"/")

      assert response(conn, 403)
    end

    test "login na lista, entra e guarda o login na sessão", %{conn: conn} do
      conn = get(conn, ~p"/")

      assert html_response(conn, 200)
      assert get_session(conn, :tailscale_login) == "test@local"
      # sem Tailscale-User-Name, o nome cai para o login
      assert get_session(conn, :tailscale_name) == "test@local"
    end

    test "decodifica o nome com acento (RFC 2047), inclusive em várias palavras", %{conn: conn} do
      for encoded <- [
            "=?utf-8?q?=C3=89ric_Freitas?=",
            "=?utf-8?q?=C3=89ric?= =?utf-8?q?_Freitas?="
          ] do
        conn = conn |> put_req_header("tailscale-user-name", encoded) |> get(~p"/")
        assert get_session(conn, :tailscale_name) == "Éric Freitas"
      end
    end

    test "nome em ASCII chega como está", %{conn: conn} do
      conn = conn |> put_req_header("tailscale-user-name", "Eric Freitas") |> get(~p"/")
      assert get_session(conn, :tailscale_name) == "Eric Freitas"
    end
  end

  describe "on_mount" do
    test "sem login na sessão, interrompe a montagem" do
      assert {:halt, _socket} =
               TailscaleAuth.on_mount(:require_login, %{}, %{}, %Phoenix.LiveView.Socket{})
    end

    test "com login permitido na sessão, segue" do
      session = %{"tailscale_login" => "test@local", "tailscale_name" => "Eric"}

      assert {:cont, socket} =
               TailscaleAuth.on_mount(:require_login, %{}, session, %Phoenix.LiveView.Socket{})

      assert socket.assigns.current_scope == %{login: "test@local", name: "Eric"}
    end
  end

  describe "API" do
    test "sem cabeçalho nem token, recusa com 401" do
      assert build_conn() |> get(~p"/api/data") |> json_response(401)
    end

    test "token errado, recusa com 401" do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer errado")
        |> get(~p"/api/data")

      assert json_response(conn, 401)
    end

    test "token certo, sem cabeçalho do Tailscale, entra" do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer test-token")
        |> get(~p"/api/data")

      assert json_response(conn, 200)
    end

    test "login do Tailscale permitido, entra", %{conn: conn} do
      assert conn |> get(~p"/api/data") |> json_response(200)
    end
  end
end
