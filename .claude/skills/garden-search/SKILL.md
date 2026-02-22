---
name: garden-search
description: Fast pattern search across all garden reference repositories
---

Fast pattern search across all garden reference repositories

## Parameters

- $1: Search pattern (required)

## Task

Quick search across garden repositories for implementations and patterns.

### Search Execution

Execute parallel search across all garden repos:

```bash
# Search in Elixir files
rg "$1" garden/ --type elixir -n --heading -C 2

# If no results, try broader search
rg "$1" garden/ -n --heading -C 2 --glob '!_build' --glob '!deps' --glob '!node_modules'
```

### Repositories Searched

- garden/platform (Elixir, TypeScript, Rust)
- garden/prismatic (Elixir)
- garden/prismatic-legacy (Elixir)
- garden/crisstal (Elixir)
- garden/prismatic-scrapper (Elixir)
- garden/hydra (Elixir)
- garden/simple_geocoder (Elixir)
- garden/code-weaver
- garden/comtesse
- garden/GHT
- garden/sig

### Output Format

```markdown
# Search Results: $1

Found X matches in Y repositories

## garden/[repo]
**[file:line]**
[matching code with context]

## garden/[repo2]
...

## Summary
- Most matches: [repo]
- Patterns found: [list]
- Recommended files to explore: [list]
```

### Exclusions

Automatically excludes:

- _build/
- deps/
- node_modules/
- .git/
- Binary files

Search for: "$1"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
