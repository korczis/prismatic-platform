# Garden Knowledge Base

**Version**: 3.0.0 **Generated**: 2025-12-15 **Total Repositories**: 109 (expanded from GitLab
portfolio) **Total Source Files**: ~5,000+ **Languages**: Elixir, Rust, Go, JavaScript/TypeScript,
Ruby, Python **History Span**: 20+ years of programming evolution **Maintainer**: GARDENER SUPREME

## Knowledge Base Specification

`knowledge-spec yaml id: "garden-knowledge-base" version: "2.0.0" type: "knowledge_base" category: "legacy_integration" auto_index: true searchable: true extractable: true mycelial_connected: true`

---

## Garden Ecosystem Overview

The garden is a curated collection of **109 repositories** representing two decades of software
development evolution. It serves as a living reference library for patterns, implementations, and
architectural decisions. The ecosystem was significantly expanded on 2025-12-15 with the complete
GitLab portfolio.

```
┌─────────────────────────────────────────────────────────────────┐
│                    GARDEN ECOSYSTEM                             │
│                    109 Repositories                             │
├─────────────────────────────────────────────────────────────────┤
│  TIER 1: PRODUCTION (2)  │  TIER 2: BETA (8+)                  │
│  ────────────────────    │  ────────────────────               │
│  • prismatic (AI, 179)   │  • code-weaver (LSP)                │
│  • sig (OSINT, 770)      │  • crisstal (scraping)              │
│                          │  • browser-scout (automation)        │
│                          │  • kuzu-ex (graph DB)                │
│                          │  • v6 (Rust NIFs)                    │
│                          │  • grasp (Phoenix)                   │
├─────────────────────────────────────────────────────────────────┤
│  TIER 3: LIBRARIES (4+)  │  TIER 4: ARCHIVE (6+)               │
│  ────────────────────    │  ────────────────────               │
│  • simple_geocoder       │  • prismatic-legacy (1,302)         │
│  • job-processor         │  • platform (331)                   │
│  • dispatcher (TS)       │  • hydra, GHT, prism                │
├─────────────────────────────────────────────────────────────────┤
│  TIER 5: GITLAB PORTFOLIO EXPANSION (89 NEW)                   │
│  ─────────────────────────────────────────────                 │
│  Categories:                                                    │
│  • Crawlers: microcrawler-*, apollo-crawler-* (Elixir/JS)      │
│  • Data: gooddata-*, data-* (Ruby/Elixir)                      │
│  • Elixir: phoenix_socket, triplex, meili_rsex                 │
│  • Rust: couchbase-rs, rust                                    │
│  • Go: couchbase-cluster-go                                    │
│  • TypeScript: ts-logger, clippy-js                            │
│  • Infrastructure: cluster-kubernetes, server-nixos            │
│  • Research: the-psycho, the-scratch, past                     │
└─────────────────────────────────────────────────────────────────┘
```

---

## Repository Index (109 Repositories)

### Tier 1: Production Ready

| Repository | Path | Files | Tech Stack | Primary Purpose |
|------------|------|-------|------------|-----------------| | **sig** | `garden/sig` | 770 |
Elixir/Phoenix 1.8 | OSINT Intelligence, Multi-Agent, 250+ providers | | **prismatic** |
`garden/prismatic` | 179 | Elixir/Phoenix 1.7 | AI Agent Framework, BEAM Introspection |

### Tier 2: Active Development / Beta

| Repository | Path | Files | Tech Stack | Primary Purpose |
|------------|------|-------|------------|-----------------| | **code-weaver** |
`garden/code-weaver` | 87 | Elixir/Phoenix | LSP Server, Code Intelligence | | **crisstal** |
`garden/crisstal` | 114 | Elixir/Broadway | Web Scraping, Bumblebee ML | | **browser-scout** |
`garden/browser-scout` | 4 | Elixir | Persistent Playwright Management | | **kuzu-ex** |
`garden/kuzu-ex` | 29 | Elixir | KuzuDB Graph Database SDK | | **v6** | `garden/v6` | 32 |
Elixir/Rust | Async Task Processing, Broadway | | **korczis.github.io** | `garden/korczis.github.io`
| 20 | Elixir/Rust | Personal Site with NIFs | | **grasp** | `garden/grasp` | 17 | Elixir/Phoenix |
Fresh Phoenix Scaffold | | **the-con-one** | `garden/the-con-one` | 51+ | Elixir | NLP Persona
Research |

### Tier 3: Libraries & Tools

| Repository | Path | Files | Tech Stack | Primary Purpose |
|------------|------|-------|------------|-----------------| | **kuzu-ex** | `garden/kuzu-ex` | 29 |
Elixir | Graph Database Client | | **browser-scout** | `garden/browser-scout` | 4 | Elixir | Browser
Automation | | **dispatcher** | `garden/dispatcher` | 6 | TypeScript | Chrome Extension Messaging |
| **simple_geocoder** | `garden/simple_geocoder` | 15 | Elixir | Geocoding Library | |
**job-processor** | `garden/job-processor` | 3 | Elixir/Plug | Task Dependency DAG |

### Tier 4: Archive / Reference

| Repository | Path | Files | Tech Stack | Primary Purpose |
|------------|------|-------|------------|-----------------| | **prismatic-legacy** |
`garden/prismatic-legacy` | 1,302 | Elixir | Historical AI Framework | | **platform** |
`garden/platform` | 331 | Elixir | Multi-app Platform | | **hydra** | `garden/hydra` | 29 | Elixir |
Web Automation (Legacy) | | **GHT** | `garden/GHT` | Legal | Prose | Custom License | | **prism** |
`garden/prism` | 1 | Markdown | Pattern Recognition Spec | | **psychonautic** |
`garden/psychonautic` | 71 | Zola/MD | Scientific Documentation |

### Tier 5: R&D / Experimental

| Repository | Path | Files | Tech Stack | Primary Purpose |
|------------|------|-------|------------|-----------------| | **comtesse** | `garden/comtesse` |
Rust | Rust/Tokio | Commit Analysis Engine | | **prismatic-scrapper** | `garden/prismatic-scrapper`
| 20 | Elixir | Modern Scraping |

---

## Extractable Components Catalog

### Tier 1: High Value - Ready Now

| Component | Source | Files | Complexity | Value |
|-----------|--------|-------|------------|-------| | `blackboard` | sig | 4 | Medium | ★★★★★ | |
`llm_middleware` | prismatic | 8 | Low | ★★★★☆ | | `osint_providers` | sig | 50+ | High | ★★★★★ | |
`adr_management` | sig | 5 | Low | ★★★☆☆ | | `multi_level_cache` | platform | 6 | Low | ★★★★☆ | |
`kuzu_client` | kuzu-ex | 29 | Medium | ★★★★★ | | `browser_pool` | browser-scout | 4 | Low | ★★★★☆ |
| `job_dag` | job-processor | 3 | Low | ★★★☆☆ |

### Tier 2: Adaptation Required

| Component | Source | Files | Complexity | Notes |
|-----------|--------|-------|------------|-------| | `hugging_face_client` | prismatic-legacy | 12
| Medium | Update to latest HF API | | `nlp_framework` | prismatic-legacy | 15 | Medium | Modernize
patterns | | `lsp_server` | code-weaver | 20 | High | Integrate with GenLSP | | `chat_commands` |
prismatic-legacy | 8 | Medium | Port command registry | | `rust_nifs` | v6, korczis.github.io | - |
High | Rustler patterns | | `broadway_pipelines` | v6, crisstal | - | Medium | Broadway patterns |

### Tier 3: Reference Patterns

| Pattern | Sources | Use For | |---------|---------|---------| | Persona modeling | the-con-one |
NLP research | | Static site gen | psychonautic | Zola patterns | | Chrome extensions | dispatcher |
TS messaging | | Commit analysis | comtesse | Rust CLI patterns |

---

## Technology Matrix

### Languages

| Language | Repos | Primary Use | |----------|-------|-------------| | **Elixir** | 18 | Core
platform language | | **Rust** | 3 | NIFs, performance-critical | | **TypeScript** | 1 | Browser
extensions | | **Markdown** | 2 | Documentation |

### Frameworks

| Framework | Version Range | Repos | |-----------|--------------|-------| | Phoenix | 1.7 - 1.8 |
12 | | LiveView | 0.18 - 1.1 | 8 | | Broadway | 1.x | 3 | | Oban | 2.x | 2 | | Rustler | 0.x | 2 | |
Plug/Cowboy | - | 2 |

### Key Dependencies

| Dependency | Repos | Purpose | |------------|-------|---------| | phoenix | 12 | Web framework | |
ecto_sql | 10 | Database | | nebulex | 5 | Caching | | req/tesla | 8 | HTTP client | | floki | 6 |
HTML parsing | | broadway | 3 | Data pipelines | | rustler | 2 | Rust NIFs |

---

## Pattern Categories

### GenServer Patterns (15 total) - Basic state container - State machine FSM - Registry-based
lookup - Pooled workers - Supervisor strategies

### Phoenix Patterns (12 total) - LiveView forms - LiveView streams - PubSub broadcasting - API
versioning - Plug pipelines

### Data Patterns (8 total) - Ecto soft delete - Multi-tenant schemas - Audit logging - Graph
relationships - Broadway pipelines

### Integration Patterns (6 total) - Rust NIFs - External API clients - Browser automation - Caching
layers - Message queues

---

## Evolution Timeline

```
2015-2017: Foundation Era
├── hydra: First distributed Elixir
├── platform: Multi-app experiments
└── simple_geocoder: First library

2018-2020: AI Exploration Era
├── prismatic-legacy: AI/LLM integration
├── Features: OpenAI, NLP, Browser automation
└── 1,300+ files accumulated

2021-2022: Specialization Era
├── code-weaver: LSP development
├── crisstal: Web scraping focus
├── job-processor: Task DAG
└── Bumblebee, Broadway adoption

2023-2024: Consolidation Era
├── prismatic: Current umbrella
├── sig: Comprehensive OSINT (770 files)
├── kuzu-ex: Graph database SDK
├── v6: Rust NIFs + Broadway
└── browser-scout: Playwright management

2025: Unification Era
├── prismatic-platform: 47-app umbrella
├── garden: 22 repos integrated
├── GARDENER SUPREME: Orchestration
└── AIAD mycelial network
```

---

## Quick Reference

### Commands

```bash
# Supreme orchestration
/gardener status              # Garden overview
/gardener sync all            # Sync all repos
/gardener cultivate           # Full cycle
/gardener analyze all         # Deep analysis

# Exploration
/garden-explore "topic"       # Deep exploration
/garden-search "pattern"      # Quick search
/garden-inspire "feature"     # Implementation ideas

# Extraction
/garden-extract blackboard    # Extract component
/garden-extract --list        # List extractable
```

### Search Patterns

```bash
# GenServer
/garden-search "use GenServer"

# Phoenix
/garden-search "use Phoenix.LiveView"

# Behaviours
/garden-search "@behaviour"

# Rust NIFs
/garden-search "use Rustler"
```

---

## Mycelial Connections

### AIAD Integration Points

```yaml
agents:
  - gardener-supreme          # Supreme orchestrator
  - garden-explorer           # Deep exploration
  - garden-extractor          # Code extraction
  - garden-analyzer           # Pattern analysis

commands:
  - /gardener                 # Orchestration
  - /garden-explore           # Exploration
  - /garden-extract           # Extraction
  - /garden-analyze           # Analysis
  - /garden-search            # Search
  - /garden-sync              # Sync
  - /garden-inspire           # Inspiration

workflows:
  - garden-cultivation        # Full cycle
  - garden-extraction         # Component migration
  - garden-inspiration        # Pattern discovery

fragments:
  - garden-repos              # Repository catalog
  - garden-search-patterns    # Search patterns
  - garden-extractable        # Extractable components

knowledge:
  - garden-knowledge-base     # This file
  - garden-patterns.library   # Pattern library
```

### Cross-Domain Links

```yaml
storage:
  - kuzu-ex → prismatic_storage_kuzudb
  - nebulex patterns → prismatic_storage_core

agents:
  - blackboard → prismatic_agents
  - llm_middleware → prismatic_llm

osint:
  - sig providers → prismatic_osint_sources

web:
  - browser-scout → prismatic_crawlers
  - crisstal patterns → prismatic_scrapers
```

---

## Metrics Dashboard

| Metric | Value | Trend | |--------|-------|-------| | Total Repositories | 109 | ↑ +87 (GitLab
expansion) | | Total Source Files | ~5,000+ | ↑ +2,000 estimated | | Elixir Files | ~3,500 | ↑ +600
| | Other Languages | ~1,500 | Rust, Go, JS/TS, Ruby, Python | | Patterns Cataloged | 55+ | ↑ +8 | |
Extractable Components | 14 | ↑ +2 | | Production Ready | 2 | = | | Active Development | 8+ | = | |
Libraries | 4+ | = | | GitLab Portfolio | 89 | NEW |

---

**Classification**: Knowledge Base v3.0 **Doctrine**: Prismatic Neuroevolution **Mycelial Status**:
CONNECTED **Last Sync**: 2025-12-15 **Maintained By**: GARDENER SUPREME

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
