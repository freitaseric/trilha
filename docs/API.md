# API

A API HTTP lê e grava tudo o que o Trilha guarda. É por ela que scripts, agentes e outras automações alimentam o histórico.

Endereço base: `http://127.0.0.1:4000/api` na máquina onde o Trilha roda, ou `https://trilha.<sua-tailnet>.ts.net/api` de outro aparelho da tailnet.

## Autenticação

Envie o token de `TRILHA_API_TOKEN` (o `install.sh` gera um e guarda no `.env`):

```
Authorization: Bearer <token>
```

Quem chega pelo endereço do Tailscale com um login permitido não precisa do token. Em desenvolvimento (`mix phx.server`) a API fica aberta para a própria máquina.

## Quem fez a mudança

As rotas que gravam histórico exigem três cabeçalhos. São as marcadas com **autoria** na tabela abaixo.

| Cabeçalho | Valores |
| --- | --- |
| `x-actor-name` | Texto livre, como `meu-script` |
| `x-actor-type` | `user`, `system`, `integration`, `agent` |
| `x-source` | `web`, `desktop`, `mobile`, `mcp`, `github_actions`, `internal`, `github_webhook`, `github_api` |

## Rotas

O corpo é JSON, com os campos dentro da chave indicada. `PATCH` aceita só os campos que mudam.

| Rota | Chave | Autoria |
| --- | --- | --- |
| `GET /data` | | |
| `POST /categories` | `category` | |
| `PATCH /categories/:id` | `category` | |
| `DELETE /categories/:id` | | |
| `POST /projects` | `project` | sim |
| `PATCH /projects/:id` | `project` | sim |
| `DELETE /projects/:id` | | |
| `POST /projects/:project_id/repositories` | `repository` | sim |
| `PATCH /repositories/:id` | `repository` | |
| `DELETE /repositories/:id` | | |
| `POST /repositories/:repository_id/deployments` | `deployment` | sim |
| `PATCH /deployments/:id` | `deployment` | sim |
| `DELETE /deployments/:id` | | |
| `POST /repositories/:repository_id/items` | `item` | sim |
| `DELETE /items/:id` | | |

`GET /data` devolve tudo de uma vez: `categories`, `projects`, `repositories`, `deployments`, `items` e `activities`. Use-o para descobrir os ids.

**Excluir um projeto apaga, sem volta, os repositórios, deployments, itens e o histórico dele.** Excluir um repositório apaga os deployments e itens, mas mantém o histórico.

## Campos

Os marcados com `*` são obrigatórios ao criar. Datas e horas vão em UTC, no formato `2026-12-21T14:30:00Z`.

**category**: `name`*, `description`, `color` (`#RRGGBB`), `icon_name` (`hero-home`, `hero-briefcase`, `hero-user`, `hero-beaker`, `hero-code-bracket`)

**project**: `slug`* (até 4 caracteres, único), `name`*, `description`, `category_id`, `status` (`planned`, `in_progress`, `paused`, `closed`), `starts_at` e `scheduled_end` (`2026-12-21`)

**repository**: `full_name`* (`dono/repositório`), `default_branch`, `github_id`

**deployment**: `commit_sha`*, `source`* (`manual`, `github`, `action`, `agent`), `deployed_at`*, `environment` (`dev`, `stage`, `prod`; padrão `dev`), `status` (`pending`, `success`, `failure`; padrão `pending`), `url`, `external_id` (único no repositório)

**item**: `kind`* (`commit`, `pull_request`, `push`, `workflow_run`, `issue`, `release`, `milestone`), `external_id`*, `occurred_at`*, `title`, `author`, `state`, `url`, `payload` (objeto livre)

### O que entra no histórico

- Projeto criado ou alterado e repositório conectado.
- Deployment com `status` `success` ou `failure`; `pending` ainda não conta.
- Issue com `state` `open` e pull request com `state` `merged`, uma vez por item. Os demais itens ficam guardados, mas não geram atividade.

Reenviar um item com o mesmo `kind` e `external_id` atualiza o que já existe, em vez de duplicar. Por isso é seguro rodar uma importação várias vezes.

## Respostas

| Código | Significado |
| --- | --- |
| `200`, `201` | Registro em `data` |
| `204` | Excluído |
| `400` | Cabeçalho de autoria ausente ou inválido, ou corpo sem a chave esperada |
| `401` | Sem token ou token errado |
| `404` | O id não existe |
| `422` | Dados inválidos, com a lista em `errors` (`field` e `message`) |

## Exemplo

```sh
export TRILHA_API_TOKEN=... # o valor que está no .env

curl http://127.0.0.1:4000/api/projects \
  -H "Authorization: Bearer $TRILHA_API_TOKEN" \
  -H "Content-Type: application/json" \
  -H "x-actor-name: meu-script" -H "x-actor-type: integration" -H "x-source: internal" \
  -d '{"project": {"slug": "LOJA", "name": "Loja virtual"}}'
```

## Importar do GitHub

Este script envia as issues e os pull requests de um repositório que já está conectado a um projeto. Precisa de [`gh`](https://cli.github.com) autenticado e de `jq`. Salve como `importar.sh`:

```sh
#!/usr/bin/env bash
# Uso: TRILHA_API_TOKEN=... bash importar.sh dono/repositorio
set -euo pipefail
repo=$1
api=${TRILHA_URL:-http://127.0.0.1:4000}/api
auth="Authorization: Bearer $TRILHA_API_TOKEN"

id=$(curl -fsS "$api/data" -H "$auth" |
  jq -r --arg repo "$repo" 'first(.data.repositories[] | select(.full_name == $repo) | .id) // empty')
[ -n "$id" ] || { echo "Conecte $repo a um projeto antes."; exit 1; }

{
  gh issue list -R "$repo" --state all --limit 1000 --json number,title,author,state,url,createdAt |
    jq -c '.[] | {kind: "issue", occurred_at: .createdAt} + .'
  gh pr list -R "$repo" --state all --limit 1000 --json number,title,author,state,url,createdAt,mergedAt |
    jq -c '.[] | {kind: "pull_request", occurred_at: (.mergedAt // .createdAt)} + .'
} |
  jq -c '{item: {kind, occurred_at, title, url, external_id: (.number | tostring), author: .author.login, state: (.state | ascii_downcase)}}' |
  while read -r item; do
    printf '%s' "$item" | curl -fsS -o /dev/null "$api/repositories/$id/items" \
      -H "$auth" -H "Content-Type: application/json" \
      -H "x-actor-name: importar.sh" -H "x-actor-type: integration" -H "x-source: github_api" \
      --data-binary @-
  done
echo "Importação de $repo concluída."
```

Para manter tudo em dia, agende o script no `cron`.
