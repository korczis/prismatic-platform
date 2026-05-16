---
"name": "ma-analyze"
"description": "Execute comprehensive M&A due diligence analysis across all domains"
"argument-hint": "[DEAL-ID] [scope]"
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

**MANDATORY FIRST ACTION** (binding for `/ma-analyze`):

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


# /ma-analyze - M&A Comprehensive Analysis Command

| Attribute | Value |
|-----------|-------|
| **Classification** | CONFIDENTIAL - STRATEGIC |
| **Operational Authority** | M&A Deal Manager + Multi-Domain Specialists |
| **Mission Type** | Comprehensive Multi-Domain Due Diligence |
| **Data Storage** | ENFORCED: data/presales/ma/deals/{deal-id}/02-due-diligence/ |

Execute comprehensive due diligence analysis across financial, technical, market, risk, and legal domains with coordinated specialist deployment.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Deal ID** | $1 (required) |
| **Analysis Scope** | $2 (default: full) |
| **Multi-Agent Coordination** | AUTOMATIC |
| **Parallel Execution** | ENABLED |

## M&A Comprehensive Analysis Command

Initiating comprehensive due diligence for deal: **$1** with scope: **${2:-full}**

### Analysis Scopes

#### Quick Analysis (4-8 hours)
```
Quick Due Diligence:
├── Financial Overview: High-level financial health assessment
├── Tech Stack Review: Technology landscape identification
├── Market Snapshot: Industry positioning and competition
├── Risk Screening: Critical risk identification
└── Deliverable: Executive briefing (5-10 pages)
```

#### Standard Analysis (1-2 weeks)
```
Standard Due Diligence:
├── Financial Analysis: 3-year historical + valuation range
├── Technology Assessment: Stack, architecture, security posture
├── Market Intelligence: Market size, trends, competitive landscape
├── Risk Assessment: Multi-domain risk identification
├── Legal Review: Compliance, IP, contracts (basic)
└── Deliverable: Comprehensive report (30-50 pages)
```

#### Full Analysis (3-4 weeks) - DEFAULT
```
Full Due Diligence:
├── Financial Deep Dive
│   ├── 3-year historical analysis + 5-year forecast
│   ├── Quality of earnings assessment
│   ├── DCF valuation model
│   ├── Comparable company analysis
│   ├── Precedent transaction analysis
│   ├── Synergy identification and quantification
│   └── Working capital analysis
│
├── Technology Assessment
│   ├── Complete technology stack analysis
│   ├── Architecture evaluation and scoring
│   ├── Security posture assessment (Shodan, vulnerabilities)
│   ├── Technical debt quantification
│   ├── IP portfolio review
│   ├── Integration complexity estimation
│   └── Technical synergy identification
│
├── Market Intelligence
│   ├── Market sizing and growth analysis
│   ├── Competitive landscape mapping
│   ├── Customer analysis and concentration
│   ├── Distribution channel assessment
│   ├── Product/service portfolio review
│   └── Go-to-market strategy evaluation
│
├── Risk Assessment
│   ├── Financial risks (earnings quality, cash flow)
│   ├── Operational risks (customer, supplier concentration)
│   ├── Technology risks (obsolescence, security)
│   ├── Market risks (competition, disruption)
│   ├── Regulatory risks (compliance, pending regulations)
│   ├── Integration risks (cultural, systems, processes)
│   └── Strategic risks (strategic fit, execution capability)
│
├── Legal & Compliance
│   ├── Corporate structure and governance
│   ├── Material contracts review
│   ├── IP ownership and protection
│   ├── Litigation and disputes
│   ├── Regulatory compliance (GDPR, SOC2, industry-specific)
│   └── Employment and labor issues
│
└── Deliverable: Complete due diligence package (100+ pages)
```

#### Strategic Analysis (4-6 weeks)
```
Strategic Due Diligence + Integration Planning:
├── All Full Analysis components
├── Extended Integration Planning
│   ├── Detailed 100-day integration plan
│   ├── Day 1 readiness checklist
│   ├── Synergy realization roadmap
│   ├── Organizational design
│   ├── Culture integration strategy
│   └── Change management plan
├── Scenario Analysis
│   ├── Best case scenario modeling
│   ├── Base case scenario modeling
│   ├── Downside scenario modeling
│   ├── Sensitivity analysis
│   └── Risk mitigation strategies
└── Deliverable: Strategic M&A package (150+ pages)
```

### Multi-Agent Orchestration

```yaml
Coordinated Specialist Deployment:

  Financial Analysis Workstream:
    Agent: ma-financial-analyst
    Duration: 2-3 weeks (full scope)
    Deliverables:
      - Historical financial analysis (3 years)
      - Valuation models (DCF, multiples, precedent)
      - Quality of earnings report
      - Synergy quantification model
      - Financial risk assessment

  Technology Assessment Workstream:
    Agent: ma-tech-assessor
    Duration: 2-3 weeks (full scope)
    Deliverables:
      - Technology stack analysis
      - Architecture evaluation and scoring
      - Security posture assessment
      - Technical debt quantification
      - Integration complexity estimate
      - Technical synergy identification
    Support Agents:
      - ghost-recon-specialist (Shodan infrastructure scan)
      - code-review-specialist (code quality assessment)

  Market Intelligence Workstream:
    Agent: ma-market-analyst
    Duration: 2-3 weeks (full scope)
    Deliverables:
      - Market size and growth analysis
      - Competitive landscape report
      - Customer analysis
      - Product portfolio review
      - Go-to-market assessment
    Support Agents:
      - osint-intelligence-operative (market research)
      - multi-engine-osint-specialist (competitive intelligence)

  Risk Assessment Workstream:
    Agent: ma-risk-assessor
    Duration: 2-3 weeks (full scope)
    Deliverables:
      - Comprehensive risk matrix
      - Risk quantification and prioritization
      - Mitigation strategy recommendations
      - Integration risk analysis

  Integration Planning Workstream:
    Agent: ma-integration-planner
    Duration: 2-3 weeks (full scope)
    Deliverables:
      - 100-day integration plan
      - Day 1 readiness checklist
      - Synergy realization roadmap
      - Organizational design recommendations
      - Culture integration strategy

Coordination:
  Deal Manager: ma-deal-manager
  Coordination Mode: Parallel execution with weekly sync points
  Progress Tracking: Real-time dashboard updates
  Milestone Review: End of each workstream
```

### Analysis Deliverables

#### Executive Summary (5-10 pages)
```markdown
1. Deal Overview
   - Target company profile
   - Deal structure and value
   - Strategic rationale

2. Key Findings (Top 10)
   - Critical insights across all workstreams
   - Major opportunities identified
   - Significant risks discovered

3. Valuation Summary
   - Valuation range (DCF, multiples, precedent)
   - Synergy quantification
   - Recommended deal value

4. Risk Assessment Summary
   - Top 5 critical risks
   - Impact and probability assessment
   - Mitigation recommendations

5. Go/No-Go Recommendation
   - Overall assessment
   - Conditions for proceeding
   - Alternative structures to consider
```

#### Financial Analysis Report (30-40 pages)
```markdown
1. Historical Financial Performance
2. Quality of Earnings Assessment
3. Valuation Analysis (DCF, Multiples, Precedent)
4. Synergy Identification and Quantification
5. Working Capital Analysis
6. Financial Risk Assessment
7. Financial Model (Excel/Elixir)
```

#### Technology Assessment Report (20-30 pages)
```markdown
1. Technology Stack Analysis
2. Architecture Evaluation and Scoring
3. Security Posture Assessment
4. Technical Debt Quantification
5. IP Portfolio Review
6. Integration Complexity Estimation
7. Technical Synergy Opportunities
```

#### Market Intelligence Report (20-25 pages)
```markdown
1. Market Size and Growth Analysis
2. Competitive Landscape Mapping
3. Customer Analysis and Concentration
4. Product/Service Portfolio Review
5. Distribution Channel Assessment
6. Go-to-Market Strategy Evaluation
```

#### Risk Assessment Report (15-20 pages)
```markdown
1. Risk Taxonomy and Classification
2. Financial Risks
3. Operational Risks
4. Technology Risks
5. Market Risks
6. Regulatory Risks
7. Integration Risks
8. Risk Mitigation Strategy
```

#### Integration Planning Document (25-35 pages)
```markdown
1. Integration Strategy Overview
2. 100-Day Integration Plan
3. Day 1 Readiness Checklist
4. Synergy Realization Roadmap
5. Organizational Design
6. Culture Integration Strategy
7. Change Management Plan
```

### Elixir Integration

```elixir
# Launch comprehensive analysis
{:ok, analysis_id} = PrismaticPresales.MA.DealManager.start_analysis(deal_id, scope: :full)

# Monitor analysis progress
PrismaticPresales.MA.DealManager.get_analysis_progress(analysis_id)

# Get completed workstream results
{:ok, financial_report} = PrismaticPresales.MA.FinancialAnalysis.get_report(deal_id)
{:ok, tech_report} = PrismaticPresales.MA.TechAssessment.get_report(deal_id)

# Generate consolidated report
{:ok, report_path} = PrismaticPresales.MA.DealManager.generate_report(
  deal_id,
  type: :comprehensive,
  format: :pdf
)
```

### Analysis Workflow Stages

```yaml
Stage 1 - Kickoff (Day 1):
  - Workstream assignments confirmed
  - Data requests sent to target
  - Initial coordination meeting
  - Timeline and milestone review

Stage 2 - Data Collection (Day 1-5):
  - Financial statements and records
  - Technology documentation and access
  - Market research and competitor data
  - Customer and supplier information
  - Legal documents and contracts

Stage 3 - Analysis Execution (Day 5-20):
  - Financial modeling and valuation
  - Technology assessment and testing
  - Market research and competitive analysis
  - Risk identification and assessment
  - Legal and compliance review

Stage 4 - Synthesis (Day 20-25):
  - Cross-workstream findings integration
  - Synergy identification and validation
  - Risk consolidation and prioritization
  - Integration complexity assessment

Stage 5 - Reporting (Day 25-30):
  - Individual workstream reports
  - Consolidated comprehensive report
  - Executive summary preparation
  - Presentation deck creation

Stage 6 - Review and Recommendation (Day 30+):
  - Internal review and validation
  - Stakeholder presentation
  - Q&A and clarifications
  - Final go/no-go recommendation
```

### Usage Examples

```bash
# Launch full comprehensive analysis
/ma-analyze deal_ma_2025_001

# Quick analysis for time-sensitive deals
/ma-analyze deal_ma_2025_001 quick

# Standard analysis with focused scope
/ma-analyze deal_ma_2025_001 standard

# Strategic analysis with integration planning
/ma-analyze deal_ma_2025_001 strategic

# Analysis with specific workstreams only
/ma-analyze deal_ma_2025_001 --workstreams financial,technical
```

### Success Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| **Analysis Accuracy** | 90%+ | Findings validation post-close |
| **Timeline Adherence** | 95%+ | On-time workstream completion |
| **Coordination Efficiency** | 90%+ | Cross-workstream collaboration score |
| **Risk Identification** | 95%+ | % of material risks identified pre-close |
| **Valuation Accuracy** | ±15% | Predicted vs actual deal value |

### Integration with Other Commands

- **/ma-create**: Create deal before analysis
- **/ma-report**: Generate analysis reports
- **/ma-dashboard**: Monitor real-time progress
- **/ma-status**: Check analysis status
- **/investigate**: Deep target investigation
- **/orchestrate**: Multi-agent coordination

---

## Command Execution

Engaging M&A multi-domain specialist team for comprehensive due diligence...

**Deal ID**: $1
**Analysis Scope**: ${2:-full}
**Coordination Mode**: PARALLEL EXECUTION
**Expected Duration**: 3-4 weeks (full scope)
**Data Storage**: ENFORCED to data/presales/ma/deals/$1/02-due-diligence/
**Report Generation**: AUTOMATIC

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
