#!/usr/bin/env bash
# End-to-end verification of the ONLINE (CONCURRENTLY) migrations:
#   1. load upstream schema + a small dataset
#   2. apply migrations/partial-indexes.up.sql   -> assert all 35 became partial & valid
#   3. apply migrations/partial-indexes.down.sql -> assert all 35 reverted to full & valid
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SCHEMA="${1:-/Users/kcbalusu/Desktop/Project/repos/temporal/schema/postgresql/v12/visibility/schema.sql}"
IMAGE="postgres:16"
DB="temporal_visibility"
ROWS="${ROWS:-20000}"

TARGET_ARR="ARRAY[
 'by_bool_01','by_bool_02','by_bool_03','by_datetime_01','by_datetime_02','by_datetime_03',
 'by_double_01','by_double_02','by_double_03','by_int_01','by_int_02','by_int_03',
 'by_keyword_01','by_keyword_02','by_keyword_03','by_keyword_04','by_keyword_05','by_keyword_06',
 'by_keyword_07','by_keyword_08','by_keyword_09','by_keyword_10',
 'by_temporal_bool_01','by_temporal_bool_02','by_temporal_datetime_01','by_temporal_datetime_02',
 'by_temporal_double_01','by_temporal_double_02','by_temporal_int_01','by_temporal_int_02',
 'by_temporal_keyword_01','by_temporal_keyword_02','by_temporal_keyword_03','by_temporal_keyword_04',
 'by_temporal_low_cardinality_keyword_01']"

echo ">> starting $IMAGE ..."
CID=$(docker run -d --rm -e POSTGRES_PASSWORD=pw -e POSTGRES_DB="$DB" "$IMAGE" \
        -c fsync=off -c synchronous_commit=off -c full_page_writes=off -c autovacuum=off)
trap 'docker stop "$CID" >/dev/null 2>&1 || true' EXIT
for i in $(seq 1 60); do docker exec "$CID" pg_isready -U postgres -d "$DB" >/dev/null 2>&1 && break; sleep 1; done

docker cp "$SCHEMA" "$CID:/schema.sql"
docker cp "$HERE/load-data.sql" "$CID:/load.sql"
docker cp "$HERE/../migrations/partial-indexes.up.sql" "$CID:/up.sql"
docker cp "$HERE/../migrations/partial-indexes.down.sql" "$CID:/down.sql"
PSQL=(docker exec -i "$CID" psql -U postgres -d "$DB" -v ON_ERROR_STOP=1 -q)

echo ">> load schema + $ROWS rows ..."
"${PSQL[@]}" -f /schema.sql
"${PSQL[@]}" -v rows="$ROWS" -f /load.sql
"${PSQL[@]}" -c "VACUUM ANALYZE executions_visibility;"

count_state() {  # args: label expected_partial expected_invalid
  "${PSQL[@]}" -t -A -F',' -c "
    SELECT
      (SELECT count(*) FROM pg_index i JOIN pg_class c ON c.oid=i.indexrelid
         WHERE c.relname = ANY($TARGET_ARR)) AS total,
      (SELECT count(*) FROM pg_index i JOIN pg_class c ON c.oid=i.indexrelid
         WHERE c.relname = ANY($TARGET_ARR) AND i.indpred IS NOT NULL) AS partial,
      (SELECT count(*) FROM pg_index i JOIN pg_class c ON c.oid=i.indexrelid
         WHERE c.relname = ANY($TARGET_ARR) AND NOT (i.indisvalid AND i.indisready)) AS invalid;"
}

echo ">> applying UP migration (online) ..."
"${PSQL[@]}" -f /up.sql
UP=$(count_state); echo "   after up  (total,partial,invalid) = $UP"
[[ "$UP" == "35,35,0" ]] || { echo "FAIL: expected 35,35,0 after up"; exit 1; }

echo ">> applying DOWN migration (online) ..."
"${PSQL[@]}" -f /down.sql
DOWN=$(count_state); echo "   after down (total,partial,invalid) = $DOWN"
[[ "$DOWN" == "35,0,0" ]] || { echo "FAIL: expected 35,0,0 after down"; exit 1; }

echo ""
echo "PASS: 35 indexes -> partial (valid) on up, -> full (valid) on down."
