---
name: presales-propose
description: Proposal generation - creates client-ready proposals and documents.
---

# /presales-propose Command

Proposal generation - creates client-ready proposals and documents.

## Command Specification

`command-spec yaml id: "presales-propose" name: "/presales-propose" version: "1.0.0" agent: "proposal-writer" category: "presales"`

## Usage

```bash
/presales-propose <opportunity> [options]
```

## Options

| Option | Description | Default | |--------|-------------|---------| | `--type` | Document type |
`proposal` | | `--tone` | Writing tone | `formal` | | `--format` | Output format | `md` | |
`--template` | Template to use | Auto-select |

## Document Types

- `proposal` - Full proposal document - `summary` - Executive summary (1-2 pages) - `technical` -
  Technical proposal - `deck` - Presentation deck content - `email` - Follow-up email templates

## Examples

```bash
# Generate full proposal
/presales-propose "Enterprise CRM"

# Executive summary only
/presales-propose "Web Portal" --type summary

# Technical proposal in PDF
/presales-propose "AI Integration" --type technical --format pdf

# Presentation deck content
/presales-propose "Mobile App" --type deck
```

## Output

Generates documents including: - Complete proposal with all sections - Executive summary - Technical
approach - Timeline and milestones - Investment details - Next steps - Review checklist

```yaml
command-spec:
  id: presales-propose
  version: 1.0.0
  agent: proposal-writer
  classification: P1-HIGH
  parameters:
    - name: opportunity
      type: string
      required: true
      description: Opportunity name or case ID
    - name: type
      type: enum
      values: [proposal, summary, technical, deck, email]
      default: proposal
    - name: tone
      type: enum
      values: [formal, conversational]
      default: formal
    - name: format
      type: enum
      values: [md, pdf, docx, html]
      default: md
    - name: template
      type: string
      required: false
      description: Custom template to use
  outputs:
    - proposal-document
    - executive-summary
    - review-checklist
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
