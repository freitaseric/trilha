defmodule Trilha.LocalTime do
  @timezone "America/Boa_Vista"

  def shift(%DateTime{} = dt), do: DateTime.shift_zone!(dt, @timezone)
  @doc "Lê o valor de um input datetime-local (hora local) e devolve em UTC, ou nil se inválido."
  def parse_input(<<minutes::binary-size(16)>>), do: parse_input(minutes <> ":00")

  def parse_input(value) do
    with {:ok, naive} <- NaiveDateTime.from_iso8601(value),
         {:ok, local} <- DateTime.from_naive(naive, @timezone) do
      DateTime.shift_zone!(local, "Etc/UTC")
    else
      _ -> nil
    end
  end

  @doc "Valor em hora local para um input datetime-local, com segundos para não perdê-los ao editar."
  def to_input(%DateTime{} = dt), do: dt |> shift() |> Calendar.strftime("%Y-%m-%dT%H:%M:%S")
  def to_input(value), do: value

  def to_date(%DateTime{} = dt), do: dt |> shift() |> DateTime.to_date()
end
