# Blackboard — API Contract

**Phase 1 deliverable**
**Authority**: stable v1 contract; breaking changes vyžadují bump na v2

---

## 1. Návratový kontrakt

Každá public funkce v `Prismatic.Blackboard` vrací:
- `{:ok, value}` na úspěch
- `{:error, reason}` na selhání

Žádné raise. Žádné `nil`. Žádné `false` jako error sentinel.

`reason` je vždy atom z whitelistu: `:not_found`, `:invalid_attrs`, `:unauthorized`, `:stale_sequence`, `:store_unavailable`, `:conflict_unresolvable`, `:invalid_actor`, `:idempotency_mismatch` — nebo Ecto.Changeset pro validation errors.

---

## 2. Public API surface

### `create_board(attrs, opts \\ [])`

Vytvoří nový board.

```elixir
@spec create_board(map(), keyword()) :: {:ok, Board.t()} | {:error, reason()}
```

`attrs`:
- `:name` (required) — String
- `:workspace` (default `"general"`) — `"dd"|"osint"|"decision"|"general"`
- `:case_id` (optional) — String, DD case date-slug ID
- `:metadata` (default `%{}`) — map

`opts`:
- `:actor` (default `%{kind: :system}`) — provenance pro initial event

Side effects: zapíše `:board_created` event, broadcast na `blackboard:lobby`.

### `get_board(board_id, opts \\ [])`

Načte board + nejčerstvější snapshot.

```elixir
@spec get_board(Ecto.UUID.t(), keyword()) ::
        {:ok, %{board: Board.t(), snapshot: Snapshot.t() | nil}}
        | {:error, :not_found}
```

`opts`:
- `:include_snapshot` (default true)
- `:project_to_now` (default true) — pokud má snapshot stale events, doprojektuje

### `list_boards(filters \\ %{}, opts \\ [])`

```elixir
@spec list_boards(map(), keyword()) ::
        {:ok, [Board.t()], %{has_more: boolean(), next_cursor: String.t() | nil}}
```

`filters`:
- `:case_id`, `:workspace`, `:status`, `:name_prefix`

`opts`:
- `:limit` (default 25, max 200), `:offset` (default 0), `:order_by` (`:updated_at` default)

### `append_entry(board_id, attrs, opts \\ [])`

```elixir
@spec append_entry(Ecto.UUID.t(), map(), keyword()) ::
        {:ok, Entry.t()} | {:error, reason() | Ecto.Changeset.t()}
```

`attrs`:
- `:type` (required) — atom z entry type whitelistu
- `:body` (required) — map validovaný per type
- `:confidence` (optional) — float 0.0..1.0
- `:provenance` (default `%{}`) — `{agent_id, model, run_id, trace_id, source_refs}`
- `:parent_entry_id` (optional)

`opts`:
- `:actor` (default `%{kind: :system}`)
- `:idempotency_key` (optional) — pokud existuje, dedup
- `:expected_sequence` (optional) — optimistic concurrency
- `:detect_conflicts` (default true)

Side effects: insert entry + insert event(s) + optional conflict entries; broadcast.

### `update_entry(board_id, entry_id, attrs, opts \\ [])`

```elixir
@spec update_entry(Ecto.UUID.t(), Ecto.UUID.t(), map(), keyword()) ::
        {:ok, Entry.t()} | {:error, reason() | Ecto.Changeset.t()}
```

Update povolený jen pro: `:body`, `:confidence`, `:provenance`. Status změny jdou přes `resolve_entry/4`.

### `resolve_entry(board_id, entry_id, resolution, opts \\ [])`

```elixir
@spec resolve_entry(Ecto.UUID.t(), Ecto.UUID.t(), map(), keyword()) ::
        {:ok, Entry.t()} | {:error, reason()}
```

`resolution`:
- `:status` (required) — `:resolved | :superseded | :rejected`
- `:reason` (required) — String
- `:replacement_entry_id` (optional)

### `append_event(board_id, event, opts \\ [])`

Low-level escape hatch pro custom event types (e.g. `:custom_audit`). Většina volajících by měla používat `append_entry`.

```elixir
@spec append_event(Ecto.UUID.t(), map(), keyword()) ::
        {:ok, Event.t()} | {:error, reason()}
```

### `snapshot(board_id, opts \\ [])`

Vynutí vytvoření snapshotu now.

```elixir
@spec snapshot(Ecto.UUID.t(), keyword()) ::
        {:ok, Snapshot.t()} | {:error, :not_found}
```

### `subscribe(board_id)` / `unsubscribe(board_id)`

LiveView/process-level PubSub helpery.

```elixir
@spec subscribe(Ecto.UUID.t()) :: :ok | {:error, term()}
@spec unsubscribe(Ecto.UUID.t()) :: :ok
```

Topic: `"blackboard:#{board_id}"`. Messages:
- `{:board_updated, %Board{}}`
- `{:entry_appended, %Entry{}}`
- `{:entry_updated, %Entry{}}`
- `{:entry_resolved, %Entry{}}`
- `{:conflict_detected, %Entry{}}`
- `{:snapshot_created, %Snapshot{}}`

### `list_entries(board_id, filters \\ %{}, opts \\ [])`

```elixir
@spec list_entries(Ecto.UUID.t(), map(), keyword()) ::
        {:ok, [Entry.t()], pagination_meta()}
```

`filters`: `:type`, `:status`, `:actor_kind`, `:since`, `:until`, `:parent_entry_id`
`opts`: `:limit` (default 50, max 500), `:offset`, `:order_by` (default `:inserted_at`, `:desc`)

### `list_events(board_id, filters \\ %{}, opts \\ [])`

```elixir
@spec list_events(Ecto.UUID.t(), map(), keyword()) ::
        {:ok, [Event.t()], pagination_meta()}
```

`filters`: `:type`, `:actor_kind`, `:since_sequence`, `:until_sequence`
`opts`: `:limit`, `:offset`, `:order_by` (default `:sequence`, `:asc`)

### `detect_conflicts(board_id, opts \\ [])`

Vynutí scan všech open entries. Vrací list nově vytvořených conflict entries (může být prázdný).

```elixir
@spec detect_conflicts(Ecto.UUID.t(), keyword()) ::
        {:ok, [Entry.t()]} | {:error, :not_found}
```

### `attach_to_case(board_id, case_id, opts \\ [])`

```elixir
@spec attach_to_case(Ecto.UUID.t(), String.t(), keyword()) ::
        {:ok, Board.t()} | {:error, reason()}
```

Side effect: zapíše `:board_attached_to_case` event.

### `replay(board_id)` (debugging utility)

```elixir
@spec replay(Ecto.UUID.t()) :: {:ok, map()} | {:error, :not_found}
```

Načte všechny eventy a projektuje stav. Užívá se v testech a pro recovery.

### `archive(board_id, opts \\ [])`

```elixir
@spec archive(Ecto.UUID.t(), keyword()) ::
        {:ok, Board.t()} | {:error, reason()}
```

Side effect: status → `:archived`, vytvoří final snapshot, broadcast `:board_archived`.

---

## 3. Telemetry events

Všechny eventy mají namespace `[:prismatic, :blackboard, ...]`.

| Event | Measurements | Metadata |
|-------|--------------|----------|
| `[:prismatic, :blackboard, :board, :created]` | `%{count: 1}` | `%{board_id, actor_kind, workspace, case_id}` |
| `[:prismatic, :blackboard, :entry, :appended]` | `%{count: 1, body_bytes: integer()}` | `%{board_id, entry_id, entry_type, actor_kind}` |
| `[:prismatic, :blackboard, :entry, :updated]` | `%{count: 1}` | `%{board_id, entry_id, entry_type}` |
| `[:prismatic, :blackboard, :entry, :resolved]` | `%{count: 1}` | `%{board_id, entry_id, resolution_status}` |
| `[:prismatic, :blackboard, :event, :appended]` | `%{count: 1}` | `%{board_id, event_type, actor_kind}` |
| `[:prismatic, :blackboard, :snapshot, :created]` | `%{count: 1, sequence: integer()}` | `%{board_id, health_score}` |
| `[:prismatic, :blackboard, :conflict, :detected]` | `%{count: integer()}` | `%{board_id, between_count}` |
| `[:prismatic, :blackboard, :conflict, :resolved]` | `%{count: 1}` | `%{board_id, conflict_entry_id}` |
| `[:prismatic, :blackboard, :store, :error]` | `%{count: 1}` | `%{operation, reason}` |

---

## 4. PubSub topic conventions

| Topic | Messages |
|-------|----------|
| `"blackboard:lobby"` | `{:board_created, %Board{}}` |
| `"blackboard:#{board_id}"` | board-specific updates per § 2 subscribe |
| `"blackboard:case:#{case_id}"` | `{:board_attached_to_case, %Board{}}`, `{:board_archived, %Board{}}` |

---

## 5. REST API surface (Phase 6)

Base: `/api/v1/blackboards`. Auth: existing `PrismaticWeb.Auth.API` pipeline + capability `:read_dashboards` / `:write_reports` per Authorization rules.

| Verb | Path | Action |
|------|------|--------|
| GET | `/api/v1/blackboards` | list (filters: case_id, workspace, status) |
| POST | `/api/v1/blackboards` | create |
| GET | `/api/v1/blackboards/:id` | get_board with snapshot |
| GET | `/api/v1/blackboards/:id/entries` | list_entries |
| POST | `/api/v1/blackboards/:id/entries` | append_entry |
| GET | `/api/v1/blackboards/:id/events` | list_events |
| POST | `/api/v1/blackboards/:id/conflicts/:conflict_entry_id/resolve` | resolve_entry on conflict |
| POST | `/api/v1/blackboards/:id/archive` | archive |

**Response envelope**:
```json
{
  "data": { ... },
  "meta": { "request_id": "uuid", "timestamp": "..." }
}
```

**Error envelope**:
```json
{
  "error": {
    "code": "invalid_attrs",
    "message": "Body field 'statement' is required",
    "details": { ... }
  },
  "meta": { ... }
}
```

---

## 6. Validation & invariants (testovatelné)

1. `Entry.body` je validován per `Entry.type` přes Ecto changeset.
2. `Event.sequence` je strictly monotonic per `board_id` (DB constraint via PARTITION BY board_id sequence).
3. Idempotency: ekvivalence `append_entry/3` se stejným `idempotency_key` na stejném boardu = identický return.
4. `replay/1` ≡ projection ze snapshotu + následné události.
5. `:resolved` entry nepřijímá další `update_entry` (jen `resolve_entry` revertem).
6. `:conflict` entry vzniká pouze ze `ConflictDetector`, ne přímo přes API.
7. Pro každou public operaci s mutací: emituje se telemetry + broadcast PubSub.

---

## 7. Stability promise

- v1 facade je stable; změny minor (přidávání keys do return mapy) → backward compatible.
- Major bump (změna návratových tvarů, removal of fields) → nová `Prismatic.Blackboard.V2`.
- Schema migrace jsou aditivní; sloupce nejsou drop-pováné v jedné release session.
