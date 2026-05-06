# Blackboard — Release Notes

## v1.0 — Initial event-sourced implementation (2026-05-06)

**Highlights**

- Production-grade `Prismatic.Blackboard.*` event-sourced facade with
  `create_board / append_entry / update_entry / resolve_entry /
  attach_to_case / archive / snapshot / replay / detect_conflicts /
  list_*` API.
- Five Ecto schemas + reversible Postgres migration.
- Three storage backends: Ecto (durable, default), ETS (test/dev),
  Composite (write-through with read fallback).
- Pure event projector + heuristic conflict detector.
- Standard `[:prismatic, :blackboard, ...]` telemetry events.
- Phoenix LiveView UI: `/hub/blackboards`, `/hub/blackboards/:id` (10
  tabs), `/hub/dd/cases/:case_id/blackboard` (case-bound).
- REST API at `/api/v1/blackboards/*`.
- Reusable component library: `entry_card`, `board_health_badge`,
  `provenance_badge`, `confidence_meter`, `timeline_event`,
  `conflict_panel`, `empty_state`, `entry_type_badge`.
- Wired into `Prismatic.Application` supervision tree at Layer 6b.

**Coexistence with the legacy frame store**

The pre-existing `PrismaticBlackboard.*` umbrella app under
`apps/prismatic_blackboard/` is a 5-tier ETS knowledge frame KV with
MongoDB-style query and CRDT distribution. It is unrelated to this new
event-sourced subsystem and is left untouched. Both can be loaded
simultaneously; no module name collision (`PrismaticBlackboard.*` vs
`Prismatic.Blackboard.*`, distinct namespaces).

The legacy `Prismatic.Blackboard` API surface (`post_frame/1`,
`update_frame/2`, `get_stats/0`, `ping/0`, `start_link/0`,
`get_frame/1`, `get_all_frames/0`, `search_frames/1`) was retained as
no-op compatibility shims so existing call sites compile and do not
crash. They are NOT part of the documented v1 contract.

**Breaking changes**

None for callers. The previous `Prismatic.Blackboard` GenServer was
removed by commit `d024f8be4c` ("finalize embeddings provider
architecture and cleanup") prior to this work; the new facade restores
the module name with a deliberately different surface plus the legacy
shims described above.

**Known limitations** (see `BLACKBOARD_TEST_REPORT.md`)

- ETS store is not multi-node safe. Use Ecto store in production.
- Conflict detector is heuristic.
- Live integration tests against Postgres sandbox are deferred.

**Migration path**

```bash
mix ecto.migrate
```

Restart the Phoenix endpoint after migration so the supervision tree
picks up `Prismatic.Blackboard.Supervisor`. No data import is required;
new boards start fresh.

**Reference**

- Architecture: [BLACKBOARD_ARCHITECTURE.md](BLACKBOARD_ARCHITECTURE.md)
- API contract: [BLACKBOARD_API_CONTRACT.md](BLACKBOARD_API_CONTRACT.md)
- Operations: [BLACKBOARD_OPERATIONS.md](BLACKBOARD_OPERATIONS.md)
- UI guide: [BLACKBOARD_UI_GUIDE.md](BLACKBOARD_UI_GUIDE.md)
- Test report: [BLACKBOARD_TEST_REPORT.md](BLACKBOARD_TEST_REPORT.md)
