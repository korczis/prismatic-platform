# Blackboard — Documentation Index

Event-sourced coordination substrate for the Prismatic Platform. See
the documents listed below for design, contract, operations, UI, and
test details.

## What is this?

A typed, append-only, event-sourced workspace for DD case workflows,
agent reasoning, decision pipelines, and OSINT analysis. It gives the
platform a single coordinated view of "what we know, who said it,
when, and with how much confidence" — across humans, agents, and the
decision pipeline.

It is **not** a knowledge KV store (the existing `PrismaticBlackboard.*`
frame store under `apps/prismatic_blackboard/` continues to fill that
role and is unrelated to this subsystem). It is **not** an inference
engine — agents and the decision pipeline produce results; Blackboard
persists them with provenance and replays them deterministically.

## Documents

| Document | Phase | Audience |
|----------|-------|----------|
| [BLACKBOARD_BASELINE_REPORT.md](BLACKBOARD_BASELINE_REPORT.md) | 0 | engineering decision-makers |
| [BLACKBOARD_ARCHITECTURE.md](BLACKBOARD_ARCHITECTURE.md) | 1 | implementers |
| [BLACKBOARD_API_CONTRACT.md](BLACKBOARD_API_CONTRACT.md) | 1 | callers |
| [BLACKBOARD_OPERATIONS.md](BLACKBOARD_OPERATIONS.md) | 9 | operators |
| [BLACKBOARD_UI_GUIDE.md](BLACKBOARD_UI_GUIDE.md) | 9 | UI users |
| [BLACKBOARD_TEST_REPORT.md](BLACKBOARD_TEST_REPORT.md) | 9 | reviewers |
| [BLACKBOARD_RELEASE_NOTES.md](BLACKBOARD_RELEASE_NOTES.md) | 9 | everyone |
| [INTEGRATION_PATTERNS.md](INTEGRATION_PATTERNS.md) | legacy | historical (predates v1) |

## Public API at a glance

```elixir
{:ok, board} = Prismatic.Blackboard.create_board(%{name: "Acme DD", workspace: :dd})
{:ok, entry} = Prismatic.Blackboard.append_entry(board.id, %{
  type: :hypothesis,
  body: %{"statement" => "Target firm is solvent", "prior" => 0.7}
})
{:ok, %{board: _, snapshot: _}} = Prismatic.Blackboard.get_board(board.id)
{:ok, board} = Prismatic.Blackboard.attach_to_case(board.id, "2026-05-06-acme")
:ok = Prismatic.Blackboard.subscribe(board.id)  # LiveView/GenServer
```

REST surface (auth-bearing):

```
GET  /api/v1/blackboards
POST /api/v1/blackboards
GET  /api/v1/blackboards/:id
GET  /api/v1/blackboards/:id/entries
POST /api/v1/blackboards/:id/entries
GET  /api/v1/blackboards/:id/events
POST /api/v1/blackboards/:id/conflicts/:conflict_entry_id/resolve
POST /api/v1/blackboards/:id/archive
```

UI surface (within `live_session :hub`):

```
/hub/blackboards                          (index)
/hub/blackboards/:id                      (detail with tabs)
/hub/blackboards/:id/tabs/:tab            (tab deep-link)
/hub/dd/cases/:case_id/blackboard         (case-bound)
```

## Module map

```
apps/prismatic/lib/prismatic/blackboard.ex                    # public facade
apps/prismatic/lib/prismatic/blackboard/board.ex              # domain struct
apps/prismatic/lib/prismatic/blackboard/entry.ex              # domain struct + body validation
apps/prismatic/lib/prismatic/blackboard/event.ex              # domain struct (append-only)
apps/prismatic/lib/prismatic/blackboard/snapshot.ex           # domain struct
apps/prismatic/lib/prismatic/blackboard/projector.ex          # pure event reducer
apps/prismatic/lib/prismatic/blackboard/conflict_detector.ex  # type-aware detection
apps/prismatic/lib/prismatic/blackboard/pub_sub.ex            # broadcast helpers
apps/prismatic/lib/prismatic/blackboard/telemetry.ex          # standard events
apps/prismatic/lib/prismatic/blackboard/policy.ex             # auth boundary
apps/prismatic/lib/prismatic/blackboard/search.ex             # opt-in indexer hook
apps/prismatic/lib/prismatic/blackboard/store.ex              # behaviour
apps/prismatic/lib/prismatic/blackboard/store/ecto_store.ex   # Postgres backend
apps/prismatic/lib/prismatic/blackboard/store/ets_store.ex    # in-memory backend
apps/prismatic/lib/prismatic/blackboard/store/composite.ex    # write-Ecto, read-fallback
apps/prismatic/lib/prismatic/blackboard/schemas/*.ex          # Ecto schemas
apps/prismatic/lib/prismatic/blackboard/supervisor.ex         # OTP wrapper

apps/prismatic_web/lib/prismatic_web/components/blackboard_components.ex
apps/prismatic_web/lib/prismatic_web/live/blackboards/index_live.ex
apps/prismatic_web/lib/prismatic_web/live/blackboards/board_live.ex
apps/prismatic_web/lib/prismatic_web/controllers/api/blackboard_controller.ex

apps/prismatic/priv/repo/migrations/20260506100000_create_blackboard_tables.exs
apps/prismatic/test/prismatic/blackboard/event_sourced_test.exs
```

---

*The blackboard system serves as the communication backbone for multi-agent coordination and collaborative problem-solving in the Prismatic framework.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
