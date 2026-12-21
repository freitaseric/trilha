# Trilha - O histórico dos seus projetos

<p align="center">
    <!-- Trilha Logo -->
    <img alt="Trilha" src="priv/static/images/logo.svg" width="96" />
    <br/>
    <i>Tudo o que acontece em cada projeto, registrado com data, para responder "o que foi feito, o que atrasou, o que entregou" em qualquer período.</i>
    <br/>
    <br/>
    <!-- Trilha Badges -->
    <a href="https://github.com/freitaseric/trilha/actions/workflows/ci.yml" target="_blank">
        <img alt="Trilha CI" src="https://img.shields.io/github/actions/workflow/status/freitaseric/trilha/ci.yml?style=flat-square&label=CI" />
    </a>
    <a href="https://github.com/freitaseric/trilha/blob/main/LICENSE" target="_blank">
        <img alt="Trilha License" src="https://img.shields.io/github/license/freitaseric/trilha?color=162453&style=flat-square&label=Licença" />
    </a>
    <a href="https://github.com/freitaseric/trilha/pulls" target="_blank">
        <img alt="Trilha Pull Requests" src="https://img.shields.io/github/issues-pr/freitaseric/trilha?color=162453&style=flat-square&label=PRs" />
    </a>
    <a href="https://github.com/freitaseric/trilha/issues" target="_blank">
        <img alt="Trilha Issues" src="https://img.shields.io/github/issues/freitaseric/trilha?color=162453&style=flat-square&label=Issues" />
    </a>
    <a href="https://github.com/freitaseric/trilha/stargazers" target="_blank">
        <img alt="Trilha Stargazers" src="https://img.shields.io/github/stars/freitaseric/trilha?color=162453&style=flat-square&label=Stars" />
    </a>
    <br/>
    <!-- Trilha Links -->
    <a href="docs/API.md">API</a> |
    <a href="docs/ESPECIFICACAO.md">Especificação</a> |
    <a href="docs/MAPEAMENTO_PROTOTIPO.md">Protótipo × app</a> |
    <a href="https://github.com/freitaseric/trilha">GitHub</a>
    <br/>
    <br/>
    <!-- Trilha Snapshot -->
    <kbd>
        <img alt="Trilha Snapshot" src="priv/static/images/screenshot-wide.png" />
    </kbd>
</p>

## Por que o Trilha?

Quem toca vários projetos ao mesmo tempo perde o fio: o que entrou em produção na semana passada, qual issue ficou aberta, quando foi o último deploy. Essas respostas estão espalhadas entre commits, pull requests, releases e a memória de cada um.

O Trilha junta tudo em um **histórico confiável** por projeto. Você registra o principal pela interface, e o resto chega pela [API](docs/API.md): um script, um agente de IA ou outra automação sua envia issues, pull requests e deployments.

> **Estado atual:** versão inicial, já utilizável. O Trilha ainda **não** busca dados no GitHub sozinho nem gera relatórios; veja o que está [em andamento](#funcionalidades). Enquanto isso, a documentação da API traz um [script pronto](docs/API.md#importar-do-github) que importa issues e pull requests.

> Se o projeto for útil para você, **deixe uma estrela ⭐** e **faça um fork 🤞**!

## Funcionalidades

- Projetos organizados por categoria
  - Sigla, status, datas de início e de fim previsto
- Repositórios ligados a cada projeto
  - Página do projeto com o último deployment de cada ambiente
  - Commits, pull requests, issues, releases, milestones e Actions recebidos pela API
- API HTTP com token
  - Leitura e escrita de tudo, com registro de quem fez cada mudança
- Linha do tempo de atividades, atualizada na hora
  - Filtro por origem e busca, com a data do fato e quem o fez
- Registro de deployments
  - Ambiente (dev, stage, prod), status e commit de cada entrega
- Busca global e atalhos de teclado
  - Atalhos que se adaptam ao sistema (⌘ no macOS, Ctrl nos demais)
- Tema claro e escuro
  - Interface em pt-BR, feita com LiveView, Tailwind e daisyUI

Em andamento: sincronização periódica com a API do GitHub, relatório por período (Markdown e CSV), fila de sugestões do agente e backup automático. Os detalhes estão na [especificação](docs/ESPECIFICACAO.md).

## Começando

O Trilha é um app [Phoenix](https://www.phoenixframework.org/) com banco PostgreSQL. Ele foi pensado para rodar em uma máquina sua, de um usuário só, acessível pela VPN.

### Requisitos

- Elixir 1.17 ou mais novo (o CI usa Elixir 1.20 e OTP 29)
- Docker com Docker Compose, para subir o PostgreSQL
- macOS ou Linux

### Rodando localmente

Copie o arquivo de ambiente e preencha as credenciais do banco. Em desenvolvimento, o app usa `postgres` como usuário e senha:

```sh
cp .env.example .env
```

Suba o banco:

```sh
docker compose up -d --wait db
```

Instale as dependências, crie o banco com os dados de exemplo e compile os assets:

```sh
mix setup
```

Inicie o servidor:

```sh
mix phx.server
```

ou, dentro do IEx:

```sh
iex -S mix phx.server
```

Depois abra [`localhost:4000`](http://localhost:4000) no navegador.

As horas aparecem no fuso `America/Boa_Vista`. Para usar outro, defina `TRILHA_TIMEZONE`:

```sh
TRILHA_TIMEZONE=America/Sao_Paulo mix phx.server
```

### Testes

```sh
mix test
```

Antes de abrir um pull request, rode o mesmo conjunto de verificações do CI (compilação sem avisos, formatação e testes):

```sh
mix precommit
```

### Recriando o banco

Apaga o banco, cria de novo e roda as seeds:

```sh
mix ecto.reset
```

### Hospedando com um comando

Precisa só de Docker e de uma conta no [Tailscale](https://tailscale.com) com MagicDNS e HTTPS ligados (em *DNS* no painel). Gere uma chave em [Settings → Keys](https://login.tailscale.com/admin/settings/keys) e rode:

```sh
git clone https://github.com/freitaseric/trilha.git && cd trilha && ./install.sh
```

O script pede a chave e o seu login do Tailscale, gera as senhas e detecta o fuso no `.env`, sobe banco, app e Tailscale com Docker Compose e mostra o link `https://trilha.<sua-tailnet>.ts.net`. O mesmo link funciona nesta máquina e em qualquer aparelho seu na tailnet. Para atualizar, rode `git pull && ./install.sh` de novo.

Para pular as perguntas, passe as variáveis: `TS_AUTHKEY=tskey-... TAILSCALE_ALLOWED_LOGINS=voce@gmail.com ./install.sh`.

### Backup

Ainda não há backup automático. Para salvar uma cópia do banco instalado com Docker:

```sh
docker compose exec -T db sh -c 'pg_dump -U "$POSTGRES_USER" -Fc "$POSTGRES_DB"' > trilha.dump
```

O arquivo contém todos os seus dados: guarde-o fora desta máquina e não o envie para o repositório.

### Acesso pela VPN sem Docker

Em produção o Phoenix escuta só em `127.0.0.1`, e o acesso de fora chega pelo Tailscale:

```sh
sudo tailscale serve --bg 4000
```

O app fica em `https://<nome-da-máquina>.<sua-tailnet>.ts.net`. Variáveis de ambiente do release:

- `PHX_HOST`: o nome completo acima
- `TAILSCALE_ALLOWED_LOGINS`: logins do Tailscale que podem entrar, separados por vírgula. Vazio, ninguém entra
- `TRILHA_API_TOKEN`: token da API para quem chama `127.0.0.1` direto, como o agente (`Authorization: Bearer <token>`)
- `TRILHA_TIMEZONE`: fuso em que as horas aparecem, como `America/Sao_Paulo`. Vazio, usa `America/Boa_Vista`

## Contribuindo

Ideias, bugs e pull requests são bem-vindos. Antes de começar algo grande, abra uma [issue](https://github.com/freitaseric/trilha/issues) para conversarmos sobre a proposta.

1. Faça um fork e crie um branch a partir de `main`
2. Faça a mudança, com testes
3. Rode `mix precommit` e corrija o que aparecer
4. Abra o pull request descrevendo o que mudou e por quê

Ao participar, você concorda em seguir o [Código de Conduta](CODE_OF_CONDUCT.md). Para relatar uma vulnerabilidade, siga a [Política de Segurança](SECURITY.md) e não abra uma issue pública.

## Licença

Distribuído sob a [Apache License 2.0](LICENSE).

Copyright 2026 freitaseric
