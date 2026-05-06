# Blackboard — Operations

## Migration

```bash
mix ecto.migrate                  # forward
mix ecto.rollback --step 1        # back out one step (idempotent on the blackboard migration)
```

The migration `20260506100000_create_blackboard_tables.exs` creates:
- `blackboard_boards`
- `blackboard_entries`
- `blackboard_events`
- `blackboard_snapshots`
- `blackboard_subscriptions`

All `binary_id` UUIDs, `utc_datetime_usec` timestamps. Indexes per spec.
The migration is reversible (Ecto auto-generates `down` from `change`).

## Configuration

Default store is `Prismatic.Blackboard.Store.Ecto`. Override:

```elixir
# config/test.exs (recommended)
config :prismatic, :blackboard_store, Prismatic.Blackboard.Store.ETS

# config/prod.exs (resilient)
config :prismatic, :blackboard_store, Prismatic.Blackboard.Store.Composite
config :prismatic, :blackboard_composite,
  primary: Prismatic.Blackboard.Store.Ecto,
  fallback: Prismatic.Blackboard.Store.ETS
```

Optional search indexer:

```elixir
config :prismatic, :blackboard_search, MyApp.Blackboard.MeilisearchAdapter
```

## Supervision

`Prismatic.Blackboard.Supervisor` is wired into `Prismatic.Application` at
Layer 6b (after `ApplicationSupervisor`). It is a stateless wrapper that:
1. Initializes ETS tables when the configured store is `Store.ETS`.
2. Hosts `Prismatic.Blackboard.TaskSupervisor` for asynchronous conflict
   detection / snapshot tasks.

There are no in-process GenServers in v1. Failures fall through to the
caller as `{:error, reason}` tuples; persistence transactions are
Postgres-managed.

## Failure modes

| Failure | Effect | Recovery |
|---------|--------|----------|
| `Prismatic.Repo` down | `{:error, :store_unavailable}` from Composite store; raw raise from Ecto store | Repo reconnects; no manual action |
| Phoenix.PubSub down | broadcast fails silently; LiveView loses real-time updates | restart `Prismatic.Application` |
| Snapshot generation crash | warning log; next snapshot succeeds | none (snapshots are idempotent) |
| Idempotency conflict | dedupe returns the original entry | none — by design |
| Stale sequence | `{:error, :stale_sequence}` to caller | retry without `expected_sequence` |

## Telemetry

Subscribe via `:telemetry.attach_many/4` to:

```elixir
[
  [:prismatic, :blackboard, :board, :created],
  [:prismatic, :blackboard, :board, :archived],
  [:prismatic, :blackboard, :board, :attached_to_case],
  [:prismatic, :blackboard, :entry, :appended],
  [:prismatic, :blackboard, :entry, :updated],
  [:prismatic, :blackboard, :entry, :resolved],
  [:prismatic, :blackboard, :event, :appended],
  [:prismatic, :blackboard, :snapshot, :created],
  [:prismatic, :blackboard, :conflict, :detected],
  [:prismatic, :blackboard, :conflict, :resolved],
  [:prismatic, :blackboard, :store, :error]
]
```

Each emits `%{count: integer()}` measurements (plus event-specific extras
like `body_bytes`, `sequence`) and `%{board_id, ...}` metadata.

## Replay

```elixir
{:ok, projection} = Prismatic.Blackboard.replay(board_id)
```

Returns the deterministic projection from the full event log. Use for
recovery, debugging, audit. Snapshot rows are advisory caches, never
authoritative.

## Recovery

If the snapshots table becomes inconsistent (corrupt or pruned), the
authoritative state is recoverable from `blackboard_events` alone via
`Prismatic.Blackboard.replay/1`. Snapshots can be re-materialized with
`Prismatic.Blackboard.snapshot/1`.

If Postgres is unavailable and the Composite store is configured, reads
fall through to ETS for boards/entries that have been hot-cached;
writes return `:store_unavailable` (no in-memory durable buffer in v1).
