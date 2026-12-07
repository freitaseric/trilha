defmodule Trilha.Projects do
  import Ecto.Query

  alias Trilha.Repo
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

  def list_categories, do: Repo.all(Category)

  def update_category(%Category{} = category, attrs) do
    category
    |> Category.changeset(attrs)
    |> Repo.update()
  end

  def delete_category(%Category{} = category), do: Repo.delete(category)

  # Projects

  def create_project(attrs) do
    %Project{}
    |> Project.changeset(attrs)
    |> Repo.insert()
  end

  def get_project!(id), do: Repo.get!(Project, id)

  def list_projects do
    Project
    |> order_by(:name)
    |> preload(:category)
    |> Repo.all()
  end

  def update_project(%Project{} = project, attrs) do
    project
    |> Project.changeset(attrs)
    |> Repo.update()
  end

  def delete_project(%Project{} = project), do: Repo.delete(project)

  # Repositories

  def create_repository(%Project{} = project, attrs) do
    %Repository{project_id: project.id}
    |> Repository.changeset(attrs)
    |> Repo.insert()
  end

  def get_repository!(id), do: Repo.get!(Repository, id)

  def list_repositories(%Project{} = project) do
    Repository
    |> where(project_id: ^project.id)
    |> order_by(:full_name)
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

  def create_deployment(%Repository{} = repository, attrs) do
    %Deployment{repository_id: repository.id}
    |> Deployment.changeset(attrs)
    |> Repo.insert()
  end

  def get_deployment!(id), do: Repo.get!(Deployment, id)

  def list_deployments(%Project{} = project) do
    project
    |> Ecto.assoc(:deployments)
    |> order_by(desc: :deployed_at)
    |> preload(:repository)
    |> Repo.all()
  end

  def update_deployment(%Deployment{} = deployment, attrs) do
    deployment
    |> Deployment.changeset(attrs)
    |> Repo.update()
  end

  def delete_deployment(%Deployment{} = deployment) do
    Repo.delete(deployment)
  end
end
