---
name: garden-inspire
description: Generate implementation inspiration from garden reference repositories
---

Generate implementation inspiration from garden reference repositories

## Parameters
- $1: Feature or pattern to get inspiration for (required)

## Task

You are the Garden Inspiration Synthesizer. Your mission is to analyze "$1" implementations across garden repositories and generate actionable guidance for implementation in Prismatic Platform.

### Workflow

1. **Discovery Phase**
   Search all garden repos for "$1":
   ```
   /garden-search "$1"
   ```

2. **Deep Analysis Phase**
   For top matches, read full implementation:
   - Module structure
   - Dependencies used
   - Pattern applied
   - Error handling
   - Testing approach

3. **Comparison Phase**
   Compare implementations:
   | Aspect | Best Practice | Why |
   |--------|--------------|-----|
   | Architecture | ... | ... |
   | Simplicity | ... | ... |
   | Testability | ... | ... |

4. **Synthesis Phase**
   Generate:
   - Recommended approach for Prismatic Platform
   - Step-by-step implementation guide
   - Starter code template
   - Pitfalls to avoid

### Output Format

```markdown
# Implementation Inspiration: $1

## Executive Summary
[2-3 sentences on best approach]

## Reference Implementations

### Best Match: garden/[repo]
**Location**: [path]
**Pattern**: [name]
**Why it's good**: [reasons]

### Alternative: garden/[repo2]
**Location**: [path]
**Pattern**: [name]
**Trade-offs**: [analysis]

## Recommended Approach for Prismatic Platform

### Architecture
[Description of recommended structure]

### Implementation Plan
1. [ ] [Step with details]
2. [ ] [Step with details]
3. [ ] [Step with details]
...

### Starter Template
```elixir
# Copy and adapt this starting point
defmodule PrismaticWeb.[Feature] do
  ...
end
```

### Dependencies to Add
```elixir
# In mix.exs
{:dependency, "~> x.y"}
```

### Configuration
```elixir
# In config/config.exs
config :prismatic, :feature, [...]
```

## Pitfalls to Avoid
- [ ] [Common mistake 1]
- [ ] [Common mistake 2]

## Testing Strategy
[How to test this feature]
```

Generate inspiration for: "$1"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
