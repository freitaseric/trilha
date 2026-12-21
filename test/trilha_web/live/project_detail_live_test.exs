defmodule TrilhaWeb.ProjectDetailLiveTest do
  use TrilhaWeb.ConnCase

  import Phoenix.LiveViewTest
  import Trilha.ProjectsFixtures

  alias Trilha.{Activities, Github, Projects}

  setup do
    %{project: project_fixture(%{slug: "LOJA", name: "Loja"})}
  end

  defp repository_fixture(project, name \\ "acme/loja") do
    {:ok, repository} =
      Projects.create_repository(project, %{full_name: name}, test_execution_context())

    repository
  end

  defp deployment_fixture(repository, attrs) do
    {:ok, deployment} =
      attrs
      |> Enum.into(%{
        commit_sha: "abc1234",
        source: :manual,
        deployed_at: ~U[2026-12-10 12:00:00Z]
      })
      |> then(&Projects.create_deployment(repository, &1, test_execution_context()))

    deployment
  end

  defp item_fixture(repository, attrs) do
    {:ok, item} =
      attrs
      |> Enum.into(%{kind: :issue, external_id: "1", occurred_at: ~U[2026-12-10 12:00:00Z]})
      |> then(&Github.upsert_item(repository, &1, test_execution_context()))

    item
  end

  test "abre pelo card de Projetos e avisa quando a sigla não existe", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    {:ok, view, _html} =
      view |> element("article a", "Loja") |> render_click() |> follow_redirect(conn)

    assert has_element?(view, "#project-header h1", "Loja")

    {:ok, view, _html} = live(conn, ~p"/projetos/NADA")
    assert has_element?(view, "#project-not-found")
  end

  test "editar a sigla muda o endereço", %{conn: conn, project: project} do
    {:ok, view, _html} = live(conn, ~p"/projetos/LOJA")
    view |> element("#edit-project") |> render_click()
    view |> form("#project-form", project: %{slug: "SHOP"}) |> render_submit()

    assert_patch(view, ~p"/projetos/SHOP?aba=deployments")
    assert Projects.get_project!(project.id).slug == "SHOP"
  end

  test "só muda o status depois de confirmar", %{conn: conn, project: project} do
    {:ok, view, _html} = live(conn, ~p"/projetos/LOJA")

    view |> form("#status-form", status: "paused") |> render_change()
    view |> element(~s{#confirm-modal [phx-click="close_modal"]}) |> render_click()
    assert Projects.get_project!(project.id).status == :planned
    assert has_element?(view, ~s{#status-select option[selected][value="planned"]})

    view |> form("#status-form", status: "paused") |> render_change()
    view |> element("#confirm-action") |> render_click()
    assert Projects.get_project!(project.id).status == :paused
  end

  test "exclui o projeto e volta para a lista", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/projetos/LOJA")
    view |> element("#delete-project") |> render_click()
    view |> element("#confirm-action") |> render_click()

    assert_redirect(view, ~p"/")
    assert Projects.list_projects() == []
  end

  test "conecta, edita e remove um repositório", %{conn: conn, project: project} do
    {:ok, view, _html} = live(conn, ~p"/projetos/LOJA")
    assert has_element?(view, "#repositories-empty")

    view |> element("#primary-action") |> render_click()
    view |> form("#repository-form", repository: %{full_name: "sem-dono"}) |> render_submit()
    assert has_element?(view, "#repository-form", "dono/repositório")

    view |> form("#repository-form", repository: %{full_name: "acme/loja"}) |> render_submit()
    refute has_element?(view, "#repository-form")
    assert [repository] = Projects.list_repositories(project)

    view |> element("#repository-#{repository.id} [phx-click=edit_repository]") |> render_click()
    view |> form("#repository-form", repository: %{default_branch: "main"}) |> render_submit()
    assert has_element?(view, "#repository-#{repository.id}", "main")

    view
    |> element("#repository-#{repository.id} [phx-click=delete_repository]")
    |> render_click()

    view |> element("#confirm-action") |> render_click()
    assert Projects.list_repositories(project) == []
  end

  test "registra um deployment com hora local e grava em UTC", %{conn: conn, project: project} do
    repository = repository_fixture(project)
    {:ok, view, _html} = live(conn, ~p"/projetos/LOJA")

    view
    |> element("#repository-#{repository.id} [phx-value-environment=prod]")
    |> render_click()

    params = %{commit_sha: "f00ba47", status: "pending", deployed_at: "2026-12-20T10:30"}

    view |> form("#deployment-form", deployment: Map.put(params, :url, "x")) |> render_submit()
    assert has_element?(view, "#deployment-form", "http://")
    # o erro não pode trocar a hora digitada
    assert has_element?(view, ~s{#deployment-form input[value="2026-12-20T10:30:00"]})

    view |> form("#deployment-form", deployment: Map.put(params, :url, "")) |> render_submit()
    refute has_element?(view, "#deployment-form")

    assert [%{environment: :prod, deployed_at: ~U[2026-12-20 14:30:00Z]}] =
             Projects.list_deployments(project)

    assert has_element?(view, "#deployments td", "20/12/2026 10:30")
  end

  test "corrigir um deployment não mexe na hora", %{conn: conn, project: project} do
    at = ~U[2026-12-10 12:34:56Z]
    deployment = project |> repository_fixture() |> deployment_fixture(%{deployed_at: at})
    {:ok, view, _html} = live(conn, ~p"/projetos/LOJA")

    view
    |> element("#deployments [phx-click=edit_deployment]")
    |> render_click()

    view |> form("#deployment-form", deployment: %{commit_sha: "novo"}) |> render_submit()
    assert %{commit_sha: "novo", deployed_at: ^at} = Projects.get_deployment!(deployment.id)
  end

  test "avisa quando o identificador externo já existe", %{conn: conn, project: project} do
    project |> repository_fixture() |> deployment_fixture(%{external_id: "run-1"})
    {:ok, view, _html} = live(conn, ~p"/projetos/LOJA")
    view |> element("#primary-action") |> render_click()

    view
    |> form("#deployment-form", deployment: %{commit_sha: "a", external_id: "run-1"})
    |> render_submit()

    assert has_element?(view, "#deployment-form .text-error")
  end

  test "a matriz mostra o último deployment e conclui o pendente", %{conn: conn, project: project} do
    repository = repository_fixture(project)
    deployment_fixture(repository, %{commit_sha: "velho", status: :success})

    pending =
      deployment_fixture(repository, %{
        commit_sha: "novo",
        deployed_at: ~U[2026-12-11 12:00:00Z]
      })

    {:ok, view, _html} = live(conn, ~p"/projetos/LOJA")
    assert has_element?(view, "#repository-#{repository.id}", "novo")
    refute has_element?(view, "#repository-#{repository.id}", "velho")

    view
    |> element("#repository-#{repository.id} [phx-value-status=success]")
    |> render_click()

    view |> element("#confirm-action") |> render_click()
    assert Projects.get_deployment!(pending.id).status == :success
    assert has_element?(view, "#tab-historico", "4")
  end

  test "filtra e exclui deployments", %{conn: conn, project: project} do
    repository = repository_fixture(project)
    dev = deployment_fixture(repository, %{commit_sha: "aaa"})
    prod = deployment_fixture(repository, %{commit_sha: "bbb", environment: :prod})
    {:ok, view, _html} = live(conn, ~p"/projetos/LOJA")

    view |> form("#deployment-filters", filters: %{environment: "prod"}) |> render_change()
    assert has_element?(view, "#deployments-#{prod.id}")
    refute has_element?(view, "#deployments-#{dev.id}")

    view |> form("#deployment-filters", filters: %{q: "aaa"}) |> render_change()
    assert has_element?(view, "#deployments-empty")

    view |> element("button[phx-click=clear]") |> render_click()
    view |> element("#deployments-#{dev.id} [phx-click=delete_deployment]") |> render_click()
    view |> element("#confirm-action") |> render_click()
    refute has_element?(view, "#deployments-#{dev.id}")
    assert has_element?(view, "#deployments-#{prod.id}")
  end

  test "filtra e remove itens do GitHub, só os do projeto", %{conn: conn, project: project} do
    repository = repository_fixture(project)
    issue = item_fixture(repository, %{title: "Carrinho", state: "open"})
    pr = item_fixture(repository, %{kind: :pull_request, title: "Frete", state: "merged"})
    other = project_fixture() |> repository_fixture("acme/outro") |> item_fixture(%{})

    {:ok, view, _html} = live(conn, ~p"/projetos/LOJA")
    view |> element("#tab-github") |> render_click()
    assert has_element?(view, "#items-#{issue.id}")
    refute has_element?(view, "#items-#{other.id}")

    view |> form("#item-filters", filters: %{state: "merged"}) |> render_change()
    assert has_element?(view, "#items-#{pr.id}")
    refute has_element?(view, "#items-#{issue.id}")

    view |> element("#items-#{pr.id} [phx-click=delete_item]") |> render_click()
    view |> element("#confirm-action") |> render_click()
    assert has_element?(view, "#items-empty")
  end

  test "o histórico se atualiza quando outro grava no projeto", %{conn: conn, project: project} do
    {:ok, view, _html} = live(conn, ~p"/projetos/LOJA?aba=historico")
    assert has_element?(view, "#activities", "Projeto criado")

    repository_fixture(project)
    assert has_element?(view, "#activities", "Repositório conectado")
  end

  test "o link com item pede o destaque da linha", %{conn: conn, project: project} do
    %{id: id} = project |> repository_fixture() |> item_fixture(%{state: "open"})

    {:ok, view, _html} = live(conn, ~p"/projetos/LOJA?aba=github&item=#{id}")
    assert has_element?(view, ~s{#items [data-target-id="#{id}"]})
    assert_push_event(view, "highlight", %{id: ^id})
  end

  test "falha ao gravar não avisa ninguém", %{project: project} do
    Activities.subscribe()
    assert {:error, _} = Projects.create_repository(project, %{}, test_execution_context())
    refute_received {:activity_created, _}

    repository_fixture(project)
    assert_received {:activity_created, %{event: :repository_connected}}
  end
end
