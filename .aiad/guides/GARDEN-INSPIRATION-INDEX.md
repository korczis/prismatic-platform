# Garden Inspiration Index

**Version**: 1.0.0
**Purpose**: Quick reference for where to find what, where to look for inspiration, what we tried where
**Last Updated**: 2025-12-15
**Maintainer**: GARDENER SUPREME

---

## Quick Lookup: What → Where

### By Problem Domain

| Need | Best Source | Path | Notes |
|------|-------------|------|-------|
| **OSINT/Intelligence** | sig | `garden/sig/lib/sig/providers/` | 250+ providers, Czech registries |
| **AI/LLM Integration** | prismatic | `garden/prismatic/lib/prismatic/llm/` | Middleware, agents |
| **Graph Database** | kuzu-ex | `garden/kuzu-ex/lib/` | KuzuDB SDK with DSL |
| **Web Scraping** | crisstal | `garden/crisstal/lib/crisstal/` | Broadway + Bumblebee |
| **Browser Automation** | browser-scout | `garden/browser-scout/lib/` | Playwright pool |
| **LSP/Code Intelligence** | code-weaver | `garden/code-weaver/lib/` | Full LSP server |
| **Task Orchestration** | job-processor | `garden/job-processor/lib/` | DAG topological sort |
| **Rust NIFs** | v6 | `garden/v6/native/` | Rustler patterns |
| **Chrome Extensions** | dispatcher | `garden/dispatcher/src/` | TypeScript messaging |
| **Geocoding** | simple_geocoder | `garden/simple_geocoder/lib/` | OSM integration |
| **Caching** | platform | `garden/platform/apps/insighter/lib/insighter/cache/` | Nebulex multi-level |
| **NLP/Document Processing** | prismatic-legacy | `garden/prismatic-legacy/lib/nlp/` | Historical but valuable |
| **HuggingFace** | prismatic-legacy | `garden/prismatic-legacy/lib/hugging_face/` | Model download client |

---

## By Pattern Type

### GenServer Patterns

| Pattern | Best Example | File |
|---------|--------------|------|
| Basic State Container | hydra | `garden/hydra/lib/hydra/worker.ex` |
| State Machine FSM | sig | `garden/sig/lib/sig/state_machine.ex` |
| Registry-based Lookup | sig | `garden/sig/lib/sig/registry.ex` |
| Worker Pool | browser-scout | `garden/browser-scout/lib/browser_scout/pool.ex` |
| Rate Limiter | sig | `garden/sig/lib/sig/rate_limiter.ex` |

### Phoenix/LiveView Patterns

| Pattern | Best Example | File |
|---------|--------------|------|
| Form Handling | sig | `garden/sig/lib/sig_web/live/entity_form_live.ex` |
| Streams | sig | `garden/sig/lib/sig_web/live/list_live.ex` |
| PubSub | sig | `garden/sig/lib/sig/pubsub.ex` |
| Authentication | platform | `garden/platform/apps/app/lib/app_web/` |
| API Versioning | sig | `garden/sig/lib/sig_web/router.ex` |

### Data Pipeline Patterns

| Pattern | Best Example | File |
|---------|--------------|------|
| Broadway Pipeline | v6 | `garden/v6/lib/v6/pipeline.ex` |
| Flow Processing | v6 | `garden/v6/lib/v6/flow_processor.ex` |
| Oban Jobs | sig | `garden/sig/lib/sig/jobs/` |
| GenStage | sig | `garden/sig/lib/sig/pipeline/` |

### Testing Patterns

| Pattern | Best Example | File |
|---------|--------------|------|
| Contract Testing | sig | `garden/sig/test/support/provider_contract.ex` |
| Property Testing | prismatic | `garden/prismatic/test/property/` |
| Mox Mocking | sig | `garden/sig/test/support/mocks.ex` |

---

## What We Tried Where (Lessons Learned)

### Successful Experiments ✅

| Experiment | Repository | Outcome | Reusable? |
|------------|-----------|---------|-----------|
| Blackboard for multi-agent | sig | Excellent coordination | Yes, HIGH priority |
| Broadway for scraping | crisstal | Great throughput | Yes |
| Rust NIFs for perf | v6 | 10x speedup | Yes |
| Graph DSL | kuzu-ex | Clean API | Yes |
| Playwright persistence | browser-scout | Stable automation | Yes |
| OSINT provider behaviour | sig | 250+ providers | Yes |

### Partial Success ⚠️

| Experiment | Repository | Outcome | Notes |
|------------|-----------|---------|-------|
| LSP in Elixir | code-weaver | Works but complex | Needs GenLSP update |
| Bumblebee NLP | crisstal | Memory intensive | Good for specific tasks |
| Multi-tenant | prismatic | Complex | Needs careful extraction |

### Deprecated Approaches ❌

| Experiment | Repository | Why Deprecated | Alternative |
|------------|-----------|----------------|-------------|
| HTTPoison | hydra | Replaced by Req/Finch | Use Req |
| Distillery releases | hydra | Use Mix releases | Native releases |
| Mochiweb | older projects | Ancient | Use Bandit/Cowboy |

---

## By Technology Stack

### Elixir Core

```
Recommended starting points:
├── sig/                    # Most comprehensive
├── prismatic/              # Clean AI patterns
├── code-weaver/            # LSP reference
└── kuzu-ex/                # Graph patterns
```

### Rust Integration

```
Recommended starting points:
├── v6/native/              # Working NIFs
├── comtesse/               # CLI patterns
└── korczis.github.io/native/  # Hybrid example
```

### TypeScript/Frontend

```
Recommended starting points:
├── dispatcher/             # Chrome extension messaging
├── clippy-js/              # Browser utilities
└── apollo-crawler-extension/  # Extension architecture
```

### Ruby (Historical)

```
Reference only:
├── gooddata-ruby/          # GoodData SDK
├── gooddata-fs/            # FUSE filesystem
└── gooddata_connectors_*/  # Connector patterns
```

---

## Energy-Saving Quick Paths

### "I need to build an OSINT feature"

1. **First**: Check `garden/sig/lib/sig/providers/` for existing providers
2. **Pattern**: Use `Sig.Provider` behaviour
3. **Example**: Any provider in that directory
4. **Time saved**: ~4 hours per provider

### "I need web scraping"

1. **First**: Check `garden/crisstal/lib/crisstal/spiders/`
2. **Pattern**: Broadway pipeline + Playwright
3. **Example**: `garden/browser-scout/` for browser management
4. **Time saved**: ~1 day for full pipeline

### "I need graph database queries"

1. **First**: Check `garden/kuzu-ex/lib/kuzu/`
2. **Pattern**: Query builder DSL
3. **Example**: `garden/kuzu-ex/examples/`
4. **Time saved**: ~2 days for SDK

### "I need LLM middleware"

1. **First**: Check `garden/prismatic/lib/prismatic/llm/middleware/`
2. **Pattern**: Middleware chain
3. **Example**: Logging, retry, cache middlewares
4. **Time saved**: ~1 day for pipeline

### "I need performance optimization"

1. **First**: Check `garden/v6/native/` for Rust NIF patterns
2. **Pattern**: Rustler NIF with resource
3. **Example**: Hash functions, heavy computation
4. **Time saved**: Variable (10x speedup potential)

---

## Repository Deep Dives

### sig (770 files) - The Crown Jewel

```
garden/sig/
├── lib/sig/
│   ├── providers/         # 250+ OSINT providers ⭐
│   ├── blackboard/        # Multi-agent coordination ⭐
│   ├── pipeline/          # GenStage processing
│   ├── intelligence/      # Fusion engine
│   └── state_machine.ex   # FSM pattern ⭐
├── lib/sig_web/
│   ├── live/              # LiveView examples
│   └── controllers/       # API patterns
└── docs/adrs/             # Architecture decisions

Best for: OSINT, multi-agent, Phoenix patterns
```

### kuzu-ex (29 files) - Graph Mastery

```
garden/kuzu-ex/
├── lib/
│   ├── kuzu.ex            # Main API
│   ├── kuzu/connection.ex # Connection pooling
│   ├── kuzu/query.ex      # Query builder ⭐
│   └── kuzu/dsl.ex        # DSL macros ⭐
└── examples/              # Usage examples

Best for: Graph database integration
```

### v6 (32 files) - Performance Patterns

```
garden/v6/
├── lib/v6/
│   ├── pipeline.ex        # Broadway ⭐
│   └── flow_processor.ex  # Flow patterns
├── native/v6_nif/
│   └── src/lib.rs         # Rust NIFs ⭐
└── lib/v6_crawlers/       # Crawler examples

Best for: Performance, data pipelines
```

---

## AIAD Tooling Integration

### Commands Available

```bash
# Supreme orchestration
/gardener [action] [target]

# Exploration
/garden-explore [topic] --depth=[quick|deep]
/garden-search [pattern] --repos=[list]

# Extraction
/garden-extract [component] --from=[repo] --to=[app]

# Analysis
/garden-analyze [type] --scope=[scope]

# Sync
/garden-sync [repo|all]
```

### Agent Integration

| Agent | Purpose | Invoke |
|-------|---------|--------|
| gardener-supreme | Supreme orchestration | `/gardener` |
| garden-explorer | Deep exploration | `/garden-explore` |
| garden-analyzer | Pattern analysis | `/garden-analyze` |
| garden-extractor | Code extraction | `/garden-extract` |

### Knowledge Integration

```yaml
Knowledge Base Files:
  - .aiad/knowledge/garden-knowledge-base.kb.md
  - .aiad/patterns/garden-patterns.library.md

Knowledge Chunks:
  - .aiad/knowledge-chunks/garden-core-rules.chunk.yaml
  - .aiad/knowledge-chunks/garden-extractable-components.chunk.yaml
  - .aiad/knowledge-chunks/garden-repository-index.chunk.yaml

Guides:
  - .aiad/guides/GARDEN-MASTER-INTEGRATION-GUIDE.md
  - .aiad/guides/GARDEN-INSPIRATION-INDEX.md (this file)
  - .aiad/guides/GARDEN-EXTRACTION-GUIDE.md

Philosophy:
  - .aiad/philosophy/GARDENING-PHILOSOPHY.md
```

---

## Common Searches

```bash
# Find GenServer implementations
/garden-search "use GenServer" --output=files

# Find behaviour definitions
/garden-search "@behaviour" --repos=tier1,tier2

# Find Phoenix LiveView patterns
/garden-search "use.*LiveView" --repos=sig,prismatic

# Find test patterns
/garden-search "describe.*do" --path=test

# Find Rust NIFs
/garden-search "rustler::nif" --repos=v6,korczis.github.io
```

---

**Classification**: Inspiration Index v1.0
**Purpose**: Quick reference for garden exploration
**Maintained By**: GARDENER SUPREME

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
