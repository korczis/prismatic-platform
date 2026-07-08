# Prismatická realitní inteligence

## 🇨🇿 Manažerské shrnutí

`prismatic_property_intelligence` je český systém realitní inteligence pro automatizovaný sběr nemovitostních dat, přístup do katastru nemovitostí a oceňování. Jádrem je přímá integrace s ČÚZK (Český úřad zeměměřický a katastrální) přes `nahlizenidokn.cuzk.cz`, doplněná o aktivní crawler, multimetodické oceňování a verifikaci vlastnictví proti oficiálnímu rejstříku.

Hlavní schopnosti: **Cadastral Registry Access** (přímé čtení z ČÚZK), **Automated Property Crawling** (systematický sběr s inteligentní traversal), **Property Valuation** (porovnávací analýza, lokační prémie, market trend adjustment), **Owner Verification** (ověření proti oficiálním datům), **Market Analysis** (historické transakce a trendy), **Rate Limiting** (token bucket, default 30 req/min, burst 5) a **Caching** (TTL 24 h pro detaily, 1 h pro market data, 6 h pro ownership searches).

Použití pokrývá vyhledávání podle vlastníka (jméno + datum narození), podle adresy nebo přímo přes List vlastnictví (LV). Výstup zahrnuje parcely, budovy, vlastnické podíly, břemena, věcná břemena a právní omezení. Oceňovací engine vrací odhad v CZK, value range, cenu za m², confidence skóre a počet srovnatelných nemovitostí.

Datové zdroje: ČÚZK (katastr), Justice.cz (obchodní rejstřík), ČSÚ, transakční databáze a realitní agregátory. Klíčové moduly: `PropertyCrawler`, `ValuationAgent`, `MarketData`, `RateLimiter`. Závisí na `prismatic_core` a `prismatic_czech_courts`. Typické use-cases: due diligence (kompletní soupis majetku osoby), portfolio monitoring, M&A oceňování. Výkon: search by owner ~1-2 s, property details ~500 ms (cached <10 ms), valuation ~200 ms.

## Original English content

# Prismatic Property Intelligence
## Abstract

Real estate and property intelligence platform providing valuation, ownership research, and market analysis capabilities.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[OSINT Sources](../prismatic_osint_sources/README.md)** - Source adapters

---



Czech Property Intelligence System for automated real estate data collection, cadastral registry access, and property valuation.

## Features

- **Cadastral Registry Access** - Direct integration with ČÚZK (Czech Office for Surveying, Mapping and Cadastre)
- **Automated Property Crawling** - Systematic collection of property data with intelligent traversal
- **Property Valuation** - Multi-methodology valuation using comparative analysis and market data
- **Owner Verification** - Verify property ownership with official registry data
- **Market Analysis** - Access to historical transactions and market trends
- **Rate Limiting** - Automatic compliance with API rate limits
- **Caching** - Efficient data caching to minimize API calls

## Architecture

```elixir
┌─────────────────────────────────────────────────────────────┐
│             Prismatic Property Intelligence                  │
│                        Core API                              │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐     │
│  │ ČÚZK Client  │  │   Property   │  │  Valuation   │     │
│  │              │  │   Crawler    │  │    Agent     │     │
│  └──────────────┘  └──────────────┘  └──────────────┘     │
│                                                              │
├─────────────────────────────────────────────────────────────┤
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐     │
│  │ Market Data  │  │   Storage    │  │ Rate Limiter │     │
│  │              │  │              │  │              │     │
│  └──────────────┘  └──────────────┘  └──────────────┘     │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```elixir

## Installation

Add to your `mix.exs` dependencies:

```elixir
def deps do
  [
    {:prismatic_property_intelligence, in_umbrella: true}
  ]
end
```elixir

## Quick Start

### Search Properties by Owner

```elixir
# Search for all properties owned by a person
{:ok, properties} = PrismaticPropertyIntelligence.search_by_owner(
  name: "Tomáš Rašovský",
  birth_date: ~D[1969-11-15]
)

# Properties list
[
  %{
    list_of_ownership: "LV123456",
    cadastral_area: "Ponava",
    municipality: "Brno",
    address: "Skřivanova 337/7",
    property_type: :commercial,
    ownership_share: "1/1"
  }
]
```text

### Search Properties by Address

```elixir
{:ok, properties} = PrismaticPropertyIntelligence.search_by_address(
  municipality: "Brno",
  cadastral_area: "Ponava",
  street: "Skřivanova",
  house_number: "337",
  orientation_number: "7"
)
```text

### Get Property Details

```elixir
{:ok, property} = PrismaticPropertyIntelligence.get_property_details("LV123456")

# Complete property information
%{
  list_of_ownership: "LV123456",
  cadastral_area: "Ponava",
  municipality: "Brno",
  parcels: [
    %{number: "123/45", area_sqm: 500, type: :built_up_area}
  ],
  buildings: [
    %{number: "337", address: "Skřivanova 337/7", built_up_area_sqm: 250}
  ],
  owners: [
    %{
      name: "Mgr. Tomáš Rašovský",
      birth_date: ~D[1969-11-15],
      share: "1/1"
    }
  ],
  encumbrances: [],  # Liens and mortgages
  easements: [],     # Rights of way
  restrictions: []   # Legal restrictions
}
```text

### Estimate Property Value

```elixir
{:ok, valuation} = PrismaticPropertyIntelligence.estimate_value(
  address: "Skřivanova 337/7, Brno",
  property_type: :commercial,
  area_sqm: 120
)

# Valuation result
%{
  estimated_value_czk: 7_200_000,
  value_range: %{min: 6_000_000, max: 8_400_000},
  price_per_sqm: 60_000,
  confidence: 0.85,
  methodology: [:comparative_analysis, :location_premium, :market_trend_adjustment],
  comparable_properties_count: 15,
  last_updated: ~U[2025-01-15 10:30:00Z]
}
```text

### Verify Property Ownership

```elixir
{:ok, verification} = PrismaticPropertyIntelligence.verify_ownership(
  %{name: "Tomáš Rašovský", birth_date: ~D[1969-11-15]},
  "LV123456"
)

# Verification result
%{
  is_owner: true,
  ownership_share: "1/1",
  ownership_type: :sole_owner,
  registration_date: ~D[2021-05-15],
  verified_at: ~U[2025-01-15 10:30:00Z]
}
```text

### Automated Property Crawling

```elixir
# Start asynchronous crawl
{:ok, job_id} = PrismaticPropertyIntelligence.crawl_and_update(
  {:owner, "Tomáš Rašovský", ~D[1969-11-15]},
  deep_crawl: true,        # Include related properties
  include_valuation: true, # Add property valuations
  async: true             # Run in background
)

# Check crawl status
{:ok, status} = PrismaticPropertyIntelligence.PropertyCrawler.get_status(job_id)
%{
  job_id: "crawler-12345",
  status: :running,
  statistics: %{
    properties_found: 5,
    properties_processed: 3,
    api_calls: 12
  },
  queue_size: 2,
  results_count: 3
}
```text

## Configuration

```elixir
# config/config.exs
config :prismatic_property_intelligence,
  cuzk_base_url: "https://nahlizenidokn.cuzk.cz",
  rate_limit_per_minute: 30,
  cache_ttl_hours: 24,
  enable_automatic_valuation: true

config :prismatic_property_intelligence, PrismaticPropertyIntelligence.ValuationAgent,
  enable_ml_predictions: true,
  comparable_properties_count: 15,
  max_distance_km: 2.0,
  confidence_threshold: 0.7

config :prismatic_property_intelligence, PrismaticPropertyIntelligence.RateLimiter,
  cuzk_rate_limit: 30,  # requests per minute
  cuzk_burst: 5         # burst allowance
```text

## Advanced Usage

### Market Analysis

```elixir
# Get market trends
{:ok, trends} = PrismaticPropertyIntelligence.MarketData.get_market_trends(
  "Brno",
  :commercial
)

# Get average price per sqm
{:ok, avg_price} = PrismaticPropertyIntelligence.MarketData.get_average_price_per_sqm(
  "Brno",
  "Ponava",
  :commercial
)
```elixir

### Comparable Properties

```elixir
{:ok, comparables} = PrismaticPropertyIntelligence.ValuationAgent.get_comparables(
  property_data,
  max_distance_km: 2.0,
  max_age_difference: 10,
  max_results: 15
)
```text

### Ownership History

```elixir
{:ok, history} = PrismaticPropertyIntelligence.get_ownership_history(
  "LV123456",
  from_date: ~D[2020-01-01],
  to_date: ~D[2024-12-31]
)
```text

## Data Sources

The system integrates with official Czech government registries:

- **ČÚZK** (nahlizenidokn.cuzk.cz) - Cadastral registry
- **Justice.cz** - Commercial registry
- **ČSÚ** - Czech Statistical Office
- Real estate transaction databases
- Property listing aggregators

## Rate Limiting

Automatic rate limiting ensures compliance with API usage policies:

- Default: 30 requests per minute for ČÚZK
- Automatic backoff on rate limit errors
- Token bucket algorithm with burst capacity
- Configurable per-service limits

## Caching Strategy

Efficient caching minimizes API calls:

- Property details: 24 hour TTL
- Market data: 1 hour TTL
- Owner searches: 6 hour TTL
- Automatic cache invalidation
- Configurable per-query cache settings

## Error Handling

Comprehensive error handling with automatic retry:

```elixir
case PrismaticPropertyIntelligence.search_by_owner(name: "Invalid") do
  {:ok, properties} ->
    # Success case

  {:error, :name_too_short} ->
    # Validation error

  {:error, :rate_limit_exceeded} ->
    # Rate limit (automatic retry after delay)

  {:error, reason} ->
    # Other errors
end
```text


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
# Run all tests
mix test

# Run with coverage
mix test --cover

# Run specific test file
mix test test/prismatic_property_intelligence_test.exs
```text

## Documentation

Generate documentation:

```bash
mix docs
```elixir

View at: `doc/index.html`

## Performance

- **Search by owner**: ~1-2 seconds
- **Property details**: ~500ms (cached: <10ms)
- **Property valuation**: ~200ms
- **Market analysis**: ~100ms (cached: <10ms)
- **Concurrent crawling**: Up to 5 parallel workers

## Use Cases

### Due Diligence

```elixir
# Complete due diligence report for a person
defmodule DueDiligence do
  def generate_report(name, birth_date) do
    # 1. Find all properties
    {:ok, properties} = PrismaticPropertyIntelligence.search_by_owner(
      name: name,
      birth_date: birth_date,
      include_valuation: true
    )

    # 2. Get detailed information
    detailed_properties = Enum.map(properties, fn prop ->
      {:ok, details} = PrismaticPropertyIntelligence.get_property_details(
        prop.list_of_ownership
      )
      details
    end)

    # 3. Calculate total wealth
    total_value = Enum.reduce(detailed_properties, 0, fn prop, acc ->
      acc + (prop.valuation && prop.valuation.estimated_value_czk || 0)
    end)

    %{
      owner: %{name: name, birth_date: birth_date},
      properties_count: length(properties),
      total_estimated_value: total_value,
      properties: detailed_properties,
      generated_at: DateTime.utc_now()
    }
  end
end
```text

### Real Estate Portfolio Management

```elixir
# Monitor property portfolio
defmodule PortfolioMonitor do
  def monitor_portfolio(owner_list) do
    Enum.map(owner_list, fn {name, birth_date} ->
      {:ok, properties} = PrismaticPropertyIntelligence.crawl_and_update(
        {:owner, name, birth_date},
        force_refresh: true,
        include_valuation: true,
        async: false
      )

      {name, properties}
    end)
  end
end
```

## License

MIT License - See LICENSE file for details

## Support

For issues, questions, or contributions:
- GitHub Issues: [Prismatic Platform Issues](https://github.com/yourusername/prismatic-platform/issues)
- Documentation: [Full API Documentation](https://hexdocs.pm/prismatic_property_intelligence)

## Roadmap

- [ ] Machine learning-based valuation improvements
- [ ] Integration with additional Czech registries
- [ ] Real-time property monitoring and alerts
- [ ] Advanced market prediction models
- [ ] GraphQL API
- [ ] Web dashboard for property intelligence
- [ ] Export to PDF/Excel reports
- [ ] Multi-language support (EN/CS)

## AIAD Integration

### Related Agents
- **[property-intelligence-specialist](.aiad/agents/)** - Property analysis expertise
- **[osint-intelligence-operative](.aiad/agents/osint/)** - OSINT operations

### Related Commands
- **/investigate** - Property investigation command
- **/property** - Property intelligence operations

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **Czech Registry Compliance** - ČÚZK integration standards
- **NABLA** - Epistemic uncertainty handling

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[OSINT Sources](../prismatic_osint_sources/CLAUDE.md)** - Source adapters
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

## Contributing

Contributions welcome! Please read CONTRIBUTING.md for guidelines.

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade Property Intelligence*

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_storage`](../prismatic_storage/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_czech_courts`](../prismatic_czech_courts/README.md)

### Sibling Apps — Intelligence Fusion

- [`prismatic_intelligence`](../prismatic_intelligence/README.md)
- [`prismatic_intelligence_fusion`](../prismatic_intelligence_fusion/README.md)
- `prismatic_property_intelligence` _(this app)_
- [`prismatic_quality_intelligence`](../prismatic_quality_intelligence/README.md)
- [`prismatic_visitor_intelligence`](../prismatic_visitor_intelligence/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticPropertyIntelligence`
- `PrismaticPropertyIntelligence.Application`
- `PrismaticPropertyIntelligence.CUZKClient`
- `PrismaticPropertyIntelligence.ML.ValuationModel`
- `PrismaticPropertyIntelligence.MarketData`
- `PrismaticPropertyIntelligence.PropertyCrawler`
- `PrismaticPropertyIntelligence.RateLimiter`
- `PrismaticPropertyIntelligence.Storage`
- `PrismaticPropertyIntelligence.ValuationAgent`
- `State`
<!-- /RDME:MODULE-INDEX -->
