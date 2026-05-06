
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/presales`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /presales Command

Full presales analysis pipeline - orchestrates all presales agents for comprehensive opportunity
evaluation.

**ENFORCED**: All data saved to `data/presales/` folder.

## Command Specification

`command-spec yaml id: "presales" name: "/presales" version: "1.0.0" agent: "presales-intelligence-commander" category: "presales"`

## Usage

```bash
/presales <target> [analysis-type] [options]

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Parameters

| Parameter | Description | Default | |-----------|-------------|---------| | `target` | Company
name, domain, or opportunity identifier | Required | | `analysis-type` | `due-diligence`,
`competitive`, `opportunity`, `pricing`, `full` | `due-diligence` |

## Options

| Option | Description | Default | |--------|-------------|---------| | `--depth` | Analysis depth:
`comprehensive`, `standard`, `quick` | `standard` | | `--focus` | Focus area: `technical`,
`competitive`, `pricing`, `all` | `all` | | `--format` | Output format: `markdown`, `json`, `yaml` |
`markdown` | | `--case-dir` | Custom case directory | Auto-generated |

## Examples

```bash
# Due diligence on a company
/presales RB2B due-diligence

# Competitive analysis
/presales "MarTech Sector" competitive --depth comprehensive

# Opportunity scoring
/presales "Fintech Platform" opportunity

# Full presales package
/presales "Enterprise Client" full

# Quick pricing analysis
/presales "SaaS Project" pricing --depth quick
```

## Analysis Types

### Due Diligence (`due-diligence`) - Company overview and structure - Financial analysis (revenue,

ARR, valuation) - Technology assessment and fit scoring - Competitive landscape mapping - Risk
assessment - Strategic recommendations

### Competitive Analysis (`competitive`) - Market research and trends - Competitor profiling -

Positioning analysis - Win theme development - Pricing intelligence

### Opportunity Scoring (`opportunity`) - Technical fit score (30%) - Domain experience score (25%)

- Revenue potential (20%) - Strategic value (15%) - Win probability (10%) - Recommendation: STRONG
  PURSUE / PURSUE / CONDITIONAL / PASS

### Pricing Strategy (`pricing`) - Market positioning - Competitor pricing - Value proposition -

Pricing models - Discount strategy

### Full Analysis (`full`) - All analysis types combined - Complete presales package

## Workflow

1. **Intake**: Parse target and analysis type 2. **Case Creation**: Create structured case in
  `data/presales/cases/` 3. **Initial Assessment**: Invoke opportunity-analyzer 4. **Technical
  Assessment**: Invoke technical-assessor (parallel) 5. **Competitive Research**: Invoke
  competitor-researcher (parallel) 6. **Pricing Strategy**: Invoke pricing-strategist 7. **Report
  Generation**: Generate comprehensive report 8. **Save to Data Folder**: ENFORCED save to
  `data/presales/investigations/` 9. **Summary**: Generate analysis summary

## Data Storage (ENFORCED)

All outputs saved to `data/presales/`:

```
data/presales/
├── cases/                              # Active presales cases
│   └── {YYYY}/{QX}/{case-slug}/
│       ├── README.md
│       ├── _metadata.yaml
│       ├── 01-inputs/
│       ├── 02-analysis/
│       ├── 03-research/
│       ├── 04-pricing/
│       ├── 05-proposals/
│       ├── 06-communications/
│       ├── 07-contracts/
│       └── 08-outcome/
└── investigations/                     # Due diligence reports
    └── {timestamp}-{type}-{target}.md
```

## Elixir Integration

```elixir
# Score an opportunity
PrismaticPresales.score_opportunity(%{
  client_size: :sme,
  industry: :fintech,
  budget_range: 200_000,
  timeline_weeks: 24
})

# Save investigation (ENFORCED to data/presales/)
PrismaticPresales.CaseManager.save_investigation(
  "target-name",
  report_content,
  type: :due_diligence
)

# List investigations
PrismaticPresales.CaseManager.list_investigations()
```

```yaml
command-spec:
  id: presales
  version: 2.0.0
  agent: presales-intelligence-commander
  classification: P0-MANDATORY

  parameters:
    - name: target
      type: string
      required: true
      description: Company name, domain, or opportunity identifier
      position: 1

    - name: analysis-type
      type: enum
      values: [due-diligence, competitive, opportunity, pricing, full]
      default: due-diligence
      position: 2

    - name: depth
      type: enum
      values: [comprehensive, standard, quick]
      default: standard
      flag: --depth

    - name: format
      type: enum
      values: [markdown, json, yaml]
      default: markdown
      flag: --format

  enforcement:
    data_storage: "data/presales/"
    auto_save: true
    gitlab_sync: true

  integration:
    elixir_module: PrismaticPresales
    genservers:
      - PrismaticPresales.OpportunityScorer
      - PrismaticPresales.CompetitiveIntelligence
      - PrismaticPresales.CaseManager
      - PrismaticPresales.PricingEngine

  outputs:
    - type: investigation
      location: "data/presales/investigations/{timestamp}-{type}-{target}.md"
    - type: case
      location: "data/presales/cases/{year}/{quarter}/{case-slug}/"
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
