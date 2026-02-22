# CLAUDE.md - Prismatic Property Intelligence

## Overview

`prismatic_property_intelligence` provides real estate and property intelligence capabilities including property valuation, ownership research, and market analysis.

## Purpose

- **Property Search** - Find properties by criteria
- **Ownership Research** - Identify property owners
- **Valuation** - Property value estimation
- **Market Analysis** - Real estate market trends
- **Transaction History** - Property sale records

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticPropertyIntelligence` | Main API |
| `PrismaticPropertyIntelligence.Search` | Property search |
| `PrismaticPropertyIntelligence.Ownership` | Ownership research |
| `PrismaticPropertyIntelligence.Valuation` | Value estimation |
| `PrismaticPropertyIntelligence.Market` | Market analysis |

## Usage

```elixir
# Search properties
{:ok, properties} = PrismaticPropertyIntelligence.search(%{
  city: "Prague",
  type: :apartment,
  min_price: 5_000_000
})

# Get ownership
{:ok, owner} = PrismaticPropertyIntelligence.get_ownership(property_id)

# Estimate value
{:ok, valuation} = PrismaticPropertyIntelligence.estimate_value(property)

# Market analysis
{:ok, trends} = PrismaticPropertyIntelligence.market_trends("Prague")
```

## Data Sources

- Cadastre (Katastr nemovitostí)
- Real estate portals
- Transaction databases
- Mapping services

## Dependencies

- `prismatic_core` - Core utilities
- `prismatic_czech_courts` - Legal records

## Configuration

```elixir
config :prismatic_property_intelligence,
  cadastre_url: "https://nahlizenidokn.cuzk.cz",
  cache_ttl: 86_400
```

## Testing

```bash
cd apps/prismatic_property_intelligence
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
