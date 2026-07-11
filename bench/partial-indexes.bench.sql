-- Benchmark variant of the partial-index migration (NON-concurrent, runs in a txn).
-- Converts the 35 pre-allocated custom + CHASM SCALAR search-attribute btree
-- indexes to partial indexes (WHERE <col> IS NOT NULL), preserving the exact
-- key order of the upstream schema. The online (CONCURRENTLY) production variant
-- lives in ../migrations/partial-indexes.up.sql.
--
-- NOT touched here (intentionally kept FULL):
--   default_idx, by_status (NOT NULL col), by_parent_workflow_id, by_parent_run_id,
--   by_temporal_namespace_division (default List/Count queries add
--   "TemporalNamespaceDivision IS NULL", which a partial index cannot serve),
--   the 10 other pre-defined scalar indexes, and all GIN text/keyword-list indexes.

BEGIN;

-- ---- pre-allocated custom scalar search attributes (22) ----
DROP INDEX by_bool_01;      CREATE INDEX by_bool_01     ON executions_visibility (namespace_id, Bool01,     (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Bool01     IS NOT NULL;
DROP INDEX by_bool_02;      CREATE INDEX by_bool_02     ON executions_visibility (namespace_id, Bool02,     (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Bool02     IS NOT NULL;
DROP INDEX by_bool_03;      CREATE INDEX by_bool_03     ON executions_visibility (namespace_id, Bool03,     (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Bool03     IS NOT NULL;
DROP INDEX by_datetime_01;  CREATE INDEX by_datetime_01 ON executions_visibility (namespace_id, Datetime01, (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Datetime01 IS NOT NULL;
DROP INDEX by_datetime_02;  CREATE INDEX by_datetime_02 ON executions_visibility (namespace_id, Datetime02, (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Datetime02 IS NOT NULL;
DROP INDEX by_datetime_03;  CREATE INDEX by_datetime_03 ON executions_visibility (namespace_id, Datetime03, (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Datetime03 IS NOT NULL;
DROP INDEX by_double_01;    CREATE INDEX by_double_01   ON executions_visibility (namespace_id, Double01,   (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Double01   IS NOT NULL;
DROP INDEX by_double_02;    CREATE INDEX by_double_02   ON executions_visibility (namespace_id, Double02,   (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Double02   IS NOT NULL;
DROP INDEX by_double_03;    CREATE INDEX by_double_03   ON executions_visibility (namespace_id, Double03,   (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Double03   IS NOT NULL;
DROP INDEX by_int_01;       CREATE INDEX by_int_01      ON executions_visibility (namespace_id, Int01,      (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Int01      IS NOT NULL;
DROP INDEX by_int_02;       CREATE INDEX by_int_02      ON executions_visibility (namespace_id, Int02,      (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Int02      IS NOT NULL;
DROP INDEX by_int_03;       CREATE INDEX by_int_03      ON executions_visibility (namespace_id, Int03,      (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Int03      IS NOT NULL;
DROP INDEX by_keyword_01;   CREATE INDEX by_keyword_01  ON executions_visibility (namespace_id, Keyword01,  (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Keyword01  IS NOT NULL;
DROP INDEX by_keyword_02;   CREATE INDEX by_keyword_02  ON executions_visibility (namespace_id, Keyword02,  (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Keyword02  IS NOT NULL;
DROP INDEX by_keyword_03;   CREATE INDEX by_keyword_03  ON executions_visibility (namespace_id, Keyword03,  (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Keyword03  IS NOT NULL;
DROP INDEX by_keyword_04;   CREATE INDEX by_keyword_04  ON executions_visibility (namespace_id, Keyword04,  (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Keyword04  IS NOT NULL;
DROP INDEX by_keyword_05;   CREATE INDEX by_keyword_05  ON executions_visibility (namespace_id, Keyword05,  (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Keyword05  IS NOT NULL;
DROP INDEX by_keyword_06;   CREATE INDEX by_keyword_06  ON executions_visibility (namespace_id, Keyword06,  (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Keyword06  IS NOT NULL;
DROP INDEX by_keyword_07;   CREATE INDEX by_keyword_07  ON executions_visibility (namespace_id, Keyword07,  (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Keyword07  IS NOT NULL;
DROP INDEX by_keyword_08;   CREATE INDEX by_keyword_08  ON executions_visibility (namespace_id, Keyword08,  (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Keyword08  IS NOT NULL;
DROP INDEX by_keyword_09;   CREATE INDEX by_keyword_09  ON executions_visibility (namespace_id, Keyword09,  (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Keyword09  IS NOT NULL;
DROP INDEX by_keyword_10;   CREATE INDEX by_keyword_10  ON executions_visibility (namespace_id, Keyword10,  (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE Keyword10  IS NOT NULL;

-- ---- pre-allocated CHASM scalar search attributes (13) ----
DROP INDEX by_temporal_bool_01;      CREATE INDEX by_temporal_bool_01      ON executions_visibility (namespace_id, TemporalBool01,     (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE TemporalBool01     IS NOT NULL;
DROP INDEX by_temporal_bool_02;      CREATE INDEX by_temporal_bool_02      ON executions_visibility (namespace_id, TemporalBool02,     (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE TemporalBool02     IS NOT NULL;
DROP INDEX by_temporal_datetime_01;  CREATE INDEX by_temporal_datetime_01  ON executions_visibility (namespace_id, TemporalDatetime01, (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE TemporalDatetime01 IS NOT NULL;
DROP INDEX by_temporal_datetime_02;  CREATE INDEX by_temporal_datetime_02  ON executions_visibility (namespace_id, TemporalDatetime02, (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE TemporalDatetime02 IS NOT NULL;
DROP INDEX by_temporal_double_01;    CREATE INDEX by_temporal_double_01    ON executions_visibility (namespace_id, TemporalDouble01,   (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE TemporalDouble01   IS NOT NULL;
DROP INDEX by_temporal_double_02;    CREATE INDEX by_temporal_double_02    ON executions_visibility (namespace_id, TemporalDouble02,   (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE TemporalDouble02   IS NOT NULL;
DROP INDEX by_temporal_int_01;       CREATE INDEX by_temporal_int_01       ON executions_visibility (namespace_id, TemporalInt01,      (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE TemporalInt01      IS NOT NULL;
DROP INDEX by_temporal_int_02;       CREATE INDEX by_temporal_int_02       ON executions_visibility (namespace_id, TemporalInt02,      (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE TemporalInt02      IS NOT NULL;
DROP INDEX by_temporal_keyword_01;   CREATE INDEX by_temporal_keyword_01   ON executions_visibility (namespace_id, TemporalKeyword01,  (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE TemporalKeyword01  IS NOT NULL;
DROP INDEX by_temporal_keyword_02;   CREATE INDEX by_temporal_keyword_02   ON executions_visibility (namespace_id, TemporalKeyword02,  (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE TemporalKeyword02  IS NOT NULL;
DROP INDEX by_temporal_keyword_03;   CREATE INDEX by_temporal_keyword_03   ON executions_visibility (namespace_id, TemporalKeyword03,  (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE TemporalKeyword03  IS NOT NULL;
DROP INDEX by_temporal_keyword_04;   CREATE INDEX by_temporal_keyword_04   ON executions_visibility (namespace_id, TemporalKeyword04,  (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE TemporalKeyword04  IS NOT NULL;
DROP INDEX by_temporal_low_cardinality_keyword_01; CREATE INDEX by_temporal_low_cardinality_keyword_01 ON executions_visibility (namespace_id, TemporalLowCardinalityKeyword01, (COALESCE(close_time, '9999-12-31 23:59:59')) DESC, start_time DESC, run_id) WHERE TemporalLowCardinalityKeyword01 IS NOT NULL;

COMMIT;
