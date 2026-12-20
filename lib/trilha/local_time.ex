defmodule Trilha.LocalTime do
  @timezone "America/Boa_Vista"

  def shift(%DateTime{} = dt), do: DateTime.shift_zone!(dt, @timezone)
  def to_date(%DateTime{} = dt), do: dt |> shift() |> DateTime.to_date()
end
