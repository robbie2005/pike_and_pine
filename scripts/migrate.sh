#!/usr/bin/env bash
# Apply SQL migrations to the database pointed at by DATABASE_URL.
# Usage (from repo root):
#   ./scripts/migrate.sh
# Or with an explicit URL:
#   DATABASE_URL=postgresql://postgres:postgres@localhost:5432/pike_and_pine ./scripts/migrate.sh
#
# If psql is missing but Docker Compose DB is running, falls back to:
#   docker compose exec -T db psql ...

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MIGRATIONS_DIR="$ROOT/supabase/migrations"

RAW_URL="${DATABASE_URL:-postgresql://postgres:postgres@localhost:5432/pike_and_pine}"
PSQL_URL="${RAW_URL/postgresql+psycopg:\/\//postgresql:\/\/}"

run_psql_file() {
  local file="$1"
  if command -v psql >/dev/null 2>&1; then
    psql "$PSQL_URL" -v ON_ERROR_STOP=1 -f "$file"
  elif command -v docker >/dev/null 2>&1 && docker compose -f "$ROOT/docker-compose.yml" ps --status running 2>/dev/null | grep -q pike_and_pine_db; then
    docker compose -f "$ROOT/docker-compose.yml" exec -T db \
      psql -U postgres -d pike_and_pine -v ON_ERROR_STOP=1 < "$file"
  else
    echo "Neither psql nor a running docker compose DB was found."
    echo "Start Postgres:  docker compose up -d"
    echo "Then re-run:     ./scripts/migrate.sh"
    exit 1
  fi
}

echo "Applying migrations from $MIGRATIONS_DIR"

shopt -s nullglob
files=("$MIGRATIONS_DIR"/*.sql)
if [ ${#files[@]} -eq 0 ]; then
  echo "No .sql files found in $MIGRATIONS_DIR"
  exit 1
fi

for file in "${files[@]}"; do
  echo "→ $(basename "$file")"
  run_psql_file "$file"
done

echo "Done."
