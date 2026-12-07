defmodule Trilha.Projects do
  import Ecto.Query

  alias Trilha.Repo
  alias Trilha.Projects.Category
  alias Trilha.Projects.Project

  def create_category(attrs) do
    %Category{}
    |> Category.changeset(attrs)
    |> Repo.insert()
  end

  def create_project(attrs) do
    %Project{}
    |> Project.changeset(attrs)
    |> Repo.insert()
  end

  def get_project!(id), do: Repo.get!(Project, id)

  def list_projects() do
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
end
