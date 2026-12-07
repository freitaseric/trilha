defmodule Trilha.ProjectTest do
  use Trilha.DataCase

  import Trilha.ProjectsFixtures

  alias Trilha.Projects
  alias Trilha.Projects.Category
  alias Trilha.Projects.Project

  describe "categorias" do
    test "criar só com o nome usa a cor e o ícone padrão" do
      assert {:ok, %Category{} = category} = Projects.create_category(%{name: "Pessoal"})

      assert category.name == "Pessoal"
      assert category.color == "#0055AA"
      assert category.icon_name == "home"
    end

    test "sem nome é recusada" do
      assert {:error, changeset} = Projects.create_category(%{})

      assert "can't be blank" in errors_on(changeset).name
    end

    test "nome repetido é recusado" do
      category = category_fixture()

      assert {:error, changeset} = Projects.create_category(%{name: category.name})

      assert "has already been taken" in errors_on(changeset).name
    end
  end

  describe "projetos" do
    test "criar com slug e nome começa como planejado" do
      assert {:ok, %Project{} = project} =
               Projects.create_project(%{slug: "1234", name: "Trilha"})

      assert project.slug == "1234"
      assert project.name == "Trilha"
      assert project.status == :planned
    end

    test "slug com 5 caracteres é recusado" do
      assert {:error, changeset} = Projects.create_project(%{slug: "12345", name: "Trilha"})

      assert "should be at most 4 character(s)" in errors_on(changeset).slug
    end

    test "sem nome é recusada" do
      assert {:error, changeset} = Projects.create_project(%{slug: "1234"})

      assert "can't be blank" in errors_on(changeset).name
    end

    test "slug repetido é recusado" do
      project = project_fixture()

      assert {:error, changeset} =
               Projects.create_project(%{slug: project.slug, name: "Outro nome"})

      assert "has already been taken" in errors_on(changeset).slug
    end

    test "editar muda só o que foi enviado" do
      project = project_fixture()

      assert {:ok, updated} = Projects.update_project(project, %{status: :paused})

      assert updated.status == :paused
      assert updated.name == project.name
    end

    test "editar com slug longo é recusado e nada muda" do
      project = project_fixture()

      assert {:error, changeset} = Projects.update_project(project, %{slug: "12345"})

      assert "should be at most 4 character(s)" in errors_on(changeset).slug
      assert Repo.reload!(project).slug == project.slug
    end

    test "excluir remove o projeto" do
      project = project_fixture()

      assert {:ok, %Project{}} = Projects.delete_project(project)

      assert_raise Ecto.NoResultsError, fn -> Projects.get_project!(project.id) end
    end

    test "listar ordena por nome e carrega categorias" do
      category = category_fixture()
      project_fixture(%{name: "Beta"})
      project_fixture(%{name: "Alfa", category_id: category.id})

      assert [first, second] = Projects.list_projects()

      assert first.name == "Alfa"
      assert first.category.name == category.name
      assert second.name == "Beta"
    end
  end

  describe "repositórios" do
    test "criar vincula o repositório ao projeto" do
      project = project_fixture()

      assert {:ok, repository} =
               Projects.create_repository(project, %{full_name: "freitaseric/trilha"})

      assert repository.project_id == project.id
      assert repository.full_name == "freitaseric/trilha"
    end

    test "o mesmo full_name é recusado no mesmo projeto, mas aceito em outro" do
      project_1 = project_fixture()
      project_2 = project_fixture()

      assert {:ok, repository_1} =
               Projects.create_repository(project_1, %{full_name: "freitaseric/trilha"})

      assert {:ok, repository_2} =
               Projects.create_repository(project_2, %{full_name: "freitaseric/trilha"})

      assert repository_1.project_id == project_1.id
      assert repository_2.project_id == project_2.id

      assert {:error, changeset} =
               Projects.create_repository(project_1, %{full_name: "freitaseric/trilha"})

      assert "has already been taken" in errors_on(changeset).full_name
    end

    test "listar traz só os repositórios do projeto, em ordem" do
      project = project_fixture()
      other = project_fixture()

      {:ok, _} = Projects.create_repository(project, %{full_name: "eu/web"})
      {:ok, _} = Projects.create_repository(project, %{full_name: "eu/api"})
      {:ok, _} = Projects.create_repository(other, %{full_name: "eu/outro"})

      names = project |> Projects.list_repositories() |> Enum.map(& &1.full_name)

      assert names == ["eu/api", "eu/web"]
    end
  end

  describe "deployments" do
    test "listar traz só os do projeto, o mais recente primeiro" do
      project = project_fixture()
      {:ok, repository} = Projects.create_repository(project, %{full_name: "eu/api"})
      {:ok, other} = Projects.create_repository(project_fixture(), %{full_name: "eu/outro"})

      attrs = %{commit_sha: "abc", source: :manual, deployed_at: ~U[2026-12-01 10:00:00Z]}
      newer = %{attrs | deployed_at: ~U[2026-12-02 10:00:00Z]}

      {:ok, _} = Projects.create_deployment(repository, Map.put(attrs, :environment, :stage))
      {:ok, _} = Projects.create_deployment(repository, Map.put(newer, :environment, :prod))
      {:ok, _} = Projects.create_deployment(other, attrs)

      assert [first, second] = Projects.list_deployments(project)

      assert first.environment == :prod
      assert second.environment == :stage
      assert first.repository.full_name == "eu/api"
    end
  end
end
