---
"name": "presales"
"description": "Presales intelligence command - Due diligence, competitive analysis, opportunity scoring"
"argument-hint": "[TARGET] [analysis-type]"
"allowed-tools": "Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob"
"model": "claude-sonnet-4-20250514"
---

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


# /presales - Presales Intelligence Command

| Attribute | Value |
|-----------|-------|
| **Classification** | CONFIDENTIAL |
| **Operational Authority** | Presales Intelligence Commander |
| **Mission Type** | Strategic Business Intelligence |
| **Data Storage** | ENFORCED: data/presales/ |

Central command for presales intelligence operations including due diligence, competitive analysis, and opportunity scoring.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Target** | $1 (company name, domain, or identifier) |
| **Analysis Type** | $2 (due-diligence, competitive, opportunity, pricing, full) |
| **Auto-Save** | ENFORCED to data/presales/investigations/ |
| **Multi-Agent Coordination** | AUTOMATIC |

## Presales Intelligence Command

Initiating presales analysis for: **$1** with type: **${2:-due-diligence}**

### Analysis Types

#### Due Diligence Analysis (default)
```
Due Diligence Operations:
├── Company Overview: Name, structure, ownership
├── Financial Analysis: Revenue, ARR, valuation estimates
├── Technology Assessment: Stack, capabilities, fit score
├── Competitive Landscape: Key competitors, market position
├── Risk Assessment: Regulatory, operational, strategic risks
├── Strategic Recommendations: Partnership, competition, acquisition
└── Deliverable: Complete due diligence report saved to data/presales/
```

#### Competitive Analysis
```
Competitive Intelligence:
├── Market Research: Industry size, trends, growth
├── Competitor Profiles: Size, strengths, weaknesses
├── Positioning Analysis: Differentiation opportunities
├── Win Themes: How to beat competition
├── Pricing Intelligence: Competitor pricing models
└── Deliverable: Competitive analysis report
```

#### Opportunity Scoring
```
Opportunity Assessment:
├── Technical Fit: Technology alignment score (0-100)
├── Domain Experience: Industry expertise match
├── Revenue Potential: Budget and value analysis
├── Strategic Value: Long-term partnership potential
├── Risk Factors: Timeline, budget, competition risks
├── Recommendation: STRONG PURSUE / PURSUE / CONDITIONAL / PASS
└── Deliverable: Opportunity scorecard
```

#### Pricing Strategy
```
Pricing Analysis:
├── Market Positioning: Premium, competitive, value
├── Competitor Pricing: Market rate analysis
├── Value Proposition: ROI and business case
├── Pricing Models: Fixed, T&M, retainer, hybrid
├── Discount Strategy: Volume, commitment incentives
└── Deliverable: Pricing recommendation
```

#### Full Analysis
```
Comprehensive Presales Package:
├── Due Diligence: Complete company analysis
├── Competitive Intelligence: Market landscape
├── Opportunity Scoring: Win probability
├── Pricing Strategy: Optimal pricing approach
├── Proposal Framework: Key themes and approach
└── Deliverable: Complete presales package
```

### Data Storage Enforcement

**ENFORCED**: All presales data is saved to `data/presales/`:

```
data/presales/
├── cases/                    # Active presales cases
│   └── YYYY/QX/{case-slug}/  # Organized by year/quarter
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
└── investigations/           # Due diligence reports
    └── YYYY-MM-DD-{type}-{target}.md
```

### Elixir Integration

The presales system integrates with `PrismaticPresales` module:

```elixir
# Score an opportunity
PrismaticPresales.score_opportunity(%{
  client_size: :sme,
  industry: :fintech,
  budget_range: 200_000,
  timeline_weeks: 24
})

# Create a case
PrismaticPresales.create_case("Target Company", client: "Client", industry: :fintech)

# Run full analysis
PrismaticPresales.analyze("case-slug", depth: :full)

# Research competitors
PrismaticPresales.research_competitors("Target", depth: :full)

# Save investigation
PrismaticPresales.CaseManager.save_investigation("target", report, type: :due_diligence)
```

### Opportunity Scoring Methodology

#### Feature Weights
| Feature | Weight | Description |
|---------|--------|-------------|
| **Tech Fit** | 30% | Technology stack alignment |
| **Domain Experience** | 25% | Industry expertise match |
| **Revenue Potential** | 20% | Budget and value analysis |
| **Strategic Value** | 15% | Long-term partnership potential |
| **Win Probability** | 10% | Competition and relationship factors |

#### Score Interpretation
| Score | Recommendation | Action |
|-------|---------------|--------|
| **80-100** | STRONG PURSUE | Prioritize, assign senior team |
| **65-79** | PURSUE | Standard pursuit with focus |
| **50-64** | CONDITIONAL | Pursue with specific conditions |
| **0-49** | PASS | Decline or minimal effort |

### Technology Expertise Scores

```yaml
Core Competencies (90-95%):
  - elixir: 0.95
  - phoenix: 0.95
  - liveview: 0.90
  - osint: 0.95
  - postgresql: 0.90

Strong Capabilities (80-89%):
  - react: 0.85
  - typescript: 0.85
  - redis: 0.85
  - ai: 0.85
  - blockchain: 0.80

Moderate (70-79%):
  - python: 0.70
  - rust: 0.75
  - nlp: 0.75
  - ethereum: 0.75
```

### Usage Examples

```bash
# Due diligence on a company
/presales RB2B due-diligence

# Competitive analysis
/presales "B2B Visitor Identification Market" competitive

# Opportunity scoring
/presales "Fintech Platform Project" opportunity

# Pricing strategy
/presales "Enterprise Client" pricing

# Full presales package
/presales "Target Company" full
```

### Report Structure

```markdown
# Presales Report: [TARGET]

## Executive Summary
- Target identification
- Key findings (5-10 critical points)
- Risk assessment summary
- Recommendation

## Company Overview
| Attribute | Value |
|-----------|-------|
| Name | ... |
| ARR | ... |
| Market | ... |
| Valuation | ... |

## Technology Assessment
- Tech stack analysis
- Fit score
- Capability gaps

## Competitive Landscape
| Competitor | Threat | Differentiator |
|------------|--------|----------------|
| ... | ... | ... |

## Risk Factors
| Risk | Severity | Mitigation |
|------|----------|------------|
| ... | ... | ... |

## Opportunity Scoring
- Score: X/100
- Recommendation: ...
- Win Probability: X%

## Strategic Recommendations
1. ...
2. ...
3. ...

## Next Steps
- [ ] Action item 1
- [ ] Action item 2
- [ ] Action item 3
```

### Integration with Other Commands

- **/investigate**: Deep target investigation
- **/orchestrate**: Multi-agent coordination
- **/osint-engines**: OSINT data enrichment
- **/archer-supreme**: Strategic mission execution

---

## Command Execution

Engaging Presales Intelligence Commander for comprehensive business analysis with opportunity scoring, competitive intelligence, and strategic recommendations...

**Target**: $1
**Analysis Type**: ${2:-due-diligence}
**Data Storage**: ENFORCED to data/presales/
**Report Generation**: AUTOMATIC

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
