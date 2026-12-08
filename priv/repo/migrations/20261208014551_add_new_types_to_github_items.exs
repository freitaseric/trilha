defmodule Trilha.Repo.Migrations.AddNewTypesToGithubItems do
  use Ecto.Migration

  def change do
    drop constraint(:github_items, :kind_must_be_valid)

    create constraint(:github_items, :kind_must_be_valid, check: "kind IN (0, 1, 2, 3, 4, 5, 6)")
  end
end
