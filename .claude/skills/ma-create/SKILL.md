---
"name": "ma-create"
"description": "Create new M&A deal with complete initialization and workflow setup"
"argument-hint": "[TARGET-COMPANY] [deal-value] [strategic-rationale]"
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

**MANDATORY FIRST ACTION** (binding for `/ma-create`):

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


# /ma-create - M&A Deal Creation Command

| Attribute | Value |
|-----------|-------|
| **Classification** | CONFIDENTIAL - STRATEGIC |
| **Operational Authority** | M&A Deal Manager |
| **Mission Type** | Strategic M&A Deal Lifecycle Management |
| **Data Storage** | ENFORCED: data/presales/ma/ |

Create and initialize a new M&A deal with complete workflow setup, team assignment, and milestone tracking.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Target Company** | $1 (required) |
| **Deal Value** | $2 (optional, USD) |
| **Strategic Rationale** | $3 (optional) |
| **Timeline** | Default: 90 days |
| **Auto-Setup** | ENABLED |

## M&A Deal Creation Command

Initiating M&A deal creation for: **$1** with value: **${2:-TBD}**

### Deal Creation Workflow

```
Deal Initialization:
├── 1. Deal Registration
│   ├── Generate unique deal ID (deal_ma_YYYY_###)
│   ├── Create deal directory structure
│   ├── Initialize metadata file
│   └── Set up tracking dashboard
│
├── 2. Strategic Setup
│   ├── Define strategic rationale
│   ├── Set deal value and structure
│   ├── Establish timeline (default: 90 days)
│   └── Define success criteria
│
├── 3. Team Assignment
│   ├── Assign M&A Deal Manager
│   ├── Allocate Financial Analyst
│   ├── Allocate Tech Assessor
│   ├── Allocate Market Analyst
│   ├── Allocate Risk Assessor
│   └── Allocate Integration Planner
│
├── 4. Milestone Planning
│   ├── Phase 1: Preliminary Assessment (Week 1-2)
│   ├── Phase 2: Due Diligence (Week 3-6)
│   ├── Phase 3: Valuation (Week 7-9)
│   ├── Phase 4: Negotiation (Week 10-12)
│   └── Phase 5: Integration Planning (Week 13+)
│
└── 5. Workflow Activation
    ├── Initialize due diligence workflows
    ├── Set up automated reporting
    ├── Configure stakeholder notifications
    └── Launch executive dashboard
```

### Deal Directory Structure

```
data/presales/ma/
└── deals/
    └── {deal-id}/
        ├── README.md                    # Deal overview
        ├── _metadata.yaml               # Deal metadata
        ├── 01-preliminary/              # Initial assessment
        │   ├── target-profile.md
        │   ├── strategic-rationale.md
        │   └── initial-valuation.md
        ├── 02-due-diligence/           # Comprehensive analysis
        │   ├── financial-analysis.md
        │   ├── tech-assessment.md
        │   ├── market-analysis.md
        │   ├── risk-assessment.md
        │   └── legal-review.md
        ├── 03-valuation/               # Valuation models
        │   ├── dcf-model.md
        │   ├── multiples-analysis.md
        │   ├── synergy-model.md
        │   └── final-valuation.md
        ├── 04-negotiation/             # Deal negotiation
        │   ├── negotiation-strategy.md
        │   ├── deal-structure.md
        │   └── term-sheet.md
        ├── 05-integration/             # Post-merger planning
        │   ├── integration-plan.md
        │   ├── day-1-readiness.md
        │   └── 100-day-plan.md
        ├── 06-reporting/               # Reports and dashboards
        │   └── executive-reports/
        └── 07-outcome/                 # Final results
            └── post-mortem.md
```

### Deal Metadata Format

```yaml
deal_metadata:
  deal_id: "deal_ma_2025_001"
  created_at: "2025-12-13T10:00:00Z"
  status: "preliminary"

  target:
    company_name: "Target Corp"
    industry: "Technology"
    domain: "targetcorp.com"
    estimated_revenue: "$50M ARR"

  deal_structure:
    deal_value: "$100,000,000"
    deal_type: "acquisition"  # acquisition|merger|investment
    strategic_rationale: "Technology acquisition for AI capabilities"

  timeline:
    start_date: "2025-12-13"
    target_close_date: "2026-03-15"
    timeline_days: 90

  team:
    deal_manager: "ma-deal-manager"
    financial_analyst: "ma-financial-analyst"
    tech_assessor: "ma-tech-assessor"
    market_analyst: "ma-market-analyst"
    risk_assessor: "ma-risk-assessor"
    integration_planner: "ma-integration-planner"

  milestones:
    - name: "Preliminary Assessment"
      deadline: "2025-12-27"
      status: "in_progress"
    - name: "Due Diligence Complete"
      deadline: "2026-01-24"
      status: "pending"
    - name: "Valuation Complete"
      deadline: "2026-02-14"
      status: "pending"
    - name: "Final Recommendation"
      deadline: "2026-03-01"
      status: "pending"
```

### Deal Lifecycle States

```yaml
lifecycle_states:
  preliminary:
    description: "Initial target identification and assessment"
    duration: "1-2 weeks"
    deliverables: ["Target profile", "Strategic rationale", "High-level valuation"]

  due_diligence:
    description: "Comprehensive multi-domain analysis"
    duration: "4-6 weeks"
    deliverables: ["Financial analysis", "Tech assessment", "Market analysis", "Risk assessment"]

  valuation:
    description: "Detailed valuation modeling and synergy quantification"
    duration: "2-3 weeks"
    deliverables: ["DCF model", "Multiples analysis", "Synergy model", "Final valuation range"]

  negotiation:
    description: "Deal structure and term negotiation"
    duration: "2-4 weeks"
    deliverables: ["Negotiation strategy", "Deal structure", "Term sheet"]

  closing:
    description: "Final approvals and transaction close"
    duration: "1-2 weeks"
    deliverables: ["Final agreements", "Regulatory approvals", "Integration readiness"]

  integration:
    description: "Post-merger integration execution"
    duration: "100+ days"
    deliverables: ["Day 1 readiness", "100-day plan", "Synergy realization tracking"]

  completed:
    description: "Deal successfully closed and integrated"

  abandoned:
    description: "Deal abandoned or failed to close"
    deliverables: ["Post-mortem analysis", "Lessons learned"]
```

### Elixir Integration

The deal creation integrates with `PrismaticPresales.MA.DealManager`:

```elixir
# Create new deal
{:ok, deal} = PrismaticPresales.MA.DealManager.create_deal(%{
  target_company: "Target Corp",
  deal_value: 100_000_000,
  strategic_rationale: "Technology acquisition for AI capabilities",
  timeline_days: 90
})

# Get deal status
PrismaticPresales.MA.DealManager.get_deal_status(deal_id)

# Update deal phase
PrismaticPresales.MA.DealManager.update_status(deal_id, :due_diligence)

# Assign team members
PrismaticPresales.MA.DealManager.assign_team(deal_id, %{
  financial_analyst: "analyst-1",
  tech_assessor: "tech-lead-1"
})
```

### Automated Workflows

Upon deal creation, the following workflows are automatically triggered:

#### 1. Preliminary Assessment Workflow
- Target company profile generation
- Initial market research
- Strategic rationale validation
- High-level valuation estimate
- **Duration**: 1-2 weeks

#### 2. Due Diligence Planning
- Workstream definition and scope
- Team assignment and resource allocation
- Timeline establishment with milestones
- Stakeholder communication plan
- **Duration**: 1 week

#### 3. Executive Dashboard Setup
- Real-time deal progress tracking
- Milestone adherence monitoring
- Team workload visualization
- Risk status dashboard
- **Auto-refresh**: Every 15 minutes

### Usage Examples

```bash
# Create basic deal
/ma-create "TechCorp Inc"

# Create deal with value
/ma-create "TechCorp Inc" 150000000

# Create deal with full details
/ma-create "TechCorp Inc" 150000000 "Technology acquisition for AI capabilities"

# Create deal with custom timeline
/ma-create "TechCorp Inc" --value 150M --timeline 120 --rationale "Market expansion"
```

### Success Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| **Setup Time** | <15 minutes | From command to active dashboard |
| **Team Coordination** | 90%+ | Successful team assignment rate |
| **Milestone Planning** | 100% | All milestones defined with deadlines |
| **Dashboard Availability** | 99%+ | Executive dashboard uptime |

### Integration with Other Commands

- **/ma-analyze**: Launch comprehensive due diligence
- **/ma-report**: Generate executive reports
- **/ma-dashboard**: Access real-time dashboard
- **/ma-status**: Check deal progress
- **/investigate**: Deep target company investigation
- **/orchestrate**: Multi-agent coordination

---

## Command Execution

Engaging M&A Deal Manager for deal creation and workflow initialization...

**Target**: $1
**Deal Value**: ${2:-TBD}
**Strategic Rationale**: ${3:-To be defined}
**Timeline**: 90 days (default)
**Data Storage**: ENFORCED to data/presales/ma/deals/
**Workflow**: AUTOMATIC ACTIVATION

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
