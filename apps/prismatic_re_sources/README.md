# Aplikace prismatic_re_sources — Zdroje realitních tržních dat (Prismatic RE Sources)

[![Status](https://img.shields.io/badge/status-Production-green.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.17+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Domain](https://img.shields.io/badge/Domain-real%20estate-blue.svg)]()

## 🇨🇿 Manažerské shrnutí

Aplikace `prismatic_re_sources` poskytuje **pluggable konektory na externí realitní tržní data** pro pilíř Prismatic DD (rezidenční RE). Slouží jako zdroj *externích tržních signálů* — nabídkových cen, srovnatelných inzerátů a oblastní statistiky — které během due diligence auditují předpoklady Business Planu o ceně pozemků a prodejní ceně.

Aplikace je úmyslně malá a stavově prázdná: jednotlivé zdroje jsou bezstavové HTTP klienty (Tesla + hackney connection pool), takže supervizní strom startuje s prázdným seznamem child procesů. První a referenční implementací je `PrismaticReSources.Sreality` — konektor na živý veřejný JSON endpoint `sreality.cz/api/v1/estates/search`, který vrací inzeráty kolem lokality projektu, normalizuje je do tvaru `MarketObservation` a agreguje do statistik ceny za m².

Dvě řídící zásady (genesis doktrína) určují chování celé aplikace: **fail-closed** (při jakékoli chybě fetchování/parsování zdroj vrací `{:error, reason}` a nikdy nevymyslí cenu, aby zaplnil mezeru) a **asking-price honesty** (Sreality uvádí *nabídkové* ceny, nikoli realizované transakce — každá observace nese `price_kind: :asking` a epistemologie zdroje záměrně biasuje směrem k nadhodnocení, aby ji downstream scoring mohl diskontovat). Všechny částky jsou v CZK.

**Real-estate source adapters — pluggable external market-signal connectors (Sreality.cz) feeding the Prismatic DD residential RE audit pipeline.**

## Navigation

| Link | Description |
|------|-------------|
| [Apps Overview](../README.md) | All applications |
| [Platform Root](../../README.md) | Main documentation |
| [Prismatic DD](../prismatic_dd/README.md) | Due Diligence platform (consumer) |
| [Prismatic OSINT Core](../prismatic_osint_core/README.md) | Source behaviour definition |
| [AIAD Standard](../../.aiad/README.md) | AI-Assisted Development |

---

## Overview

`prismatic_re_sources` hosts the real-estate market-data connectors used by the
Prismatic DD residential RE pillar. Each connector pulls *external market
signals* — asking prices, comparable listings, area statistics — that audit a
Business Plan's land/sale-price assumptions during due diligence.

Every source implements the `PrismaticOsintCore.Behaviours.Source` behaviour and
returns either `{:ok, _}` or `{:error, reason}`. Sources are stateless HTTP
clients, so the OTP application supervises an empty child list; should a future
source need a rate-limiter `GenServer` or a cache, it is added to the supervision
tree at that point.

### Key Features

| Feature | Description | Status |
|---------|-------------|--------|
| Sreality connector | Live `/api/v1/estates/search` JSON listings, client-side haversine radius filter | Implemented |
| Market observations | Listings normalized to `MarketObservation`-shaped maps (CZK/m²) | Implemented |
| Price statistics | Per-m² aggregates (median, percentiles) over filtered observations | Implemented |
| Source profile | 7-dimension reliability profile biased for asking-price overstatement | Implemented |
| Fail-closed semantics | Soft errors (HTTP 200 with in-body `status_code: 500`) surface as `{:error, _}` | Implemented |
| Pluggable registry | `PrismaticReSources.sources/0` enumerates registered source modules | Implemented |

## Architecture

```
lib/
├── prismatic_re_sources.ex            # Facade: sources/0 registry of source modules
└── prismatic_re_sources/
    ├── application.ex                 # OTP Application (empty child list — stateless sources)
    └── sreality.ex                    # Sreality.cz /api/v1 connector (Source behaviour)
```

### Supervision Tree

```
PrismaticReSources.Application
└── PrismaticReSources.Supervisor (:one_for_one)
    └── (no children — sources are stateless HTTP clients)
```

The empty child list is intentional. The connectors hold no long-running process
state; they issue HTTP requests on demand via the Tesla/hackney connection pool.

### Source Behaviour Contract

Each source implements `PrismaticOsintCore.Behaviours.Source`:

| Callback | Purpose |
|----------|---------|
| `search/2` | Query listings for a segment |
| `get_details/2` | Fetch a single listing by source id |
| `health_check/0` | Probe endpoint health (distinguishes empty-because-error from empty-because-no-listings) |
| `rate_limit_info/0` | Report current rate-limit status |

`Sreality` also exposes domain helpers beyond the behaviour: `observations/1`
(normalized market observations), `price_statistics/1` (per-m² aggregates), and
`source_profile/0` (reliability/bias profile).

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_re_sources, in_umbrella: true}
```

### List registered sources

```elixir
PrismaticReSources.sources()
# => [PrismaticReSources.Sreality]
```

### Fetch market observations

```elixir
alias PrismaticReSources.Sreality

# Listings within 10 km of the project centroid, normalized to CZK/m².
{:ok, observations} = Sreality.observations(radius_km: 10, max_pages: 5)

# Deterministic timestamp for reproducible audits.
{:ok, observations} = Sreality.observations(observed_at: ~U[2026-06-16 12:00:00Z])

# Per-m² price aggregates over the filtered observations.
{:ok, stats} = Sreality.price_statistics(radius_km: 10)
```

### Health check (fail-closed)

```elixir
case PrismaticReSources.Sreality.health_check() do
  :ok -> :endpoint_healthy
  {:error, :empty_or_degraded} -> :no_usable_data
  {:error, {:api_status, code, message}} -> {:soft_error, code, message}
end
```

## Configuration

```elixir
# Override the Sreality base URL (used by tests to redirect at a bypass server;
# the live default endpoint is otherwise used unchanged).
config :prismatic_re_sources, :sreality_base_url, "http://localhost:4040/search"
```

## Dependencies

| Package | Purpose |
|---------|---------|
| `prismatic_osint_core` | `Source` behaviour implemented by every connector (umbrella) |
| `tesla` ~> 1.8 | HTTP client |
| `hackney` ~> 1.18 | HTTP connection pool adapter |
| `jason` ~> 1.4 | JSON decoding |
| `bypass` ~> 2.1 | HTTP mocking (test only) |

## Testing

```bash
# Run all tests for this app
mix test apps/prismatic_re_sources

# Run the Sreality connector regression suite
mix test apps/prismatic_re_sources/test/prismatic_re_sources/sreality_test.exs

# Quality checks
mix compile --warnings-as-errors --force
mix credo --strict
```

The Sreality suite mocks HTTP with `bypass` and redirects the connector's base
URL via the `:sreality_base_url` app-env override. Its guiding invariant is
**empty-because-error ≠ empty-because-no-listings**: a soft error must surface as
`{:error, _}`, never as a silent `{:ok, []}` that downstream reads as "no
competition".

## Doctrine Compliance

- **Fail-closed** — any fetch/parse failure returns `{:error, reason}`; no fabricated prices
- **Asking-price honesty** — observations carry `price_kind: :asking`; profile biases toward overstatement
- **Evidence-based** — all numbers trace back to a fetched listing; nothing is invented
- **CZK throughout** — every monetary value is in Czech koruna

---

| Navigation | Link |
|------------|------|
| Platform Documentation | [../../CLAUDE.md](../../CLAUDE.md) |
| Prismatic DD (consumer) | [../prismatic_dd/README.md](../prismatic_dd/README.md) |
| OSINT Core (behaviour) | [../prismatic_osint_core/README.md](../prismatic_osint_core/README.md) |
| AIAD Standard | [../../.aiad/README.md](../../.aiad/README.md) |

---

**Built with Elixir/OTP** | **Fail-Closed Market Signals** | **Production Ready**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
