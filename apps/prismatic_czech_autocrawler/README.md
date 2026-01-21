# Prismatic Czech Autocrawler

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Intelligent 3NL autonomous crawling engine for Czech business registries with automatic entity discovery, relationship mapping, and Meilisearch indexing.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[OSINT Sources](../prismatic_osint_sources/README.md)** - Source adapters

---

## Overview

Prismatic Czech Autocrawler implements a complete **3NL (Three-Nested-Loops)** architecture for autonomous crawling, processing, and indexing of Czech business registry data. It automatically discovers entities from official government registries (ARES, Justice.cz, ISIR, RŽP), builds relationship graphs, and indexes data for instant search.

### Key Features

- **3-Layer Architecture**: L1 Pattern Recognition, L2 Knowledge Synthesis, L3 Meta-Learning
- **Multi-Registry Support**: ARES, Justice.cz, CEDR, CNB, SUKL, ERU, CTU
- **Automatic Entity Discovery**: ICO/DIC validation, Czech NLP processing
- **Relationship Mapping**: Ownership, management, partnership discovery
- **Real-time Indexing**: Meilisearch integration with Czech language support
- **ML-Driven Optimization**: Adaptive rate limiting, resource allocation

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_czech_autocrawler, in_umbrella: true}
```

### Basic Usage

```elixir
alias PrismaticCzechAutocrawler

# Start crawling
{:ok, _} = PrismaticCzechAutocrawler.start_crawl(registries: [:ares])

# Process single entity
{:ok, result} = PrismaticCzechAutocrawler.process_entity(%{ico: "25596641"})

# Search indexed entities
{:ok, results} = PrismaticCzechAutocrawler.search("Google")
```

## Architecture

```
+------------------+     +--------------------+     +-------------------+
| L1 PATTERN       | --> | L2 SYNTHESIS       | --> | L3 META-LEARNING  |
| Recognition      |     | Knowledge Building |     | Strategy Optim    |
+------------------+     +--------------------+     +-------------------+
| - ICO/DIC Valid  |     | - Entity Resolver  |     | - RL Optimizer    |
| - HTML Parsing   |     | - Relationship Map |     | - Anomaly Detect  |
| - Quality Score  |     | - Deduplication    |     | - Performance ML  |
| - Czech NLP      |     | - Cross-Registry   |     | - Adaptive Rates  |
+------------------+     +--------------------+     +-------------------+
        |                        |                         |
        v                        v                         v
   Raw Entities           Unified Entities          Optimized Strategy
                               |
                               v
                    +--------------------+
                    | MEILISEARCH INDEX  |
                    | - Full-text Search |
                    | - Czech Language   |
                    | - Real-time Index  |
                    +--------------------+
```

## Czech Registries Supported

| Registry | Priority | Status | Description |
|----------|----------|--------|-------------|
| **ARES** | P1 | Production | Business Registry (all entities) |
| **Justice.cz** | P1 | Production | Commercial Register |
| **CEDR** | P2 | Production | Central Register of Subsidies |
| **CNB** | P2 | Production | Czech National Bank entities |
| **SUKL** | P3 | Production | State Institute for Drug Control |
| **ERU** | P3 | Production | Energy Regulatory Office |
| **CTU** | P3 | Production | Czech Telecommunication Office |

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticCzechAutocrawler` | Main API |
| `L1Pattern.PatternEngine` | L1 orchestrator |
| `L1Pattern.CzechValidators` | ICO/DIC validation |
| `L2Synthesis.EntityResolver` | Entity resolution |
| `L2Synthesis.RelationshipMapper` | Relationship discovery |
| `L3Meta.StrategyOptimizer` | ML-driven optimization |
| `MeilisearchIndexer` | Real-time search indexing |

## Performance Targets

| Metric | Target | Typical |
|--------|--------|---------|
| ICO Validation | <1ms | 0.1ms |
| Entity Processing | <100ms | 50ms |
| Batch Processing (100) | <5s | 2-3s |
| Meilisearch Index | <10ms/entity | 5ms |
| Throughput | >1000/hour | 1500/hour |

## Configuration

```elixir
config :prismatic_czech_autocrawler,
  autocrawler_enabled: true,
  meilisearch_enabled: true,
  autocrawler: [
    registries: [:ares, :justice, :cedr],
    batch_size: 100,
    rate_limit_ms: 2000,
    retry_count: 3,
    timeout_ms: 30_000,
    worker_count: 4
  ],
  quality: [
    min_completeness: 0.7,
    min_validity: 0.8,
    min_consistency: 0.75
  ]
```

## Testing

```bash
cd apps/prismatic_czech_autocrawler
mix test

# Run specific layer tests
mix test test/prismatic_czech_autocrawler/l1_pattern/
mix test test/prismatic_czech_autocrawler/l2_synthesis/
mix test test/prismatic_czech_autocrawler/l3_meta/

# Run property tests
mix test --only property
```

## Dependencies

### Umbrella Dependencies
- `prismatic` - Core platform
- `prismatic_osint_sources` - OSINT adapters
- `prismatic_storage_core` - Storage traits
- `prismatic_storage_meilisearch` - Search backend

### External Dependencies
- `broadway` - Pipeline processing
- `gen_stage` - Backpressure handling
- `flow` - Parallel processing
- `req` - HTTP client
- `floki` - HTML parsing

## AIAD Integration

### Related Agents
- **[osint-intelligence-operative](.aiad/agents/osint/)** - OSINT domain expertise
- **[czech-autocrawler](.aiad/agents/osint/czech-autocrawler.agent.md)** - Czech registry specialist

### Related Commands
- **/investigate** - Entity investigation command
- **/osint** - OSINT operations command

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **3NL Architecture** - Multi-layer cognitive processing
- **NABLA** - Epistemic uncertainty handling

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[OSINT Sources](../prismatic_osint_sources/CLAUDE.md)** - Source adapters
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade OSINT Infrastructure*
*Built with ARCHER SUPREME authority for M44 milestone delivery*
