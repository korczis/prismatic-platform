# AIAD AI Tooling Index

**Purpose**: Master index for AI assistants to find and use garden patterns
**Version**: 1.0.0
**Updated**: 2025-12-15

---

## Quick Start for AI Assistants

When implementing features, check these resources in order:

1. **Quick Pattern Lookup**: `.aiad/fragments/AI-QUICK-PATTERNS.frag.md`
2. **Full Pattern Index**: `.aiad/knowledge/AI-PATTERN-INDEX.yaml`
3. **Ready Components**: `.aiad/fragments/AI-COMPONENT-CATALOG.frag.md`
4. **Usage Guide**: `.aiad/prompts/pattern-reuse.prompt.md`

---

## Resource Map

```
.aiad/
├── AI-TOOLING-INDEX.md          # This file - start here
│
├── knowledge/
│   ├── AI-PATTERN-INDEX.yaml    # Machine-readable pattern catalog
│   ├── GARDEN-ROLE-AND-POSITIONING.kb.md  # Strategic context
│   └── garden-knowledge-base.kb.md        # Full knowledge base
│
├── fragments/
│   ├── AI-QUICK-PATTERNS.frag.md    # Copy-paste ready templates
│   ├── AI-COMPONENT-CATALOG.frag.md # Ready-to-extract components
│   ├── garden-repos.frag.md         # Repository catalog
│   └── garden-search-patterns.frag.md # Search patterns
│
├── prompts/
│   └── pattern-reuse.prompt.md      # Detailed usage guide
│
├── commands/
│   ├── pattern.cmd.md               # /pattern command
│   ├── garden-explore.cmd.md        # /garden-explore
│   ├── garden-extract.cmd.md        # /garden-extract
│   └── gardener.cmd.md              # /gardener (supreme)
│
├── patterns/
│   └── garden-patterns.library.md   # Full pattern library (55+)
│
├── guides/
│   └── GARDEN-MASTER-INTEGRATION-GUIDE.md  # Complete guide
│
└── philosophy/
    └── GARDENING-PHILOSOPHY.md      # GARDENing principles
```

---

## Task → Resource Lookup

| When you need to... | Use this resource |
|---------------------|-------------------|
| Find a pattern quickly | AI-QUICK-PATTERNS.frag.md |
| Look up pattern by ID | AI-PATTERN-INDEX.yaml |
| Extract a component | AI-COMPONENT-CATALOG.frag.md |
| Understand when to use pattern | AI-PATTERN-INDEX.yaml (use_when/avoid_when) |
| See full pattern details | garden-patterns.library.md |
| Run pattern command | `/pattern find "task"` |

---

## Pattern Categories Summary

| Category | Count | Key Patterns |
|----------|-------|--------------|
| **GenServer** | 4 | basic, state_machine, registry, pooled |
| **Phoenix/LiveView** | 3 | form, streams, pubsub |
| **Data Processing** | 3 | broadway, flow, task_dag |
| **Behaviour** | 2 | provider, middleware |
| **Error Handling** | 2 | with_clause, result_tuple |
| **Graph Database** | 2 | kuzu_client, graph_dsl |
| **Browser Automation** | 2 | browser_pool, page_context |
| **Rust NIFs** | 2 | basic, async |
| **Ecto** | 2 | soft_delete, multi_tenant |
| **Testing** | 2 | contract, property |
| **Caching** | 1 | multi_level |
| **API Clients** | 1 | geocoder |

---

## Ready Components

| Component | Source | Target App | Complexity |
|-----------|--------|------------|------------|
| Blackboard | sig | prismatic_agents | Medium |
| LLM Middleware | prismatic | prismatic | Low |
| KuzuDB Client | kuzu-ex | prismatic_storage_kuzudb | Medium |
| Browser Pool | browser-scout | prismatic_crawlers | Low |
| Multi-Level Cache | platform | prismatic_storage | Low |
| OSINT Providers | sig | prismatic_osint_sources | High |

---

## Commands

| Command | Purpose |
|---------|---------|
| `/pattern find "task"` | Find patterns by task |
| `/pattern show <id>` | Show pattern template |
| `/pattern component <name>` | Show component details |
| `/garden-explore "topic"` | Deep exploration |
| `/garden-extract <comp>` | Extract component |
| `/gardener status` | Garden status |

---

## AI Usage Tips

### Finding Patterns
```
# Check task_lookup in AI-PATTERN-INDEX.yaml
# Example: "worker pool" → genserver_pooled
```

### Applying Patterns
```
1. Copy template from AI-QUICK-PATTERNS.frag.md
2. Replace MyApp → Prismatic (or specific app)
3. Replace Entity/Item with your domain
4. Add @impl true for callbacks
5. Add dependencies to mix.exs
```

### Extracting Components
```
1. Check AI-COMPONENT-CATALOG.frag.md
2. Copy full template
3. Transform namespace
4. Add to supervision tree
5. Run tests
```

---

## Source Statistics

| Metric | Value |
|--------|-------|
| Total Repositories | 109 |
| Total Patterns | 55+ |
| Ready Components | 14 |
| OSINT Providers | 250+ |
| Languages | 6+ |
| History | 20+ years |

---

**This is the master index for AI pattern reuse.**
**Start here, then follow links to specific resources.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
