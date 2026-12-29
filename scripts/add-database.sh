#!/usr/bin/env bash
# Adds a game's database to the shared PostgreSQL: a user and a database with the same name, closed to the
# other users, and the user's password as the Secret "database" in the game's namespace.
# Usage: ./scripts/add-database.sh <name> <namespace>     e.g. ./scripts/add-database.sh chronology chronology
# Needs the tunnel (./scripts/tunnel.sh).
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <name> <namespace>" >&2
  exit 1
fi
name="$1"
namespace="$2"
kubectl_portfolio=(kubectl --context portfolio)

# The name goes into SQL as is: only lowercase letters, digits and _.
if [[ ! "$name" =~ ^[a-z][a-z0-9_]*$ ]]; then
  echo "The name may only contain lowercase letters, digits and _." >&2
  exit 1
fi
if "${kubectl_portfolio[@]}" -n "$namespace" get secret database >/dev/null 2>&1; then
  echo "The Secret database already exists in $namespace: nothing done." >&2
  exit 1
fi

# Hexadecimal: no quote or special character to escape in SQL.
password="$(openssl rand -hex 24)"

# SQL and password go through stdin, so they never appear in a command line or in the shell history.
"${kubectl_portfolio[@]}" -n databases exec -i postgres-0 -- psql -v ON_ERROR_STOP=1 -U postgres <<SQL
CREATE ROLE $name LOGIN PASSWORD '$password';
CREATE DATABASE $name OWNER $name;
REVOKE CONNECT ON DATABASE $name FROM PUBLIC;
REVOKE CONNECT ON DATABASE postgres FROM PUBLIC;
SQL

printf '%s' "$password" | "${kubectl_portfolio[@]}" -n "$namespace" create secret generic database --from-file=password=/dev/stdin
echo "Database $name ready. The game connects to jdbc:postgresql://postgres.databases:5432/$name as $name."
