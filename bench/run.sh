#!/usr/bin/env bash
# Reproducible benchmark for Temporal PostgreSQL executions_visibility index bloat.
# Spins up a throwaway PostgreSQL 16 container, loads sparse synthetic visibility
# data against the UPSTREAM v12 visibility schema, then measures index sizes:
#   (1) baseline    - all indexes full (upstream)
#   (2) partial     - 35 custom/CHASM scalar indexes converted to partial
#   (3) churn+vacuum- UPDATE churn (simulates workflow-close upserts) then VACUUM
#   (4) reindex     - REINDEX to show the bloat REINDEX reclaims (issue symptom)
#
# Usage:  ./run.sh [path-to-upstream-schema.sql]
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SCHEMA="${1:-/Users/kcbalusu/Desktop/Project/repos/temporal/schema/postgresql/v12/visibility/schema.sql}"
IMAGE="postgres:16"
DB="temporal_visibility"

if [[ ! -f "$SCHEMA" ]]; then echo "schema not found: $SCHEMA" >&2; exit 1; fi

echo ">> starting $IMAGE ..."
CID=$(docker run -d --rm -e POSTGRES_PASSWORD=pw -e POSTGRES_DB="$DB" "$IMAGE" \
        -c fsync=off -c synchronous_commit=off -c full_page_writes=off -c autovacuum=off)
cleanup() { docker stop "$CID" >/dev/null 2>&1 || true; }
trap cleanup EXIT

echo ">> waiting for readiness ..."
for i in $(seq 1 60); do
  if docker exec "$CID" pg_isready -U postgres -d "$DB" >/dev/null 2>&1; then break; fi
  sleep 1
done

docker cp "$SCHEMA" "$CID:/schema.sql"
docker cp "$HERE/load-data.sql" "$CID:/load.sql"
docker cp "$HERE/partial-indexes.bench.sql" "$CID:/partial.sql"
docker cp "$HERE/measure.sql" "$CID:/measure.sql"

PSQL=(docker exec -i "$CID" psql -U postgres -d "$DB" -v ON_ERROR_STOP=1 -q)

echo ">> applying upstream v12 visibility schema ..."
"${PSQL[@]}" -f /schema.sql

echo ">> loading sparse synthetic data ..."
"${PSQL[@]}" -v rows="${ROWS:-200000}" -f /load.sql
"${PSQL[@]}" -c "VACUUM ANALYZE executions_visibility;"

echo ""
echo "============================================================"
echo " (1) BASELINE - upstream schema, all indexes FULL"
echo "============================================================"
"${PSQL[@]}" -f /measure.sql

echo ""
echo ">> converting 35 custom/CHASM scalar indexes to PARTIAL ..."
"${PSQL[@]}" -f /partial.sql
"${PSQL[@]}" -c "VACUUM ANALYZE executions_visibility;"

echo ""
echo "============================================================"
echo " (2) AFTER PARTIAL-INDEX MIGRATION"
echo "============================================================"
"${PSQL[@]}" -f /measure.sql

echo ""
echo ">> UPDATE churn: 3 rounds of close_time/status updates (simulates workflow-close upserts) ..."
"${PSQL[@]}" -c "DO \$\$ BEGIN FOR i IN 1..3 LOOP UPDATE executions_visibility SET close_time = COALESCE(close_time, start_time) + interval '1 second'; END LOOP; END \$\$;"
"${PSQL[@]}" -c "VACUUM ANALYZE executions_visibility;"

echo ""
echo "============================================================"
echo " (3) AFTER CHURN + VACUUM (index bloat that VACUUM cannot compact)"
echo "============================================================"
"${PSQL[@]}" -f /measure.sql

echo ""
echo ">> REINDEX TABLE executions_visibility ..."
"${PSQL[@]}" -c "REINDEX TABLE executions_visibility;"
"${PSQL[@]}" -c "VACUUM ANALYZE executions_visibility;"

echo ""
echo "============================================================"
echo " (4) AFTER REINDEX (bloat reclaimed - matches the issue report)"
echo "============================================================"
"${PSQL[@]}" -f /measure.sql

echo ""
echo ">> done."
