# Especificação funcional (clean room) — gestor de projetos com histórico

Documento escrito a partir da observação do comportamento de um app existente. Descreve **o quê**, não **como**: não há código, nomes de arquivos nem estrutura interna copiados. Quem implementa deve trabalhar só a partir deste documento. Nomes de campos e rótulos abaixo são sugestões: renomeie à vontade.

> **Como ler (revisão de 07/12/2026).** As seções 1 a 9 descrevem o app original e ficam como referência. O que o Trilha de fato vai ter está nas seções 12 a 14: **onde houver conflito, elas valem.**

---

## 1. Propósito

App local, de um usuário só, para registrar com data tudo o que acontece em cada projeto de software e depois responder "o que foi feito, o que atrasou, o que entregou" em qualquer período. O valor central é o **histórico confiável** e o **relatório por período**. A digitação deve ser mínima: no seu caso, a maior parte virá de uma automação (agente lendo o GitHub).

## 2. Conceitos

Um **projeto** tem uma categoria (profissional ou pessoal) e contém: módulos, tarefas, marcos, requisitos, bugs, releases, notas de diário, recursos (links) e melhorias. **Demandas extras** podem existir com ou sem projeto. Toda mudança relevante gera um **evento de histórico**. Uma vez por mês é gravado um **retrato de progresso** de cada projeto.

## 3. Modelo de dados

Datas são sempre dia civil local (AAAA-MM-DD), sem fuso. Carimbos de criação guardam data e hora locais. Todo registro tem id numérico e data de criação.

| Entidade            | Campos (além de id/criação)                                                                                                                     |
| ------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------- |
| Projeto             | sigla (1–4 caracteres), nome, descrição, repositórios (texto livre), url de produção, início, fim previsto, data de produção, status, categoria |
| Módulo              | projeto, nome, descrição, início/entrega previstos, início/entrega reais, status, % concluído (0–100), links                                    |
| Tarefa              | projeto, módulo (opcional), título, status, prioridade, prazo, data de conclusão                                                                |
| Marco               | projeto, nome, data prevista, data real                                                                                                         |
| Requisito           | projeto, módulo (opc.), código (opc.), descrição, data, status, origem (quem pediu), data de implementação                                      |
| Bug                 | projeto, módulo (opc.), release (opc.), título, descrição, severidade, abertura, prazo, correção, status, link da correção                      |
| Demanda extra       | projeto (opcional), título, solicitante, data do pedido, prazo, entrega, status                                                                 |
| Release             | projeto, versão, data, ambiente, notas                                                                                                          |
| Nota de diário      | projeto, módulo (opc.), data, texto                                                                                                             |
| Recurso             | projeto, tipo, título, url                                                                                                                      |
| Melhoria            | projeto, título, problema, o que foi feito, áreas atendidas, data de implantação, link                                                          |
| Evento de histórico | projeto (opc.), data, tipo, texto, referência à entidade e ao id                                                                                |
| Progresso mensal    | projeto, mês (AAAA-MM), % — único por projeto e mês                                                                                             |
| Backup (registro)   | data, nome do arquivo, tamanho                                                                                                                  |

**Valores de lista**

- Status de projeto: planejado, em andamento, em produção, pausado, encerrado.
- Status de módulo: planejado, em andamento, entregue, pausado.
- Status de tarefa: a fazer, em andamento, concluída. Prioridade: baixa, média, alta.
- Status de requisito: pendente, implementado, validado.
- Status de bug: aberto, em correção, corrigido, descartado. Severidade: baixa, média, alta, crítica.
- Status de demanda: recebida, em andamento, entregue, cancelada.
- Ambiente de release: homologação, produção.
- Tipo de recurso: repositório, homologação, produção, wiki, documentos, contato.

**Integridade referencial**

- Apagar um projeto apaga tudo que pertence a ele (inclusive eventos e progresso).
- Apagar um módulo não apaga os itens ligados: apenas desfaz o vínculo (tarefas, requisitos, bugs, notas ficam sem módulo). Idem para a release de um bug.
- Apagar um registro apaga também os eventos de histórico que apontam para ele.

## 4. Regras de negócio (o coração do sistema)

Todas rodam **no servidor** a cada criação ou edição, dentro de uma transação junto com a gravação do histórico. O cliente nunca precisa calcular nem enviar essas datas.

**Validação**: campos de data aceitam só o formato ISO ou vazio; texto vazio vira "sem valor"; títulos/nomes obrigatórios não podem ser vazios; números de referência devem ser inteiros positivos; % entre 0 e 100. Na edição só valem os campos enviados (não reaplicar padrões aos omitidos). Erros voltam como lista de (campo, mensagem).

**Datas e valores automáticos**

- Módulo passa a _entregue_ → entrega real = hoje (se vazia) e % = 100.
- Módulo passa a _em andamento_ sem início real → início real = hoje.
- Módulo recebe entrega real e o status não foi alterado na mesma edição → status vira _entregue_ e % = 100.
- Tarefa passa a _concluída_ → data de conclusão = hoje (se vazia). Qualquer outro status limpa a data de conclusão.
- Requisito passa a _implementado_ ou _validado_ sem data de implementação → data = hoje.
- Bug novo sem abertura → abertura = hoje. Bug passa a _corrigido_ → correção = hoje (se vazia).
- Demanda nova sem data do pedido → hoje. Demanda passa a _entregue_ → entrega = hoje (se vazia).
- Release nova sem data → hoje.
- Nota de diário sem data → hoje.

**Eventos de histórico** (texto curto em português, com a data do fato):

- Criação de qualquer registro: "<Tipo> criado: <título>", na data de hoje. Exceções: nota de diário ("Nota do diário: <trecho de 70 caracteres>", na data da nota) e release ("Release <versão> (produção|homologação)", na data da release).
- Mudança de status em qualquer entidade: "<Tipo> <título>: <status antigo> → <status novo>".
- Eventos de "fato", gerados apenas na primeira vez que o campo recebe valor (não ao editar de novo): início real do módulo; entrega real do módulo; marco atingido; requisito implementado; bug corrigido; demanda entregue; melhoria implantada; entrada em produção do projeto.

**Atraso (nunca gravado, sempre calculado)**: dias entre a entrega prevista e a entrega real, ou hoje se ainda não entregue; mínimo zero. Sem entrega prevista, o módulo nunca está atrasado.

**Situação de marco**: atingido (tem data real); sem data (sem prevista); atrasado (prevista anterior a hoje); previsto (demais).

**Progresso do projeto** = média arredondada do % dos módulos; sem módulos = 0.

**Retrato mensal**: ao iniciar e a cada hora, o sistema garante um registro por projeto do _mês anterior_ (útil se ficou desligado); no último dia do mês grava/atualiza o mês corrente. Projetos criados depois do mês em questão são ignorados.

## 5. Interface — comportamento esperado

**Escopo global**: seletor Todos / Profissional / Pessoal, persistido no navegador, que filtra Início, Hoje/Semana, Projetos, Cronograma, Bugs, Demandas, Histórico e a seleção inicial do relatório.

**Telas gerais**

- _Início_: saudação com data; 4 contadores clicáveis (tarefas para hoje, módulos atrasados, bugs abertos, demandas abertas); lista de alertas (módulo atrasado, marco vencido, bug crítico aberto, bug ou demanda fora do prazo); "meu dia" (tarefas com prazo até hoje, não concluídas); última nota do diário; projetos ativos com barra de progresso e próximo marco; entregas do mês; marcos dos próximos 60 dias; atividade recente (8 eventos mais novos).
- _Semana/Hoje_: tarefas por dia, semana começando na segunda.
- _Projetos_: lista/cartões com progresso e status.
- _Cronograma geral_: Gantt de todos os projetos.
- _Bugs_ e _Demandas_: listas globais com agrupamento e filtro.
- _Histórico geral_: eventos mais recentes primeiro, com link para o item.
- _Relatórios_ e _Backup_ (seções 6 e 7).

**Detalhe do projeto**, em 12 abas: Visão geral (inclui melhorias), Cronograma (Gantt), Módulos, Tarefas, Marcos, Requisitos, Bugs, Demandas, Releases, Diário, Recursos, Histórico. Cabeçalho com sigla, status, módulos entregues/total e progresso; botões Repositório, Editar, Novo registro. Cada aba mostra contagem (abertos, quando fizer sentido).

**Gantt**: uma linha por módulo com barra do período _previsto_ e barra do _real_ (fim real = entrega ou hoje, se em andamento), cor pelo status, marca de atraso em dias; marcos como losangos coloridos pela situação; linha do "hoje"; ao abrir, a janela de tempo deve rolar até o fim das atividades.

**Interação**

- Registro rápido (tecla N): bug, demanda, requisito, entrega de módulo, tarefa, marco, nota, release.
- Busca global (Ctrl+K), sem diferenciar acentos nem maiúsculas, que também executa ações (registrar, novo projeto, trocar tema, trocar escopo).
- Atalhos: G seguido de letra navega entre telas; T alterna tema claro/escuro; ? lista atalhos; Ctrl+Enter salva o formulário.
- Links profundos para um item dentro da aba do projeto, com destaque visual temporário.
- Confirmação antes de excluir. Avisos (toast) após salvar.
- Idioma pt-BR, datas dd/mm/aaaa, números no padrão brasileiro.

## 6. Relatório por período

Entrada: projetos (vazio = todos), data inicial, data final, seções desejadas. Saída em JSON (tela), CSV (`;`, BOM UTF-8, aspas duplas escapadas), Markdown e PDF (A4 paisagem, cabeçalho, tabelas por seção, rodapé com paginação).

Seções e o critério de inclusão (data dentro do período):

- Módulos entregues — pela entrega real.
- Requisitos implementados — pela data de implementação.
- Bugs — por abertura **ou** correção.
- Demandas — por pedido **ou** entrega (demandas sem projeto só entram quando nenhum projeto específico foi escolhido).
- Marcos — por data real **ou** prevista.
- Notas do diário — pela data.
- Releases — pela data.
- Ações de melhoria — pela data de implantação.

Cada seção lista colunas fixas (projeto primeiro), ordenadas por data; seção vazia mostra "Nenhum registro no período".

## 7. Backup e restauração

- Exportar: gera um JSON com identificador de formato e versão, data da exportação e o conteúdo de todas as tabelas (inclusive o registro do próprio backup). Baixa no navegador e **também** guarda uma cópia numa pasta local de backups.
- Importar: **substitui tudo**. Exige que o usuário digite uma palavra de confirmação. Apaga as tabelas na ordem filhos→pais, insere pais→filhos, valida integridade referencial ao final e desfaz tudo se houver referência inválida.
- Mostra o último backup e a lista de backups feitos.

## 8. Contrato de API sugerido

Recursos por entidade com criar / editar parcial / excluir; uma leitura em bloco de todos os dados (volume pequeno, a interface filtra e busca no cliente); relatório; backup. Respostas de erro com mensagem e, na validação, a lista (campo, mensagem). Sem autenticação **só porque** escuta em localhost.

## 9. Requisitos não funcionais

Uso individual, dados em um único arquivo, sobe com um comando, sem dependência de nuvem, fuso fixo configurável, acessível só pela máquina local.

---

## 10. Pontos que o app original NÃO tem e você vai querer (seu caso)

1. **Origem do registro** (manual ou automático) e id externo (hash do commit, número de PR/issue). Torna a automação idempotente e auditável.
2. **Cursor de sincronização** por repositório (último commit/evento analisado).
3. **Fila de sugestões**: o agente propõe, você aprova. Opção segura enquanto não confiar na interpretação do agente.
4. **Ferramentas MCP** com nomes de intenção (registrar entrega, abrir/fechar bug, anotar diário) sobre a mesma API.
5. **Histórico com valor antigo → novo** (o original só guarda o texto da mudança de status).
6. **Autenticação**, já que o servidor será acessível por rede.
7. **Testes** das regras da seção 4, que são a parte que mais quebra silenciosamente.

---

## 11. Decisão de stack e quando migrar

**Princípio**: o domínio (seção 4) é pequeno e estável. O risco do projeto não é a tecnologia, é você não terminar. Separe _o que precisa funcionar_ do _o que você quer aprender_, e aprenda em camadas que podem ser trocadas depois.

**Camadas e minha recomendação**

| Camada                    | Recomendação                                             | Por quê                                                                                                                                      |
| ------------------------- | -------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| Servidor + regras + banco | **Phoenix (Elixir) + PostgreSQL**                        | É onde mora o valor. Transações, jobs agendados (Oban) e canais ajudam muito. Roda bem em máquina antiga como release. Detalhes na seção 12. |
| Primeira interface        | **LiveView (web)**                                       | Zero cliente separado. Resolve leitura, relatório e correções. Funciona de qualquer aparelho pela VPN.                                       |
| Automação                 | **Agente do Claude → ferramentas MCP → API do servidor** | Agente em cron na própria Dell. Comece só com a API, adicione MCP quando o fluxo estabilizar.                                                |
| Cliente nativo            | **SwiftUI (desktop) depois**                             | Só quando a API estiver estável. Cliente fino, sem regra de negócio.                                                                         |
| Android                   | **Compose, só se precisar**                              | Uma interface web responsiva já cobre o celular.                                                                                             |

**Marcos de expansão (não pule)**

1. _Núcleo_: modelo (seção 13) + histórico + testes + API. Sem UI bonita.
2. _Web mínima_: Início, projeto, histórico, relatório. Já útil no dia a dia.
3. _Automação lendo o GitHub_, com fila de sugestões. Aqui o app começa a se pagar.
4. _Backup automático fora da máquina_ e acesso por VPN.
5. _Só então_ cliente nativo, por curiosidade ou conforto, não por necessidade.

**Sinais para migrar ou trocar algo**

- Banco: já começa em Postgres, então não há migração prevista (ver seção 12).
- LiveView → cliente nativo: quando você sentir falta de atalhos globais, notificações do sistema ou uso offline.
- API de leitura em bloco → paginada: quando o carregamento inicial passar de ~1 s, por conta do histórico acumulado.
- Agente local → nuvem: só se desistir da Dell, e aí a API precisa de autenticação forte e túnel.

**Armadilha a evitar**: aprender três tecnologias novas ao mesmo tempo no mesmo projeto. Fixe uma como "nova" por fase (Phoenix na 1–3, SwiftUI na 5) e mantenha o resto conhecido.

---

## 12. Decisões fechadas (para não decidir de novo)

Estas escolhas valem até haver um motivo concreto para mudar. Revistas em 07/12/2026: o Trilha é alimentado pelo GitHub (commits, pushes, pull requests, issues, releases, milestones e Actions), por agentes de IA e por outras automações, com o mínimo de digitação.

**Banco: PostgreSQL.** Padrão do Phoenix, suporta bem dois escritores (você e a automação), é a base de referência do Oban, tem `jsonb` para guardar o que veio do GitHub e evita a decisão mais cara de desfazer.

| Tema         | Decisão                                                                                                                                              |
| ------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| Estrutura    | Um único app Phoenix, sem umbrella. Contextos: `Projects`, `Github` e `Activities` (existem); `Reports` (a criar).                                      |
| Nomes        | Código e banco em inglês. Textos da interface em pt-BR, sem Gettext por enquanto.                                                                     |
| IDs          | UUID (`binary_id`). O identificador de fora fica em `external_id`.                                                                                    |
| Listas       | `Ecto.Enum` gravado como inteiro, com `check` no banco. **Nunca renumerar** um valor já gravado; valores novos entram no fim.                         |
| Datas        | Tipo `date` para dias; instantes em `utc_datetime`, exibidos no fuso configurado. Dia "de hoje" calculado no fuso configurado, nunca em UTC.          |
| Entrada      | Tudo o que vem do GitHub entra por `Github.upsert_item/3`, seja qual for a fonte.                                                                     |
| Sincronização | Consulta periódica à API do GitHub primeiro, porque o servidor só escuta na VPN. Webhooks e Actions ficam para depois e usam a mesma entrada.        |
| Jobs         | Oban: sincronização, rotina do agente e backup.                                                                                                       |
| Interface    | LiveView + Tailwind do gerador. Sem biblioteca de componentes.                                                                                        |
| Autenticação | Você entra pelo login do Tailscale (lista em `TAILSCALE_ALLOWED_LOGINS`); o agente usa o token de API (`TRILHA_API_TOKEN`, a tornar revogável).          |
| Rede         | Phoenix só em `127.0.0.1`, exposto na tailnet pelo `tailscale serve` (HTTPS e nome do MagicDNS). Login pelo cabeçalho `Tailscale-User-Login`. Sem domínio público. |
| Deploy       | `mix release` + systemd na Dell. Sem Docker.                                                                                                          |
| Backup       | `pg_dump` diário + cópia para fora da máquina; restauração testada ao menos uma vez.                                                                  |
| Testes       | ExUnit, nos contextos (seção 14).                                                                                                                     |
| Relatório    | Markdown e CSV primeiro. PDF por último.                                                                                                              |
| MCP          | Só depois que o agente funcionar via API HTTP.                                                                                                        |

### Escopo

Premissas: todos os projetos estão no GitHub; o que chegar por fora vira issue.

| Conceito do original | No Trilha                                                                                          |
| -------------------- | -------------------------------------------------------------------------------------------------- |
| Projeto, categoria   | Tabelas próprias                                                                                   |
| Bug, demanda         | Issue do GitHub (`github_items`)                                                                   |
| Release              | Release do GitHub (`github_items`); onde está rodando, `deployments`                               |
| Módulo, marco        | Milestone do GitHub (`github_items`), quando o projeto tiver prazo                                 |
| Histórico            | Tabela `activities`                                                                          |
| Nota de diário       | Adiada até fazer falta                                                                             |
| Tarefa, requisito, recurso, melhoria, progresso mensal | Fora por enquanto                                                |

### Regras que continuam da seção 4

- **Validação:** campos obrigatórios não podem ser vazios; texto vazio vira "sem valor"; erros voltam como lista de (campo, mensagem).
- **Histórico:** a atividade é gravada na mesma transação da mudança, com a data do fato e quem a fez (`actor_type`, `actor_name`, `source`).
- **Datas automáticas:** não há. As datas de abertura, fechamento e publicação vêm do GitHub.
- **Atraso:** só para milestone com data limite: dias entre a data limite e o fechamento (ou hoje, se aberto), mínimo zero. Nunca gravado.

### Relatório por período (proposta, revisar no Marco 2)

Entrada e formatos como na seção 6. Seções: pull requests mesclados, issues abertas ou fechadas, releases publicadas, deployments e milestones com data limite ou fechamento no período.

---

## 13. Esquema do banco (para Ecto)

Convenções: ids `binary_id`; toda tabela tem `inserted_at` e `updated_at`; datas em branco são `null`. Apagar um projeto apaga em cascata tudo o que é dele.

### Tabelas que existem

**categories**
`name` (obrigatório, único), `description`, `color`, `icon_name`. Apagar uma categoria deixa os projetos sem categoria.

**projects**
`category_id` (opc.), `slug` (obrigatório, até 4 caracteres, único), `name` (obrigatório), `description`, `status` (planned, in_progress, paused, closed), `starts_at`, `scheduled_end`.

**repositories**
`project_id`, `full_name` (dono/repositório), `github_id` (opc., único), `default_branch`, `last_synced_at`. Único por (`project_id`, `full_name`).

**deployments**
`repository_id`, `commit_sha`, `environment` (dev, stage, prod), `status` (pending, success, failure), `source` (manual, github, action, agent), `deployed_at`, `url` (opc.), `external_id` (opc.). Único por (`repository_id`, `external_id`).

**github_items** (espelho do GitHub, uma linha por coisa, não por aviso)
`repository_id`, `kind` (commit, pull_request, push, workflow_run, issue, release, milestone), `external_id`, `title`, `author`, `state`, `url`, `payload` (jsonb), `occurred_at`, `processed_at` (vazio = ainda não analisado; volta a ficar vazio quando o item muda). Único por (`repository_id`, `kind`, `external_id`).

**activities** (o histórico)
`project_id`, `actor_type` (user, system, integration, agent), `actor_name`, `source` (web, desktop, mobile, mcp, github_actions, internal, github_webhook, github_api), `event`, `title`, `description` (opc.), `source_event_id` (opc., único por projeto e origem), `subject_type`, `subject_id`, `metadata` (jsonb), `occurred_at`.

- `event`: project_created, project_updated, project_status_changed, repository_connected, deployment_succeeded, deployment_failed, github_issue_opened, github_pull_request_merged, note_created.
- Já são gravadas: criação e mudança de projeto, repositório conectado e deployment concluído (com sucesso ou falha). Do GitHub: issue aberta (`state` "open") e pull request mesclado (`state` "merged"), uma vez por item, com o `occurred_at` do item; quem sincronizar precisa enviar "merged" nos pull requests mesclados. `note_created` fica reservado para quando houver notas.
- `subject_id` não tem chave estrangeira, porque aponta para tabelas diferentes. Apagar um repositório ou deployment **mantém** as atividades dele.

### Tabelas a criar

**suggestions** (Marco 3, fila de aprovação do agente)
`project_id`, `action`, `params` (jsonb), `summary`, `evidence` (jsonb), `state` (pending, approved, rejected, expired), `decided_at`. Aprovar executa a ação pelo **mesmo contexto** que a interface usa.

**Backup**: com Postgres o arquivo `.dump` substitui o JSON do original.

---

## 14. Lista de testes (escreva antes do código)

Cada item é um teste sobre a função pública do contexto, com banco real (sandbox do Ecto).

**Projects**

1. Categoria e projeto: obrigatórios, únicos, tamanho do `slug` e valores padrão.
2. Mesmo `full_name` é recusado no mesmo projeto e aceito em outro.
3. O mesmo commit pode ser publicado em `stage` e em `prod`.
4. Listagens trazem só o que é do projeto, na ordem esperada.
5. Apagar um projeto remove repositórios, deployments e itens; apagar uma categoria solta os projetos.

**Github**

6. Item novo é criado; o mesmo item atualizado continua um só.
7. Item processado que muda volta para a fila; sem mudança, continua processado.
8. Itens `issue`, `release` e `milestone` são aceitos.

**Activities**

9. Criar um projeto ou conectar um repositório gera uma atividade; deployment, só quando termina com sucesso ou falha.
10. Mudança de status do projeto guarda o valor antigo e o novo.
11. Upsert gera atividade para o que importa (issue aberta, pull request mesclado); sem mudança, não gera.
12. Falha ao gravar a atividade desfaz a gravação do registro.
13. Apagar um repositório ou deployment mantém as atividades; apagar o projeto as remove.

**Cálculos e relatório**

14. Atraso de milestone: mínimo zero; sem data limite, nunca atrasado.
15. "Hoje" respeita o fuso configurado.
16. Cada seção do relatório usa o critério de data correto.
17. CSV usa `;`, BOM e escapa aspas.

**Automação e backup**

18. Sincronizar duas vezes não duplica nada.
19. Rejeitar ou expirar uma sugestão não altera dados; aprovar usa o mesmo caminho da interface.
20. Token de API revogado é recusado; token válido não acessa telas de usuário.
21. Restaurar um `.dump` em banco vazio reproduz contagens e integridade (teste manual, uma vez).
