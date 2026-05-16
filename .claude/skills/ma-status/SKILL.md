---
name: ma-status
description: Check M&A deal status with progress, milestones, and risk summary
argument-hint: [DEAL-ID]
allowed-tools: Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob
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

**MANDATORY FIRST ACTION** (binding for `/ma-status`):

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


# /ma-status - M&A Deal Status Command

| Attribute | Value |
|-----------|-------|
| **Classification** | CONFIDENTIAL - STRATEGIC |
| **Operational Authority** | M&A Deal Manager |
| **Mission Type** | Deal Progress Monitoring |
| **Output** | CLI + Markdown Summary |

Quick status check for M&A deals with progress tracking, milestone monitoring, and risk alerts.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Deal ID** | $1 (optional - defaults to all active deals) |
| **Detail Level** | Summary / Detailed / Full |
| **Output Format** | CLI table + optional Markdown |

## M&A Status Check Command

Checking status for deal: **${1:-all-active-deals}**

### Status Output Formats

#### Summary Status (Default)
```
═══════════════════════════════════════════════════════════
M&A DEAL STATUS SUMMARY
═══════════════════════════════════════════════════════════

Deal ID: deal_ma_2025_001
Target: TechCorp Inc
Value: $150,000,000
Phase: Due Diligence (Week 3 of 4)
Overall Progress: ████████████░░░░░░░░ 60%

───────────────────────────────────────────────────────────
WORKSTREAM STATUS
───────────────────────────────────────────────────────────
Financial Analysis    ████████████████░░░░ 80%  ✓ On Track
Technology Assessment ████████████░░░░░░░░ 60%  ⚠ At Risk
Market Intelligence   ██████████████████░░ 90%  ✓ On Track
Risk Assessment       ████████░░░░░░░░░░░░ 40%  ⚠ At Risk
Integration Planning  ░░░░░░░░░░░░░░░░░░░░  0%  ○ Not Started

───────────────────────────────────────────────────────────
KEY METRICS
───────────────────────────────────────────────────────────
Timeline:           Day 21 of 90 (23% elapsed)
Days to Close:      69 days
Milestone Adherence: 85% (17 of 20 on time)
Risk Status:        2 Critical, 5 High, 12 Medium, 8 Low

───────────────────────────────────────────────────────────
UPCOMING MILESTONES
───────────────────────────────────────────────────────────
✓ Dec 27: Preliminary Assessment       [COMPLETED]
● Jan 03: Financial Data Collection    [IN PROGRESS]
○ Jan 10: Tech Stack Assessment        [PENDING - Due in 7 days]
○ Jan 17: Market Analysis Complete     [PENDING - Due in 14 days]
⚠ Jan 24: Due Diligence Complete       [PENDING - AT RISK]

───────────────────────────────────────────────────────────
CRITICAL ALERTS
───────────────────────────────────────────────────────────
⚠ Technology Assessment behind schedule (20% delay)
⚠ Critical risk identified: Customer concentration (Top 3 = 65% revenue)
🔴 ESCALATION REQUIRED: Quality of earnings issue - EBITDA adjustment needed

═══════════════════════════════════════════════════════════
```

#### Detailed Status
```
═══════════════════════════════════════════════════════════
M&A DEAL STATUS - DETAILED VIEW
═══════════════════════════════════════════════════════════

Deal Information:
─────────────────────────────────────────────────────────
Deal ID:              deal_ma_2025_001
Target Company:       TechCorp Inc
Industry:             Technology / SaaS
Domain:               techcorp.com
Deal Value:           $150,000,000
Deal Type:            Acquisition
Strategic Rationale:  Technology acquisition for AI capabilities
Created:              2025-12-13
Current Phase:        Due Diligence
Days in Phase:        21 of 28 (75%)
Target Close:         2026-03-15
Days Remaining:       69 days

Team Assignments:
─────────────────────────────────────────────────────────
Deal Manager:         ma-deal-manager
Financial Analyst:    analyst-1, analyst-2
Tech Assessor:        tech-lead-1
Market Analyst:       market-researcher-1
Risk Assessor:        risk-specialist-1
Integration Planner:  integration-manager-1

Workstream Detailed Status:
─────────────────────────────────────────────────────────

1. FINANCIAL ANALYSIS (80% Complete)
   Status:            ✓ On Track
   Owner:             analyst-1, analyst-2
   Started:           2025-12-15
   Target Complete:   2026-01-10
   Progress:
     ✓ Historical data collection      [100%]
     ✓ Financial ratio analysis        [100%]
     ● Quality of earnings assessment   [60%]
     ● DCF model development            [70%]
     ○ Comparable company analysis      [40%]
     ○ Synergy quantification           [30%]
   Key Findings:
     • ARR: $45M (25% YoY growth)
     • EBITDA Margin: 22% (industry avg: 18%)
     ⚠ Quality of earnings adjustment: -$2.5M (non-recurring revenue)

2. TECHNOLOGY ASSESSMENT (60% Complete)
   Status:            ⚠ At Risk (20% behind schedule)
   Owner:             tech-lead-1
   Started:           2025-12-18
   Target Complete:   2026-01-12
   Delay Reason:      Waiting for repository access
   Progress:
     ✓ Tech stack identification        [100%]
     ● Architecture assessment          [70%]
     ● Security posture (Shodan scan)   [50%]
     ○ Technical debt analysis          [20%]
     ○ Integration complexity estimate  [10%]
   Key Findings:
     • Stack: Elixir/Phoenix, PostgreSQL, React
     • Architecture Score: 75/100 (Good)
     ⚠ Security: 3 medium vulnerabilities identified
     • Technical Debt: Estimated $1.2M remediation cost

3. MARKET INTELLIGENCE (90% Complete)
   Status:            ✓ On Track (ahead of schedule)
   Owner:             market-researcher-1
   Started:           2025-12-14
   Target Complete:   2026-01-08
   Progress:
     ✓ Market sizing analysis           [100%]
     ✓ Competitive landscape research   [100%]
     ✓ Customer analysis                [100%]
     ● Product portfolio review          [80%]
     ○ Distribution channel assessment   [70%]
   Key Findings:
     • TAM: $8.5B (12% CAGR)
     • Market Position: #4 in niche SaaS vertical
     ⚠ Customer Concentration: Top 3 = 65% revenue (HIGH RISK)
     • NPS Score: 68 (industry avg: 45)

4. RISK ASSESSMENT (40% Complete)
   Status:            ⚠ At Risk (just started)
   Owner:             risk-specialist-1
   Started:           2025-12-20
   Target Complete:   2026-01-15
   Progress:
     ● Risk identification               [60%]
     ○ Risk quantification               [30%]
     ○ Mitigation strategy development   [20%]
   Identified Risks:
     🔴 Critical (2):
        • Customer concentration (Top 3 = 65%)
        • Key person dependency (CTO holds critical IP knowledge)
     ⚠ High (5):
        • Technology obsolescence risk
        • Security vulnerabilities
        • Market competition intensifying
        • Regulatory compliance gaps (GDPR)
        • Integration complexity

5. INTEGRATION PLANNING (0% Complete)
   Status:            ○ Not Started (scheduled for Phase 4)
   Owner:             integration-manager-1
   Scheduled Start:   2026-02-01
   Target Complete:   2026-02-28

Valuation Status:
─────────────────────────────────────────────────────────
DCF Model:               In Progress (70% complete)
  Preliminary Range:     $120M - $180M (wide range - refinement needed)
Multiples Analysis:      In Progress (40% complete)
  EV/Revenue:            3.2x (peer avg: 2.8x - 3.5x)
  EV/EBITDA:             14.5x (peer avg: 12x - 16x)
Synergy Estimate:        Preliminary
  Revenue Synergies:     $8M NPV (cross-sell opportunities)
  Cost Synergies:        $15M NPV (infrastructure consolidation)
  Total Synergy NPV:     $23M

Timeline & Milestones:
─────────────────────────────────────────────────────────
[=====COMPLETED=====][====IN PROGRESS====][===PENDING===]
Dec 13 ──── Dec 27 ──── Jan 10 ──── Jan 24 ──── Mar 15
  │            │           │           │           │
Start    Prelim Done  Financial    DD Done    Target
                       Complete              Close

Milestone Status:
  ✓ Deal Created                     Dec 13  [COMPLETED]
  ✓ Preliminary Assessment Complete  Dec 27  [COMPLETED]
  ● Financial Data Collection        Jan 03  [IN PROGRESS]
  ○ Tech Stack Assessment Complete   Jan 10  [PENDING - 7 days]
  ○ Market Analysis Complete         Jan 17  [PENDING - 14 days]
  ⚠ Due Diligence Complete           Jan 24  [AT RISK - 21 days]
  ○ Valuation Complete               Feb 14  [PENDING - 49 days]
  ○ Final Recommendation             Mar 01  [PENDING - 63 days]
  ○ Target Close Date                Mar 15  [PENDING - 69 days]

Critical Path Items:
  ⚠ Repository access for tech assessment (blocking)
  ⚠ Quality of earnings clarification needed (blocking DCF)
  ⚠ Customer concentration risk mitigation plan required

═══════════════════════════════════════════════════════════
```

#### Full Status (All Details + Export)
```
Full status includes:
- Detailed status output (above)
- Complete workstream findings to date
- Full risk register with all identified risks
- Team workload and capacity analysis
- Historical progress tracking (trend charts)
- Export to Markdown file in deal directory
```

### CLI Status Commands

```bash
# Quick summary status
/ma-status deal_ma_2025_001

# Detailed status
/ma-status deal_ma_2025_001 --detailed

# Full status with export
/ma-status deal_ma_2025_001 --full --export

# Status for all active deals
/ma-status

# Status filtered by phase
/ma-status --phase due_diligence

# Status with specific workstream focus
/ma-status deal_ma_2025_001 --workstream financial
```

### Elixir Integration

```elixir
# Get deal status
{:ok, status} = PrismaticPresales.MA.DealManager.get_status(deal_id)

# Get detailed workstream status
{:ok, workstream_status} = PrismaticPresales.MA.DealManager.get_workstream_status(
  deal_id,
  :financial_analysis
)

# Get milestone status
{:ok, milestones} = PrismaticPresales.MA.DealManager.get_milestones(deal_id)

# Get risk summary
{:ok, risks} = PrismaticPresales.MA.DealManager.get_risk_summary(deal_id)

# Export status to file
{:ok, file_path} = PrismaticPresales.MA.DealManager.export_status(
  deal_id,
  format: :markdown,
  detail_level: :full
)
```

### Status Indicators

```yaml
progress_indicators:
  symbols:
    completed: "✓"
    in_progress: "●"
    pending: "○"
    at_risk: "⚠"
    blocked: "🔴"
    ahead_schedule: "↑"
    behind_schedule: "↓"

  colors:
    on_track: "green"
    at_risk: "yellow"
    delayed: "red"
    not_started: "gray"
    completed: "blue"

  progress_bars:
    format: "████████░░░░░░░░░░░░"
    width: 20
    filled: "█"
    empty: "░"
```

### Alert Thresholds

```yaml
alert_configuration:
  critical:
    condition: "Milestone >7 days overdue OR Critical risk identified"
    action: "Immediate escalation to executive team"
    notification: "Email + Dashboard alert + SMS"

  warning:
    condition: "Workstream >20% behind schedule OR High risk identified"
    action: "Deal manager notification"
    notification: "Email + Dashboard alert"

  info:
    condition: "Milestone approaching (within 3 days)"
    action: "Team reminder"
    notification: "Dashboard alert"
```

### Usage Examples

```bash
# Check status of specific deal
/ma-status deal_ma_2025_001

# Check all deals in due diligence phase
/ma-status --phase due_diligence

# Detailed status with workstream breakdown
/ma-status deal_ma_2025_001 --detailed

# Export full status to Markdown
/ma-status deal_ma_2025_001 --full --export markdown

# Show only critical alerts
/ma-status deal_ma_2025_001 --alerts critical

# Monitor specific workstream
/ma-status deal_ma_2025_001 --workstream technology
```

### Success Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| **Status Accuracy** | 100% | Real-time data synchronization |
| **Query Response Time** | <2 seconds | Status retrieval latency |
| **Alert Reliability** | 99%+ | Alert delivery success rate |

### Integration with Other Commands

- **/ma-create**: Status available immediately after creation
- **/ma-analyze**: Status updates with analysis progress
- **/ma-report**: Generate reports from status data
- **/ma-dashboard**: Visual representation of status

---

## Command Execution

Retrieving M&A deal status...

**Deal ID**: ${1:-all-active-deals}
**Detail Level**: Summary (use --detailed or --full for more)
**Real-Time Data**: ENABLED
**Export**: Optional (use --export)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
