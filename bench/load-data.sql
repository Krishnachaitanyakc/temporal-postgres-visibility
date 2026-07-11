-- Sparse synthetic visibility data for the index-bloat benchmark.
-- Models the real-world case the issue describes: most pre-allocated custom /
-- CHASM search-attribute columns are NEVER set, yet an ordinary (full) btree
-- still stores one entry PER ROW for every such column.
--
-- Row distribution (N = :rows):
--   * Keyword01 set on ~2% of rows  -> exercises a search attribute that IS in use
--   * Int01     set on ~1% of rows  -> exercises a numeric search attribute in use
--   * all other 33 custom/CHASM scalar attributes: NULL (never used)
--   * ~50% of workflows are "closed" (close_time set), ~50% "running" (NULL)

-- Row count is supplied by the caller via `-v rows=N` (see run.sh / verify-online.sh).
\timing on

INSERT INTO executions_visibility
  (namespace_id, run_id, start_time, execution_time, workflow_id,
   workflow_type_name, status, close_time, encoding, task_queue, search_attributes)
SELECT
  rpad('namespace-default', 64, ' '),
  rpad(md5(g::text), 64, '0'),
  timestamp '2026-01-01 00:00:00' + (g * interval '1 second'),
  timestamp '2026-01-01 00:00:00' + (g * interval '1 second'),
  'wf-' || g,
  'BenchWorkflow',
  CASE WHEN g % 2 = 0 THEN 2 ELSE 1 END,   -- 2 = COMPLETED, 1 = RUNNING
  CASE WHEN g % 2 = 0
       THEN timestamp '2026-01-01 01:00:00' + (g * interval '1 second')
       ELSE NULL END,
  'proto3',
  'bench-tq',
  CASE
    WHEN g % 50 = 0  THEN jsonb_build_object('Keyword01', 'k' || (g % 137))
    WHEN g % 100 = 1 THEN jsonb_build_object('Int01', g)
    ELSE NULL
  END
FROM generate_series(1, :rows) AS g;
