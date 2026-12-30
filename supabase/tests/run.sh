#!/usr/bin/env bash
# Tests the migrations on a throwaway Postgres. Needs Docker.
set -euo pipefail
cd "$(dirname "$0")/.."
name="syncme-sql-test-$$"
image="${PG_IMAGE:-postgres:16-alpine}"
docker run -d --rm --name "$name" -e POSTGRES_PASSWORD=test "$image" >/dev/null
trap 'docker stop "$name" >/dev/null' EXIT
until docker exec "$name" pg_isready -h 127.0.0.1 -U postgres >/dev/null 2>&1; do sleep 0.5; done
sql() { docker exec -i "$name" psql -h 127.0.0.1 -U postgres -v ON_ERROR_STOP=1 -q "$@"; }
sql < tests/stubs.sql
for f in migrations/*.sql; do sql < "$f"; done
for f in migrations/202612*.sql; do sql < "$f"; done  # must be safe to re-run
sql -t -A < tests/launch_core_test.sql 2>&1 | grep -v '^$'
