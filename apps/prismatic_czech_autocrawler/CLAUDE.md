# CLAUDE.md - Prismatic Czech Autocrawler

## Overview

`prismatic_czech_autocrawler` implements a complete 3NL (Three-Nested-Loops) architecture for autonomous crawling, processing, and indexing of Czech business registry data.

**Version**: 1.0.0
**Status**: Production Ready
**Architecture**: 3NL (L1 Pattern, L2 Synthesis, L3 Meta-Learning)
**Milestone**: M44 Czech Registry Autocrawler

## Architecture

### 3NL Processing Layers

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

### Module Structure

```
lib/prismatic_czech_autocrawler/
├── application.ex                    # OTP Application & Supervision
├── prismatic_czech_autocrawler.ex    # Main API module
│
├── core/
│   ├── autocrawler.ex               # Main coordinator
│   └── pipeline_integration.ex       # Broadway pipeline integration
│
├── l1_pattern/
│   ├── pattern_engine.ex            # L1 orchestrator
│   ├── czech_validators.ex          # ICO/DIC validation
│   ├── html_analyzer.ex             # HTML structure parsing
│   ├── quality_assessor.ex          # Multi-dimensional quality scoring
│   └── language_processor.ex        # Czech text processing
│
├── l2_synthesis/
│   ├── entity_resolver.ex           # Entity resolution & deduplication
│   └── relationship_mapper.ex       # Business relationship discovery
│
├── l3_meta/
│   └── strategy_optimizer.ex        # ML-driven strategy optimization
│
└── meilisearch_indexer.ex           # Real-time search indexing
```

## Key Features

### L1 Pattern Recognition

- **ICO Validation**: Czech business identifier validation with check digit verification
- **DIC Validation**: Tax identification number validation
- **HTML Analysis**: Adaptive parsing for ARES, Justice.cz, CUZK registry pages
- **Quality Assessment**: Multi-dimensional scoring (completeness, validity, consistency)
- **Czech NLP**: Diacritics handling, company name normalization

### L2 Knowledge Synthesis

- **Entity Resolution**: Cross-registry deduplication using similarity matching
- **Relationship Mapping**: Ownership, management, partnership discovery
- **Confidence Scoring**: Probabilistic entity matching
- **Graph Construction**: Business network relationship graphs

### L3 Meta-Learning

- **Adaptive Rate Limiting**: Response-pattern-based rate adjustment
- **Retry Strategy Optimization**: Exponential backoff tuning
- **Resource Allocation**: Dynamic worker count optimization
- **Anomaly Detection**: Performance deviation alerts
- **Quality-Performance Trade-off**: Multi-objective optimization

### Meilisearch Integration

- **Real-time Indexing**: Entities indexed during crawl
- **Czech Language Support**: Diacritic-insensitive search
- **Quality Filtering**: Only high-quality entities indexed
- **Faceted Search**: Filter by legal form, region, activities

## Czech Registries Supported

| Registry | Priority | Adapter | Status |
|----------|----------|---------|--------|
| ARES | P1 | `Adapters.Czech.Ares` | Production |
| Justice.cz | P1 | `Adapters.Czech.Justice` | Production |
| CEDR | P2 | `Adapters.Czech.Cedr` | Production |
| CNB | P2 | `Adapters.Czech.Cnb` | Production |
| SUKL | P3 | `Adapters.Czech.Sukl` | Production |
| ERU | P3 | `Adapters.Czech.Eru` | Production |
| CTU | P3 | `Adapters.Czech.Ctu` | Production |

## Usage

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

### L1 Pattern Engine

```elixir
alias PrismaticCzechAutocrawler.L1Pattern.PatternEngine

# Analyze entity
{:ok, patterns} = PatternEngine.analyze_entity(entity_data)

# Validate ICO
{:ok, true} = PatternEngine.validate_ico("25596641")

# Assess quality
{:ok, 0.95} = PatternEngine.assess_data_quality(entity)
```

### L2 Entity Resolver

```elixir
alias PrismaticCzechAutocrawler.L2Synthesis.EntityResolver

# Resolve duplicates
{:ok, resolved} = EntityResolver.resolve_entities(entities)

# Find duplicates
{:ok, duplicates} = EntityResolver.find_duplicates(entity)

# Merge entities
{:ok, merged} = EntityResolver.merge_entities([entity1, entity2])
```

### L3 Strategy Optimizer

```elixir
alias PrismaticCzechAutocrawler.L3Meta.StrategyOptimizer

# Optimize strategy
{:ok, strategy} = StrategyOptimizer.optimize_strategy(current_stats)

# Learn from results
:ok = StrategyOptimizer.learn_from_results(strategy, results)

# Detect anomalies
{:ok, anomalies} = StrategyOptimizer.detect_anomalies(current_stats)
```

## Configuration

```elixir
# config/config.exs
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

  meilisearch: [
    index_name: "czech_business_entities",
    quality_threshold: 0.8,
    batch_size: 100
  ],

  quality: [
    min_completeness: 0.7,
    min_validity: 0.8,
    min_consistency: 0.75
  ]
```

## Testing

```bash
# Run all tests
cd apps/prismatic_czech_autocrawler && mix test

# Run L1 tests
mix test test/prismatic_czech_autocrawler/l1_pattern/

# Run L2 tests
mix test test/prismatic_czech_autocrawler/l2_synthesis/

# Run L3 tests
mix test test/prismatic_czech_autocrawler/l3_meta/

# Run property tests
mix test --only property

# Run integration tests
mix test test/integration/

# Run benchmarks
mix test test/benchmarks/ --include benchmark
```

## Performance Targets

| Metric | Target | Typical |
|--------|--------|---------|
| ICO Validation | <1ms | 0.1ms |
| Entity Processing | <100ms | 50ms |
| Batch Processing (100) | <5s | 2-3s |
| Meilisearch Index | <10ms/entity | 5ms |
| L3 Optimization | <1s | 500ms |
| Throughput | >1000/hour | 1500/hour |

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
- `stream_data` - Property testing

## Links

- **[Main Project](../../CLAUDE.md)** - Platform overview
- **[OSINT Sources](../prismatic_osint_sources/CLAUDE.md)** - Source adapters
- **[3NL System](../prismatic_3nl/CLAUDE.md)** - Language layer
- **[Meilisearch](../prismatic_storage_meilisearch/CLAUDE.md)** - Search storage
- **[AIAD Agent](.aiad/agents/osint/czech-autocrawler.agent.md)** - Agent spec

---

**Built with ARCHER SUPREME authority for M44 milestone delivery.**

*Part of the Prismatic Platform - Enterprise-grade OSINT Infrastructure*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
