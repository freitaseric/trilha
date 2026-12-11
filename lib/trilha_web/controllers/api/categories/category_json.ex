defmodule TrilhaWeb.Api.CategoryJSON do
  def show(%{category: category}), do: %{data: data(category)}

  def data(category),
    do: %{
      id: category.id,
      name: category.name,
      description: category.description,
      color: category.color,
      icon_name: category.icon_name
    }
end
