---
"name": "ma-report"
"description": "Generate M&A deal reports with comprehensive findings and recommendations"
"argument-hint": "[DEAL-ID] [report-type]"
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

**MANDATORY FIRST ACTION** (binding for `/ma-report`):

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


# /ma-report - M&A Report Generation Command

| Attribute | Value |
|-----------|-------|
| **Classification** | CONFIDENTIAL - STRATEGIC |
| **Operational Authority** | M&A Deal Manager |
| **Mission Type** | Executive Reporting and Documentation |
| **Data Storage** | ENFORCED: data/presales/ma/deals/{deal-id}/06-reporting/ |

Generate comprehensive M&A deal reports across all analysis domains with executive summaries and detailed findings.

## Mission Parameters

| Parameter | Value |
|-----------|-------|
| **Deal ID** | $1 (required) |
| **Report Type** | $2 (default: executive) |
| **Format** | PDF, Markdown, HTML |
| **Auto-Generation** | ENABLED |

## M&A Report Generation Command

Generating comprehensive report for deal: **$1** of type: **${2:-executive}**

### Report Types

#### Executive Summary (5-10 pages)
```
Executive Briefing:
├── Deal Overview
│   ├── Target company profile
│   ├── Deal structure and value
│   ├── Strategic rationale
│   └── Timeline and status
│
├── Key Findings (Top 10)
│   ├── Critical opportunities
│   ├── Major risks
│   ├── Synergy highlights
│   └── Integration challenges
│
├── Valuation Summary
│   ├── Valuation range (low-mid-high)
│   ├── Methodology overview (DCF, multiples, precedent)
│   ├── Synergy quantification
│   └── Recommended deal value
│
├── Risk Assessment
│   ├── Top 5 critical risks
│   ├── Impact and probability matrix
│   ├── Mitigation recommendations
│   └── Deal-breaker identification
│
└── Recommendation
    ├── Go/No-Go decision
    ├── Conditions for proceeding
    ├── Alternative structures
    └── Next steps
```

#### Financial Report (30-40 pages)
```
Comprehensive Financial Analysis:
├── Executive Summary (2 pages)
├── Historical Performance Analysis (5-7 pages)
│   ├── Revenue and growth trends
│   ├── Profitability analysis (gross, EBITDA, net margins)
│   ├── Cash flow generation
│   └── Financial ratio analysis
│
├── Quality of Earnings (5-7 pages)
│   ├── Revenue quality assessment
│   ├── Expense normalization
│   ├── EBITDA adjustments and bridge
│   ├── Cash flow quality
│   └── Working capital analysis
│
├── Valuation Analysis (8-10 pages)
│   ├── DCF model with assumptions
│   ├── Comparable company analysis
│   ├── Precedent transaction analysis
│   ├── Valuation range and recommendation
│   └── Sensitivity analysis
│
├── Synergy Quantification (5-7 pages)
│   ├── Revenue synergies identification
│   ├── Cost synergies identification
│   ├── Synergy realization timeline
│   ├── Implementation costs
│   └── Net present value of synergies
│
└── Financial Risk Assessment (3-5 pages)
    ├── Earnings sustainability risks
    ├── Cash flow risks
    ├── Customer concentration risks
    └── Financial covenant risks
```

#### Technology Report (20-30 pages)
```
Technology Assessment Report:
├── Executive Summary (2 pages)
├── Technology Stack Analysis (5-7 pages)
│   ├── Frontend technologies
│   ├── Backend infrastructure
│   ├── Database and storage
│   ├── Cloud and hosting
│   └── Development tools and CI/CD
│
├── Architecture Evaluation (5-7 pages)
│   ├── Architecture pattern assessment
│   ├── Modularity scoring
│   ├── Scalability analysis
│   ├── Maintainability assessment
│   └── Overall architecture score
│
├── Security Posture (4-6 pages)
│   ├── Shodan infrastructure scan results
│   ├── Vulnerability assessment
│   ├── SSL/TLS configuration
│   ├── Compliance status (SOC2, ISO27001, GDPR)
│   └── Security risk matrix
│
├── Technical Debt Analysis (3-4 pages)
│   ├── Code quality metrics
│   ├── Dependency currency
│   ├── Test coverage analysis
│   ├── Technical debt quantification
│   └── Modernization roadmap
│
├── Integration Assessment (4-6 pages)
│   ├── Integration complexity estimation
│   ├── API compatibility analysis
│   ├── Data migration planning
│   ├── System consolidation opportunities
│   └── Integration timeline and cost
│
└── Technical Synergies (2-3 pages)
    ├── Infrastructure consolidation savings
    ├── Platform unification benefits
    ├── Technology stack optimization
    └── Engineering efficiency gains
```

#### Market Intelligence Report (20-25 pages)
```
Market Analysis Report:
├── Executive Summary (2 pages)
├── Market Sizing and Growth (5-6 pages)
│   ├── Total addressable market (TAM)
│   ├── Serviceable addressable market (SAM)
│   ├── Serviceable obtainable market (SOM)
│   ├── Market growth rates and trends
│   └── Market dynamics and drivers
│
├── Competitive Landscape (6-8 pages)
│   ├── Key competitor identification
│   ├── Competitive positioning matrix
│   ├── Market share analysis
│   ├── Competitive strengths and weaknesses
│   └── Differentiation opportunities
│
├── Customer Analysis (4-5 pages)
│   ├── Customer segmentation
│   ├── Customer concentration analysis
│   ├── Customer acquisition costs (CAC)
│   ├── Customer lifetime value (LTV)
│   └── Churn analysis
│
└── Strategic Positioning (3-4 pages)
    ├── Product/service portfolio assessment
    ├── Go-to-market strategy evaluation
    ├── Distribution channel analysis
    └── Brand positioning and reputation
```

#### Risk Assessment Report (15-20 pages)
```
Comprehensive Risk Analysis:
├── Executive Summary (2 pages)
├── Risk Taxonomy and Framework (2 pages)
├── Financial Risks (3-4 pages)
│   ├── Earnings quality and sustainability
│   ├── Cash flow generation risks
│   ├── Customer concentration
│   └── Debt and covenant risks
│
├── Operational Risks (3-4 pages)
│   ├── Key person dependencies
│   ├── Supplier concentration
│   ├── Business continuity
│   └── Operational scalability
│
├── Technology Risks (2-3 pages)
│   ├── Technology obsolescence
│   ├── Security vulnerabilities
│   ├── Technical debt impact
│   └── Integration complexity
│
├── Market Risks (2-3 pages)
│   ├── Competitive threats
│   ├── Market disruption potential
│   ├── Customer retention risks
│   └── Pricing pressure
│
├── Regulatory Risks (2-3 pages)
│   ├── Compliance gaps
│   ├── Pending regulations
│   ├── Licensing and permits
│   └── Data privacy and security
│
└── Risk Mitigation Strategy (2-3 pages)
    ├── Priority risk mitigation plans
    ├── Risk monitoring framework
    ├── Contingency planning
    └── Risk ownership assignments
```

#### Integration Planning Report (25-35 pages)
```
Post-Merger Integration Plan:
├── Executive Summary (2-3 pages)
├── Integration Strategy (4-5 pages)
│   ├── Integration approach and philosophy
│   ├── Integration governance structure
│   ├── Integration timeline and phases
│   └── Success metrics and KPIs
│
├── Day 1 Readiness (5-6 pages)
│   ├── Critical path items for Day 1
│   ├── Communication plan
│   ├── IT systems access and setup
│   ├── Employee notifications
│   └── Customer communications
│
├── 100-Day Integration Plan (8-10 pages)
│   ├── Phase 1 (Days 1-30): Stabilization
│   ├── Phase 2 (Days 31-60): Quick wins
│   ├── Phase 3 (Days 61-100): Integration execution
│   └── Milestone tracking and accountability
│
├── Synergy Realization Roadmap (4-5 pages)
│   ├── Revenue synergy initiatives
│   ├── Cost synergy initiatives
│   ├── Implementation timeline
│   ├── Resource requirements
│   └── Tracking and reporting mechanisms
│
├── Organizational Design (3-4 pages)
│   ├── Org structure recommendations
│   ├── Leadership team composition
│   ├── Talent retention strategy
│   └── Workforce planning
│
└── Culture Integration (3-4 pages)
    ├── Culture assessment (target vs acquirer)
    ├── Culture integration strategy
    ├── Change management approach
    └── Employee engagement initiatives
```

#### Comprehensive Deal Package (100+ pages)
```
Complete M&A Analysis Package:
├── Executive Summary (5-10 pages)
├── Deal Overview (5 pages)
├── Financial Analysis Report (30-40 pages)
├── Technology Assessment Report (20-30 pages)
├── Market Intelligence Report (20-25 pages)
├── Risk Assessment Report (15-20 pages)
├── Integration Planning Report (25-35 pages)
└── Appendices (Variable)
    ├── Financial models (Excel/Elixir)
    ├── Detailed data tables
    ├── Supporting documentation
    └── References and sources
```

### Report Formats

#### PDF Format (Default for Executive Presentations)
```yaml
PDF Generation:
  purpose: "Board presentations, executive distribution"
  features:
    - Professional formatting with company branding
    - Table of contents with hyperlinks
    - Charts and visualizations
    - Appendices with supporting data
  tools: "wkhtmltopdf or Elixir PDF libraries"
```

#### Markdown Format (Collaboration and Version Control)
```yaml
Markdown Generation:
  purpose: "Collaborative editing, version tracking"
  features:
    - Human-readable text format
    - Easy diff and merge for revisions
    - Convertible to other formats
    - Git-friendly for version control
  storage: "data/presales/ma/deals/{deal-id}/06-reporting/"
```

#### HTML Format (Interactive Dashboards)
```yaml
HTML Generation:
  purpose: "Interactive web-based reports"
  features:
    - Interactive charts and visualizations
    - Drill-down capabilities
    - Real-time data updates
    - Responsive design for mobile/desktop
  deployment: "Phoenix LiveView dashboards"
```

### Elixir Integration

```elixir
# Generate executive summary
{:ok, report_path} = PrismaticPresales.MA.DealManager.generate_report(
  deal_id,
  type: :executive,
  format: :pdf
)

# Generate financial analysis report
{:ok, report_path} = PrismaticPresales.MA.FinancialAnalysis.generate_report(
  deal_id,
  format: :pdf
)

# Generate comprehensive deal package
{:ok, report_path} = PrismaticPresales.MA.DealManager.generate_comprehensive_package(
  deal_id,
  format: :pdf,
  sections: [:all]
)

# Generate custom report with specific sections
{:ok, report_path} = PrismaticPresales.MA.DealManager.generate_report(
  deal_id,
  type: :custom,
  sections: [:executive_summary, :financial, :risk],
  format: :pdf
)
```

### Report Templates

#### Executive Summary Template
```markdown
# M&A Executive Summary: {Target Company}

## Deal Overview
| Attribute | Value |
|-----------|-------|
| **Target** | {Company Name} |
| **Industry** | {Industry} |
| **Deal Value** | ${Value}M |
| **Deal Type** | {Acquisition/Merger/Investment} |
| **Strategic Rationale** | {Rationale} |
| **Status** | {Current Phase} |

## Key Findings

### Top Opportunities
1. **{Opportunity 1}**: {Description} - Estimated value: ${Value}M
2. **{Opportunity 2}**: {Description} - Estimated value: ${Value}M
3. **{Opportunity 3}**: {Description} - Estimated value: ${Value}M

### Top Risks
1. **{Risk 1}** (Severity: {High/Medium/Low}): {Description}
2. **{Risk 2}** (Severity: {High/Medium/Low}): {Description}
3. **{Risk 3}** (Severity: {High/Medium/Low}): {Description}

## Valuation Summary
| Methodology | Low | Mid | High |
|-------------|-----|-----|------|
| **DCF** | ${Low}M | ${Mid}M | ${High}M |
| **Multiples** | ${Low}M | ${Mid}M | ${High}M |
| **Precedent** | ${Low}M | ${Mid}M | ${High}M |
| **Weighted Average** | **${Low}M** | **${Mid}M** | **${High}M** |

**Synergies (NPV)**: ${Synergies}M over {Years} years

## Risk Matrix
| Risk Category | Critical | High | Medium | Low |
|---------------|----------|------|--------|-----|
| **Financial** | {Count} | {Count} | {Count} | {Count} |
| **Operational** | {Count} | {Count} | {Count} | {Count} |
| **Technology** | {Count} | {Count} | {Count} | {Count} |
| **Market** | {Count} | {Count} | {Count} | {Count} |
| **Regulatory** | {Count} | {Count} | {Count} | {Count} |

## Recommendation

**Decision**: {STRONG PURSUE / PURSUE / CONDITIONAL PURSUE / PASS}

**Rationale**: {2-3 sentences on recommendation rationale}

**Conditions** (if CONDITIONAL):
1. {Condition 1}
2. {Condition 2}
3. {Condition 3}

## Next Steps
- [ ] {Action item 1} (Owner: {Name}, Deadline: {Date})
- [ ] {Action item 2} (Owner: {Name}, Deadline: {Date})
- [ ] {Action item 3} (Owner: {Name}, Deadline: {Date})
```

### Usage Examples

```bash
# Generate executive summary PDF
/ma-report deal_ma_2025_001 executive

# Generate comprehensive financial report
/ma-report deal_ma_2025_001 financial

# Generate technology assessment report
/ma-report deal_ma_2025_001 technology

# Generate full deal package
/ma-report deal_ma_2025_001 comprehensive

# Generate custom report with specific sections
/ma-report deal_ma_2025_001 --sections executive,financial,risk --format pdf

# Generate Markdown version for collaboration
/ma-report deal_ma_2025_001 executive --format markdown
```

### Success Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| **Report Generation Time** | <2 hours | From request to delivery |
| **Accuracy** | 95%+ | Factual accuracy validation |
| **Stakeholder Satisfaction** | 90%+ | Report usefulness rating |
| **Revision Cycles** | <2 | Average revisions per report |

### Integration with Other Commands

- **/ma-create**: Create deal structure for reporting
- **/ma-analyze**: Generate analysis data for reports
- **/ma-dashboard**: View real-time report metrics
- **/ma-status**: Check report generation status

---

## Command Execution

Engaging M&A reporting system for comprehensive report generation...

**Deal ID**: $1
**Report Type**: ${2:-executive}
**Format**: PDF (default)
**Data Storage**: ENFORCED to data/presales/ma/deals/$1/06-reporting/
**Generation**: AUTOMATIC

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
