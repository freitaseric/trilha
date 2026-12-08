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

  def upsert_item(%Repository{} = repository, attrs) do
    changeset =
      %Item{repository_id: repository.id}
      |> Item.changeset(attrs)

    kind = Ecto.Changeset.get_field(changeset, :kind)
    external_id = Ecto.Changeset.get_field(changeset, :external_id)

    with {:ok, _item} <-
           Repo.insert(changeset,
             on_conflict: on_conflict_query(),
             conflict_target: [:repository_id, :kind, :external_id],
             allow_stale: true
           ) do
      item =
        Repo.get_by!(Item, repository_id: repository.id, kind: kind, external_id: external_id)

      {:ok, item}
    end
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

  defp on_conflict_query do
    from item in Item,
      where:
        fragment(
          """
          ROW(?, ?, ?, ?, ?, ?) IS DISTINCT FROM
          ROW(
            EXCLUDED.title,
            EXCLUDED.author,
            EXCLUDED.state,
            EXCLUDED.url,
            EXCLUDED.payload,
            EXCLUDED.occurred_at
          )
          """,
          item.title,
          item.author,
          item.state,
          item.url,
          item.payload,
          item.occurred_at
        ),
      update: [
        set: [
          title: fragment("EXCLUDED.title"),
          author: fragment("EXCLUDED.author"),
          state: fragment("EXCLUDED.state"),
          url: fragment("EXCLUDED.url"),
          payload: fragment("EXCLUDED.payload"),
          occurred_at: fragment("EXCLUDED.occurred_at"),
          processed_at: nil,
          updated_at: fragment("EXCLUDED.updated_at")
        ]
      ]
  end
end
