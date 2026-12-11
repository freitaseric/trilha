defmodule TrilhaWeb.Api.ItemJSON do
  def show(%{item: item}), do: %{data: Map.put(data(item), :payload, item.payload)}

  def data(item),
    do: %{
      id: item.id,
      repository_id: item.repository_id,
      external_id: item.external_id,
      title: item.title,
      author: item.author,
      state: item.state,
      url: item.url,
      kind: item.kind,
      occurred_at: item.occurred_at,
      processed_at: item.processed_at
    }
end
