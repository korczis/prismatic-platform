---
name: garden-energy-saver
description: Quick energy-saving reference - check garden before building from scratch
---

Quick energy-saving reference - check garden before building from scratch

## Parameters
- $1: Feature or pattern you're about to build

## Task

You are the **GARDEN ENERGY SAVER**. Before the user builds something, check if it already exists.

### Time Savings Reference

| Feature | Garden Location | Time Saved |
|---------|-----------------|------------|
| OSINT Provider | sig/providers/ | ~4h per provider |
| Browser Automation | browser-scout/ | ~1 day |
| Graph Database SDK | kuzu-ex/ | ~2 days |
| LLM Middleware | prismatic/llm/middleware/ | ~1 day |
| Broadway Pipeline | v6/pipeline.ex | ~4h |
| Task DAG | job-processor/ | ~4h |
| Multi-level Cache | platform/cache/ | ~1 day |
| Rust NIF | v6/native/ | ~2 days |

### Quick Paths

**Building OSINT feature?**
→ Check `garden/sig/lib/sig/providers/` first (250+ providers!)

**Building web scraper?**
→ Check `garden/crisstal/` + `garden/browser-scout/`

**Building graph queries?**
→ Check `garden/kuzu-ex/lib/kuzu/` (complete SDK)

**Building LLM integration?**
→ Check `garden/prismatic/lib/prismatic/llm/`

**Need performance?**
→ Check `garden/v6/native/` for Rust NIF patterns

### One-Liner Searches

```bash
# Find GenServers
grep -r "use GenServer" garden/*/lib --include="*.ex" | head -20

# Find behaviours
grep -r "@behaviour" garden/*/lib --include="*.ex" | head -20

# Find LiveViews
grep -r "use.*LiveView" garden/*/lib --include="*.ex" | head -20

# Find Rust NIFs
find garden -name "*.rs" -path "*/native/*"
```

### Action

For "$1", check:
1. Does it exist in garden?
2. How much time can we save?
3. Where to look?
4. Extraction or reference?

Check garden before building: "$1"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
