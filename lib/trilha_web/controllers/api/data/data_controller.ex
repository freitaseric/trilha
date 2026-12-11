defmodule TrilhaWeb.Api.DataController do
  use TrilhaWeb, :controller

  alias Trilha.Projects
  alias Trilha.Github
  alias Trilha.Activities

  action_fallback TrilhaWeb.Api.FallbackController

  def show(conn, _params) do
    categories = Projects.list_categories()
    projects = Projects.list_projects()
    repositories = Projects.list_all_repositories()
    deployments = Projects.list_all_deployments()
    items = Github.list_all_items()
    activities = Activities.list_all_activities()

    conn
    |> render(:show,
      categories: categories,
      projects: projects,
      repositories: repositories,
      deployments: deployments,
      items: items,
      activities: activities
    )
  end
end
