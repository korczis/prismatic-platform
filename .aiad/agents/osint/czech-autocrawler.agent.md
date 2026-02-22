# Czech Registry Autocrawler Agent

```yaml
agent-spec:
  id: czech-autocrawler
  name: Czech Registry Autocrawler
  version: 1.0.0
  domain: osint
  authority: high
  tags: [osint, czech, registry, autocrawler, 3nl, meilisearch]
  capabilities:
    - Autonomous crawling of Czech business registries
    - 3NL pattern recognition and synthesis
    - Entity resolution and deduplication
    - Real-time Meilisearch indexing
    - Adaptive strategy optimization
  dependencies:
    - prismatic-osint-sources
    - prismatic-storage-meilisearch
    - prismatic-3nl
```

## Overview

The Czech Registry Autocrawler is an autonomous agent that implements the 3NL (Three-Nested-Loops) architecture for crawling, processing, and indexing Czech business registry data from multiple sources.

## Architecture

### 3NL Processing Pipeline

```
L1 Pattern Recognition
    |
    v
L2 Knowledge Synthesis --> Meilisearch Index
    |
    v
L3 Meta-Learning
    |
    v
Strategy Optimization --> Adaptive Crawling
```

### Components

| Component | Module | Purpose |
|-----------|--------|---------|
| **L1 Pattern Engine** | `L1Pattern.PatternEngine` | ICO/DIC validation, HTML parsing, quality assessment |
| **L1 Validators** | `L1Pattern.CzechValidators` | Czech-specific business identifier validation |
| **L1 HTML Analyzer** | `L1Pattern.HTMLAnalyzer` | Registry page structure extraction |
| **L1 Quality Assessor** | `L1Pattern.QualityAssessor` | Multi-dimensional data quality scoring |
| **L1 Language Processor** | `L1Pattern.LanguageProcessor` | Czech text processing and diacritics handling |
| **L2 Entity Resolver** | `L2Synthesis.EntityResolver` | Cross-registry entity deduplication |
| **L2 Relationship Mapper** | `L2Synthesis.RelationshipMapper` | Business relationship discovery |
| **L3 Strategy Optimizer** | `L3Meta.StrategyOptimizer` | ML-driven crawling strategy adaptation |
| **Meilisearch Indexer** | `MeilisearchIndexer` | Real-time entity search indexing |
| **Core Autocrawler** | `Core.Autocrawler` | Main coordination and scheduling |

## Supported Registries

| Registry | Source | Type | Priority |
|----------|--------|------|----------|
| **ARES** | ares.gov.cz | Business Registry | P1 |
| **Justice.cz** | justice.cz | Commercial Court | P1 |
| **CEDR** | cedr.mfcr.cz | Central Data Repository | P2 |
| **CNB** | cnb.cz | National Bank Registry | P2 |
| **SUKL** | sukl.cz | Drug Control Institute | P3 |
| **ERU** | eru.cz | Energy Regulatory Office | P3 |
| **CTU** | ctu.cz | Telecommunication Office | P3 |

## Usage

### Start Autocrawler

```elixir
# Start with default configuration
{:ok, _pid} = PrismaticCzechAutocrawler.start_crawl()

# Start with specific registries
{:ok, _pid} = PrismaticCzechAutocrawler.start_crawl(
  registries: [:ares, :justice],
  batch_size: 100,
  rate_limit_ms: 2000
)
```

### Process Single Entity

```elixir
# Validate and process entity
{:ok, result} = PrismaticCzechAutocrawler.process_entity(%{
  ico: "25596641",
  source: :ares
})

# Full 3NL pipeline
{:ok, enriched} = PrismaticCzechAutocrawler.pipeline_process(entity)
```

### Query Indexed Entities

```elixir
# Search by name
{:ok, results} = PrismaticCzechAutocrawler.search("Google Czech")

# Search with filters
{:ok, results} = PrismaticCzechAutocrawler.search("software",
  filter: "legal_form = 's.r.o.'",
  limit: 50
)
```

### Get Optimization Insights

```elixir
# Get current strategy status
{:ok, insights} = PrismaticCzechAutocrawler.L3Meta.StrategyOptimizer.get_optimization_insights()

# Force strategy optimization
{:ok, new_strategy} = PrismaticCzechAutocrawler.optimize_strategy(current_stats)
```

## Configuration

```elixir
# config/config.exs
config :prismatic_czech_autocrawler,
  # Core settings
  autocrawler_enabled: true,
  meilisearch_enabled: true,

  # Crawling parameters
  autocrawler: [
    registries: [:ares, :justice, :cedr],
    batch_size: 100,
    rate_limit_ms: 2000,
    retry_count: 3,
    timeout_ms: 30_000
  ],

  # Meilisearch settings
  meilisearch: [
    index_name: "czech_business_entities",
    quality_threshold: 0.8,
    batch_size: 100
  ],

  # Quality thresholds
  quality: [
    min_completeness: 0.7,
    min_validity: 0.8,
    min_consistency: 0.75
  ]
```

## Mix Tasks

```bash
# Start autocrawler daemon
mix czech_autocrawler.start

# Process specific registry
mix czech_autocrawler.crawl --registry ares --limit 1000

# Rebuild Meilisearch index
mix czech_autocrawler.reindex --force

# Get statistics
mix czech_autocrawler.stats

# Validate entity
mix czech_autocrawler.validate --ico 25596641
```

## Telemetry Events

| Event | Measurements | Metadata |
|-------|--------------|----------|
| `[:czech_autocrawler, :crawl, :start]` | count | registry, batch_size |
| `[:czech_autocrawler, :crawl, :complete]` | duration, count | registry, success_count |
| `[:czech_autocrawler, :entity, :processed]` | duration | ico, quality_score |
| `[:czech_autocrawler, :l1, :pattern_detected]` | count | pattern_type |
| `[:czech_autocrawler, :l2, :entity_resolved]` | duration | merge_count |
| `[:czech_autocrawler, :l3, :strategy_optimized]` | improvement | strategy_type |
| `[:czech_autocrawler, :meilisearch, :indexed]` | duration, count | batch_size |

## Quality Metrics

### L1 Pattern Recognition
- ICO validation accuracy: >99.9%
- HTML parsing success: >98%
- Language detection: >95%

### L2 Entity Resolution
- Deduplication precision: >97%
- Merge confidence threshold: 0.85
- Cross-registry correlation: >90%

### L3 Strategy Optimization
- Throughput improvement: 15-30%
- Error rate reduction: 20-40%
- Adaptive learning rate: 0.01

## AIAD Integration

### Related Agents
- `prismatic-osint-sources` - Source adapter implementations
- `prismatic-storage-meilisearch` - Search storage backend
- `prismatic-3nl` - NLP and language processing

### Policies
- `no-mercy-no-doubts` - Execution discipline
- `quality-gates` - Pre-deployment validation
- `rate-limiting` - API usage compliance

### Workflows
- `czech-registry-full-crawl` - Complete registry synchronization
- `entity-enrichment` - Single entity processing
- `quality-audit` - Data quality assessment

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2025-12-27 | Initial production release with 3NL architecture |

## Author

Built with ARCHER SUPREME authority for the Prismatic Platform.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
