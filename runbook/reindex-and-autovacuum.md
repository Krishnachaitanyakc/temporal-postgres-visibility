# Runbook: keeping `executions_visibility` index health under control (PostgreSQL)

Operational guidance for self-hosted Temporal deployments using the **PostgreSQL
visibility store**. Covers detecting index bloat, `REINDEX`, and autovacuum tuning.
Related: [temporalio/temporal#10145](https://github.com/temporalio/temporal/issues/10145).

> For high-volume production visibility workloads Temporal recommends
> **Elasticsearch**. This runbook is for teams that run the SQL visibility store
> and need to keep its on-disk footprint manageable.

## Why the index footprint grows

- Each pre-allocated custom / CHASM search attribute has a **nullable** column and
  its own btree index. PostgreSQL btrees store NULL keys, so an unused attribute
  still has one index entry per row.
- Workflow close/update runs an upsert (`INSERT ... ON CONFLICT ... DO UPDATE`).
  Because the indexes include `COALESCE(close_time, ...)`, closing a workflow
  changes an indexed value and creates dead index entries.
- **`VACUUM` reclaims heap space but does not compact btree index bloat.** Only
  `REINDEX` rewrites an index densely.
- **Retention does not help the index bloat**: retention deletes remove rows (and
  their heap tuples) but leave the accumulated index page bloat behind.

## 1. Detect bloat

Sizes of the visibility table vs. its indexes:

```sql
SELECT
  pg_size_pretty(pg_relation_size('executions_visibility'))  AS table_size,
  pg_size_pretty(pg_indexes_size('executions_visibility'))   AS indexes_size,
  pg_size_pretty(pg_total_relation_size('executions_visibility')) AS total_size;
```

Per-index sizes (largest first):

```sql
SELECT indexrelname AS index, pg_size_pretty(pg_relation_size(indexrelid)) AS size
FROM pg_stat_user_indexes
WHERE relname = 'executions_visibility'
ORDER BY pg_relation_size(indexrelid) DESC;
```

If `indexes_size` is a large multiple of `table_size` and shrinks dramatically
after a `REINDEX`, you are seeing this bloat. For a precise bloat estimate install
[`pgstattuple`](https://www.postgresql.org/docs/current/pgstattuple.html) and check
`pgstatindex('<index>')` (`leaf_fragmentation`, `avg_leaf_density`).

## 2. Reclaim with REINDEX (online)

`REINDEX ... CONCURRENTLY` rebuilds an index without blocking reads or writes. It
needs roughly the size of the index in additional disk and additional I/O, so
schedule it during lower-traffic windows.

Whole table:

```sql
REINDEX TABLE CONCURRENTLY executions_visibility;
```

Or target the largest offenders individually to bound disk/I/O:

```sql
REINDEX INDEX CONCURRENTLY by_status;
REINDEX INDEX CONCURRENTLY default_idx;
```

Notes:
- An interrupted `REINDEX CONCURRENTLY` can leave an `INVALID` index; find it with
  `SELECT indexrelid::regclass FROM pg_index WHERE NOT indisvalid;` and either
  `DROP INDEX CONCURRENTLY` it or plain-`REINDEX` it.
- `REINDEX` is a recurring treatment, not a cure. To reduce how often it is needed,
  see the partial-index migration below.

## 3. Tune autovacuum for the visibility table

The visibility table is update-heavy; per-table settings that make autovacuum run
more often and more aggressively keep dead tuples (and downstream index bloat)
lower:

```sql
ALTER TABLE executions_visibility SET (
  autovacuum_vacuum_scale_factor  = 0.02,   -- vacuum after ~2% of rows change (default 0.20)
  autovacuum_analyze_scale_factor = 0.02,
  autovacuum_vacuum_cost_limit    = 2000,   -- let autovacuum do more work per run
  autovacuum_vacuum_cost_delay    = 2       -- ms
);
```

Guidance:
- Start conservative and watch `pg_stat_user_tables` (`n_dead_tup`,
  `last_autovacuum`, `autovacuum_count`) plus overall CPU/IO.
- On very large tables a low fixed threshold can be better than a scale factor;
  consider `autovacuum_vacuum_threshold` / `autovacuum_vacuum_insert_threshold`.
- Autovacuum keeps dead-tuple accumulation down but **cannot compact existing
  btree bloat** — combine with periodic `REINDEX`.

## 4. Reduce the bloat at the source (partial indexes)

Most pre-allocated search-attribute indexes are mostly NULL. Converting them to
partial indexes (`WHERE <col> IS NOT NULL`) removes the NULL entries entirely and
sharply reduces both the steady-state footprint and how much churn/`REINDEX` is
needed. See the [migrations](../migrations) and the
[benchmark](../bench/RESULTS.md) in this repo, and the compatibility caveats in the
[README](../README.md) (notably: keep `by_temporal_namespace_division` full).

## Checklist

- [ ] Alert when `pg_indexes_size('executions_visibility') / pg_relation_size(...)`
      exceeds a threshold for your workload.
- [ ] Schedule periodic `REINDEX ... CONCURRENTLY` (whole-table or top indexes).
- [ ] Apply per-table autovacuum tuning; monitor `n_dead_tup` / `last_autovacuum`.
- [ ] Evaluate the partial-index migration if unused pre-allocated attributes
      dominate your index footprint.
- [ ] For sustained high volume, evaluate migrating visibility to Elasticsearch.
