defmodule Trilha.LocalTime do
  @moduledoc "Hora local de quem usa o app, no fuso de `config :trilha, :timezone`."

  def timezone, do: Application.fetch_env!(:trilha, :timezone)

  @doc "Chamado ao subir o app: um fuso errado para a subida, em vez de quebrar cada tela."
  def validate_timezone! do
    case DateTime.now(timezone()) do
      {:ok, _} ->
        :ok

      {:error, _} ->
        raise "TRILHA_TIMEZONE inválido: #{inspect(timezone())}. Use um nome como America/Sao_Paulo."
    end
  end

  def shift(%DateTime{} = dt), do: DateTime.shift_zone!(dt, timezone())

  @doc "Lê o valor de um input datetime-local (hora local) e devolve em UTC, ou nil se inválido."
  def parse_input(<<minutes::binary-size(16)>>), do: parse_input(minutes <> ":00")

  def parse_input(value) do
    case NaiveDateTime.from_iso8601(value) do
      {:ok, naive} -> naive |> to_local() |> DateTime.shift_zone!("Etc/UTC")
      {:error, _} -> nil
    end
  end

  # shortcut: na hora que se repete no fim do horário de verão vale a primeira, perguntar se fizer falta
  defp to_local(naive) do
    case DateTime.from_naive(naive, timezone()) do
      {:ok, local} -> local
      {:ambiguous, first, _second} -> first
      {:gap, _before, just_after} -> just_after
    end
  end

  @doc "Valor em hora local para um input datetime-local, com segundos para não perdê-los ao editar."
  def to_input(%DateTime{} = dt), do: dt |> shift() |> Calendar.strftime("%Y-%m-%dT%H:%M:%S")
  def to_input(value), do: value

  def to_date(%DateTime{} = dt), do: dt |> shift() |> DateTime.to_date()
end
