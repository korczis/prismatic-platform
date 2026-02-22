# AIAD Garden Tooling Reference

**Version**: 1.0.0
**Purpose**: Complete reference for all garden-related AIAD tooling
**Last Updated**: 2025-12-15
**Maintainer**: GARDENER SUPREME

---

## Overview

The AIAD Garden tooling provides a comprehensive suite of agents, commands, workflows, and knowledge bases for managing the 98-repository garden ecosystem.

```
┌─────────────────────────────────────────────────────────────┐
│                    AIAD GARDEN TOOLING                       │
├─────────────────────────────────────────────────────────────┤
│  AGENTS        │  COMMANDS      │  WORKFLOWS    │  KNOWLEDGE │
│  ────────────  │  ────────────  │  ──────────── │ ──────────│
│  gardener-     │  /gardener     │  cultivation  │  kb.md     │
│  supreme       │  /garden-      │  extraction   │  chunks    │
│  garden-       │    explore     │  analysis     │  patterns  │
│  explorer      │  /garden-      │  sync         │  guides    │
│  garden-       │    extract     │               │  philosophy│
│  analyzer      │  /garden-      │               │            │
│  garden-       │    analyze     │               │            │
│  extractor     │  /garden-sync  │               │            │
│                │  /garden-      │               │            │
│                │    search      │               │            │
└─────────────────────────────────────────────────────────────┘
```

---

## Agents

### gardener-supreme (Supreme Command)

**Location**: `.aiad/agents/gardener-supreme.agent.md`
**Authority**: Platform-wide strategic and tactical
**Purpose**: Ultimate orchestrator for all garden operations

**Capabilities**:
- Repository synchronization
- Auto-discovery of new repositories
- Full cultivation cycles
- Knowledge base management
- Subordinate agent coordination

**Invocation**:
```bash
/gardener [action] [target] [options]

# Actions:
#   sync       - Sync repositories
#   discover   - Find new repositories
#   cultivate  - Full cultivation cycle
#   analyze    - Deep analysis
#   extract    - Component extraction
#   status     - Garden overview
#   report     - Generate report
```

**Subordinates**:
- garden-explorer
- garden-analyzer
- garden-extractor
- chronic-documentation-specialist

---

### garden-explorer (Exploration Specialist)

**Location**: `.aiad/agents/garden-explorer.agent.md`
**Authority**: Domain expertise
**Purpose**: Deep exploration of repositories

**Capabilities**:
- Topic-based exploration
- Pattern discovery
- Cross-repository comparison
- Implementation search
- Inspiration synthesis

**Invocation**:
```bash
/garden-explore [topic] [options]

# Options:
#   --depth=quick|standard|deep
#   --repos=tier1,tier2,all
#   --output=report|code|both
```

**Example**:
```bash
/garden-explore "GenServer patterns" --depth=deep --repos=sig,prismatic
```

---

### garden-analyzer (Analysis Specialist)

**Location**: `.aiad/agents/garden-analyzer.agent.md`
**Authority**: Domain expertise
**Purpose**: Pattern detection and architecture analysis

**Capabilities**:
- Pattern frequency analysis
- Architecture assessment
- Dependency mapping
- Evolution tracking
- Gap identification

**Invocation**:
```bash
/garden-analyze [type] [options]

# Types:
#   patterns     - Pattern detection
#   architecture - Architecture assessment
#   dependencies - Dependency mapping
#   evolution    - Evolution tracking
#   gaps         - Gap analysis

# Options:
#   --scope=all|tier1|tier2|[repo]
#   --depth=quick|standard|deep
#   --output=report|json|yaml
```

**Example**:
```bash
/garden-analyze patterns --scope=tier1 --depth=deep
```

---

### garden-extractor (Extraction Specialist)

**Location**: `.aiad/agents/garden-extractor.agent.md`
**Authority**: Domain expertise
**Purpose**: Code extraction and migration

**Capabilities**:
- Component extraction
- Namespace transformation
- Dependency resolution
- Test migration
- Quality verification

**Invocation**:
```bash
/garden-extract [component] [options]

# Options:
#   --from=[repo]        - Source repository
#   --to=[app]           - Target application
#   --preview            - Preview only, no changes
#   --execute            - Execute extraction
#   --namespace=[ns]     - Custom namespace
#   --filter=[pattern]   - Filter files
```

**Example**:
```bash
/garden-extract blackboard --from=sig --to=apps/prismatic_agents --preview
```

---

## Commands

### /gardener (Supreme Orchestration)

**Location**: `.aiad/commands/gardener.cmd.md`

```bash
# Sync all repositories
/gardener sync all

# Discover new repositories
/gardener discover

# Full cultivation cycle
/gardener cultivate --scope=all

# Generate status report
/gardener status --verbose

# Generate comprehensive report
/gardener report --format=markdown
```

---

### /garden-explore (Deep Exploration)

**Location**: `.aiad/commands/garden-explore.cmd.md`

```bash
# Explore a topic
/garden-explore "web scraping" --depth=deep

# Compare implementations
/garden-explore compare "caching" --across=tier1,tier2

# Find inspiration
/garden-explore inspire "real-time updates"
```

---

### /garden-extract (Component Extraction)

**Location**: `.aiad/commands/garden-extract.cmd.md`

```bash
# List extractable components
/garden-extract --list

# Preview extraction
/garden-extract blackboard --from=sig --to=apps/prismatic_agents --preview

# Execute extraction
/garden-extract blackboard --from=sig --to=apps/prismatic_agents --execute
```

---

### /garden-analyze (Analysis)

**Location**: `.aiad/commands/garden-analyze.cmd.md`

```bash
# Pattern analysis
/garden-analyze patterns --scope=all

# Architecture analysis
/garden-analyze architecture --repo=sig

# Dependency mapping
/garden-analyze dependencies --component=blackboard
```

---

### /garden-search (Quick Search)

**Location**: `.aiad/commands/garden-search.cmd.md`

```bash
# Search for pattern
/garden-search "use GenServer"

# Search in specific repos
/garden-search "@behaviour" --repos=sig,prismatic

# Search with context
/garden-search "handle_call" --context=5
```

---

### /garden-sync (Repository Sync)

**Location**: `.aiad/commands/garden-sync.cmd.md`

```bash
# Sync all
/garden-sync all

# Sync specific repo
/garden-sync sig

# Sync with force update
/garden-sync all --force
```

---

## Workflows

### garden-cultivation.workflow.md

**Location**: `.aiad/workflows/garden-cultivation.workflow.md`

**Phases**:
1. Discovery & Sync (5-10 min)
2. Analysis (10-20 min)
3. Identification (5-10 min)
4. Exploration (10-30 min)
5. Extraction (variable)
6. Integration (10-20 min)
7. Documentation (5-10 min)

**Invocation**:
```bash
/gardener cultivate --scope=all --depth=standard
```

---

## Knowledge Base

### Core Files

| File | Purpose | Location |
|------|---------|----------|
| Knowledge Base | Complete garden KB | `.aiad/knowledge/garden-knowledge-base.kb.md` |
| Pattern Library | All 55+ patterns | `.aiad/patterns/garden-patterns.library.md` |
| Philosophy | Gardening principles | `.aiad/philosophy/GARDENING-PHILOSOPHY.md` |

### Knowledge Chunks

| Chunk | Purpose | Location |
|-------|---------|----------|
| Core Rules | Quick rules reference | `.aiad/knowledge-chunks/garden-core-rules.chunk.yaml` |
| Extractable Components | Component catalog | `.aiad/knowledge-chunks/garden-extractable-components.chunk.yaml` |
| Repository Index | Full repo index | `.aiad/knowledge-chunks/garden-repository-index.chunk.yaml` |

### Guides

| Guide | Purpose | Location |
|-------|---------|----------|
| Master Integration | Complete guide | `.aiad/guides/GARDEN-MASTER-INTEGRATION-GUIDE.md` |
| Inspiration Index | Where to find what | `.aiad/guides/GARDEN-INSPIRATION-INDEX.md` |
| Extraction Guide | How to extract | `.aiad/guides/GARDEN-EXTRACTION-GUIDE.md` |
| Tooling Reference | This file | `.aiad/guides/AIAD-GARDEN-TOOLING-REFERENCE.md` |

---

## Integration Points

### With Other AIAD Components

```yaml
integration:
  agents:
    - chronic-documentation-specialist: "Documentation updates"
    - px-architecture-coordinator: "Architecture decisions"
    - consolidation-architect: "Pattern consolidation"

  commands:
    - /orchestrate: "Can invoke garden operations"
    - /analyze: "Can include garden in analysis"
    - /evolve: "Garden patterns in evolution"

  workflows:
    - quality-check: "Verify extracted components"
    - startup: "Load garden status"

  knowledge:
    - AI-PATTERN-INDEX.yaml: "Garden patterns indexed"
    - platform-core-rules: "Garden rules included"
```

### With Platform Components

```yaml
platform_integration:
  apps:
    - prismatic_agents: "Blackboard, coordination"
    - prismatic_osint_sources: "OSINT providers"
    - prismatic_storage_kuzudb: "Graph SDK"
    - prismatic_crawlers: "Browser automation"

  storage:
    - ETS: "Garden cache"
    - PostgreSQL: "Extraction history"

  pubsub:
    - topic: "garden:events"
    - events: ["sync", "extract", "analyze"]
```

---

## Quick Reference Card

```
┌─────────────────────────────────────────────────────────────┐
│              GARDEN TOOLING QUICK REFERENCE                  │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  SYNC:        /gardener sync all                            │
│  DISCOVER:    /gardener discover                            │
│  STATUS:      /gardener status --verbose                    │
│                                                              │
│  EXPLORE:     /garden-explore "topic" --depth=deep          │
│  SEARCH:      /garden-search "pattern" --repos=sig          │
│  ANALYZE:     /garden-analyze patterns --scope=tier1        │
│                                                              │
│  EXTRACT:     /garden-extract component --from=repo         │
│               --to=app --preview                            │
│                                                              │
│  CULTIVATE:   /gardener cultivate --scope=all               │
│                                                              │
├─────────────────────────────────────────────────────────────┤
│  KNOWLEDGE LOCATIONS:                                        │
│                                                              │
│  KB:          .aiad/knowledge/garden-knowledge-base.kb.md   │
│  Patterns:    .aiad/patterns/garden-patterns.library.md     │
│  Chunks:      .aiad/knowledge-chunks/garden-*.chunk.yaml    │
│  Guides:      .aiad/guides/GARDEN-*.md                      │
│  Philosophy:  .aiad/philosophy/GARDENING-PHILOSOPHY.md      │
│                                                              │
├─────────────────────────────────────────────────────────────┤
│  REPOSITORY TIERS:                                           │
│                                                              │
│  Tier 1:      sig, prismatic (Production)                   │
│  Tier 2:      code-weaver, crisstal, kuzu-ex... (Beta)      │
│  Tier 3:      simple_geocoder, job-processor... (Libraries) │
│  Tier 4:      prismatic-legacy, platform... (Archive)       │
│  Tier 5:      comtesse, experiments... (R&D)                │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

---

**Classification**: Tooling Reference v1.0
**Purpose**: Complete AIAD garden tooling reference
**Maintained By**: GARDENER SUPREME

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
