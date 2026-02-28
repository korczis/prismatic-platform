---
name: presales-research
description: Competitive intelligence research - analyzes competitive landscape and positioning.
---

# /presales-research Command

Competitive intelligence research - analyzes competitive landscape and positioning.

## Command Specification

`command-spec yaml id: "presales-research" name: "/presales-research" version: "1.0.0" agent: "competitor-researcher" category: "presales"`

## Usage

```bash
/presales-research <company-or-opportunity> [options]
```

## Options

| Option | Description | Default | |--------|-------------|---------| | `--competitors` | Specific
competitors to analyze | Auto-detect | | `--depth` | Research depth: `full` or `quick` | `full` | |
`--update-kb` | Update knowledge base with findings | `true` |

## Examples

```bash
# Research competitive landscape
/presales-research "Fintech Portal Project"

# Research specific competitors
/presales-research "CRM Project" --competitors "Accenture,Deloitte,Local Vendor"

# Quick competitive scan
/presales-research "Mobile App" --depth quick
```

## Output

Generates competitive analysis including: - Identified competitors - SWOT analysis per competitor -
Competitive positioning matrix - Win/loss patterns - Differentiation strategy - Pricing intelligence

```yaml
command-spec:
  id: presales-research
  version: 1.0.0
  agent: competitor-researcher
  classification: P1-HIGH
  parameters:
    - name: target
      type: string
      required: true
      description: Company name or opportunity to research
    - name: competitors
      type: string
      required: false
      description: Comma-separated list of competitors
    - name: depth
      type: enum
      values: [full, quick]
      default: full
    - name: update-kb
      type: boolean
      default: true
      description: Update knowledge base with findings
  outputs:
    - competitive-landscape
    - competitor-profiles
    - positioning-recommendations
  integrations:
    - prismatic-osint
    - google-hacking
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
