defmodule Trilha.Github do
  import Ecto.Query

  alias Trilha.Repo
  alias Trilha.Github.Item
  alias Trilha.Projects.Repository

  def create_item(%Repository{} = repository, attrs) do
    %Item{repository_id: repository.id}
    |> Item.changeset(attrs)
    |> Repo.insert()
  end

  def get_item!(id), do: Repo.get!(Item, id)

  def list_items(%Repository{} = repository) do
    Item
    |> where(repository_id: ^repository.id)
    |> order_by(:inserted_at)
    |> Repo.all()
  end

  def update_item(%Item{} = item, attrs) do
    item
    |> Item.changeset(attrs)
    |> Repo.update()
  end

  def delete_item(%Item{} = item) do
    Repo.delete(item)
  end
end
