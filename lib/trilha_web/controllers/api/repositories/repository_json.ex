defmodule TrilhaWeb.Api.RepositoryJSON do
  def show(%{repository: repository}), do: %{data: data(repository)}

  def data(repository),
    do: %{
      id: repository.id,
      project_id: repository.project_id,
      full_name: repository.full_name,
      default_branch: repository.default_branch,
      github_id: repository.github_id,
      last_synced_at: repository.last_synced_at
    }
end
