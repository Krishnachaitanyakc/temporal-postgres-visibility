# Benchmark results — `executions_visibility` index bloat

Reproduced with [`run.sh`](./run.sh) against the upstream **v12 visibility schema**
(`schema/postgresql/v12/visibility/schema.sql`, `VisibilityVersion = 1.14`) on
**PostgreSQL 16**.

**Dataset:** 200,000 workflow rows in a single namespace (sparse — the realistic
case). `Keyword01` set on ~2% of rows, `Int01` on ~1%; the other 33 pre-allocated
custom/CHASM scalar search attributes are never set (NULL), which is exactly how
most deployments use the pre-allocated attribute slots. ~50% of workflows closed.

Sizes are as reported by `pg_indexes_size()` / `pg_relation_size()`.

## 1. Static size — full (upstream) vs. partial

| Measurement | Full (upstream) | Partial | Reduction |
| --- | ---: | ---: | ---: |
| Table (heap) | 50 MB | 50 MB | — |
| **Total indexes** | **4176 MB** | **1738 MB** | **−58.4%** |
| The 35 converted indexes (aggregate) | 2439 MB | 1.48 MB | −99.94% |
| `by_int_02`  (attribute NEVER used) | 70 MB | 8 KB | −99.99% |
| `by_temporal_keyword_01` (NEVER used) | 70 MB | 8 KB | −99.99% |
| `by_keyword_01` (in use, ~2% of rows) | 69 MB | 800 KB | −98.9% |
| `by_int_01` (in use, ~1% of rows) | 70 MB | 416 KB | −99.4% |
| `by_status` (kept FULL — NOT NULL col) | 67 MB | 67 MB | unchanged ✓ |
| `default_idx` (kept FULL) | 67 MB | 67 MB | unchanged ✓ |
| `by_temporal_namespace_division` (kept FULL) | 70 MB | 70 MB | unchanged ✓ |

The reduction is driven by **NULL elimination**, not index density: a full btree
stores one entry per row even when the attribute is NULL, so a search attribute
that is never used still costs ~70 MB at 200k rows. The partial index
(`WHERE col IS NOT NULL`) stores nothing for those rows.

## 2. Churn + REINDEX (reproduces the reported symptom)

After the partial migration, 3 rounds of `close_time` updates (simulating the
`INSERT ... ON CONFLICT DO UPDATE` upsert Temporal runs on workflow close), then
`VACUUM`:

| State | Total indexes | `by_status` (full) | `default_idx` (full) | `by_keyword_01` (partial) | `by_int_02` (partial, empty) |
| --- | ---: | ---: | ---: | ---: | ---: |
| After partial migration | 1738 MB | 67 MB | 67 MB | 800 KB | 8 KB |
| After churn + `VACUUM` | 4380 MB | 233 MB | 168 MB | 3904 KB | 8 KB |
| After `REINDEX TABLE` | 987 MB | 38 MB | 38 MB | 800 KB | 8 KB |

- **`VACUUM` does not compact btree bloat** — total indexes grew to 4380 MB after
  churn and stayed there through `VACUUM`.
- **`REINDEX` reclaims it** (4380 MB → 987 MB), matching the issue reporter's
  "REINDEX halved the index size."
- Partial indexes bloat far less in absolute terms and the empty ones don't bloat
  at all, so partial indexes both shrink the steady-state footprint **and** reduce
  how much `REINDEX` maintenance is needed.
- Note the packed baseline: even after `REINDEX` densely rebuilds a full index, an
  unused-attribute full index still costs ~38 MB (one NULL entry per row) versus
  ~8 KB for the partial equivalent.

## Notes / scope

- Numbers scale with row count; the reporter's 100k+ workflows/hour case is far
  larger than 200k rows, so the absolute savings grow accordingly.
- Only the 35 pre-allocated **custom + CHASM scalar** btree indexes are converted.
  The 10 pre-defined scalar SA indexes (e.g. `by_batcher_user`,
  `by_temporal_scheduled_*`) are ALSO nullable and each cost ~70 MB here; they are
  left full in this migration as a conservative first pass (and
  `by_temporal_namespace_division` **must** stay full — see the README risk notes).
  Converting the safe subset of those would recover several hundred MB more.
- `autovacuum` was disabled during the run so measurements are deterministic;
  `VACUUM`/`ANALYZE` were issued manually at each step.
