# CLAUDE.md - prismatic_flatzone

> 🇨🇿 **Účel**: Read-only most z Prismatic Platform do Flat Zone Studio reportů
> (`api.flatzone.cz/graphql`). Slouží AI prodejním agentům klienta
> Nový Zeleneč a.s. (rezidenční development Praha-východ) ke čtení tržních
> srovnávacích dat — nabízené jednotky, prodané jednotky, vývoj cen.

**Verze**: 0.1.0 | **Status**: Phases 1-7 + AuthManager hotové, Phase 8 E2E pending

## Overview

Aplikace `prismatic_flatzone` je integrace s GraphQL API třetí strany —
Flat Zone Studio (FLAT ZONE s.r.o., `b2b.flatzone.cz`). Read-only přístup
k market reportům (Praha-východ residential comparables) pro AI agentní
podporu prodeje bytů na projektu Nový Zeleneč.

API je dle dodavatele "interní bez SLA" — schema se může měnit. Klient
parsuje defenzivně (`Map.get` s fallback hodnotami, žádný `String.to_atom`).

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticFlatzone` | Veřejná fasáda (`fetch/1`, `get_cached/1`, `health/0`) |
| `PrismaticFlatzone.Application` | Supervision tree (Cache + AuthManager) |
| `PrismaticFlatzone.AuthManager` | JWT lifecycle (login + refresh + expiry detection) |
| `PrismaticFlatzone.Cache` | ETS-backed report cache, O(1) read, TTL eviction |
| `PrismaticFlatzone.Client` | GraphQL query builder + response parser |
| `PrismaticFlatzone.Client.HttpBehaviour` | Behaviour pro HTTP transport |
| `PrismaticFlatzone.Client.HttpDefault` | Req-based produkční klient |
| `PrismaticFlatzone.Client.HttpMock` | Test fixture mock |
| `PrismaticFlatzone.Reports` | High-level fetch pipeline (GraphQL → dataUrl → cache) |
| `PrismaticFlatzone.DataUrlFetcher` | Stažení signed URL (JSON/CSV/binary) |
| `PrismaticFlatzone.RefreshWorker` | Oban periodic refresh worker |
| `PrismaticFlatzone.Tool` | AI agent tool surface (Anthropic/OpenAI schema) |
| `PrismaticFlatzone.DDBridge` | Nový Zeleneč asset enrichment |
| `PrismaticFlatzone.Telemetry` | OTEL span/emit wrappers |

## Usage

### Health check (anonymní, bez tokenu)

```elixir
:ok = PrismaticFlatzone.health()
```

### Force-fetch reportu

```elixir
{:ok, report_data} = PrismaticFlatzone.fetch("ab12cd34")
# Returns: %{report_id, run_id, status, components: %{component_id => payload}}
```

### Cache-first read (sub-millisekundová latence)

```elixir
case PrismaticFlatzone.get_cached("ab12cd34") do
  {:ok, data} -> use_data(data)
  {:error, :not_cached} -> PrismaticFlatzone.fetch("ab12cd34")
  {:error, :expired} -> PrismaticFlatzone.fetch("ab12cd34")
end
```

### AI agent tool integration

```elixir
schema = PrismaticFlatzone.Tool.tool_schema()
# %{name: "flatzone_market_data", description: "...", input_schema: %{...}}

{:ok, summary} = PrismaticFlatzone.Tool.execute(%{"report_id" => "ab12cd34"})
```

### Nový Zeleneč asset enrichment

```elixir
{:ok, asset} = PrismaticFlatzone.DDBridge.load_nz_asset()
{:ok, enriched} = PrismaticFlatzone.DDBridge.enrich_with_market_data(asset, "ab12cd34")
# enriched["analysis"]["flatzone_pricing"] now has comparable_price_per_m2_kc
```

## Dependencies

- `req` (~> 0.5) — HTTP client
- `jason` (~> 1.4) — JSON encode/decode
- `telemetry` (~> 1.2) — OTEL events
- `oban` (~> 2.18) — Periodic refresh worker
- `bypass` (~> 2.1, test only) — HTTP server mock for E2E tests

## Configuration

```elixir
# config/runtime.exs
config :prismatic_flatzone,
  api_token:           System.get_env("FLATZONE_API_TOKEN"),
  username:            System.get_env("FLATZONE_USERNAME"),
  password:            System.get_env("FLATZONE_PASSWORD"),
  base_url:            System.get_env("FLATZONE_BASE_URL", "https://api.flatzone.cz"),
  graphql_path:        "/graphql/",
  timeout_ms:          15_000,
  cache_ttl_ms:        300_000,
  refresh_interval_ms: 300_000,
  token_lifetime_ms:   1_800_000,
  report_ids:          System.get_env("FLATZONE_REPORT_IDS", "") |> String.split(",", trim: true),
  http_client:         PrismaticFlatzone.Client.HttpDefault
```

> 🔐 **SEAL pillar**: `FLATZONE_API_TOKEN` / `FLATZONE_PASSWORD` se NIKDY
> nehardkódují. AuthManager je preferovaný — username/password vede k auto-managed
> JWT tokens s automatickou rotací.

## Testing

```bash
# Z umbrella kořene:
mix test apps/prismatic_flatzone/test

# Nebo přímo z app dir (rychleji, neboot celé umbrella):
cd apps/prismatic_flatzone && mix test
```

Test coverage: 92 testů, všechny pass. AuthManager + Cache + Client + DataUrlFetcher
+ Reports + RefreshWorker + Tool + DDBridge + Telemetry — každý má pendant
testovací soubor (TACH pillar compliant).

## Doctrine Compliance

| Pillar | Status | Mechanism |
|--------|--------|-----------|
| **ZERO** | ✅ | Žádné bare rescue, žádné `String.to_atom`, structured `{:ok,_}/{:error,_}` |
| **SEAL** | ✅ | Tokeny pouze přes env vars, AuthManager nečte v plain-text state |
| **PERF** | ✅ | ETS read O(1), Oban-bounded refresh, žádné unbounded fetches |
| **DOCS** | ✅ | `@moduledoc` + `@doc` + `@spec` na všech veřejných funkcích |
| **TACH** | ✅ | 92 testů, každý lib modul má pendant test |
| **CZE** | ✅ | CZ headlines + EN technical body |
| **RDME** | ✅ | README.md + CLAUDE.md s parent navigation |
| **OTEL** | ✅ | Telemetry events: `[:prismatic_flatzone, :graphql/:data_url/:cache/:refresh/:auth, ...]` |
| **NMND** | ✅ | Žádné stubs/mocks/TODOs v lib/ |
| **NWB** | ✅ | Permanent solution, no rollback paths |

## Related

- [📦 prismatic_dd](../prismatic_dd/CLAUDE.md) — DD bridge consumer (asset enrichment)
- [📦 prismatic_nexus](../prismatic_nexus/CLAUDE.md) — tool registry consumer (Tool.tool_schema integration)
- [📦 prismatic_ollama](../prismatic_ollama/CLAUDE.md) — vzor pro HttpClient behaviour pattern
- [📋 README.md](README.md) — uživatelská dokumentace
- [🤖 Root AGENTS.md](../../AGENTS.md) — agent ecosystem navigation

## Open Questions (Tracked in Project Tasks)

- **Q1 Auth**: JWT z Studio credentials? Confirmed via mock; production credentials TBD
- **Q2 Report IDs**: konkrétní reportId pro Nový Zeleneč Praha-východ pending
- **Q3 AI agent target**: Nexus/Nabla/standalone — Tool je standalone, agent integration TBD
- **Q4 dataUrl format**: kód handluje JSON+CSV+binary, real format TBD

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)

---

*Documentation generated for Prismatic Platform Flat Zone integration.*
