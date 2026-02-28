# CLAUDE.md - Prismatic Czech Courts

## Overview

`prismatic_czech_courts` provides integration with Czech court systems for legal intelligence, case law retrieval, and judicial document analysis.

## Purpose

- **Court Data Access** - Connect to Czech court databases
- **Case Law Search** - Find relevant legal precedents
- **Document Analysis** - Parse judicial documents
- **Entity Extraction** - Identify parties, judges, outcomes
- **Timeline Construction** - Track case progression

## Supported Courts

| Court | Code | API |
|-------|------|-----|
| Constitutional Court | US | InfoSoud |
| Supreme Court | NS | InfoSoud |
| Supreme Administrative | NSS | InfoSoud |
| Regional Courts | KS | InfoSoud |
| District Courts | OS | InfoSoud |

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticCzechCourts` | Main API |
| `PrismaticCzechCourts.InfoSoud` | InfoSoud API client |
| `PrismaticCzechCourts.Parser` | Document parsing |
| `PrismaticCzechCourts.Entity` | Entity extraction |

## Usage

```elixir
# Search cases
{:ok, cases} = PrismaticCzechCourts.search(
  court: :constitutional,
  query: "svoboda projevu",
  from_date: ~D[2020-01-01]
)

# Get case details
{:ok, case} = PrismaticCzechCourts.get_case("US", "I. US 123/24")

# Extract entities
{:ok, entities} = PrismaticCzechCourts.extract_entities(case.text)
```

## Dependencies

- `prismatic_core` - Core utilities
- `req` - HTTP client
- `floki` - HTML parsing

## Configuration

```elixir
config :prismatic_czech_courts,
  infosoud_url: "https://infosoud.justice.cz",
  timeout: 30_000,
  cache_ttl: 86_400
```

## Testing

```bash
cd apps/prismatic_czech_courts
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
