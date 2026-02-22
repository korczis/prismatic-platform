---
name: presales-price
description: Pricing strategy - develops pricing options, cost analysis, and ROI modeling.
---

# /presales-price Command

Pricing strategy - develops pricing options, cost analysis, and ROI modeling.

## Command Specification

`command-spec yaml id: "presales-price" name: "/presales-price" version: "1.0.0" agent: "pricing-strategist" category: "presales"`

## Usage

```bash
/presales-price <opportunity> [options]
```

## Options

| Option | Description | Default | |--------|-------------|---------| | `--model` | Pricing model:
`t&m`, `fixed`, `value`, `hybrid` | Auto-select | | `--margin` | Target margin: `standard`,
`premium`, `competitive` | `standard` | | `--competitive` | Include competitive pricing analysis |
`true` | | `--roi` | Include client ROI analysis | `true` |

## Examples

```bash
# Full pricing strategy
/presales-price "Enterprise CRM"

# Fixed price model with premium margin
/presales-price "Custom Portal" --model fixed --margin premium

# Competitive pricing analysis
/presales-price "Web Application" --competitive true
```

## Output

Generates pricing strategy including: - Cost breakdown (direct, indirect, risk buffer) - Pricing
options (conservative, aggressive, premium) - Margin analysis - Competitive pricing comparison -
Client ROI analysis - Negotiation guidelines

```yaml
command-spec:
  id: presales-price
  version: 1.0.0
  agent: pricing-strategist
  classification: P1-HIGH
  parameters:
    - name: opportunity
      type: string
      required: true
      description: Opportunity name or case ID
    - name: model
      type: enum
      values: [t&m, fixed, value, hybrid, auto]
      default: auto
    - name: margin
      type: enum
      values: [standard, premium, competitive]
      default: standard
    - name: competitive
      type: boolean
      default: true
    - name: roi
      type: boolean
      default: true
  outputs:
    - pricing-strategy
    - cost-analysis
    - roi-model
    - negotiation-guidelines
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
