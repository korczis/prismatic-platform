---
name: presales-case
description: Case management - create, list, update, and manage presales cases.
---

# /presales-case Command

Case management - create, list, update, and manage presales cases.

## Command Specification

`command-spec yaml id: "presales-case" name: "/presales-case" version: "1.0.0" agent: "presales-coordinator" category: "presales"`

## Usage

```bash
/presales-case <action> [options]
```

## Actions

| Action | Description | |--------|-------------| | `create` | Create new case structure | | `list`
| List all cases | | `status` | Show case status | | `update` | Update case metadata | | `close` |
Close case with outcome | | `archive` | Archive completed case |

## Examples

```bash
# Create new case
/presales-case create "Fintech Portal" --client "Tech Corp" --industry fintech

# List all active cases
/presales-case list --status active

# Show case status
/presales-case status fintech-portal

# Update case metadata
/presales-case update fintech-portal --status proposal-sent

# Close case with outcome
/presales-case close fintech-portal --outcome won --value 150000

# Archive case
/presales-case archive fintech-portal
```

## Case Structure

```
cases/YYYY/QX/{case-slug}/
├── README.md              # Case overview
├── _metadata.yaml         # Structured metadata
├── _links.yaml            # Cross-references
├── 01-inputs/             # Original documents
├── 02-analysis/           # Assessment files
├── 03-research/           # Competitive intel
├── 04-pricing/            # Pricing strategy
├── 05-proposals/          # Client deliverables
├── 06-communications/     # Email/meeting notes
├── 07-contracts/          # Legal documents
└── 08-outcome/            # Win/loss analysis
```

## Output

For `status` action:

```markdown
# Case Status: {Case Name}

**Case ID**: [id]
**Client**: [client]
**Status**: [status]
**Created**: [date]
**Updated**: [date]

## Progress
- [x] Initial Assessment
- [x] Technical Assessment
- [x] Competitive Research
- [ ] Pricing Strategy
- [ ] Proposal Draft

## Key Metrics
- Opportunity Score: XX/100
- Technical Fit: XX/100
- Estimated Value: $XXX,XXX
```

```yaml
command-spec:
  id: presales-case
  version: 1.0.0
  agent: presales-coordinator
  classification: P1-HIGH
  parameters:
    - name: action
      type: enum
      values: [create, list, status, update, close, archive]
      required: true
    - name: case-id
      type: string
      required: false
      description: Case ID (for status/update/close/archive)
    - name: client
      type: string
      required: false
    - name: industry
      type: string
      required: false
    - name: status
      type: string
      required: false
    - name: outcome
      type: enum
      values: [won, lost, no-decision]
      required: false
    - name: value
      type: number
      required: false
  outputs:
    - case-structure
    - case-status
    - case-list
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
