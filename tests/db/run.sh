#!/usr/bin/env bash
# Applies the migrations to a throwaway Postgres and checks who can read what and how
# checks are counted. Needs Postgres 15+. Touches no real project.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
pgbin="${PG_BIN:-$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)}"
[ -n "$pgbin" ] || pgbin="$(dirname "$(command -v initdb)")"
port="${TEST_PG_PORT:-54331}"
data="$(mktemp -d /tmp/grader-pg.XXXXXX)"

# Postgres refuses to run as root, so drop to the postgres user when we are root.
as_pg() { if [ "$(id -u)" = 0 ]; then runuser -u postgres -- "$@"; else "$@"; fi; }
[ "$(id -u)" = 0 ] && chown postgres "$data"
cleanup() {
  (cd / && as_pg "$pgbin/pg_ctl" -D "$data/db" -m immediate stop >/dev/null 2>&1) || true
  rm -rf "$data"
}
trap cleanup EXIT

cd /
as_pg "$pgbin/initdb" -D "$data/db" -U postgres -A trust >/dev/null
as_pg "$pgbin/pg_ctl" -D "$data/db" -w -l "$data/db/server.log" \
  -o "-p $port -c listen_addresses=127.0.0.1 -c unix_socket_directories=$data -c fsync=off -c timezone=UTC" start >/dev/null

sql() { psql "postgres://postgres@127.0.0.1:$port/$1" -v ON_ERROR_STOP=1 -q "${@:2}"; }

# Once on an empty project, and once on one the older website was already using.
for project in empty existing; do
  sql postgres -c "create database $project"
  sql "$project" -f "$root/tests/db/supabase-shim.sql"
  [ "$project" = existing ] && sql "$project" -f "$root/tests/db/existing-project.sql"
  for migration in "$root"/supabase/migrations/*.sql; do sql "$project" -o /dev/null --single-transaction -f "$migration"; done
  sql "$project" -f "$root/tests/db/checks.sql"
  echo "ok: $project project"
done

# Twelve requests at once for the last ten checks: exactly ten may win.
seq 12 | xargs -P 12 -I{} psql "postgres://postgres@127.0.0.1:$port/empty" -tAc \
  "select public.grader_take_check('racer', 10, 1000)->>'outcome'" | sort | uniq -c | tr -s ' ' > "$data/race"
[ "$(tr '\n' ',' < "$data/race")" = " 2 limit, 10 ok," ] || { echo "race: unexpected $(cat "$data/race")"; exit 1; }
echo "ok: simultaneous requests can't share the last check"
