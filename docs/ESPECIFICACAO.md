# Especificação funcional (clean room) — gestor de projetos com histórico

Documento escrito a partir da observação do comportamento de um app existente. Descreve **o quê**, não **como**: não há código, nomes de arquivos nem estrutura interna copiados. Quem implementa deve trabalhar só a partir deste documento. Nomes de campos e rótulos abaixo são sugestões: renomeie à vontade.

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

1. _Núcleo_: modelo + regras da seção 4 + testes + API. Sem UI bonita.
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

Estas escolhas valem até haver um motivo concreto para mudar. Se surgir dúvida durante o desenvolvimento, a resposta já está aqui.

**Banco: PostgreSQL.** Padrão do Phoenix (todo tutorial assume), suporta bem dois escritores (você e o agente), é a base de referência do Oban, tem `jsonb` para guardar o que o agente leu do GitHub e evita a decisão mais cara de desfazer (trocar de banco depois). Custo: um serviço a mais na máquina e um `pg_dump` agendado.

| Tema         | Decisão                                                                                                                                                       |
| ------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Estrutura    | Um único app Phoenix. Contextos: `Projetos`, `Historico`, `Relatorios`, `Sincronizacao`. Sem umbrella.                                                        |
| Jobs         | Oban: rotina diária do agente, retrato mensal, backup.                                                                                                        |
| Interface    | LiveView + Tailwind do gerador. Sem biblioteca de componentes.                                                                                                |
| Gantt        | SVG gerado no servidor, sem biblioteca JS.                                                                                                                    |
| IDs          | Inteiros (bigint) + campo `id_externo` onde couber.                                                                                                           |
| Datas        | Tipo `date` para dias; carimbo de criação em `utc_datetime` e exibição no fuso configurado. Dia "de hoje" sempre calculado no fuso configurado, nunca em UTC. |
| Idioma       | pt-BR direto nos textos. Sem Gettext por enquanto.                                                                                                            |
| Autenticação | `phx.gen.auth` para você; token de API separado (revogável) para o agente.                                                                                    |
| Rede         | Escutar só na interface da VPN. Sem proxy reverso, sem domínio público.                                                                                       |
| Deploy       | `mix release` + systemd na Dell. Sem Docker.                                                                                                                  |
| Backup       | `pg_dump` diário + cópia para fora da máquina; restauração testada ao menos uma vez.                                                                          |
| Testes       | ExUnit. As regras da seção 4 viram testes dos contextos (seção 14).                                                                                           |
| Relatório    | Markdown e CSV primeiro. PDF por último.                                                                                                                      |
| MCP          | Só depois que o agente funcionar via API HTTP.                                                                                                                |

**Escopo inicial (cortes em relação ao original)**: começar com projeto, módulo, bug, release, nota e evento. Tarefa, marco, requisito, demanda, recurso e melhoria entram depois, cada uma seguindo o mesmo molde (tabela + regras de data + eventos). Interface: um painel por projeto com filtros, em vez de 12 abas.

---

## 13. Esquema do banco (para Ecto)

Convenções: toda tabela tem `inserted_at`/`updated_at`. Enumerações como `string` com validação no changeset (mais fácil de evoluir que enum nativo). Campos de data em branco são `null`. Remoções seguem a seção 3 (projeto apaga em cascata; módulo e release "soltam" os filhos).

**Campos comuns de rastreabilidade** (em módulo, bug, release, nota e evento):

- `origem`: `manual` ou `agente`.
- `id_externo`: texto opcional (hash de commit, número de PR/issue, tag).
- `evidencia`: `map`/`jsonb` opcional (links e trechos que justificaram o registro automático).
- Índice **único parcial** em (`projeto_id`, `id_externo`) onde `id_externo` não é nulo, por tabela. É isso que torna a rotina do agente idempotente: reexecutar não duplica.

### Tabelas

**projetos**
`sigla` (1–4 caracteres, única), `nome`, `descricao`, `categoria` (profissional|pessoal), `status` (planejado|em_andamento|em_producao|pausado|encerrado), `inicio`, `fim_previsto`, `data_producao`, `url_producao`.

**repositorios** (substitui o campo de texto livre do original)
`projeto_id`, `nome_completo` (ex.: dono/repositório), `url`, `ultimo_sha_analisado`, `ultima_sincronizacao_em`. Único por (`projeto_id`, `nome_completo`).

**modulos**
`projeto_id`, `nome`, `descricao`, `inicio_previsto`, `entrega_prevista`, `inicio_real`, `entrega_real`, `status` (planejado|em_andamento|entregue|pausado), `pct_concluido` (0–100, com restrição no banco), campos de rastreabilidade.

**bugs**
`projeto_id`, `modulo_id` (opc.), `release_id` (opc.), `titulo`, `descricao`, `severidade` (baixa|media|alta|critica), `abertura`, `prazo`, `correcao`, `status` (aberto|em_correcao|corrigido|descartado), `link_correcao`, campos de rastreabilidade.

**releases**
`projeto_id`, `versao`, `data`, `ambiente` (homologacao|producao), `notas`, campos de rastreabilidade. Único por (`projeto_id`, `versao`, `ambiente`).

**notas**
`projeto_id`, `modulo_id` (opc.), `data`, `texto`, campos de rastreabilidade.

**eventos**
`projeto_id` (opc.), `data`, `tipo`, `texto`, `entidade` (nome), `entidade_id`, `valor_antigo` e `valor_novo` (texto opcional — melhoria sobre o original), campos de rastreabilidade. Sem chave estrangeira real em `entidade_id` (aponta para tabelas diferentes); a limpeza ao apagar o registro é feita no contexto, na mesma transação.

**progresso_mensal**
`projeto_id`, `mes` (`AAAA-MM`), `pct`. Único por (`projeto_id`, `mes`).

**sugestoes** (fila de aprovação do agente)
`projeto_id`, `acao` (ex.: criar_nota, entregar_modulo, abrir_bug, corrigir_bug, registrar_release), `parametros` (jsonb, o que seria enviado ao contexto), `resumo` (uma frase para você ler), `evidencia` (jsonb), `estado` (pendente|aprovada|rejeitada|expirada), `decidida_em`. Aprovar executa a ação pelo **mesmo contexto** que a interface manual usa, então as regras da seção 4 valem igual.

**Backup**: com Postgres o arquivo `.dump` substitui o JSON do original. Opcional: manter também um "exportar JSON" para portabilidade.

### Ordem sugerida de criação

1. `projetos`, `repositorios`
2. `modulos`, `releases`
3. `bugs`, `notas`
4. `eventos`, `progresso_mensal`
5. `sugestoes`

---

## 14. Lista de testes das regras (escreva antes do código)

Organize por contexto. Cada item é um teste de unidade sobre a função pública que cria ou edita, com banco real (sandbox do Ecto).

**Módulos**

1. Marcar _entregue_ sem informar data → entrega real = hoje e % = 100.
2. Marcar _entregue_ informando data → mantém a data informada.
3. Marcar _em andamento_ sem início real → início real = hoje; com início já preenchido, não altera.
4. Informar entrega real sem mexer no status → status vira _entregue_ e % = 100.
5. Informar entrega real **junto com** outro status explícito (ex.: pausado) → respeita o status enviado.
6. Editar um módulo já entregue não gera segundo evento de entrega.
7. % fora de 0–100 é rejeitado.

**Bugs** 8. Criar sem abertura → abertura = hoje. 9. Marcar _corrigido_ → correção = hoje se vazia; se já houver, mantém. 10. Reabrir (corrigido → aberto) não apaga a data de correção anterior _(decisão sua: o original não define; recomendo limpar e registrar o evento "reaberto")_. 11. Severidade inválida é rejeitada.

**Releases e notas** 12. Release sem data → hoje; evento na data da release. 13. Nota sem data → hoje; evento com trecho de até 70 caracteres. 14. Release duplicada (mesmo projeto, versão e ambiente) é rejeitada.

**Histórico** 15. Criar qualquer registro gera exatamente um evento de criação (exceto nota e release, que geram o seu próprio). 16. Mudança de status gera evento com "antigo → novo" e preenche `valor_antigo`/`valor_novo`. 17. Eventos de fato (início, entrega, correção) só nascem na primeira vez que o campo recebe valor. 18. Falha na criação do evento desfaz a gravação do registro (transação). 19. Apagar um registro remove seus eventos; apagar um projeto remove tudo; apagar um módulo solta bugs/notas sem apagá-los.

**Cálculos** 20. Atraso = dias entre prevista e (real ou hoje), mínimo 0; sem prevista = 0. 21. Progresso do projeto = média arredondada dos módulos; sem módulos = 0. 22. Retrato mensal: no último dia grava/atualiza o mês corrente; nos demais garante o mês anterior; ignora projeto criado depois do mês; não duplica. 23. "Hoje" respeita o fuso configurado (teste em horário próximo da meia-noite UTC).

**Relatório** 24. Cada seção usa o critério de data correto (ex.: bug entra por abertura **ou** correção). 25. Demanda sem projeto só aparece quando nenhum projeto foi filtrado. 26. CSV usa `;`, BOM e escapa aspas; seção vazia vira "Nenhum registro no período" no Markdown.

**Rastreabilidade e agente** 27. Mesma entrada com o mesmo `id_externo` enviada duas vezes não duplica (índice único + retorno idempotente). 28. Registro vindo do agente grava `origem = agente` e a evidência. 29. Aprovar uma sugestão executa a ação pelo mesmo caminho da interface (mesmas regras e mesmos eventos). 30. Rejeitar ou expirar uma sugestão não altera nenhum dado. 31. Token de API revogado é recusado; token válido não acessa telas de usuário.

**Backup** 32. Restaurar um `.dump` recente em banco vazio reproduz contagens e integridade (teste manual, uma vez, antes de confiar no sistema).
