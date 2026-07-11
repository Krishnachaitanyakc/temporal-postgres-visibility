#!/usr/bin/env bash
# Verifies that the exact SQL snippets used in the docs guidance run cleanly
# against the upstream v12 visibility schema on PostgreSQL 16.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
SCHEMA="${1:-/Users/kcbalusu/Desktop/Project/repos/temporal/schema/postgresql/v12/visibility/schema.sql}"
IMAGE="postgres:16"; DB="temporal_visibility"; ROWS="${ROWS:-10000}"

CID=$(docker run -d --rm -e POSTGRES_PASSWORD=pw -e POSTGRES_DB="$DB" "$IMAGE" -c autovacuum=off)
trap 'docker stop "$CID" >/dev/null 2>&1 || true' EXIT
for i in $(seq 1 60); do docker exec "$CID" pg_isready -U postgres -d "$DB" >/dev/null 2>&1 && break; sleep 1; done
docker cp "$SCHEMA" "$CID:/schema.sql"; docker cp "$HERE/load-data.sql" "$CID:/load.sql"
P=(docker exec -i "$CID" psql -U postgres -d "$DB" -v ON_ERROR_STOP=1 -q)
"${P[@]}" -f /schema.sql
"${P[@]}" -v rows="$ROWS" -f /load.sql >/dev/null
"${P[@]}" -c "VACUUM ANALYZE executions_visibility;"

echo ">> snippet 1: REINDEX TABLE CONCURRENTLY"
"${P[@]}" -c "REINDEX TABLE CONCURRENTLY executions_visibility;"
echo ">> snippet 2: REINDEX INDEX CONCURRENTLY <index_name>"
"${P[@]}" -c "REINDEX INDEX CONCURRENTLY default_idx;"
echo ">> snippet 3: ALTER TABLE ... autovacuum settings"
"${P[@]}" -c "ALTER TABLE executions_visibility SET (autovacuum_vacuum_scale_factor = 0.05, autovacuum_analyze_scale_factor = 0.05);"
"${P[@]}" -c "SELECT reloptions FROM pg_class WHERE relname='executions_visibility';"
echo ">> snippet 4: size functions"
"${P[@]}" -c "SELECT pg_size_pretty(pg_relation_size('executions_visibility')) AS table, pg_size_pretty(pg_indexes_size('executions_visibility')) AS indexes;"
echo ">> snippet 5: pgstattuple extension"
"${P[@]}" -c "CREATE EXTENSION IF NOT EXISTS pgstattuple; SELECT avg_leaf_density FROM pgstatindex('default_idx');"
echo ">> check for invalid indexes after concurrent reindex"
N=$("${P[@]}" -t -A -c "SELECT count(*) FROM pg_index WHERE NOT indisvalid;")
[[ "$N" == "0" ]] || { echo "FAIL: $N invalid indexes"; exit 1; }
echo ""; echo "PASS: all docs SQL snippets execute cleanly; 0 invalid indexes."
