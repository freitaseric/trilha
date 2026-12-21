defmodule Trilha.ProjectTest do
  use Trilha.DataCase

  import Trilha.ProjectsFixtures

  alias Trilha.Github
  alias Trilha.Github.Item
  alias Trilha.Projects
  alias Trilha.Projects.Category
  alias Trilha.Projects.Deployment
  alias Trilha.Projects.Project
  alias Trilha.Projects.Repository

  describe "categorias" do
    test "criar só com o nome usa a cor e o ícone padrão" do
      assert {:ok, %Category{} = category} = Projects.create_category(%{name: "Pessoal"})

      assert category.name == "Pessoal"
      assert category.color == "#0055AA"
      assert category.icon_name == "hero-home"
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

    test "buscar, listar e editar" do
      category = category_fixture()

      assert Projects.get_category!(category.id).name == category.name
      assert [%Category{}] = Projects.list_categories()

      assert {:ok, updated} = Projects.update_category(category, %{color: "#FF0000"})
      assert updated.color == "#FF0000"
      assert updated.name == category.name
    end

    test "recusa cor fora do formato #RRGGBB" do
      for color <- ["red", "#FFF", "#0055AA; background: url(x)"] do
        assert {:error, changeset} = Projects.create_category(%{name: "Cor", color: color})
        assert "use o formato #RRGGBB" in errors_on(changeset).color
      end
    end

    test "recusa ícone fora da lista" do
      assert {:error, changeset} =
               Projects.create_category(%{name: "Fruta", icon_name: "hero-banana"})

      assert %{icon_name: ["is invalid"]} = errors_on(changeset)
    end

    test "excluir deixa os projetos sem categoria" do
      category = category_fixture()
      project = project_fixture(%{category_id: category.id})

      assert {:ok, _} = Projects.delete_category(category)

      assert Projects.get_project!(project.id).category_id == nil
    end
  end

  describe "projetos" do
    test "criar com slug e nome começa como planejado" do
      assert {:ok, %Project{} = project} =
               Projects.create_project(%{slug: "1234", name: "Trilha"}, test_execution_context())

      assert project.slug == "1234"
      assert project.name == "Trilha"
      assert project.status == :planned
    end

    test "slug com 5 caracteres é recusado" do
      assert {:error, changeset} =
               Projects.create_project(%{slug: "12345", name: "Trilha"}, test_execution_context())

      assert "should be at most 4 character(s)" in errors_on(changeset).slug
    end

    test "sem nome é recusada" do
      assert {:error, changeset} =
               Projects.create_project(%{slug: "1234"}, test_execution_context())

      assert "can't be blank" in errors_on(changeset).name
    end

    test "slug repetido é recusado" do
      project = project_fixture()

      assert {:error, changeset} =
               Projects.create_project(
                 %{slug: project.slug, name: "Outro nome"},
                 test_execution_context()
               )

      assert "has already been taken" in errors_on(changeset).slug
    end

    test "editar muda só o que foi enviado" do
      project = project_fixture()

      assert {:ok, updated} =
               Projects.update_project(project, %{status: :paused}, test_execution_context())

      assert updated.status == :paused
      assert updated.name == project.name
    end

    test "editar com slug longo é recusado e nada muda" do
      project = project_fixture()

      assert {:error, changeset} =
               Projects.update_project(project, %{slug: "12345"}, test_execution_context())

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

    test "criar projeto registra atividade", %{} do
      assert {:ok, project} =
               Projects.create_project(
                 %{slug: "NEW1", name: "Novo projeto"},
                 test_execution_context()
               )

      assert [activity] = Trilha.Activities.list_activities(project)

      assert activity.event == :project_created
      assert activity.title == "Projeto criado: Novo projeto"
      assert activity.actor_type == :system
      assert activity.actor_name == "Test"
      assert activity.source == :internal
      assert activity.subject_type == "project"
      assert activity.subject_id == project.id
    end

    test "atualizar projeto registra atividade", %{} do
      project = project_fixture()

      assert {:ok, updated} =
               Projects.update_project(
                 project,
                 %{name: "Nome atualizado"},
                 test_execution_context()
               )

      assert [activity] = activities_for_event(updated, :project_updated)

      assert activity.title == "Projeto atualizado"
      assert activity.metadata["changed_fields"] == ["name"]
    end

    test "alterar status registra atividade com valores anteriores e novos", %{} do
      project = project_fixture()

      assert {:ok, updated} =
               Projects.update_project(
                 project,
                 %{status: :paused},
                 test_execution_context()
               )

      assert [activity] =
               activities_for_event(updated, :project_status_changed)

      assert activity.metadata["previous_status"] == "planned"
      assert activity.metadata["new_status"] == "paused"
    end

    test "mudar status e nome juntos registra os dois campos" do
      project = project_fixture()

      assert {:ok, updated} =
               Projects.update_project(
                 project,
                 %{status: :paused, name: "Outro nome"},
                 test_execution_context()
               )

      assert [activity] = activities_for_event(updated, :project_status_changed)

      assert Enum.sort(activity.metadata["changed_fields"]) == ["name", "status"]
    end

    test "atualizar projeto sem alterações não registra atividade", %{} do
      project = project_fixture()

      assert {:ok, _updated} =
               Projects.update_project(
                 project,
                 %{name: project.name},
                 test_execution_context()
               )

      assert activities_for_event(project, :project_updated) == []
      assert activities_for_event(project, :project_status_changed) == []
    end

    test "atualização inválida não registra atividade", %{} do
      project = project_fixture()

      assert {:error, _changeset} =
               Projects.update_project(
                 project,
                 %{slug: "12345"},
                 test_execution_context()
               )

      assert activities_for(project)
             |> Enum.reject(&(&1.event == :project_created)) == []
    end

    test "falha na atividade desfaz o projeto" do
      context = %{test_execution_context() | actor_name: nil}

      assert {:error, changeset} =
               Projects.create_project(%{slug: "ATOM", name: "Atômico"}, context)

      assert "can't be blank" in errors_on(changeset).actor_name
      refute Repo.get_by(Project, slug: "ATOM")
    end
  end

  describe "repositórios" do
    test "criar vincula o repositório ao projeto" do
      project = project_fixture()

      assert {:ok, repository} =
               Projects.create_repository(
                 project,
                 %{full_name: "freitaseric/trilha"},
                 test_execution_context()
               )

      assert repository.project_id == project.id
      assert repository.full_name == "freitaseric/trilha"
    end

    test "o mesmo full_name é recusado no mesmo projeto, mas aceito em outro" do
      project_1 = project_fixture()
      project_2 = project_fixture()

      assert {:ok, repository_1} =
               Projects.create_repository(
                 project_1,
                 %{full_name: "freitaseric/trilha"},
                 test_execution_context()
               )

      assert {:ok, repository_2} =
               Projects.create_repository(
                 project_2,
                 %{full_name: "freitaseric/trilha"},
                 test_execution_context()
               )

      assert repository_1.project_id == project_1.id
      assert repository_2.project_id == project_2.id

      assert {:error, changeset} =
               Projects.create_repository(
                 project_1,
                 %{full_name: "freitaseric/trilha"},
                 test_execution_context()
               )

      assert "has already been taken" in errors_on(changeset).full_name
    end

    test "listar traz só os repositórios do projeto, em ordem" do
      project = project_fixture()
      other = project_fixture()

      {:ok, _} =
        Projects.create_repository(project, %{full_name: "eu/web"}, test_execution_context())

      {:ok, _} =
        Projects.create_repository(project, %{full_name: "eu/api"}, test_execution_context())

      {:ok, _} =
        Projects.create_repository(other, %{full_name: "eu/outro"}, test_execution_context())

      names = project |> Projects.list_repositories() |> Enum.map(& &1.full_name)

      assert names == ["eu/api", "eu/web"]
    end
  end

  describe "deployments" do
    test "listar traz só os do projeto, o mais recente primeiro" do
      project = project_fixture()

      {:ok, repository} =
        Projects.create_repository(project, %{full_name: "eu/api"}, test_execution_context())

      {:ok, other} =
        Projects.create_repository(
          project_fixture(),
          %{full_name: "eu/outro"},
          test_execution_context()
        )

      attrs = %{commit_sha: "abc", source: :manual, deployed_at: ~U[2026-12-01 10:00:00Z]}
      newer = %{attrs | deployed_at: ~U[2026-12-02 10:00:00Z]}

      {:ok, _} =
        Projects.create_deployment(
          repository,
          Map.put(attrs, :environment, :stage),
          test_execution_context()
        )

      {:ok, _} =
        Projects.create_deployment(
          repository,
          Map.put(newer, :environment, :prod),
          test_execution_context()
        )

      {:ok, _} = Projects.create_deployment(other, attrs, test_execution_context())

      assert [first, second] = Projects.list_deployments(project)

      assert first.environment == :prod
      assert second.environment == :stage
      assert first.repository.full_name == "eu/api"
    end

    test "deployment pendente não registra atividade" do
      project = project_fixture()

      {:ok, repository} =
        Projects.create_repository(
          project,
          %{full_name: "eu/api"},
          test_execution_context()
        )

      assert {:ok, deployment} =
               Projects.create_deployment(
                 repository,
                 %{
                   commit_sha: "abc123",
                   source: :manual,
                   environment: :prod,
                   status: :pending,
                   deployed_at: ~U[2026-12-07 10:00:00Z]
                 },
                 test_execution_context()
               )

      assert deployment.status == :pending
      assert activities_for_event(project, :deployment_succeeded) == []
      assert activities_for_event(project, :deployment_failed) == []
    end

    test "deployment bem-sucedido registra atividade" do
      project = project_fixture()

      {:ok, repository} =
        Projects.create_repository(
          project,
          %{full_name: "eu/api"},
          test_execution_context()
        )

      assert {:ok, deployment} =
               Projects.create_deployment(
                 repository,
                 %{
                   commit_sha: "abc123",
                   source: :manual,
                   environment: :prod,
                   status: :success,
                   deployed_at: ~U[2026-12-07 10:00:00Z]
                 },
                 test_execution_context()
               )

      assert [activity] =
               activities_for_event(project, :deployment_succeeded)

      assert activity.event == :deployment_succeeded
      assert activity.subject_type == "deployment"
      assert activity.subject_id == deployment.id
      assert activity.metadata["commit_sha"] == "abc123"
      assert activity.occurred_at == ~U[2026-12-07 10:00:00Z]
    end

    test "deployment com falha registra atividade" do
      project = project_fixture()

      {:ok, repository} =
        Projects.create_repository(
          project,
          %{full_name: "eu/api"},
          test_execution_context()
        )

      assert {:ok, deployment} =
               Projects.create_deployment(
                 repository,
                 %{
                   commit_sha: "abc123",
                   source: :manual,
                   environment: :prod,
                   status: :failure,
                   deployed_at: ~U[2026-12-07 10:00:00Z]
                 },
                 test_execution_context()
               )

      assert [activity] =
               activities_for_event(project, :deployment_failed)

      assert activity.event == :deployment_failed
      assert activity.subject_id == deployment.id
    end

    test "alterar deployment de pendente para sucesso registra atividade" do
      project = project_fixture()

      {:ok, repository} =
        Projects.create_repository(
          project,
          %{full_name: "eu/api"},
          test_execution_context()
        )

      {:ok, deployment} =
        Projects.create_deployment(
          repository,
          %{
            commit_sha: "abc123",
            source: :manual,
            environment: :prod,
            status: :pending,
            deployed_at: ~U[2026-12-07 10:00:00Z]
          },
          test_execution_context()
        )

      assert {:ok, updated} =
               Projects.update_deployment(
                 deployment,
                 %{status: :success},
                 test_execution_context()
               )

      assert updated.status == :success

      assert [activity] =
               project
               |> Trilha.Activities.list_activities()
               |> Enum.filter(&(&1.event == :deployment_succeeded))

      assert activity.subject_id == deployment.id
    end

    test "atualizar URL de deployment sem mudar status não duplica atividade" do
      project = project_fixture()

      {:ok, repository} =
        Projects.create_repository(
          project,
          %{full_name: "eu/api"},
          test_execution_context()
        )

      {:ok, deployment} =
        Projects.create_deployment(
          repository,
          %{
            commit_sha: "abc123",
            source: :manual,
            environment: :prod,
            status: :success,
            url: "https://old.example.com",
            deployed_at: ~U[2026-12-07 10:00:00Z]
          },
          test_execution_context()
        )

      assert {:ok, _updated} =
               Projects.update_deployment(
                 deployment,
                 %{url: "https://new.example.com"},
                 test_execution_context()
               )

      activities = activities_for_event(project, :deployment_succeeded)

      assert length(activities) == 1
      assert hd(activities).event == :deployment_succeeded
    end
  end

  describe "exclusões e CRUD" do
    setup do
      project = project_fixture()

      {:ok, repository} =
        Projects.create_repository(project, %{full_name: "eu/api"}, test_execution_context())

      {:ok, deployment} =
        Projects.create_deployment(
          repository,
          %{
            commit_sha: "abc123",
            source: :manual,
            status: :success,
            deployed_at: ~U[2026-12-07 10:00:00Z]
          },
          test_execution_context()
        )

      %{project: project, repository: repository, deployment: deployment}
    end

    test "buscar e editar repositório", %{repository: repository} do
      assert Projects.get_repository!(repository.id).full_name == "eu/api"

      assert {:ok, updated} = Projects.update_repository(repository, %{default_branch: "main"})
      assert updated.default_branch == "main"
    end

    test "excluir deployment mantém as atividades", %{project: project, deployment: deployment} do
      assert Projects.get_deployment!(deployment.id).commit_sha == "abc123"

      assert {:ok, _} = Projects.delete_deployment(deployment)

      assert_raise Ecto.NoResultsError, fn -> Projects.get_deployment!(deployment.id) end
      assert [_] = activities_for_event(project, :deployment_succeeded)
    end

    test "excluir repositório remove deployments e mantém as atividades", context do
      assert {:ok, _} = Projects.delete_repository(context.repository)

      assert Projects.list_repositories(context.project) == []
      assert Repo.get(Deployment, context.deployment.id) == nil
      assert [_] = activities_for_event(context.project, :repository_connected)
      assert [_] = activities_for_event(context.project, :deployment_succeeded)
    end

    test "excluir projeto remove repositórios, deployments, itens e atividades", context do
      {:ok, item} =
        Github.create_item(context.repository, %{
          kind: :commit,
          external_id: "abc123",
          occurred_at: ~U[2026-12-07 10:00:00Z]
        })

      assert {:ok, _} = Projects.delete_project(context.project)

      assert Repo.get(Repository, context.repository.id) == nil
      assert Repo.get(Deployment, context.deployment.id) == nil
      assert Repo.get(Item, item.id) == nil
      assert activities_for(context.project) == []
    end
  end

  defp activities_for(project) do
    Trilha.Activities.list_activities(project)
  end

  defp activities_for_event(project, event) do
    project
    |> activities_for()
    |> Enum.filter(&(&1.event == event))
  end
end
