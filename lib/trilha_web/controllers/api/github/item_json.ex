defmodule TrilhaWeb.Api.ItemJSON do
  def show(%{item: item}), do: %{data: data(item)}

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
      payload: item.payload,
      occurred_at: item.occurred_at,
      processed_at: item.processed_at
    }
end
