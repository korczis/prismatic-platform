# PrismaticFlatzone

> 🇨🇿 **Účel**: Read-only most z Prismatic Platform do Flat Zone Studio reportů
> (`api.flatzone.cz/graphql`). Slouží AI prodejním agentům klienta
> Nový Zeleneč a.s. (rezidenční development Praha-východ) ke čtení tržních
> srovnávacích dat — nabízené jednotky, prodané jednotky, vývoj cen.

## Status

⚠️ **Fáze rozpracovanosti**: skeleton + Cache implementováno (Phase 1, 4).
Phases 2 (Client), 3 (Reports + DataUrlFetcher), 5 (RefreshWorker), 6 (Tool),
7 (DDBridge), 8 (E2E test) v plánu.

⚠️ **Auth blokující**: API klíč ani auth flow nejsou potvrzeny. Schéma docs
indikuje JWT z `login` mutace (Studio credentials). Viz Q1 v project task
listu.

## Architektura

```
PrismaticFlatzone (facade)
├── Application (supervision tree)
├── Cache (ETS, O(1) read, TTL eviction)         [DONE]
├── Client                                        [TODO Phase 2]
│   ├── HttpBehaviour
│   ├── HttpDefault (Req + Bearer JWT)
│   └── HttpMock (test fixtures)
├── Reports (orchestration pipeline)              [TODO Phase 3]
├── DataUrlFetcher (signed URL → JSON/CSV)        [TODO Phase 3]
├── RefreshWorker (Oban periodic refresh)         [TODO Phase 5]
├── Tool (AI agent surface, OSINT registry)       [TODO Phase 6]
├── DDBridge (NZ entity enrichment)               [TODO Phase 7]
└── Telemetry                                     [TODO Phase 2]
```

## Configuration

Set in `config/runtime.exs`:

```elixir
config :prismatic_flatzone,
  api_token:           System.get_env("FLATZONE_API_TOKEN"),
  base_url:            System.get_env("FLATZONE_BASE_URL", "https://api.flatzone.cz"),
  graphql_path:        "/graphql",
  timeout_ms:          15_000,
  cache_ttl_ms:        300_000,
  refresh_interval_ms: 300_000,
  report_ids:          System.get_env("FLATZONE_REPORT_IDS", "") |> String.split(",", trim: true),
  http_client:         PrismaticFlatzone.Client.HttpDefault
```

> 🔐 **SEAL pillar**: `FLATZONE_API_TOKEN` se NIKDY nehardkóduje. Required v
> produkčním prostředí — `runtime.exs` raise pokud nil v `config_env() == :prod`.

## Workflow

1. Operátor (uživatel `korcak@REDACTED` / `nakladal@REDACTED` / `karel@arkadialabs.io`)
   připraví report v UI Studia → URL `studio.flatzone.cz/reports/{reportId}`.
2. `reportId` se přidá do env `FLATZONE_REPORT_IDS` (CSV).
3. `RefreshWorker` Oban job každých `refresh_interval_ms` zavolá GraphQL
   `report(id) { lastRun { ... } }`, získá `dataUrl` per komponentu,
   stáhne raw payload, parsuje, uloží do `Cache`.
4. AI agent skrze `Tool.execute/1` (Nexus tool registry self-registration)
   vrátí market data sub-millisekundově z ETS.

## Parent links

- [📊 Core Platform](../../.claude/modules/core/core-platform.md)
- [🤖 Agent Hub](../../AGENTS.md)
- [📋 CLAUDE.md (root)](../../CLAUDE.md) — 19-pillar doctrine
- [📦 prismatic_dd](../prismatic_dd/) — DD bridge consumer
- [📦 prismatic_nexus](../prismatic_nexus/) — tool registry consumer

## Doctrine compliance

| Pillar | Status | How |
|--------|--------|-----|
| **ZERO** | ✅ | No bare rescue, no `String.to_atom/1`, structured `{:ok,_}`/`{:error,_}` tuples |
| **SEAL** | ✅ | Token via env var only, no hardcoded secrets |
| **PERF** | ✅ | ETS read O(1), Oban-bounded refresh, no unbounded fetches |
| **DOCS** | ✅ | `@moduledoc` + `@doc` + `@spec` on all public functions |
| **TACH** | 🚧 | Cache test file exists; Client/Reports/Tool tests come with each phase |
| **CZE** | ✅ | CZ headlines + EN technical body in module docs |
| **RDME** | ✅ | This file with parent navigation links |
| **OTEL** | 🚧 | Telemetry events come with Phase 2 (Client) |

## Tests

```bash
# Z umbrella kořene:
mix test apps/prismatic_flatzone/test
```

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`config/`](./config/README.md)

## Related Applications


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Mix.Tasks.Flatzone.Bootstrap`
- `Mix.Tasks.Flatzone.TestConnection`
- `PrismaticFlatzone`
- `PrismaticFlatzone.Application`
- `PrismaticFlatzone.AuthManager`
- `PrismaticFlatzone.Cache`
- `PrismaticFlatzone.Client`
- `PrismaticFlatzone.Client.HttpBehaviour`
- `PrismaticFlatzone.Client.HttpDefault`
- `PrismaticFlatzone.Client.HttpMock`
- `PrismaticFlatzone.DDBridge`
- `PrismaticFlatzone.DataUrlFetcher`
- `PrismaticFlatzone.RefreshWorker`
- `PrismaticFlatzone.Reports`
- `PrismaticFlatzone.Telemetry`
- `PrismaticFlatzone.Tool`
- `State`
<!-- /RDME:MODULE-INDEX -->
