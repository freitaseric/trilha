defmodule TrilhaWeb.Format do
  def format_date(%Date{} = date), do: Calendar.strftime(date, "%d/%m/%Y")
  def format_time(%DateTime{} = dt), do: Calendar.strftime(dt, "%H:%M")

  def format_datetime(%DateTime{} = dt),
    do: dt |> Trilha.LocalTime.shift() |> Calendar.strftime("%d/%m/%Y %H:%M")

  @doc "Diz se algum dos textos contém o termo, sem diferenciar acentos nem maiúsculas."
  def matches_search?(texts, term) do
    term = normalize(String.trim(term))
    Enum.any?(texts, &String.contains?(normalize(&1 || ""), term))
  end

  defp normalize(text),
    do: text |> String.normalize(:nfd) |> String.replace(~r/\p{Mn}/u, "") |> String.downcase()

  def http_url?(value) when is_binary(value) do
    case URI.new(String.trim(value)) do
      {:ok, %URI{scheme: scheme, host: host}}
      when scheme in ["http", "https"] and host not in [nil, ""] ->
        true

      _ ->
        false
    end
  end

  def http_url?(_), do: false
end
