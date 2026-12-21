defmodule Trilha.LocalTimeTest do
  use ExUnit.Case

  alias Trilha.LocalTime

  setup do
    previous = Application.fetch_env!(:trilha, :timezone)
    on_exit(fn -> Application.put_env(:trilha, :timezone, previous) end)
    Application.put_env(:trilha, :timezone, "America/New_York")
  end

  test "usa o fuso configurado para mostrar, ler e virar o dia" do
    at = ~U[2026-12-21 03:30:15Z]
    assert LocalTime.to_date(at) == ~D[2026-12-20]
    assert LocalTime.to_input(at) == "2026-12-20T22:30:15"
    assert LocalTime.parse_input("2026-12-20T22:30:15") == at
    assert LocalTime.parse_input("2026-12-20T22:30") == ~U[2026-12-21 03:30:00Z]
    assert LocalTime.parse_input("") == nil
  end

  test "aceita as horas que o horário de verão repete ou pula" do
    assert LocalTime.parse_input("2026-11-01T01:30") == ~U[2026-11-01 05:30:00Z]
    assert %DateTime{} = LocalTime.parse_input("2026-03-08T02:30")
  end

  test "recusa um fuso que não existe" do
    Application.put_env(:trilha, :timezone, "America/Atlantida")
    assert_raise RuntimeError, ~r/TRILHA_TIMEZONE/, &LocalTime.validate_timezone!/0
  end
end
