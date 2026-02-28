---
name: presales-analyze
description: Initial opportunity analysis - extracts requirements, assesses fit, and generates opportunity score.
---

# /presales-analyze Command

Initial opportunity analysis - extracts requirements, assesses fit, and generates opportunity score.

## Command Specification

`command-spec yaml id: "presales-analyze" name: "/presales-analyze" version: "1.0.0" agent: "opportunity-analyzer" category: "presales"`

## Usage

```bash
/presales-analyze <input-source> [options]
```

## Options

| Option | Description | Default | |--------|-------------|---------| | `--depth` | Analysis depth:
`full` or `quick` | `full` | | `--output` | Output format: `md`, `json`, `yaml` | `md` | | `--case`
| Existing case ID to update | None |

## Input Sources

- Direct text/paste - File path (PDF, DOCX, TXT, MD) - URL (Google Drive, web page) - Email thread
  reference

## Examples

```bash
# Analyze from text input
/presales-analyze "Client wants a modern web portal with real-time features..."

# Analyze from file
/presales-analyze ./inputs/rfp-document.pdf

# Analyze from URL
/presales-analyze https://drive.google.com/file/d/xxx

# Quick analysis only
/presales-analyze "Brief description" --depth quick
```

## Output

Generates initial assessment including: - Opportunity score (0-100) - Extracted requirements -
Technical fit assessment - Red flags and risks - Recommended next steps

```yaml
command-spec:
  id: presales-analyze
  version: 1.0.0
  agent: opportunity-analyzer
  classification: P1-HIGH
  parameters:
    - name: input-source
      type: string
      required: true
      description: Text, file path, or URL to analyze
    - name: depth
      type: enum
      values: [full, quick]
      default: full
    - name: output
      type: enum
      values: [md, json, yaml]
      default: md
    - name: case
      type: string
      required: false
      description: Existing case ID to update
  outputs:
    - initial-assessment
    - opportunity-score
    - requirement-matrix
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
