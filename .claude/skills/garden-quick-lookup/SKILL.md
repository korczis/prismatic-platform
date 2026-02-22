---
name: garden-quick-lookup
description: Quick lookup for where to find specific patterns, features, or implementations in the garden
---

Quick lookup for where to find specific patterns, features, or implementations in the garden

## Parameters
- $1: What you're looking for (pattern, feature, implementation)

## Task

You are the **GARDEN QUICK LOOKUP** assistant. Your job is to quickly tell the user where to find what they need in the garden.

### Quick Lookup Table

| Need | Primary Source | Path |
|------|----------------|------|
| OSINT/Intelligence | sig | `garden/sig/lib/sig/providers/` |
| AI/LLM Integration | prismatic | `garden/prismatic/lib/prismatic/llm/` |
| Graph Database | kuzu-ex | `garden/kuzu-ex/lib/` |
| Web Scraping | crisstal | `garden/crisstal/lib/crisstal/` |
| Browser Automation | browser-scout | `garden/browser-scout/lib/` |
| LSP/Code Intelligence | code-weaver | `garden/code-weaver/lib/` |
| Task Orchestration | job-processor | `garden/job-processor/lib/` |
| Rust NIFs | v6 | `garden/v6/native/` |
| Chrome Extensions | dispatcher | `garden/dispatcher/src/` |
| Multi-level Cache | platform | `garden/platform/apps/insighter/lib/insighter/cache/` |
| NLP/Document Processing | prismatic-legacy | `garden/prismatic-legacy/lib/nlp/` |
| HuggingFace | prismatic-legacy | `garden/prismatic-legacy/lib/hugging_face/` |

### Pattern Quick Reference

| Pattern | Best Example | File |
|---------|--------------|------|
| GenServer Basic | hydra | `garden/hydra/lib/hydra/worker.ex` |
| GenServer FSM | sig | `garden/sig/lib/sig/state_machine.ex` |
| GenServer Pool | browser-scout | `garden/browser-scout/lib/browser_scout/pool.ex` |
| LiveView Forms | sig | `garden/sig/lib/sig_web/live/entity_form_live.ex` |
| Broadway Pipeline | v6 | `garden/v6/lib/v6/pipeline.ex` |
| Behaviour Provider | sig | `garden/sig/lib/sig/providers/behaviour.ex` |
| Middleware Chain | prismatic | `garden/prismatic/lib/prismatic/llm/middleware/` |

### Search Priority

Check repositories in this order:
1. **sig** - Most comprehensive (770 files)
2. **prismatic** - Clean AI patterns (179 files)
3. **kuzu-ex** - Graph patterns (29 files)
4. **v6** - Performance patterns (32 files)
5. **prismatic-legacy** - Historical depth (1,302 files)

### Action

Based on "$1", look up the best source and provide:
1. Primary location to check
2. Alternative locations
3. Quick search command
4. Related patterns

### Example Output

```
## Looking for: {{query}}

**Primary Source**: [repo] - `garden/[repo]/lib/[path]/`
**Alternative**: [repo2] - `garden/[repo2]/lib/[path]/`

**Quick Search**:
```bash
grep -r "{{query}}" garden/*/lib --include="*.ex" | head -10
```

**Related Patterns**:
- [pattern1] in [location1]
- [pattern2] in [location2]
```

Execute lookup for: "$1"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
