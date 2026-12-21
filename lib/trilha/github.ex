defmodule Trilha.Github do
  import Ecto.Query

  alias Trilha.Repo
  alias Trilha.Activities
  alias Trilha.Github.Item
  alias Trilha.Projects.Project
  alias Trilha.Projects.Repository

  def create_item(%Repository{} = repository, attrs) do
    %Item{repository_id: repository.id}
    |> Item.changeset(attrs)
    |> Repo.insert()
  end

  def upsert_item(%Repository{} = repository, attrs, execution_context) do
    changeset =
      %Item{repository_id: repository.id}
      |> Item.changeset(attrs)

    kind = Ecto.Changeset.get_field(changeset, :kind)
    external_id = Ecto.Changeset.get_field(changeset, :external_id)

    Repo.transact(fn ->
      with {:ok, _item} <-
             Repo.insert(changeset,
               on_conflict: on_conflict_query(),
               conflict_target: [:repository_id, :kind, :external_id],
               allow_stale: true
             ),
           item =
             Repo.get_by!(Item,
               repository_id: repository.id,
               kind: kind,
               external_id: external_id
             ),
           {:ok, activity} <- record_activity(repository, item, execution_context) do
        {:ok, {item, activity}}
      end
    end)
    |> case do
      {:ok, {item, activity}} ->
        Activities.broadcast_created(activity)
        {:ok, item}

      error ->
        error
    end
  end

  def get_item!(id), do: Repo.get!(Item, id)

  def list_items(%Repository{} = repository) do
    Item
    |> where(repository_id: ^repository.id)
    |> order_by(:inserted_at)
    |> Repo.all()
  end

  @doc "Itens de todos os repositórios do projeto, do mais novo ao mais antigo, sem o `payload`."
  def list_project_items(%Project{} = project) do
    fields = Item.__schema__(:fields) -- [:payload]

    Item
    |> join(:inner, [i], r in assoc(i, :repository))
    |> where([i, r], r.project_id == ^project.id)
    |> order_by([i], desc: i.occurred_at, desc: i.id)
    |> select([i], struct(i, ^fields))
    |> preload(:repository)
    |> Repo.all()
  end

  def list_all_items() do
    Item
    |> order_by(desc: :occurred_at)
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

  defp record_activity(repository, item, execution_context) do
    with {event, label} <- activity_event(item),
         false <- Activities.recorded?("github_item", item.id, event) do
      attrs = %{
        event: event,
        title: "#{label}: #{item.title || item.external_id}",
        description: item.url,
        subject_type: "github_item",
        subject_id: item.id,
        occurred_at: item.occurred_at,
        metadata: %{
          "repository" => repository.full_name,
          "external_id" => item.external_id,
          "author" => item.author
        }
      }

      Project
      |> Repo.get!(repository.project_id)
      |> Activities.activity_changeset(attrs, execution_context)
      |> Repo.insert()
    else
      _nothing_to_record -> {:ok, nil}
    end
  end

  defp activity_event(%Item{kind: :issue, state: "open"}),
    do: {:github_issue_opened, "Issue aberta"}

  defp activity_event(%Item{kind: :pull_request, state: "merged"}),
    do: {:github_pull_request_merged, "Pull request mesclado"}

  defp activity_event(%Item{}), do: nil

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
