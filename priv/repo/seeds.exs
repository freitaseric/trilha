alias Trilha.{Github, Projects, Repo}
alias Trilha.Projects.Project

if Repo.exists?(Project) do
  IO.puts("Seeds ignorados: já existem projetos. Use `mix ecto.reset` para recomeçar.")
else
  ctx = %{actor_type: :user, actor_name: "Seed", source: :web}
  dias_atras = fn dias -> DateTime.utc_now(:second) |> DateTime.add(-dias * 86_400) end

  {:ok, pessoal} =
    Projects.create_category(%{name: "Pessoal", color: "#3B82F6", icon_name: "hero-user"})

  {:ok, trabalho} =
    Projects.create_category(%{name: "Trabalho", color: "#D97706", icon_name: "hero-briefcase"})

  {:ok, trilha} =
    Projects.create_project(
      %{slug: "TRLH", name: "Trilha", category_id: pessoal.id, starts_at: ~D[2026-12-01]},
      ctx
    )

  {:ok, loja} =
    Projects.create_project(
      %{slug: "LOJA", name: "Loja virtual", category_id: trabalho.id, status: :in_progress},
      ctx
    )

  # Gera project_status_changed
  {:ok, _} = Projects.update_project(trilha, %{status: :in_progress}, ctx)

  extras = [
    %{slug: "BLOG", name: "Blog pessoal", category_id: pessoal.id, status: :paused},
    %{slug: "FIN", name: "Controle financeiro", category_id: pessoal.id, status: :closed},
    %{slug: "CRM", name: "CRM interno", category_id: trabalho.id, status: :in_progress},
    %{slug: "API", name: "API de pagamentos", category_id: trabalho.id},
    # Sem categoria
    %{slug: "DOTF", name: "Dotfiles", status: :in_progress},
    %{slug: "LAB", name: "Experimentos", description: "Testes soltos e protótipos."}
  ]

  for attrs <- extras do
    {:ok, _} = Projects.create_project(attrs, ctx)
  end

  {:ok, repo_trilha} =
    Projects.create_repository(trilha, %{full_name: "freitaseric/trilha"}, ctx)

  {:ok, repo_loja} =
    Projects.create_repository(loja, %{full_name: "acme/loja-web"}, ctx)

  deploys = [
    {repo_trilha, "a1b2c3d", :dev, :success, 3},
    {repo_trilha, "e4f5a6b", :stage, :failure, 2},
    {repo_loja, "9c8d7e6", :prod, :success, 1},
    {repo_loja, "1f2e3d4", :prod, :failure, 0}
  ]

  for {repo, sha, env, status, dias} <- deploys do
    {:ok, _} =
      Projects.create_deployment(
        repo,
        %{
          commit_sha: sha,
          environment: env,
          status: status,
          source: :manual,
          deployed_at: dias_atras.(dias),
          url: "https://#{env}.example.com"
        },
        ctx
      )
  end

  # Só issue aberta (state "open") e PR mesclado (state "merged") geram atividade.
  itens = [
    {repo_trilha, :issue, "10", "Listar atividades", "open", 4},
    {repo_trilha, :pull_request, "11", "Adiciona tela de atividade", "merged", 1},
    {repo_loja, :issue, "20", "Carrinho perde itens", "open", 2},
    {repo_loja, :pull_request, "21", "Corrige cálculo do frete", "merged", 0}
  ]

  for {repo, kind, external_id, title, state, dias} <- itens do
    {:ok, _} =
      Github.upsert_item(
        repo,
        %{
          kind: kind,
          external_id: external_id,
          title: title,
          author: "freitaseric",
          state: state,
          url: "https://github.com/#{repo.full_name}/#{external_id}",
          occurred_at: dias_atras.(dias)
        },
        ctx
      )
  end

  IO.puts("Seeds criados.")
end
