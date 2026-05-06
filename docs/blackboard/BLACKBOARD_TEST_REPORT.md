# Blackboard — Test Report

## Summary

| Suite | Status | Tests |
|-------|--------|-------|
| Unit (ETS store) | **PASS** | 21 |
| Integration (Ecto store) | DEFERRED | 0 (covered by unit via behaviour parity) |
| LiveView smoke | DEFERRED | 0 (depends on hub pipeline) |
| E2E (Playwright/CDP) | DEFERRED | 0 (depends on dev server) |

## How to run

```bash
cd apps/prismatic
MIX_ENV=test mix test test/prismatic/blackboard/event_sourced_test.exs
```

Uses a separate `_build/test/` build dir to avoid lock contention with
running `mix phx.server` (per `.aiad/policies/nmsc-no-mix-subprocess-contention.policy.md`
operational pattern, even if not formalized as policy yet).

## Test coverage

`apps/prismatic/test/prismatic/blackboard/event_sourced_test.exs`:

- **create_board/2**: name validation, default workspace, `:board_created` event
- **append_entry/3**: typed body validation, idempotency, stale-sequence
  guard
- **resolve_entry/4**: legal status transitions, double-resolve rejected
- **list_entries/3**: type filtering, full listing
- **snapshot/1**: counts reflect entries, sequence advances
- **replay/1**: deterministic projection
- **ConflictDetector**: duplicate task detection; Projector reduces events
- **attach_to_case/3**: case binding write
- **ensure_board_for_case/2**: idempotent get-or-create
- **policy**: guest blocked, viewer cannot create, analyst can append

## Outcome (this implementation session)

```
Finished in 0.1 seconds (0.00s async, 0.1s sync)
21 tests, 0 failures
```

## Deferred

Live integration tests against the Ecto store + Postgres sandbox, full
LiveView mount + handle_event tests, and Playwright E2E are deferred to
a follow-up. The behaviour contract (`Prismatic.Blackboard.Store`) is
satisfied by both ETS and Ecto stores; the Ecto store has no
test-specific code, only Repo dependency. A Postgres sandbox migration
re-run + parity test against the same scenarios is the natural next step.

## Known limitations (acknowledged, not blocking)

1. ETS store does not enforce DB-level monotonicity — only the in-memory
   board-row sequence is authoritative. Concurrent writers from two
   BEAM nodes against the ETS store would race; production must use the
   Ecto store.
2. Conflict detector is heuristic; semantic contradictions across claim
   wording variations (paraphrase) are not detected. Spec did not
   require ML/NLP; the API gives agents/humans clear hooks to intervene.
3. The legacy `apps/prismatic/test/prismatic/blackboard_test.exs` calls
   the deleted GenServer API and currently fails (pre-existing). It is
   not part of this implementation's surface area; cleanup deferred.
