defmodule Trilha.Projects.Deployment do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "deployments" do
    field :url, :string
    field :external_id, :string
    field :commit_sha, :string
    field :environment, Ecto.Enum, values: [dev: 0, stage: 1, prod: 2], default: :dev
    field :status, Ecto.Enum, values: [pending: 0, success: 1, failure: 2], default: :pending
    field :source, Ecto.Enum, values: [manual: 0, github: 1, action: 2, agent: 3]
    field :deployed_at, :utc_datetime

    belongs_to :repository, Trilha.Projects.Repository

    timestamps(type: :utc_datetime)
  end

  def changeset(deployment, params \\ %{}) do
    deployment
    |> cast(params, [
      :url,
      :external_id,
      :commit_sha,
      :environment,
      :status,
      :source,
      :deployed_at
    ])
    |> validate_required([
      :repository_id,
      :commit_sha,
      :environment,
      :status,
      :source,
      :deployed_at
    ])
    |> validate_format(:url, ~r/^https?:\/\/\S+$/i, message: "comece com http:// ou https://")
    |> unique_constraint([:repository_id, :external_id], error_key: :external_id)
    |> assoc_constraint(:repository)
  end
end
