defmodule TrilhaWeb.Format do
  def format_date(%Date{} = date), do: Calendar.strftime(date, "%d/%m/%Y")
  def format_time(%DateTime{} = dt), do: Calendar.strftime(dt, "%H:%M")
end
