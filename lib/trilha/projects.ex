defmodule Trilha.Projects do
  import Ecto.Query

  alias Ecto.Multi

  alias Trilha.Repo
  alias Trilha.Activities
  alias Trilha.Projects.Category
  alias Trilha.Projects.Project
  alias Trilha.Projects.Repository
  alias Trilha.Projects.Deployment

  # Categories

  def create_category(attrs) do
    %Category{}
    |> Category.changeset(attrs)
    |> Repo.insert()
  end

  def get_category!(id), do: Repo.get!(Category, id)

  def list_categories, do: Category |> order_by(:name) |> Repo.all()

  def update_category(%Category{} = category, attrs) do
    category
    |> Category.changeset(attrs)
    |> Repo.update()
  end

  def delete_category(%Category{} = category) do
    Repo.delete(category)
  end

  # Projects

  def create_project(attrs, execution_context) do
    changeset = Project.changeset(%Project{}, attrs)

    multi =
      Multi.new()
      |> Multi.insert(:project, changeset)
      |> Multi.insert(:activity, fn %{project: project} ->
        Activities.activity_changeset(
          project,
          %{
            event: :project_created,
            title: "Projeto criado: #{project.name}",
            description: project.description,
            subject_type: "project",
            subject_id: project.id,
            metadata: %{
              "name" => project.name,
              "slug" => project.slug
            }
          },
          execution_context
        )
      end)

    transact_with_result(multi, :project)
  end

  def get_project!(id), do: Repo.get!(Project, id)

  def get_project_by_slug(slug), do: Repo.get_by(Project, slug: slug)

  def list_projects do
    Project
    |> order_by(:name)
    |> preload(:category)
    |> preload(repositories: :deployments)
    |> Repo.all()
  end

  def count_projects_by_category(category_id) do
    Project
    |> where(category_id: ^category_id)
    |> Repo.aggregate(:count)
  end

  def update_project(%Project{} = project, attrs, execution_context) do
    changeset = Project.changeset(project, attrs)

    cond do
      not changeset.valid? ->
        Repo.update(changeset)

      map_size(changeset.changes) == 0 ->
        Repo.update(changeset)

      true ->
        status_changed? = Map.has_key?(changeset.changes, :status)

        event =
          if status_changed? do
            :project_status_changed
          else
            :project_updated
          end

        changed_fields = changeset.changes |> Map.keys() |> Enum.map(&to_string/1)

        activity_attrs =
          if status_changed? do
            new_status = Ecto.Changeset.get_change(changeset, :status)

            %{
              event: event,
              title: "Status do projeto alterado",
              description: "#{project.status} → #{new_status}",
              subject_type: "project",
              subject_id: project.id,
              metadata: %{
                "previous_status" => to_string(project.status),
                "new_status" => to_string(new_status),
                "changed_fields" => changed_fields
              }
            }
          else
            %{
              event: event,
              title: "Projeto atualizado",
              subject_type: "project",
              subject_id: project.id,
              metadata: %{"changed_fields" => changed_fields}
            }
          end

        multi =
          Multi.new()
          |> Multi.update(:project, changeset)
          |> Multi.insert(:activity, fn %{project: updated_project} ->
            Activities.activity_changeset(
              updated_project,
              activity_attrs,
              execution_context
            )
          end)

        transact_with_result(multi, :project)
    end
  end

  @doc "Conta o que o banco apaga em cascata junto com o projeto ou o repositório."
  def delete_impact(%Repository{id: id}) do
    %{
      deployments: Repo.aggregate(from(d in Deployment, where: d.repository_id == ^id), :count),
      github_items:
        Repo.aggregate(from(i in Trilha.Github.Item, where: i.repository_id == ^id), :count)
    }
  end

  def delete_impact(%Project{id: id}) do
    repository_ids = from(r in Repository, where: r.project_id == ^id, select: r.id)
    deployments = from(d in Deployment, where: d.repository_id in subquery(repository_ids))

    github_items =
      from(i in Trilha.Github.Item, where: i.repository_id in subquery(repository_ids))

    activities = from(a in Trilha.Activities.Activity, where: a.project_id == ^id)

    %{
      repositories: Repo.aggregate(repository_ids, :count),
      deployments: Repo.aggregate(deployments, :count),
      github_items: Repo.aggregate(github_items, :count),
      activities: Repo.aggregate(activities, :count)
    }
  end

  def delete_project(%Project{} = project) do
    Repo.delete(project)
  end

  # Repositories

  def create_repository(%Project{} = project, attrs, execution_context) do
    changeset = Repository.changeset(%Repository{project_id: project.id}, attrs)

    multi =
      Multi.new()
      |> Multi.insert(:repository, changeset)
      |> Multi.insert(:activity, fn %{repository: repository} ->
        Activities.activity_changeset(
          project,
          %{
            event: :repository_connected,
            title: "Repositório conectado",
            description: repository.full_name,
            subject_type: "repository",
            subject_id: repository.id,
            metadata: %{
              "full_name" => repository.full_name,
              "default_branch" => repository.default_branch
            }
          },
          execution_context
        )
      end)

    transact_with_result(multi, :repository)
  end

  def get_repository!(id), do: Repo.get!(Repository, id)

  def list_repositories(%Project{} = project) do
    Repository
    |> where(project_id: ^project.id)
    |> order_by(:full_name)
    |> Repo.all()
  end

  def list_all_repositories() do
    Repository
    |> order_by(:full_name)
    |> preload(:project)
    |> Repo.all()
  end

  def update_repository(%Repository{} = repository, attrs) do
    repository
    |> Repository.changeset(attrs)
    |> Repo.update()
  end

  def delete_repository(%Repository{} = repository) do
    Repo.delete(repository)
  end

  # Deployments

  def create_deployment(
        %Repository{} = repository,
        attrs,
        execution_context
      ) do
    changeset =
      Deployment.changeset(
        %Deployment{repository_id: repository.id},
        attrs
      )

    multi =
      Multi.new()
      |> Multi.insert(:deployment, changeset)
      |> Multi.run(:activity, fn repo, %{deployment: deployment} ->
        record_deployment_activity(repo, deployment, execution_context)
      end)

    transact_with_result(multi, :deployment)
  end

  def get_deployment!(id), do: Repo.get!(Deployment, id)

  def list_deployments(%Project{} = project) do
    project
    |> Ecto.assoc(:deployments)
    |> order_by(desc: :deployed_at)
    |> preload(:repository)
    |> Repo.all()
  end

  def list_all_deployments() do
    Deployment
    |> order_by(desc: :deployed_at)
    |> preload(:repository)
    |> Repo.all()
  end

  def update_deployment(
        %Deployment{} = deployment,
        attrs,
        execution_context
      ) do
    changeset = Deployment.changeset(deployment, attrs)

    new_status = Ecto.Changeset.get_field(changeset, :status)

    status_changed? = new_status != deployment.status

    multi =
      Multi.new()
      |> Multi.update(:deployment, changeset)
      |> Multi.run(:activity, fn repo, %{deployment: updated_deployment} ->
        if status_changed? do
          record_deployment_activity(
            repo,
            updated_deployment,
            execution_context
          )
        else
          {:ok, nil}
        end
      end)

    transact_with_result(multi, :deployment)
  end

  def delete_deployment(%Deployment{} = deployment) do
    Repo.delete(deployment)
  end

  # Private helpers

  defp record_deployment_activity(repo, deployment, execution_context) do
    event =
      case deployment.status do
        :success -> :deployment_succeeded
        :failure -> :deployment_failed
        :pending -> nil
      end

    if event do
      repository = repo.get!(Repository, deployment.repository_id)
      project = repo.get!(Project, repository.project_id)

      attrs = %{
        event: event,
        title:
          if(event == :deployment_succeeded,
            do: "Deploy realizado com sucesso",
            else: "Deploy falhou"
          ),
        description: deployment.url,
        subject_type: "deployment",
        subject_id: deployment.id,
        occurred_at: deployment.deployed_at,
        metadata: %{
          "commit_sha" => deployment.commit_sha,
          "environment" => to_string(deployment.environment),
          "deployment_source" => to_string(deployment.source),
          "status" => to_string(deployment.status),
          "url" => deployment.url,
          "external_id" => deployment.external_id
        }
      }

      project
      |> Activities.activity_changeset(attrs, execution_context)
      |> repo.insert()
    else
      {:ok, nil}
    end
  end

  defp transact_with_result(multi, result_key) do
    case Repo.transaction(multi) do
      {:ok, changes} ->
        Activities.broadcast_created(changes.activity)
        {:ok, Map.fetch!(changes, result_key)}

      {:error, _operation, reason, _changes} ->
        {:error, reason}
    end
  end
end
