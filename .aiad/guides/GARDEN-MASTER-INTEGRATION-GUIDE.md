# GARDEN Master Integration Guide

**Version**: 1.0.0
**Last Updated**: 2025-12-15
**Status**: Production Ready
**Maintainer**: GARDENER SUPREME v2.0

---

## Executive Summary

The **GARDEN** ecosystem represents 20+ years of programming evolution encapsulated in **109 git submodules** containing ~5,000+ source files across 6+ programming languages. This guide provides comprehensive integration instructions for leveraging GARDEN assets within the Prismatic Platform.

### Quick Stats

| Metric | Value |
|--------|-------|
| **Total Repositories** | 109 (expanded 2025-12-15) |
| **Total Source Files** | ~5,000+ |
| **Extractable Patterns** | 55+ |
| **Ready Components** | 14 |
| **OSINT Providers** | 250+ (from sig) |
| **Programming History** | 20+ years |
| **Languages** | Elixir, Rust, Go, JS/TS, Ruby, Python |

---

## Table of Contents

1. [Quick Start](#quick-start)
2. [Architecture Overview](#architecture-overview)
3. [Repository Catalog](#repository-catalog)
4. [Extractable Components](#extractable-components)
5. [Pattern Library](#pattern-library)
6. [Integration Workflows](#integration-workflows)
7. [Commands Reference](#commands-reference)
8. [Knowledge Base](#knowledge-base)
9. [Best Practices](#best-practices)
10. [Troubleshooting](#troubleshooting)

---

## Quick Start

### 1. Synchronize Garden Repositories

```bash
# Update all garden submodules
git submodule update --init --recursive

# Or use GARDENER SUPREME command
/gardener sync all
```

### 2. Explore Available Components

```bash
# Check garden status
/gardener status --verbose

# Explore specific topic
/gardener explore "GenServer patterns" --depth=deep
```

### 3. Extract a Component

```bash
# Extract blackboard system from sig
/gardener extract blackboard --from=sig --to=apps/prismatic_agents
```

---

## Architecture Overview

### Garden Structure

```
garden/
├── TIER 1: PRODUCTION READY
│   ├── sig/                     # 770 files - OSINT, 250+ providers
│   └── prismatic/               # 179 files - AI Framework
│
├── TIER 2: ACTIVE DEVELOPMENT
│   ├── code-weaver/             # 87 files - LSP Server
│   ├── crisstal/                # 114 files - Web Scraping
│   ├── kuzu-ex/                 # 29 files - KuzuDB SDK
│   └── ... (7 more repos)
│
├── TIER 3: LIBRARIES & TOOLS
│   ├── simple_geocoder/         # Geocoding Library
│   ├── job-processor/           # Task DAG Processor
│   └── dispatcher/              # Chrome Extension
│
├── TIER 4: ARCHIVE / REFERENCE
│   ├── prismatic-legacy/        # 1,302 files - Historical
│   ├── platform/                # 331 files - Multi-app
│   └── ... (5 more repos)
│
└── TIER 5: R&D / EXPERIMENTAL
    ├── comtesse/                # Rust Commit Analysis
    └── prismatic-scrapper/      # Modern Scraping
```

### Integration Points

```
┌─────────────────────────────────────────────────────────────┐
│                    PRISMATIC PLATFORM                        │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ┌──────────────┐   ┌──────────────┐   ┌──────────────┐    │
│  │ prismatic_   │   │ prismatic_   │   │ prismatic_   │    │
│  │ agents       │◄──│ osint_       │◄──│ storage_     │    │
│  │              │   │ sources      │   │ kuzudb       │    │
│  └──────┬───────┘   └──────┬───────┘   └──────┬───────┘    │
│         │                  │                  │             │
│         ▼                  ▼                  ▼             │
│  ┌──────────────────────────────────────────────────────┐  │
│  │                    GARDEN BRIDGE                      │  │
│  │   Pattern Extraction │ Component Migration │ Sync    │  │
│  └──────────────────────────────────────────────────────┘  │
│         │                  │                  │             │
│         ▼                  ▼                  ▼             │
├─────────────────────────────────────────────────────────────┤
│                       GARDEN                                 │
│  ┌──────────┐   ┌──────────┐   ┌──────────┐   ┌──────────┐ │
│  │   sig    │   │ prismatic│   │ kuzu-ex  │   │ crisstal │ │
│  │ (OSINT)  │   │ (Legacy) │   │ (Graph)  │   │(Scraping)│ │
│  └──────────┘   └──────────┘   └──────────┘   └──────────┘ │
└─────────────────────────────────────────────────────────────┘
```

---

## Repository Catalog

### Tier 1: Production Ready

#### sig (770 files) - OSINT Intelligence Platform

**Language**: Elixir | **Status**: Production | **Priority**: High

**Key Components**:
- `Sig.Blackboard` - Multi-agent knowledge sharing blackboard
- `Sig.Providers.*` - 250+ OSINT providers
- `Sig.Pipeline` - GenStage data processing pipeline
- `Sig.Intelligence.*` - Intelligence fusion engine

**Extractable Value**:
```elixir
# Blackboard Pattern - Ready for extraction
defmodule Sig.Blackboard do
  use GenServer

  # Thread-safe knowledge sharing between agents
  def write(key, value, opts \\ [])
  def read(key, opts \\ [])
  def subscribe(pattern, callback)
end
```

**Integration Target**: `apps/prismatic_agents/`

#### prismatic (179 files) - AI Framework

**Language**: Elixir | **Status**: Production | **Priority**: High

**Key Components**:
- `Prismatic.LLM.Middleware` - LLM request/response middleware
- `Prismatic.Introspection` - BEAM introspection utilities
- `Prismatic.Agents.*` - Agent orchestration patterns

**Integration Target**: `apps/prismatic/`

### Tier 2: Active Development

#### kuzu-ex (29 files) - KuzuDB Elixir SDK

**Language**: Elixir | **Status**: Beta | **Priority**: High

**Key Components**:
- `KuzuEx.Connection` - Connection pool management
- `KuzuEx.Query` - Cypher query builder
- `KuzuEx.Graph` - Graph operations

**Integration Target**: `apps/prismatic_storage_kuzudb/`

#### crisstal (114 files) - Web Scraping Framework

**Language**: Elixir | **Status**: Beta | **Priority**: Medium

**Key Components**:
- `Crisstal.Spider` - Configurable web crawler
- `Crisstal.Bumblebee` - ML-powered content extraction
- `Crisstal.Cache` - Intelligent caching layer

**Integration Target**: `apps/prismatic_crawlers/`

### Tier 3: Libraries & Tools

#### simple_geocoder (15 files)

**Language**: Elixir | **Status**: Stable | **Type**: Library

**Usage**:
```elixir
{:ok, coords} = SimpleGeocoder.geocode("Prague, Czech Republic")
# => {:ok, %{lat: 50.0755, lon: 14.4378}}
```

#### job-processor (3 files)

**Language**: Elixir | **Status**: Stable | **Type**: Library

**Pattern**: Task DAG processing with dependency resolution

### Tier 4: Archive / Reference

#### prismatic-legacy (1,302 files)

**Language**: Elixir | **Status**: Archive | **Value**: Historical patterns

**Notable Patterns**:
- Early GenServer supervision patterns
- Phoenix channel implementations
- Ecto schema evolution history

### Tier 5: R&D / Experimental

#### comtesse (Rust)

**Language**: Rust | **Status**: Experimental

**Purpose**: Git commit analysis engine with NIF potential

---

## Extractable Components

### Ready for Extraction (Complexity: Low-Medium)

| Component | Source | Target | Complexity | Status |
|-----------|--------|--------|------------|--------|
| `blackboard` | sig | prismatic_agents | Medium | Ready |
| `llm_middleware` | prismatic | prismatic_llm | Low | Ready |
| `kuzu_client` | kuzu-ex | prismatic_storage_kuzudb | Medium | Ready |
| `browser_pool` | browser-scout | prismatic_crawlers | Low | Ready |
| `multi_level_cache` | platform | prismatic_storage | Low | Ready |
| `job_dag` | job-processor | prismatic_workflows | Low | Ready |
| `geocoder` | simple_geocoder | prismatic_geo | Low | Ready |

### Requires Adaptation (Complexity: High)

| Component | Source | Target | Notes |
|-----------|--------|--------|-------|
| `rust_nifs` | v6 | prismatic_perf | NIF compilation required |
| `osint_providers` | sig | prismatic_osint_sources | 250+ providers to migrate |
| `ml_pipeline` | crisstal | prismatic_ml | Bumblebee integration |

### Extraction Example: Blackboard

```bash
# 1. Extract with GARDENER SUPREME
/gardener extract blackboard --from=sig --to=apps/prismatic_agents

# 2. Verify extraction
mix compile --warnings-as-errors
mix test apps/prismatic_agents/test/blackboard_test.exs

# 3. Update knowledge base
/gardener document blackboard --update-kb
```

**Namespace Transformation**:
```
Sig.Blackboard           → Prismatic.Agents.Blackboard
Sig.Blackboard.Entry     → Prismatic.Agents.Blackboard.Entry
Sig.Blackboard.Supervisor → Prismatic.Agents.Blackboard.Supervisor
```

---

## Pattern Library

### 55+ Validated Patterns

The GARDEN pattern library contains patterns extracted and validated across 20+ years of development:

#### GenServer Patterns (12)

| Pattern | Source | Usage |
|---------|--------|-------|
| `supervised_genserver` | sig, prismatic | Self-healing GenServer with supervisor |
| `state_machine_genserver` | sig | FSM implementation in GenServer |
| `pooled_genserver` | platform | Connection pooling pattern |
| `cached_genserver` | crisstal | GenServer with ETS cache |

```elixir
# Example: Supervised GenServer Pattern
defmodule MyServer do
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(opts) do
    Process.flag(:trap_exit, true)
    {:ok, initial_state(opts)}
  end

  def handle_info({:EXIT, _pid, reason}, state) do
    {:stop, reason, state}
  end
end
```

#### Phoenix/LiveView Patterns (8)

| Pattern | Source | Usage |
|---------|--------|-------|
| `live_dashboard` | grasp | Real-time dashboard scaffold |
| `live_search` | sig | Debounced search with streams |
| `live_pagination` | platform | Cursor-based pagination |
| `live_form_validation` | prismatic | Real-time form validation |

#### Data Processing Patterns (10)

| Pattern | Source | Usage |
|---------|--------|-------|
| `broadway_pipeline` | sig | Broadway ingestion pattern |
| `flow_aggregation` | crisstal | Flow-based aggregation |
| `ets_cache` | platform | ETS caching with TTL |
| `mnesia_cluster` | prismatic-legacy | Distributed state |

#### Integration Patterns (7)

| Pattern | Source | Usage |
|---------|--------|-------|
| `http_client_middleware` | sig | HTTP client with retry |
| `graphql_client` | platform | GraphQL integration |
| `webhook_handler` | sig | Webhook processing |
| `event_sourcing` | prismatic | Event sourcing pattern |

#### Testing Patterns (5)

| Pattern | Source | Usage |
|---------|--------|-------|
| `property_based` | sig | PropCheck integration |
| `mock_server` | crisstal | Bypass mock server |
| `async_test` | prismatic | Async test helpers |

**Full Pattern Library**: [.aiad/patterns/garden-patterns.library.md](../patterns/garden-patterns.library.md)

---

## Integration Workflows

### Workflow 1: Component Extraction

```yaml
name: "Garden Component Extraction"
trigger: "/gardener extract [component]"
phases:
  1_analysis:
    - Identify source files
    - Map dependencies
    - Check for conflicts
  2_extraction:
    - Copy files with namespace transformation
    - Update imports
    - Generate tests
  3_validation:
    - Run compilation
    - Run tests
    - Check coverage
  4_documentation:
    - Update knowledge base
    - Add to pattern library
    - Create migration notes
```

### Workflow 2: Pattern Discovery

```yaml
name: "Garden Pattern Discovery"
trigger: "/gardener analyze patterns"
phases:
  1_scan:
    - Scan all garden repositories
    - Identify recurring patterns
    - Classify by category
  2_validate:
    - Test pattern in isolation
    - Verify cross-repo applicability
    - Document edge cases
  3_catalog:
    - Add to pattern library
    - Create usage examples
    - Update search index
```

### Workflow 3: Full Cultivation Cycle

```yaml
name: "Garden Full Cultivation"
trigger: "/gardener cultivate --scope=all"
phases:
  1_discover:
    - Scan for new repositories
    - Update catalog
  2_sync:
    - Pull latest changes
    - Check submodule health
  3_analyze:
    - Run pattern analysis
    - Identify new extractables
  4_extract:
    - Execute pending extractions
    - Validate migrations
  5_document:
    - Update all documentation
    - Sync knowledge base
```

---

## Commands Reference

### Primary Commands

| Command | Description | Agent |
|---------|-------------|-------|
| `/gardener` | Supreme garden orchestrator | gardener-supreme |
| `/gardener discover` | Auto-discover new repos | gardener-supreme |
| `/gardener sync [repo\|all]` | Synchronize repositories | gardener-supreme |
| `/gardener status` | Show garden status | gardener-supreme |
| `/gardener cultivate` | Full cultivation cycle | gardener-supreme |

### Exploration Commands

| Command | Description | Agent |
|---------|-------------|-------|
| `/garden-explore [topic]` | Deep exploration | garden-explorer |
| `/garden-search [query]` | Quick search | garden-explorer |
| `/garden-inspire [topic]` | Find inspiration | garden-explorer |

### Extraction Commands

| Command | Description | Agent |
|---------|-------------|-------|
| `/garden-extract [component]` | Extract component | garden-extractor |
| `/gardener extract [comp] --from=[repo] --to=[app]` | Targeted extraction | gardener-supreme |

### Analysis Commands

| Command | Description | Agent |
|---------|-------------|-------|
| `/garden-analyze [target]` | Deep analysis | garden-analyzer |
| `/gardener analyze patterns` | Pattern discovery | gardener-supreme |

### Usage Examples

```bash
# Explore GenServer patterns across all repositories
/garden-explore "GenServer supervision" --depth=deep --repos=tier1,tier2

# Extract blackboard system
/gardener extract blackboard --from=sig --to=apps/prismatic_agents

# Full cultivation with pattern analysis
/gardener cultivate --scope=all --analyze-patterns

# Search for specific implementation
/garden-search "Broadway producer implementation"

# Get status report
/gardener status --verbose --include-metrics
```

---

## Knowledge Base

### Documentation Artifacts

| Artifact | Location | Purpose |
|----------|----------|---------|
| **Catalog** | `garden/GARDEN_CATALOG.yaml` | Repository metadata |
| **Analysis** | `garden/GARDEN_ANALYSIS.md` | Analysis report |
| **Knowledge Base** | `.aiad/knowledge/garden-knowledge-base.kb.md` | Comprehensive KB |
| **Pattern Library** | `.aiad/patterns/garden-patterns.library.md` | 55+ patterns |
| **Repos Fragment** | `.aiad/fragments/garden-repos.frag.md` | Quick reference |
| **Components Fragment** | `.aiad/fragments/garden-extractable-components.frag.md` | Extractables |
| **Search Fragment** | `.aiad/fragments/garden-search-patterns.frag.md` | Search patterns |

### Auto-Update Protocol

The GARDEN knowledge base is automatically updated:
- On repository sync (`/gardener sync`)
- After extraction (`/garden-extract`)
- On pattern discovery
- During cultivation cycles

### Cross-References

**Related AIAD Agents**:
- [gardener-supreme.agent.md](../agents/gardener-supreme.agent.md) - Supreme orchestrator
- [garden-explorer.agent.md](../agents/garden-explorer.agent.md) - Deep exploration
- [garden-extractor.agent.md](../agents/garden-extractor.agent.md) - Code extraction
- [garden-analyzer.agent.md](../agents/garden-analyzer.agent.md) - Pattern analysis

**Related Workflows**:
- [garden-sync.workflow.md](../workflows/garden-sync.workflow.md)
- [garden-extract.workflow.md](../workflows/garden-extract.workflow.md)

---

## Best Practices

### 1. Before Extraction

- Always run `/gardener status` to check current state
- Verify target app exists and has proper structure
- Check for namespace conflicts with `mix compile --dry-run`

### 2. During Extraction

- Extract one component at a time
- Run tests after each extraction
- Document any manual adjustments needed

### 3. After Extraction

- Update knowledge base
- Add patterns to library
- Create migration notes

### 4. Repository Management

- Keep garden submodules updated weekly
- Run `/gardener cultivate` monthly for full analysis
- Archive unused repositories to Tier 4

### 5. Pattern Usage

- Always check pattern library before implementing
- Adapt patterns to platform conventions
- Contribute new patterns back to library

---

## Troubleshooting

### Common Issues

#### Submodule Not Found

```bash
# Error: garden/sig not found
git submodule update --init garden/sig
```

#### Namespace Conflict

```bash
# Check for conflicts
mix compile --dry-run 2>&1 | grep "already defined"

# Resolution: Use --namespace-prefix option
/gardener extract blackboard --from=sig --namespace-prefix=Garden
```

#### Test Failures After Extraction

```bash
# Verify dependencies
mix deps.get

# Check for missing config
# Add to config/config.exs if needed
```

#### Pattern Not Found

```bash
# Refresh pattern index
/gardener analyze patterns --refresh-index

# Search with broader terms
/garden-search "GenServer" --include-archive
```

---

## Related Documentation

- **[GARDEN_CATALOG.yaml](../../garden/GARDEN_CATALOG.yaml)** - Full repository catalog
- **[GARDEN_ANALYSIS.md](../../garden/GARDEN_ANALYSIS.md)** - Analysis report
- **[Knowledge Base](../knowledge/garden-knowledge-base.kb.md)** - Comprehensive knowledge
- **[Pattern Library](../patterns/garden-patterns.library.md)** - 55+ patterns
- **[GARDENER SUPREME Agent](../agents/gardener-supreme.agent.md)** - Agent specification

---

**Maintained by**: GARDENER SUPREME v2.0
**Last Updated**: 2025-12-15
**Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
