defmodule Trilha.Projects do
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
end
