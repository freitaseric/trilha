defmodule Trilha.ProjectsFixtures do
  alias Trilha.Projects

  def category_fixture(attrs \\ %{}) do
    {:ok, category} =
      attrs
      |> Enum.into(%{name: "Categoria #{System.unique_integer([:positive])}"})
      |> Projects.create_category()

    category
  end

  def project_fixture(attrs \\ %{}) do
    {:ok, project} =
      attrs
      |> Enum.into(%{
        slug: "P#{rem(System.unique_integer([:positive]), 1000)}",
        name: "Projeto #{System.unique_integer([:positive])}"
      })
      |> Projects.create_project()

    project
  end
end
