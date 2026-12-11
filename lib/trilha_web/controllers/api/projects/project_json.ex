defmodule TrilhaWeb.Api.ProjectJSON do
  def show(%{project: project}) do
    %{
      data: %{
        id: project.id,
        slug: project.slug,
        name: project.name,
        description: project.description,
        status: project.status,
        starts_at: project.starts_at,
        scheduled_end: project.scheduled_end
      }
    }
  end
end
