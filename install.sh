#!/bin/sh
# Sobe o Trilha completo (banco, app e Tailscale) e mostra o link.
# Pode rodar de novo: mantém o .env e só preenche o que falta.
set -eu
cd -P -- "$(dirname -- "$0")"

command -v docker >/dev/null || { echo "Instale o Docker antes: https://docs.docker.com/get-docker/"; exit 1; }
command -v openssl >/dev/null || { echo "Instale o openssl antes."; exit 1; }

touch .env

# Lê KEY do .env (vazio se não existir).
get() { sed -n "s/^$1=//p" .env | tail -n 1; }

# Grava KEY=valor no .env se ainda estiver vazio. Valor vem do ambiente, do
# comando passado ou de uma pergunta.
ensure() {
  key=$1
  [ -n "$(get "$key")" ] && return
  value=$(printenv "$key" || true)
  if [ -z "$value" ] && [ -n "${2:-}" ]; then value=$(eval "$2"); fi
  if [ -z "$value" ]; then
    printf '%s: ' "$3" >/dev/tty
    read -r value </dev/tty
  fi
  [ -n "$value" ] || { echo "$key é obrigatório."; exit 1; }
  sed -i.bak "/^$key=/d" .env && rm -f .env.bak
  echo "$key=$value" >>.env
}

ensure POSTGRES_USER "echo trilha"
ensure POSTGRES_PASSWORD "openssl rand -hex 16"
ensure SECRET_KEY_BASE "openssl rand -base64 48 | tr -d '\n'"
ensure TRILHA_API_TOKEN "openssl rand -hex 24"
ensure TRILHA_TIMEZONE "readlink /etc/localtime | sed -n 's|.*/zoneinfo/||p'" "Seu fuso horário (ex.: America/Sao_Paulo)"
ensure TAILSCALE_ALLOWED_LOGINS "" "Seu login do Tailscale (ex.: voce@gmail.com; vários separados por vírgula)"

# A chave só é usada no primeiro login; depois o estado fica no volume tsstate.
if ! docker volume inspect trilha_tsstate >/dev/null 2>&1; then
  ensure TS_AUTHKEY "" "Chave de autenticação do Tailscale (https://login.tailscale.com/admin/settings/keys)"
fi

docker compose --profile server up -d --build --wait

printf 'Esperando o Tailscale conectar'
host=""
for _ in $(seq 60); do
  host=$(docker compose exec -T tailscale tailscale status --json 2>/dev/null |
    sed -n 's/.*"DNSName": *"\([^"]*\)\.".*/\1/p' | head -n 1)
  [ -n "$host" ] && break
  printf '.'
  sleep 2
done
echo

if [ -z "$host" ]; then
  echo "O Tailscale não conectou. Veja: docker compose logs tailscale"
  exit 1
fi

cat <<EOF

Trilha no ar.

  Navegador (desta máquina ou de qualquer aparelho na sua tailnet):
    https://$host

  API local para o agente:
    http://127.0.0.1:4000/api  com  Authorization: Bearer $(get TRILHA_API_TOKEN)

O primeiro acesso pode demorar alguns segundos enquanto o certificado HTTPS é emitido.
EOF
