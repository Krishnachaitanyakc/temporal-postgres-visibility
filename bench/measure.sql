-- Measurement queries for the index-bloat benchmark.

\echo '--- table + total index size ---'
SELECT
  pg_size_pretty(pg_relation_size('executions_visibility'))  AS table_size,
  pg_size_pretty(pg_indexes_size('executions_visibility'))   AS total_indexes_size,
  pg_size_pretty(pg_total_relation_size('executions_visibility')) AS total_size;

\echo '--- aggregate size of the 35 converted (custom + CHASM scalar) indexes ---'
SELECT
  count(*)                                              AS n_indexes,
  pg_size_pretty(sum(pg_relation_size(indexrelid)))    AS target35_total,
  sum(pg_relation_size(indexrelid))                    AS target35_bytes
FROM pg_stat_user_indexes
WHERE relname = 'executions_visibility'
  AND indexrelname = ANY (ARRAY[
    'by_bool_01','by_bool_02','by_bool_03',
    'by_datetime_01','by_datetime_02','by_datetime_03',
    'by_double_01','by_double_02','by_double_03',
    'by_int_01','by_int_02','by_int_03',
    'by_keyword_01','by_keyword_02','by_keyword_03','by_keyword_04','by_keyword_05',
    'by_keyword_06','by_keyword_07','by_keyword_08','by_keyword_09','by_keyword_10',
    'by_temporal_bool_01','by_temporal_bool_02',
    'by_temporal_datetime_01','by_temporal_datetime_02',
    'by_temporal_double_01','by_temporal_double_02',
    'by_temporal_int_01','by_temporal_int_02',
    'by_temporal_keyword_01','by_temporal_keyword_02','by_temporal_keyword_03','by_temporal_keyword_04',
    'by_temporal_low_cardinality_keyword_01'
  ]);

\echo '--- representative individual indexes ---'
SELECT
  indexrelname                                         AS index_name,
  pg_size_pretty(pg_relation_size(indexrelid))         AS size,
  pg_relation_size(indexrelid)                         AS bytes
FROM pg_stat_user_indexes
WHERE relname = 'executions_visibility'
  AND indexrelname IN (
    'by_keyword_01',                    -- converted, attribute IN USE (~2% rows)
    'by_int_01',                        -- converted, attribute IN USE (~1% rows)
    'by_int_02',                        -- converted, attribute NEVER USED (all NULL)
    'by_temporal_keyword_01',           -- converted, attribute NEVER USED (all NULL)
    'default_idx',                      -- kept FULL (null-sensitive)
    'by_status',                        -- kept FULL (NOT NULL column)
    'by_temporal_namespace_division'    -- kept FULL (default-query IS NULL hazard)
  )
ORDER BY index_name;
