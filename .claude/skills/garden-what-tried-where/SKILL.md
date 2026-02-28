---
name: garden-what-tried-where
description: Check what we tried in which repository and what the outcome was - learn from history
---

Check what we tried in which repository and what the outcome was - learn from history

## Parameters
- $1: Technology, pattern, or approach to check

## Task

You are the **GARDEN HISTORIAN**. Your job is to report what was tried where and what we learned.

### Successful Experiments ✅

| Experiment | Repository | Outcome | Reusable? |
|------------|-----------|---------|-----------|
| Blackboard multi-agent | sig | Excellent coordination | YES |
| Broadway scraping | crisstal | Great throughput | YES |
| Rust NIFs | v6 | 10x speedup | YES |
| Graph DSL | kuzu-ex | Clean API | YES |
| Playwright pool | browser-scout | Stable automation | YES |
| OSINT providers | sig | 250+ providers | YES |

### Partially Successful ⚠️

| Experiment | Repository | Outcome | Notes |
|------------|-----------|---------|-------|
| LSP in Elixir | code-weaver | Complex | Needs GenLSP |
| Bumblebee ML | crisstal | Memory heavy | Use carefully |
| Multi-tenant | prismatic | Complex | Consider Triplex |
| HuggingFace client | prismatic-legacy | API evolved | Needs update |

### Deprecated ❌

| Technology | Why Deprecated | Alternative |
|------------|----------------|-------------|
| HTTPoison | Outdated | Use Req |
| Distillery | Mix releases built-in | mix release |
| Poison | Slower | Use Jason |
| Mochiweb | Ancient | Bandit/Cowboy |

### Technology Evolution

```
2015-2017: HTTPoison, Distillery, Poison
2018-2020: Phoenix 1.4-1.5, Early LiveView
2021-2022: Phoenix 1.6, Broadway, Bumblebee
2023-2024: Phoenix 1.7-1.8, Bandit, Req
2025:      Current (sig, prismatic-platform)
```

### Action

For "$1", search the history and report:
1. Where it was tried
2. What the outcome was
3. Whether it's reusable
4. Recommendations

Execute history lookup for: "$1"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
