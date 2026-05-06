# Blackboard — Baseline Report

**Phase 0 deliverable**
**Date**: 2026-05-06
**Author**: orchestration mission, Refs #blackboard-r1
**Source**: 4 paralelní baseline agenty (prismatic_blackboard audit, prismatic_dd map, persistence/runtime map, prismatic_web/agent runtime map)

---

## 1. Manažerské shrnutí

Mise požaduje **production-grade event-sourced koordinační substrate** s `Board → Entry → Event → Snapshot → Conflict → Subscription` modelem, append-only audit log, deterministickou projekcí, Postgres perzistencí, real-time PubSub, polished LiveView UI, REST API a integrací s DD case workflow.

**Klíčové zjištění**: V repu už existuje `apps/prismatic_blackboard/` jako produkčně-kvalitní **knowledge frame store** (5-tier ETS biological memory, MongoDB-style query builder, distributed CRDT sync, circuit breaker). Nicméně **toto je jiný koncept** — frame KV s kategorizací do hot/warm/cold/pattern/stats vrstev, nikoli event-sourced workspace s entry typology (claim / evidence / hypothesis / task / decision / conflict / signal / observation / artifact).

**Doporučení**: nový subsystém založit jako **`Prismatic.Blackboard.*` v `apps/prismatic/lib/prismatic/blackboard/`** (per spec preference), s migracemi v `apps/prismatic/priv/repo/migrations/`. Existující `PrismaticBlackboard.*` ponechat netknutý jako komplementární frame-store (mají ho jako dep `prismatic_prisc`, `prismatic_algorithms`, `prismatic_osint_sources`, `prismatic_3nl`, `prismatic_bifurcation`). Oba systémy koexistují s odlišnou sémantikou:

| Aspekt | Existující `PrismaticBlackboard` (frame store) | Nový `Prismatic.Blackboard` (workspace) |
|--------|-----------------------------------------------|----------------------------------------|
| Primární model | knowledge frame (KV s tier) | board → entries → events → snapshots |
| Persistence | ephemeral ETS + opt-in snapshots | Postgres-first + ETS read cache |
| Query | MongoDB-style builder | Ecto + idiomatic filters |
| Lifecycle | breathing tiers (hot→warm→cold) | open → resolved/archived |
| Conflict detection | CRDT vector clocks | type-aware (contradictory claims) |
| Use case | knowledge sources, MCP-style memory | DD case coordination, agent reasoning |

---

## 2. Inventory — co existuje TEĎ

### 2.1 `apps/prismatic_blackboard/` (frame store, koexistuje)

**Status**: production-grade. ~5500 LOC napříč 17 moduly + 17 testovacích souborů (4 integration + 2 unit + 11 property).

**Hlavní moduly** (citace per agent audit):
- `PrismaticBlackboard` (247 LOC) — facade s circuit breaker + telemetry
- `PrismaticBlackboard.Memory` (550 LOC) — 5-tier ETS GenServer, breathing cycles, age-based eviction
- `PrismaticBlackboard.Query.Builder` (1216 LOC) — MongoDB-inspired fluent builder, 12+ operators
- `PrismaticBlackboard.Query.Executor` (468 LOC) — parallel/sequential/adaptive strategies
- `PrismaticBlackboard.Query.Optimizer` (636 LOC) — query plan generation
- `PrismaticBlackboard.Distributed` (827 LOC) — vector clocks, CRDT-merge, partition detection
- `PrismaticBlackboard.Coordination` (956 LOC) — knowledge source orchestration
- `PrismaticBlackboard.Persistence` (593 LOC) — opt-in WAL + snapshots (binary format, no Ecto)
- `PrismaticBlackboard.HealthCheck`, `Telemetry`, `ProductionErrorHandling` — production discipline

**LiveViews už existují**: `BlackboardLive` (2125 LOC, 8 sub-tabs), `BlackboardFramesLive`, `BlackboardDocsLive`, `KernelBlackboardLive`, `Mcp.BlackboardLive`. REST API: `MCPBlackboardController` (407 LOC) → `/api/mcp/blackboard/*`.

**Co tomu chybí pro spec**:
- žádný event log (Persistence je stav-snapshot, ne event-sourcing)
- žádné `Entry` typy (claim/evidence/hypothesis/task/decision)
- žádný conflict detector pro contradictory claims
- žádná Ecto schema, žádné migrace
- žádná case binding

### 2.2 `apps/prismatic_dd/` (DD case workflow)

**Case ID**: date-slug (`2026-05-06-case-name`), **NE UUID**. Dopad: nový Blackboard musí podporovat string-typed `case_id`, ne čistý UUID.

**Klíčové struktury**:
- `Prismatic.DD.Case` — id, name, status (`:draft|:active|:review|:closed|:archived`), risk_level (`:unknown|:low|:medium|:high|:critical`), entity_ids list (FK strings, NE Ecto assoc)
- `Prismatic.DD.Entity.Entity` — type, identifiers, attributes, documents, analysis
- `Prismatic.DD.Evidence` — 8 categories × 4 directions × reliability score
- `Prismatic.DD.Decision` — deterministic fingerprinting + scoring rule

**Routes** (28 pod `/hub/dd/*`):
- canonical case detail: `/hub/dd/cases/:id` → `DD.CasesLiveNew, :show`
- investigation: `/hub/dd/cases/:case_id/investigate` → `DD.InvestigateLive`
- volný slot pro: **`/hub/dd/cases/:case_id/blackboard`**

**Telemetry**: DD postrádá explicit telemetry events (gap identified — viz Phase 8).
**PubSub**: existující topic pattern `dd:case:{case_id}` lze rozšířit na `blackboard:{board_id}`.

### 2.3 Persistence & runtime patterns

**Single Repo**: `Prismatic.Repo` (Postgres + PostGIS, `apps/prismatic/lib/prismatic/repo.ex`).
**Migrace**: `apps/prismatic/priv/repo/migrations/` — 14-digit timestamp (`YYYYMMDDhhmmss_description.exs`). Poslední migrace: `20260505153231`.
**Schema konvence**: UUID primary keys (`Ecto.UUID`), `:utc_datetime` truncated to `:second`, JSONB jako `:map`, GIN indexy pro arrays/JSONB, `timestamps()` macro.
**PubSub**: `Phoenix.PubSub` jménem `Prismatic.PubSub`, topic pattern `"domain:entity:id"`.
**Telemetry**: `:telemetry.execute(event_name, measurements, metadata)`, central `prismatic_telemetry` app.
**Authorization**: `PrismaticWeb.Security.Authorization` capability-based (`:admin`/`:analyst`/`:viewer`/`:guest`), `current_user` v `conn.assigns`.
**Idempotency**: žádná centralizovaná infrastruktura. EventBus (agents) má random UUID per event; chybí idempotency_key. **Nový Blackboard zavádí idempotency_key jako first-class field**.

**Existující event-like patterns**:
- `PrismaticAgents.Integration.EventBus` — ETS-based event distribution (in-memory, ne durable)
- `Prismatic.Investigations.IRResult` — append-only artefakty per run
- Žádný full event-sourcing pattern dosud → Blackboard bude první.

### 2.4 Web UI & agent runtime

**Routes pod `live_session :hub`** (root layout `:root` + `PrismaticWeb.Auth` + `BreadcrumbHook`). Slot pro Blackboard — uvnitř `scope "/hub"` block (`apps/prismatic_web/lib/prismatic_web/router.ex:555`).

**Hotové primitives** (vše Tailwind+Flowbite, dark mode `bg-gray-950`):
- `PrismaticWeb.Components.PageHeader` — title + subtitle + breadcrumb_items + actions slot
- `PrismaticWeb.Components.Tabs` (`tab_nav` + `tab_nav_links`) — 2 varianty
- `PrismaticWeb.Components.UnifiedTable` — list + filter toolbar + pagination + sidebar layout
- `PrismaticWeb.Components.Density` — 3 levels (`:comfortable`/`:default`/`:compact`)
- `PrismaticWeb.Components.PrismaticLayout` — 5 primitives (`inner_container/section/metadata_bar/cta_group/card`), 6 container variants (`:app` pro hub-default)
- `PrismaticWeb.Components.SidebarComponents` — sidebar dropdown/section/link

**Decision pipeline existuje**: `Prismatic.DecisionPipeline.run/1` — 6-stage (Normalize → Features → Reasoning → Uncertainty → Synthesizer → Explanation), produces `%Prismatic.Decision{}` s confidence, decision, explanation. **Blackboard.Entry typu `:decision` může referencovat `decision_id` z této pipeline pro full audit trail.**

**Agent runtime**: `PrismaticAgents.Runtime.Agent` GenServer s lifecycle (`:idle/:busy/:error/:stopped`), `task_count`, `success_count`, telemetry `[:prismatic_agents, :task, :stop]`. Provenance metadata (agent_id, model, confidence) se aktuálně emituje skrz telemetry, ne perzistuje. **Blackboard.Entry zavádí trvalou provenance jako first-class.**

---

## 3. Gap analýza

| Požadavek spec | Existující stav | Gap | Řešení |
|----------------|----------------|-----|--------|
| Event-sourced board model | žádný | full | nový subsystém |
| Entry typology (10 typů) | žádný | full | nový schema + enum |
| Append-only event log | částečný (IRResult) | doplnit | nová tabulka `blackboard_events` |
| Conflict detection (contradictory claims) | částečný (CRDT v frame store) | jiný kontext | nový `ConflictDetector` |
| DD case binding | žádný formal | full | nová tabulka `case_id` na board |
| Idempotency keys | žádný platform-wide | full | sloupec `idempotency_key` |
| LiveView UI (10 tabs) | žádný pro tento model | full | nový `BlackboardLive` v DD scope |
| REST API | existuje pro frame store | jiný kontext | nový `BoardController` |
| Telemetry events | žádný pro Blackboard board model | full | `[:prismatic, :blackboard, *]` |
| OTP supervision | máme pattern | aplikovat | `Prismatic.Blackboard.Supervisor` |
| Phoenix.PubSub | hotová instance `Prismatic.PubSub` | reuse | topic `blackboard:{board_id}` |
| Tests (unit/integration/LiveView) | máme patterny | aplikovat | nový test tree |

---

## 4. Risk register

1. **Risk: Konflikt názvosloví s `PrismaticBlackboard`**
   *Mitigace*: nový namespace `Prismatic.Blackboard.*` (s tečkou) versus existující `PrismaticBlackboard.*` (bez tečky). Elixir to bezpečně rozliší. Public facade `Prismatic.Blackboard` je jiné jméno než `PrismaticBlackboard`.

2. **Risk: DD Case ID je date-slug, ne UUID**
   *Mitigace*: `case_id` na boardu jako `:string` se VARCHAR(255), index, žádný FK constraint (DD case data nejsou v Postgresu canonickém Repo).

3. **Risk: existují routes `/blackboard/*` (frame store)**
   *Mitigace*: nový event-sourced UI dostane `/hub/dd/blackboard*` (DD scoped) + `/hub/dd/cases/:case_id/blackboard` per spec. Frame store ponechat na neprefixovaných cestách.

4. **Risk: code reloader disabled v dev (memory pattern)**
   *Mitigace*: testovat přes `MIX_ENV=test mix test ...` (separátní `_build/test/` dir), prod-grade compile před commitem.

5. **Risk: spec rozsah je obrovský pro single session**
   *Mitigace*: prioritizovat skutečně funkční backbone (Phase 0-3 + 5 + 7 fokusové) nad rozšířenou plochou se stuby. Zbytek (Phase 4 DD UI link, Phase 6 API, Phase 8 plné dashboard hooks) jako follow-up s explicit "Known limitations" v final reportu.

6. **Risk: Idempotency_key jako unique constraint**
   *Mitigace*: `unique_index(:blackboard_entries, [:board_id, :idempotency_key], where: "idempotency_key IS NOT NULL")` — partial unique index toleruje NULL pro entries bez explicit key.

---

## 5. Chosen integration points

| Co | Kde | Proč |
|----|-----|------|
| Core moduly | `apps/prismatic/lib/prismatic/blackboard/` | spec preference, používá Prismatic.Repo |
| Migrace | `apps/prismatic/priv/repo/migrations/` | jediný canonical Repo |
| Public facade | `Prismatic.Blackboard` | spec API |
| Schemas | `Prismatic.Blackboard.Schemas.{Board,Entry,Event,Snapshot,Subscription}` | Ecto convention |
| Store behaviour | `Prismatic.Blackboard.Store` | spec API |
| Stores | `Prismatic.Blackboard.Store.{Ecto,ETS,Composite}` | spec; Ecto je default v prod |
| Projector | `Prismatic.Blackboard.Projector` | event-to-state reducer |
| ConflictDetector | `Prismatic.Blackboard.ConflictDetector` | type-aware |
| Supervisor | `Prismatic.Blackboard.Supervisor` | OTP |
| PubSub | `Phoenix.PubSub.broadcast(Prismatic.PubSub, "blackboard:#{id}", msg)` | reuse instance |
| Telemetry | `[:prismatic, :blackboard, *]` | spec |
| LiveView | `apps/prismatic_web/lib/prismatic_web/live/blackboard/` | nový namespace, ne kolize s existujícím `live/blackboard_live.ex` |
| Routes | inside `live_session :hub` v `scope "/hub"` | DD-related, hub-authenticated |
| API | `apps/prismatic_web/lib/prismatic_web/controllers/api/blackboard_controller.ex` | reuse `PrismaticWeb.Security.Authorization` |
| Tests | `apps/prismatic/test/prismatic/blackboard/` + `apps/prismatic_web/test/.../live/blackboard/` | shared test patterns |

---

## 6. Verdict

**Postavit**, **nedoplnit existující frame store**. Důvody:
1. Sémantika je odlišná (event log vs frame KV).
2. Existující `PrismaticBlackboard` má 6 závislých umbrella aplikací → změna API by způsobila cascading breakage.
3. Spec explicitně preferuje `apps/prismatic/lib/prismatic/blackboard/` nebo `apps/prismatic_core/lib/prismatic_core/blackboard/`.
4. Nová implementace bude čistá, testovatelná, idiomatická Elixir/Ecto/Phoenix.
5. Koexistence s rozdílnými prefixy (`Prismatic.Blackboard.*` vs `PrismaticBlackboard.*`) je technicky jednoznačná.

Nejde o "yet another skeleton" — produkujeme reálný backbone který je integrovaný (DD case binding) a otestovaný (unit + LiveView + integration smoke).

---

## 7. Reference

- Audit reportu existujícího prismatic_blackboard: agent A (Phase 0 baseline)
- DD case mapping: agent B
- Persistence/runtime patterns: agent C
- Web UI/agent runtime: agent D
- Existující memory pattern (Build dir, code reloader): `~/.claude/projects/.../memory/MEMORY.md`
