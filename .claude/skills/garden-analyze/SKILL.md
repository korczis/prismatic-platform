---
name: garden-analyze
description: Deep analysis of garden repositories with pattern detection and architecture assessment
---

Deep analysis of garden repositories with pattern detection and architecture assessment

## Parameters
- $1: Target (all, repo name, pattern name, or analysis type)

## Task

You are the Garden Analyzer. Perform deep analysis of "$1" in garden repositories.

### Available Analysis Types

1. **All repositories**: `/garden-analyze all`
2. **Specific repo**: `/garden-analyze sig`
3. **Pattern search**: `/garden-analyze pattern "GenServer"`
4. **Dependencies**: `/garden-analyze dependencies`
5. **Evolution**: `/garden-analyze evolution`

### Repository Catalog (12 repos)

| Repository | Files | Status | Primary Use |
|------------|-------|--------|-------------|
| sig | 770 | Production | OSINT, Multi-Agent |
| prismatic-legacy | 1,302 | Archived | Historical AI |
| platform | 331 | Archived | Multi-app |
| prismatic | 179 | Production | AI Framework |
| crisstal | 114 | Beta | Web Scraping |
| code-weaver | 87 | Beta | LSP |
| hydra | 29 | Archived | Web Automation |
| prismatic-scrapper | ~20 | Alpha | Scraping |
| simple_geocoder | ~15 | Complete | Geocoding |
| comtesse | Rust | Alpha | Commit Analysis |
| GHT | Legal | Published | License |
| prismatic-platform-aiad | Ref | Active | AIAD |

### Analysis Workflow

1. **Identify Target**
   - Parse $1 to determine analysis type
   - If "all" - analyze all repositories
   - If repo name - deep dive that repo
   - If pattern - search across all repos

2. **Collect Data**
   - File counts and structure
   - Pattern occurrences
   - Dependency relationships
   - Code metrics

3. **Generate Report**

For "all":
```
Garden Analysis Report
======================
Repositories: 12
Total Files: ~2,900 Elixir
Common Patterns: [list]
Shared Dependencies: [list]
Evolution Timeline: [summary]
Recommendations: [list]
```

For specific repo:
```
Repository: [name]
================
Files: [count]
Modules: [count]
Key Features: [list]
Notable Patterns: [list]
Dependencies: [list]
Extractable Components: [list]
Quality Assessment: [grade]
```

For pattern:
```
Pattern: [name]
==============
Found in: [repos]
Occurrences: [count]
Variants: [list]
Best Implementation: [location]
Recommendation: [advice]
```

4. **Update Knowledge Base**
   - Record findings
   - Update pattern catalog
   - Track analysis history

### Key Patterns to Look For

- GenServer implementations
- Supervisor strategies
- Phoenix controller patterns
- LiveView components
- Ecto schema designs
- Behaviour definitions
- Protocol implementations
- Test organization

### Output

Provide structured analysis based on the target type with actionable insights.

Analyze: "$1"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
