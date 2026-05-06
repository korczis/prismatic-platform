# Blackboard — Architecture

**Phase 1 deliverable**
**Status**: contract ratified pro Phase 2+ implementaci
**Owner**: `Prismatic.Blackboard.*` v `apps/prismatic/lib/prismatic/blackboard/`

---

## 1. Cíl a scope

Blackboard je **event-sourced koordinační substrate** pro DD case workflow, agent reasoning, decision pipeline a OSINT analytics. Není to nový framework; je to disciplinovaná aplikace ověřených patternů (event log → projection → snapshot) na konkrétní doménu.

**In scope**:
- Persistentní event log s deterministickou projekcí
- Type-safe entry typology (claim / evidence / hypothesis / task / decision / conflict / signal / observation / artifact / human_note)
- Conflict detection mezi entries
- Authorization hooks
- Real-time PubSub broadcasting do LiveView
- Postgres + ETS storage backendy
- DD case binding
- REST API s OpenAPI

**Out of scope** (explicit non-goals):
- Distributed multi-node sync — to dělá existující `PrismaticBlackboard.Distributed` v jiné doméně
- Generic KV store — to dělá `prismatic_storage`
- Document-level full-text search — case-by-case Meilisearch hook (placeholder modul)
- AI inference — Blackboard pouze persistuje výstupy decision pipeline a agent runs

---

## 2. Domain model (kanonický slovník)

### 2.1 Board

Logická koordinační plocha vázaná na (volitelně) DD case nebo workspace. Drží metadata o aktivním stavu, conflict count, agent activity.

```elixir
%Prismatic.Blackboard.Board{
  id: Ecto.UUID,
  name: String.t(),                           # human-readable
  case_id: String.t() | nil,                  # date-slug DD case ID or nil
  workspace: String.t(),                      # "dd" | "osint" | "decision" | "general"
  status: :open | :resolved | :archived,
  metadata: map(),                            # JSONB freeform
  inserted_at: DateTime.t(),
  updated_at: DateTime.t()
}
```

### 2.2 Entry

Atomická typovaná jednotka znalosti na boardu. Každá entry je projekcí nejméně jednoho `Event` (často právě jednoho — vznik; resolve/update přidávají další eventy).

```elixir
%Prismatic.Blackboard.Entry{
  id: Ecto.UUID,
  board_id: Ecto.UUID,
  type: :claim | :evidence | :hypothesis | :task | :decision
       | :conflict | :signal | :observation | :artifact | :human_note,
  status: :open | :resolved | :superseded | :rejected,
  body: map(),                                # type-specific JSONB payload
  confidence: float() | nil,                  # 0.0..1.0 nullable
  provenance: map(),                          # {agent_id, model, run_id, trace_id, source_refs}
  parent_entry_id: Ecto.UUID | nil,           # for evidence→claim, decision→hypothesis
  resolved_at: DateTime.t() | nil,
  resolution: map() | nil,                    # {by, reason, replacement_entry_id}
  inserted_at: DateTime.t(),
  updated_at: DateTime.t()
}
```

**Body schemas per type** (validovány `Entry.changeset/2`):
- `:claim` — `%{statement: String.t(), domain: String.t(), tags: [String.t()]}`
- `:evidence` — `%{summary: String.t(), source_urls: [String.t()], reliability: 0.0..1.0, direction: :supports | :refutes | :neutral, supports_entry_id: Ecto.UUID | nil}`
- `:hypothesis` — `%{statement: String.t(), prior: 0.0..1.0, posterior: 0.0..1.0 | nil}`
- `:task` — `%{title: String.t(), assignee: String.t() | nil, due_at: DateTime.t() | nil, priority: :low|:normal|:high|:urgent}`
- `:decision` — `%{verdict: String.t(), rationale: String.t(), decision_pipeline_id: String.t() | nil}`
- `:conflict` — `%{between: [Ecto.UUID, ...], reason: String.t(), suggested_resolution: String.t() | nil}`
- `:signal` — `%{kind: String.t(), data: map(), severity: :info|:warning|:alert}`
- `:observation` — `%{summary: String.t(), seen_at: DateTime.t(), tags: [String.t()]}`
- `:artifact` — `%{kind: :file|:url|:doc, ref: String.t(), description: String.t()}`
- `:human_note` — `%{author: String.t(), text: String.t()}`

### 2.3 Event

Append-only zápis. Nikdy se nemaže ani neupravuje. Snapshot a aktuální `Entry` row jsou projekcí nad event sequence.

```elixir
%Prismatic.Blackboard.Event{
  id: Ecto.UUID,
  board_id: Ecto.UUID,
  entry_id: Ecto.UUID | nil,                  # null pro board-level eventy
  type: :board_created | :entry_appended | :entry_updated | :entry_resolved
      | :conflict_detected | :conflict_resolved | :board_attached_to_case
      | :board_archived | :snapshot_created | :subscription_added,
  payload: map(),                             # JSONB
  actor: map(),                               # {kind: :agent|:human|:system, id, metadata}
  idempotency_key: String.t() | nil,          # client-supplied dedupe
  sequence: integer(),                        # monotonic per board
  inserted_at: DateTime.t()
}
```

### 2.4 Snapshot

Materialized projekce boardu v daném okamžiku — counts per entry type, active conflicts, last activity, board health score. Periodicky generován pro rychlé reads, ne autoritativní (event log je truth).

```elixir
%Prismatic.Blackboard.Snapshot{
  id: Ecto.UUID,
  board_id: Ecto.UUID,
  sequence: integer(),                        # = highest event.sequence at time of snapshot
  entry_counts: map(),                        # %{claim: 4, evidence: 12, ...}
  active_conflicts: integer(),
  last_activity_at: DateTime.t() | nil,
  health_score: float(),                      # 0.0..1.0
  state: map(),                               # JSONB freeform projection cache
  inserted_at: DateTime.t()
}
```

### 2.5 Subscription

Persistentní PubSub registrace pro asynchronní subscribery (např. background agent). Live LiveView socket subscriptions jsou ephemerní a nelogují.

```elixir
%Prismatic.Blackboard.Subscription{
  id: Ecto.UUID,
  board_id: Ecto.UUID,
  subscriber_id: String.t(),                  # agent_id, user_id, webhook_url
  filter: map(),                              # event types, entry types
  inserted_at: DateTime.t()
}
```

### 2.6 Vedlejší koncepty (mapování na existující entity)

- **Workspace** — string label (`"dd"`, `"osint"`, `"decision"`, `"general"`); není samostatná tabulka, jen field na boardu pro filtrování.
- **Case binding** — `Board.case_id` jako string FK na DD case (date-slug), nominálně bez DB FK constraint (case data nejsou všechna v Postgres).
- **Topic** — synonymum boardu pro PubSub účely (`blackboard:#{board_id}`).
- **Audit entry** — synonymum eventu, pro audit reporty filtrujeme `Event` po `actor` a typu.
- **Access policy** — implicitní, řízená skrz `Prismatic.Blackboard.Policy.authorize/3` plug pattern.

---

## 3. Behavior contract

### 3.1 Append-only event trail
Žádné `UPDATE blackboard_events`, žádné `DELETE`. Migrace má `disable_ddl_transaction: false`, ale events tabulka nepovoluje row-level update v change-sourced režimu (vynuceno na aplikační vrstvě, ne DB triggerem — DB triggers zvyšují provoz a ladí se hůř; aplikační invariant je doložen testem).

### 3.2 Deterministic projection
`Projector.project(events) → state` je čistá funkce. Stejná sequence eventů → stejný `Snapshot.state`. Replayability test (Phase 7) ji potvrzuje.

### 3.3 Optimistic concurrency
Při `append_entry/2` klient volitelně předá `expected_sequence: n`. Pokud aktuální `Board.last_event_sequence > n`, vrací se `{:error, :stale_sequence}`. Bez parametru = best-effort write (default).

### 3.4 Conflict detection
`ConflictDetector.scan/2` po každém entry insertu kontroluje:
- `:claim` typu se stejným `body.statement` ale opačným `direction` evidence cross-check → emit `:conflict` entry s `between: [entry_a, entry_b]`
- `:task` se stejným `body.title` v open status → duplicate
- `:decision` na již decision-resolved hypothesis → stale_decision

Detekce je heuristická a deterministická; dál může běžet AI agent na vyšší vrstvě.

### 3.5 Idempotent writes
Když klient pošle stejný `idempotency_key` pro `append_entry/2` na stejný board, vrací stejný entry result. Implementováno `unique_index` partial (NULL allowed) v migraci a `on_conflict: :nothing` + read-back v Repo operaci.

### 3.6 Replayability
`Prismatic.Blackboard.replay(board_id) → {:ok, projected_state}` čte všechny eventy v sequence pořadí a aplikuje `Projector`. Užívá se v testech a recovery.

### 3.7 Telemetry
Každá public operation emituje telemetry. Viz `BLACKBOARD_API_CONTRACT.md` § Telemetry.

### 3.8 PubSub broadcast
Všechny mutace board state broadcastují na `"blackboard:#{board_id}"` topic v `Prismatic.PubSub`. LiveView se subscriberuje v `mount/3 if connected?(socket)`.

### 3.9 Persisted snapshots
Snapshot se generuje:
1. po každých N eventech (config `snapshot_interval`, default 50)
2. on-demand přes `Prismatic.Blackboard.snapshot/1`
3. před `archive`

### 3.10 Pagination & filtering
`list_entries/3` a `list_events/3` přijímají `:limit`, `:offset`, `:before_sequence`, `:type`, `:status`, `:actor_kind`. Vždy vrací `{:ok, list, meta}` kde `meta` má `:has_more`, `:next_cursor`.

### 3.11 Search hooks
`Prismatic.Blackboard.Search` modul má behavioural callbacks; default impl no-op. Meilisearch hook je opt-in přes config (`config :prismatic, :blackboard_search, MyApp.Search.Meilisearch`).

### 3.12 Authorization
Každá public operace v `Prismatic.Blackboard` přijímá `opts[:actor]`. Pokud chybí, default je `system`. Policy modul rozhoduje:
- read: `:viewer+`
- write entries: `:analyst+`
- archive board: `:admin`

### 3.13 Graceful degradation
Pokud `Store.Ecto` selže, fallback na `Store.ETS` v read-only mode (s log warning). Write se vrací `{:error, :store_unavailable}`. Toto je opt-in přes `config :prismatic, :blackboard_store, Prismatic.Blackboard.Store.Composite`.

---

## 4. Module decomposition

```
apps/prismatic/lib/prismatic/blackboard/
├── blackboard.ex                  # Public facade Prismatic.Blackboard
├── application_starter.ex         # Wires supervisor into Prismatic.Application
├── supervisor.ex                  # Prismatic.Blackboard.Supervisor
├── board.ex                       # Domain struct + business rules
├── entry.ex                       # Domain struct + body validation
├── event.ex                       # Domain struct + event types
├── snapshot.ex                    # Domain struct
├── projector.ex                   # Event reducer
├── conflict_detector.ex           # Detect duplicate/contradictory/stale
├── pub_sub.ex                     # Broadcast helper
├── telemetry.ex                   # :telemetry.execute wrapper
├── policy.ex                      # Authorize actor for action
├── search.ex                      # Optional indexer hook (no-op default)
├── store.ex                       # Behaviour
├── store/
│   ├── ecto_store.ex              # Postgres backend (production)
│   ├── ets_store.ex               # Test/dev fast backend
│   └── composite.ex               # Write-Ecto, read-cache-ETS
├── schemas/
│   ├── board.ex                   # Ecto schema
│   ├── entry.ex                   # Ecto schema
│   ├── event.ex                   # Ecto schema
│   ├── snapshot.ex                # Ecto schema
│   └── subscription.ex            # Ecto schema
└── README.md                      # short module overview
```

---

## 5. Diagrams

### 5.1 Write path

```mermaid
sequenceDiagram
    participant Caller as Caller (LiveView/API/Agent)
    participant Facade as Prismatic.Blackboard
    participant Policy
    participant Store as Store (Ecto)
    participant Conflict as ConflictDetector
    participant PubSub as Phoenix.PubSub
    participant Telemetry

    Caller->>Facade: append_entry(board_id, attrs, opts)
    Facade->>Policy: authorize(actor, :append_entry, board_id)
    Policy-->>Facade: :ok
    Facade->>Store: idempotency_lookup(board_id, key)
    alt key exists
        Store-->>Facade: existing entry
        Facade-->>Caller: {:ok, entry}
    else new
        Facade->>Store: insert_entry+event (transaction)
        Store-->>Facade: {entry, event}
        Facade->>Conflict: scan(board_id, entry)
        Conflict-->>Facade: [conflict_entries] | []
        opt conflicts found
            Facade->>Store: insert_conflict_entries+events
            Facade->>Telemetry: emit conflict_detected
        end
        Facade->>PubSub: broadcast(blackboard:id, {:entry_appended, entry})
        Facade->>Telemetry: emit entry_appended
        Facade-->>Caller: {:ok, entry}
    end
```

### 5.2 Read path (board overview)

```mermaid
sequenceDiagram
    participant Caller
    participant Facade as Prismatic.Blackboard
    participant Snap as Snapshot cache
    participant Store

    Caller->>Facade: get_board(board_id, opts)
    Facade->>Snap: latest_snapshot(board_id)
    alt snapshot fresh (last 5 events)
        Snap-->>Facade: snapshot
        Facade-->>Caller: {:ok, %{board, snapshot}}
    else stale or missing
        Facade->>Store: load_events_since(snapshot.sequence)
        Store-->>Facade: events
        Facade->>Facade: project(snapshot.state, events)
        Facade-->>Caller: {:ok, %{board, projected_state}}
    end
```

### 5.3 LiveView real-time update

```mermaid
sequenceDiagram
    participant LV as LiveView (BlackboardDetail)
    participant PubSub as Phoenix.PubSub
    participant Facade as Prismatic.Blackboard
    participant Browser

    LV->>LV: mount(params, session, socket)
    LV->>PubSub: subscribe("blackboard:#{board_id}")
    LV->>Facade: get_board(id) + list_entries(id)
    Facade-->>LV: data
    LV-->>Browser: render initial DOM

    Note over Facade,PubSub: Some other process appends entry
    PubSub->>LV: {:entry_appended, entry}
    LV->>LV: handle_info → update streams + assigns
    LV-->>Browser: render diff
```

### 5.4 DD case integration

```mermaid
sequenceDiagram
    participant User
    participant DDLive as DD.CasesLiveNew
    participant Facade as Prismatic.Blackboard
    participant Store
    participant Case as Prismatic.DD.Case

    User->>DDLive: open /hub/dd/cases/case-id
    DDLive->>Case: load_case(case_id)
    Case-->>DDLive: %Case{}
    DDLive->>Facade: list_boards(%{case_id: case_id})
    Facade->>Store: query
    Store-->>Facade: [board, ...] | []
    DDLive-->>User: render case detail with boards link

    User->>DDLive: click "Open blackboard"
    DDLive->>Facade: ensure_board_for_case(case_id, actor)
    alt no board exists
        Facade->>Facade: create_board + attach_to_case
    end
    Facade-->>DDLive: {:ok, board}
    DDLive->>User: navigate to /hub/dd/cases/case-id/blackboard
```

### 5.5 Agent contribution

```mermaid
sequenceDiagram
    participant Agent as PrismaticAgents.Runtime.Agent
    participant Facade as Prismatic.Blackboard
    participant Pipeline as Prismatic.DecisionPipeline
    participant Board

    Agent->>Pipeline: run(input)
    Pipeline-->>Agent: %Decision{confidence: 0.85, decision: ...}
    Agent->>Facade: append_entry(board_id, %{type: :decision, body: ..., provenance: %{agent_id, model, run_id, decision_pipeline_id: decision.id, confidence: 0.85}}, idempotency_key: trace_id)
    Facade->>Board: create entry + event
    Facade-->>Agent: {:ok, entry}
```

---

## 6. Concurrency & supervision

```
Prismatic.Application
└── Prismatic.Blackboard.Supervisor (one_for_one)
    ├── Phoenix.PubSub (sharedwith platform — already started)
    ├── Prismatic.Blackboard.Telemetry (Task to attach handlers)
    └── (no GenServers required for v1; stateless modules + Repo)
```

**Důvod absence GenServerů**: append/read jsou Repo transaction operace, idempotency je DB-level constraint, conflict detection je čistá funkce. Žádný in-memory state hot-path → žádná pěna. Pokud později přijde požadavek na in-process counter cache nebo backpressure, GenServer se přidá — teď zbytečný.

---

## 7. Performance characteristics (cílové)

| Operace | p50 | p95 | poznámka |
|---------|-----|-----|----------|
| `get_board/2` (cache hit) | < 5 ms | < 15 ms | snapshot z poslední 5 eventů |
| `append_entry/3` | < 30 ms | < 80 ms | single Repo.transaction |
| `list_entries/3` (50 items) | < 20 ms | < 50 ms | indexed query |
| `list_events/3` (100 items) | < 25 ms | < 60 ms | indexed sequence |
| LiveView mount | < 150 ms | < 300 ms | per platform PERF pillar |

---

## 8. Migration & rollback strategy

- Migrace jsou reversible (`up` + `down`). 
- Žádný breaking change na existující schémata.
- Žádná `String.to_atom` na external input.
- Default Store je `Prismatic.Blackboard.Store.Ecto` — zapne se po `mix ecto.migrate`.
- Rollback = `mix ecto.rollback` (drop tables) + zrušení router záznamů. Žádný data-loss mimo Blackboard.

---

## 9. Reference

- `BLACKBOARD_BASELINE_REPORT.md` — Phase 0
- `BLACKBOARD_API_CONTRACT.md` — Phase 1 sister doc, kanonický API
- `apps/prismatic/lib/prismatic/decision_pipeline.ex` — integration target
- `apps/prismatic_dd/lib/prismatic_dd/case.ex` — case binding target
