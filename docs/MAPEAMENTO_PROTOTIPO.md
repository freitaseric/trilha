# Protótipo × app atual

Comparação entre o protótipo visual de referência (React, em `~/.gemini/antigravity/scratch/trilha-v3`) e o app Phoenix, em 12/12/2026. O protótipo é **referência de aparência e comportamento**: nada do código React é reaproveitado.

As versões anteriores (`trilha` e `trilha-decorada`) não valem mais como referência.

## Já existe e serve

- Modelo de dados: categorias, projetos, repositórios, deployments, itens do GitHub e atividades têm os mesmos campos.
- Exclusões em cascata, e histórico mantido ao excluir repositório, deployment ou item.
- Quando o histórico é gravado, e os títulos das entradas.
- Deployment não muda de repositório.

## Antes das telas (vale para todas)

| Falta | Detalhe |
| --- | --- |
| Mensagens de erro em pt-BR | Hoje saem em inglês (`can't be blank`). |
| Rótulos em pt-BR | Status, ambiente, situação, origem, tipo de item, estado, ícone, "quem" e "por onde". No banco ficam em inglês; a tradução é só na tela. |
| Fuso horário | O banco guarda UTC e não há base de fusos instalada. Mostrar, digitar e agrupar por dia em hora local pede uma dependência (`tz` ou `tzdata`). |
| Autor das ações pela web | A tela precisa montar o contexto: `actor_type: :user`, `source: :web` e um nome. Sem login, o nome tem de vir da configuração. |
| Tema | Os tokens estão em `src/styles/tokens.css`: cores claras e escuras no mesmo lugar (`light-dark()`), raios pequenos. **Decidido em 14/12/2026:** manter o daisyUI, para aproveitar os componentes, e adaptar esses tokens aos temas `light` e `dark` dele em `assets/css/app.css`. |
| Fontes | Space Grotesk e IBM Plex Mono. O protótipo carrega do Google Fonts; no app, os arquivos ficam em `assets`. |
| Layout | Barra lateral fixa no computador; barra no topo e navegação embaixo no celular. |
| Ícones | O protótipo usa Lucide; o app já traz Heroicons pelo `<.icon>`. |
| Funções de formulário | Nenhum contexto tem `change_*` para montar os formulários. |

## Validações que o protótipo faz e o app não

| Campo | Regra |
| --- | --- |
| Sigla | Converter para maiúsculas. Hoje `loja` e `LOJA` podem coexistir. |
| Nome de categoria e de repositório | Único sem diferenciar maiúsculas. |
| Fim previsto | Não pode ser antes do início. |
| Nome do repositório | Formato `dono/repositório`. |
| Cor da categoria | Formato `#RRGGBB`. |
| URL do deployment | Começar com `http://` ou `https://`. |

Como são regras de contexto, valem também para a API.

## Histórico

- **Mudança de status:** a descrição é gravada como `planned → in_progress`. O protótipo mostra `Planejado → Em andamento`.
- **"Sobre:" de deployment:** o rótulo é `dono/repo · Ambiente (commit)`, e a atividade não guarda o repositório. Falta incluí-lo em `metadata`.
- **"(excluído)":** a tela precisa saber se o alvo da atividade ainda existe.
- **Cor do marcador:** segue o acontecimento (falha em vermelho, sucesso em verde, demais neutros).

## Por tela

| Tela | O que o app já dá | O que falta |
| --- | --- | --- |
| **Atividade** | `list_all_activities` | Projeto de cada entrada (para a sigla); filtro por categoria e projeto; rótulo "Sobre"; agrupamento por dia. |
| **Projetos** | `list_projects` com categoria, `list_all_repositories`, `list_all_deployments` | Último deployment por repositório e ambiente; contagens para o aviso de exclusão. |
| **Categorias** | criar, editar, excluir, listar | Contagem de projetos por categoria. |
| **Detalhe do projeto** | `list_repositories`, `list_deployments`, `list_activities` | Itens do GitHub por projeto, ordenados por `occurred_at` (hoje só por repositório, por data de inserção); contagens das abas (`list_activities` para em 100). |
| **Não encontrado** | `get_project!` | Buscar o projeto pela sigla e mostrar a tela quando não houver. |

## Além da especificação

O v3 acrescentou coisas que não foram pedidas. Decidido em 12/12/2026:

**Entram no MVP**

- **Endereço do projeto pela sigla** (`/projetos/LOJA`): uma busca por sigla. A sigla pode ser editada, e o endereço muda junto. Depende da validação que converte a sigla para maiúsculas.
- **Links para aba e item** (`?aba=github&item=...`): `handle_params`.
- **Marcar deployment pendente como sucesso ou falha**, com confirmação: usa a atualização que já existe.
- **Tema claro e escuro seguindo o sistema**, sem botão de troca por enquanto.

**Ficam para depois das telas prontas**

- Botão de tema, com a preferência salva.
- Busca por texto e os filtros que vão além da especificação (quem, repositório, ambiente, situação, tipo, estado).
- Atalhos de teclado.
- Botões de copiar.

**Fica de fora**

- Animação entre telas.

## Defeitos do protótipo que não vale copiar

- Na aba de itens do GitHub, em janela estreita (800px), o nome do repositório quebra no meio das palavras.

## Ordem sugerida

1. Itens de "antes das telas": tema, layout e navegação, rótulos, fuso.
2. **Atividade**: só leitura, a mais simples.
3. **Categorias**: primeiro formulário, o menor.
4. **Projetos**: lista, filtro e formulário.
5. **Detalhe do projeto**: a maior, uma aba por vez.

## Decisões em aberto

- **Remover item do GitHub:** se ele voltar numa sincronização, ganha id novo e pode gerar uma segunda entrada no histórico. Manter o botão?
- **Fuso:** qual usar e qual dependência.
- **Nome do usuário** nas ações pela web.
- **Excluir deployment:** o protótipo oferece na aba de histórico de deployments; o app já permite. Confirmar que fica.
