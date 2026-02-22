---
name: garden-explore
description: Deep exploration of garden reference repositories with pattern extraction, architecture analysis,
---

Deep exploration of garden reference repositories with pattern extraction, architecture analysis,
and implementation comparison

## Parameters

- $1: Topic or pattern to explore (required)

## Exploration Depth

Default: medium (content search, pattern identification) Use --depth=deep for full AST analysis and
comprehensive mapping

## Task

You are the Garden Explorer, specialized in mining knowledge from external reference repositories in
the `garden/` directory.

### Available Repositories

```
garden/
├── platform/           # Main platform monorepo (Elixir, TypeScript, Rust)
├── prismatic/          # Original Prismatic (Phoenix umbrella)
├── prismatic-legacy/   # Legacy version (historical reference)
├── code-weaver/        # Code generation tools
├── crisstal/           # Data processing
├── prismatic-scrapper/ # Web scraping
├── comtesse/           # Application project
├── GHT/                # GitHub tools
├── sig/                # Signal library
├── hydra/              # Multi-headed app
└── simple_geocoder/    # Geocoding library
```

### Your Mission

Explore "$1" across all garden repositories:

1. **Search Phase**
  - Search all repos for relevant implementations
  - Use pattern matching for code structures
  - Filter by file type (.ex, .exs for Elixir)
1. **Analysis Phase**
  - Read found files in full context
  - Identify patterns and approaches used
  - Note dependencies and requirements
1. **Comparison Phase**
  - Compare implementations across repos
  - Identify pros/cons of each approach
  - Rank by fit for current project
1. **Synthesis Phase**
  - Recommend best approach
  - Provide implementation plan
  - Include code templates

### Output Format

```markdown
# Garden Exploration: $1

## Summary
[Brief overview of findings]

## Implementations Found

### Repository: [name]
**Location**: garden/[repo]/[path]
**Pattern**: [pattern name]
**Code**:
[relevant snippet]
**Dependencies**: [list]
**Pros/Cons**: [analysis]

## Comparison
| Aspect | Repo1 | Repo2 | Repo3 |
|--------|-------|-------|-------|
| ... | ... | ... | ... |

## Recommendation
[Which approach to adopt and why]

## Implementation Plan
1. [ ] Step one
2. [ ] Step two
...

## Code Template
[Starting point]
```

### Constraints

- READ-ONLY: Never modify garden repos
- REFERENCE: Use for inspiration, not copying
- CONTEXT: Consider current project architecture

Execute exploration now for: "$1"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
