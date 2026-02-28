---
name: presales-assess
description: Technical assessment - evaluates technical fit, complexity, and resource requirements.
---

# /presales-assess Command

Technical assessment - evaluates technical fit, complexity, and resource requirements.

## Command Specification

`command-spec yaml id: "presales-assess" name: "/presales-assess" version: "1.0.0" agent: "technical-assessor" category: "presales"`

## Usage

```bash
/presales-assess <opportunity> [options]
```

## Options

| Option | Description | Default | |--------|-------------|---------| | `--focus` | Focus areas
(comma-separated) | `all` | | `--depth` | Assessment depth: `full` or `quick` | `full` | |
`--include-estimate` | Include effort estimation | `true` |

## Focus Areas

- `architecture` - Solution architecture assessment - `technology` - Technology stack fit -
  `complexity` - Complexity scoring - `resources` - Team and resource planning - `risks` - Technical
  risk assessment - `all` - Complete assessment

## Examples

```bash
# Full technical assessment
/presales-assess "Enterprise Integration Project"

# Focus on architecture and risks
/presales-assess "Legacy Migration" --focus architecture,risks

# Quick technical scan
/presales-assess "Small Web App" --depth quick
```

## Output

Generates technical assessment including: - Technical fit score (0-100) - Complexity scoring -
Architecture recommendation - Resource estimation - Risk assessment - Team composition
recommendation

```yaml
command-spec:
  id: presales-assess
  version: 1.0.0
  agent: technical-assessor
  classification: P1-HIGH
  parameters:
    - name: opportunity
      type: string
      required: true
      description: Opportunity name or case ID
    - name: focus
      type: string
      default: all
      description: Comma-separated focus areas
    - name: depth
      type: enum
      values: [full, quick]
      default: full
    - name: include-estimate
      type: boolean
      default: true
  outputs:
    - technical-assessment
    - architecture-recommendation
    - resource-estimate
    - risk-matrix
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
