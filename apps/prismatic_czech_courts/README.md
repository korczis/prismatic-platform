# Prismatic Czech Courts

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Czech court systems integration for legal intelligence, case law retrieval, and judicial document analysis.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Czech Legal OSINT](../prismatic_osint_czech_legal/README.md)** - Czech legal data sources

---

## Overview

`prismatic_czech_courts` provides integration with Czech court systems for legal intelligence gathering, including case law search, document parsing, and entity extraction from judicial records.

## Supported Courts

| Court | Code | API |
|-------|------|-----|
| Constitutional Court | US | InfoSoud |
| Supreme Court | NS | InfoSoud |
| Supreme Administrative | NSS | InfoSoud |
| Regional Courts | KS | InfoSoud |
| District Courts | OS | InfoSoud |

## Key Features

- **Court Data Access** - Connect to Czech court databases
- **Case Law Search** - Find relevant legal precedents
- **Document Analysis** - Parse judicial documents
- **Entity Extraction** - Identify parties, judges, outcomes
- **Timeline Construction** - Track case progression

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_czech_courts, in_umbrella: true}
```

### Basic Usage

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

## AIAD Integration

### Related Agents
- **[czech-legal-specialist](.aiad/agents/)** - Czech legal expertise
- **[osint-czech-coordinator](.aiad/agents/)** - Czech OSINT operations

### Related Commands
- **/investigate** - Investigation coordination
- **/google-hacking** - Advanced search techniques

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **AIAD Standard** - Full compliance

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Czech Legal OSINT](../prismatic_osint_czech_legal/README.md)** - Legal data sources
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*
