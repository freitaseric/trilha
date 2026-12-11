defmodule TrilhaWeb.Api.DeploymentJSON do
  def show(%{deployment: deployment}), do: %{data: data(deployment)}

  def data(deployment),
    do: %{
      id: deployment.id,
      repository_id: deployment.repository_id,
      url: deployment.url,
      external_id: deployment.external_id,
      commit_sha: deployment.commit_sha,
      environment: deployment.environment,
      status: deployment.status,
      source: deployment.source,
      deployed_at: deployment.deployed_at
    }
end
