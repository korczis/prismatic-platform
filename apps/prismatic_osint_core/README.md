# Prismatic OSINT Core

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![OSINT](https://img.shields.io/badge/OSINT-Foundation-green.svg)]()

**Foundation component of the Prismatic OSINT ecosystem defining core behaviors, protocols, and infrastructure.**

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

`prismatic_osint_core` provides the foundational layer for the entire OSINT investigation framework. It defines standardized interfaces, type-safe schemas, and infrastructure services that enable a consistent, extensible intelligence platform.

**Key Statistics**:
- **3 Core Behaviours** - Provider, Source, Client interfaces
- **2 Schemas** - Finding, SourceResult type definitions
- **Infrastructure** - Rate limiting, circuit breakers, telemetry

## Key Features

- **Provider Behaviour** - Interface for OSINT investigation providers (268 lines)
- **Source Behaviour** - Interface for 27K+ intelligence sources (372 lines)
- **Finding Schema** - Type-safe data structures with risk assessment
- **RateLimiter** - Production-grade token bucket algorithm with ETS storage
- **Telemetry Integration** - Standardized metrics and monitoring

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_osint_core, in_umbrella: true}
```

### Basic Usage

```elixir
alias PrismaticOsintCore.Schemas.Finding
alias PrismaticOsintCore.Infrastructure.RateLimiter

# Create a finding with auto-generated ID
finding = Finding.new(
  title: "Company Active in Czech Registry",
  category: :legal,
  risk_level: :low,
  confidence: 0.98,
  source_type: :registry,
  metadata: %{ico: "24138819", country: "CZ"}
)

# Check rate limit before API call
case RateLimiter.check_rate_limit("czech_ares") do
  :ok -> make_api_call()
  {:error, :rate_limited} -> handle_rate_limit()
end
```

## Architecture

```
prismatic_osint_core/
├── behaviours/
│   ├── provider.ex    # OSINT provider interface
│   ├── source.ex      # Intelligence source interface
│   └── client.ex      # HTTP client interface (planned)
├── schemas/
│   ├── finding.ex     # Intelligence finding schema
│   └── source_result.ex # Query result schema (planned)
└── infrastructure/
    ├── rate_limiter.ex   # Token bucket rate limiting
    ├── circuit_breaker.ex # Fault tolerance (planned)
    └── telemetry.ex       # Metrics collection (planned)
```

## Configuration

```elixir
# Rate limiter configuration
config :prismatic_osint_core, :rate_limits,
  czech_ares: %{max_tokens: 10, refill_rate: 2, refill_interval: 1000},
  linkedin: %{max_tokens: 5, refill_rate: 1, refill_interval: 1000},
  default: %{max_tokens: 10, refill_rate: 2, refill_interval: 1000}
```

## Testing

```bash
cd apps/prismatic_osint_core
mix test

# With coverage
mix test --cover

# Specific test file
mix test test/prismatic_osint_core_test.exs
```

## Dependencies

| Package | Version | Purpose |
|---------|---------|---------|
| `ecto` | 3.11+ | Schemas and changesets |
| `jason` | 1.4+ | JSON encoding/decoding |
| `telemetry` | 1.2+ | Metrics and monitoring |
| `phoenix_pubsub` | 2.1+ | Event broadcasting |

## AIAD Integration

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **osint-intelligence-operative** | OSINT investigation coordination | Domain Expertise |
| **asset-intelligence-commander** | Asset intelligence operations | Domain Expertise |
| **network-intelligence-commander** | Network intelligence analysis | Domain Expertise |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/investigate` | Comprehensive investigation |
| `/email-osint` | Email intelligence operations |
| `/google-hacking` | Google dorking searches |

### Doctrine Compliance

This module operates under **NO MERCY, NO DOUBTS** doctrine:
- All behaviors enforce complete implementation
- Rate limiting provides zero-tolerance enforcement
- Findings require validated data structures

---

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture & implementation guide
- **[OSINT Sources](../prismatic_osint_sources/README.md)** - 120 production adapters
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

*Part of [Prismatic Platform](../../README.md) - OSINT Foundation Layer*
