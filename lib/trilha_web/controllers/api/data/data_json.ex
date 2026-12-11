defmodule TrilhaWeb.Api.DataJSON do
  alias TrilhaWeb.Api.CategoryJSON
  alias TrilhaWeb.Api.ProjectJSON
  alias TrilhaWeb.Api.RepositoryJSON
  alias TrilhaWeb.Api.DeploymentJSON
  alias TrilhaWeb.Api.ItemJSON
  alias TrilhaWeb.Api.ActivityJSON

  def show(%{
        categories: categories,
        projects: projects,
        repositories: repositories,
        deployments: deployments,
        items: items,
        activities: activities
      }),
      do: %{
        data: %{
          categories: Enum.map(categories, &CategoryJSON.data/1),
          projects: Enum.map(projects, &ProjectJSON.data/1),
          repositories: Enum.map(repositories, &RepositoryJSON.data/1),
          deployments: Enum.map(deployments, &DeploymentJSON.data/1),
          items: Enum.map(items, &ItemJSON.data/1),
          activities: Enum.map(activities, &ActivityJSON.data/1)
        }
      }
end
