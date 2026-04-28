# Politika vynucování M&A platformy (M&A Platform Enforcement Policy)

**Version**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Status**: MANDATORY
**Effective Date**: 2025-12-13
**Classification**: STRATEGIC ENFORCEMENT
**Authority**: ECHO SQUAD DEPLOYMENT

---

## 🇨🇿 Manažerské shrnutí

Tato politika ustanovuje povinné vynucování M&A platformy (Mergers & Acquisitions — fúze a akvizice) — všechny akviziční vyšetřování, deal evaluace a due diligence aktivity automaticky aktivují komplexní sadu specializovaných agentů, workflows a kvalitativních bran. Cílem je zajistit, že žádná M&A operace neprobíhá ad-hoc bez strukturované metodologie, ale prochází standardizovaným pipeline pokrývajícím finanční analýzu, technologické posouzení, market intelligence, risk assessment a integrační plánování.

Detekce M&A kontextu je automatická a probíhá ve čtyřech vrstvách. **Klíčová slova** v investigaci (primární: "acquisition", "merger", "M&A", "due diligence", "deal", "target company", "valuation"; sekundární: "synergy", "integration", "strategic rationale"). **Presales indikátory** (`/presales` příkaz s deal kontextem, případy typu "M&A", "strategic transaction"). **OSINT indikátory** (`/investigate` cílící na akviziční target, analýza SEC EDGAR filings, technology stack assessment s integration intent). **File system indikátory** (soubory v `data/presales/ma/`, deal tracking dokumenty). Při dosažení confidence 50+ se aktivuje automatic routing na L2 koordinátora `ma-deal-manager` a paralelní L3 specialisty: `ma-financial-analyst` (DCF, multiples, synergy quantification), `ma-tech-assessor` (Shodan integration, integration complexity), `ma-market-analyst` (TAM/SAM/SOM, Porter's Five Forces), `ma-risk-assessor` (probability × impact scoring) a `ma-integration-planner` (100-day roadmap, ADKAR framework).

Workflows aktivované automaticky zahrnují **M&A Deal Lifecycle Workflow** (90 dní, 3 go/no-go gates: Preliminary → Due Diligence → Valuation → Negotiation → Integration) a **M&A Due Diligence Workflow** (45 dní, 5 paralelních workstreams, 100+ stránkový DD package). Quality gates jsou striktní: finanční analýza minimálně 3 roky historických dat + 2 valuation metodologie + ±15% accuracy target; tech assessment kompletní stack inventory + architektonický scoring 0-100 + Shodan vulnerability assessment; market analýza s TAM/SAM/SOM metodologií + 5-letý forecast; risk assessment minimálně 20 rizik napříč 5 doménami; integration planning s ADKAR change management. Kvalitativní skóre se počítá váženým průměrem (Financial 30%, Tech 25%, Market 20%, Risk 15%, Integration 10%) s minimem 80/100 pro deal recommendation a target 90/100 pro executive presentation.

Vynucování má tři úrovně: **L1 ADVISORY** (M&A keywords detected → suggestion, user může odmítnout), **L2 RECOMMENDED** (high confidence 70%+ → automatic routing, override přes `--skip-ma-routing`) a **L3 MANDATORY** (explicit `/ma-*` commands → full activation, no override). 34 MCP tools (deal management, financial, tech, market, risk, integration — každá kategorie 5-6 nástrojů) je auto-registrováno na startup. Compliance monitoring trackuje detection rate (target 95%+), routing accuracy (98%+), quality score (85+) a time-to-first-insight (<24 hodin). Compliance s českou regulací (ČNB, FAÚ AML, GDPR) je zahrnuta v risk assessment workstream.

## Original English specification

## Overview

This policy establishes **MANDATORY** enforcement mechanisms to ensure all M&A-related investigations, deals, and due diligence activities automatically leverage the comprehensive M&A platform capabilities.

---

## Automatic M&A Detection

### Trigger Conditions

**AUTOMATIC M&A PLATFORM ACTIVATION** when ANY of the following conditions are detected:

#### 1. Investigation Keywords
- **Primary Keywords**: "acquisition", "merger", "M&A", "due diligence", "deal", "target company", "valuation"
- **Secondary Keywords**: "synergy", "integration", "target analysis", "competitive bidding", "strategic rationale"

#### 2. Presales Indicators
- `/presales` command used with deal-related context
- Investigation case type includes "M&A", "acquisition", or "strategic transaction"
- Opportunity scoring includes "strategic acquisition" or "inorganic growth"

#### 3. OSINT Indicators
- `/investigate` command targeting potential acquisition targets
- Competitive intelligence gathering for M&A purposes
- Financial filings analysis (SEC EDGAR, annual reports)
- Technology stack assessment with integration intent

#### 4. File System Indicators
- Files created in `data/presales/ma/` directory
- Investigation files containing M&A-related metadata
- Deal tracking documents or valuation models

---

## Automatic Agent Routing

### L2 Strategic Coordination

**When M&A detected → AUTOMATIC routing to**:
```yaml
Primary Coordinator: ma-deal-manager
Authority: MA_COORDINATOR
Escalation Path: supreme-coordinator → ma-deal-manager → domain specialists
```

### L3 Domain Specialists

**AUTOMATIC workstream assignments**:

1. **Financial Analysis** → `ma-financial-analyst`
   - Valuation modeling (DCF, multiples, precedent)
   - Quality of earnings assessment
   - Synergy quantification

2. **Technology Assessment** → `ma-tech-assessor`
   - Technology stack analysis
   - Architecture evaluation
   - Security posture (Shodan integration)
   - Integration complexity estimation

3. **Market Intelligence** → `ma-market-analyst`
   - Market sizing (TAM/SAM/SOM)
   - Competitive landscape analysis
   - Customer segmentation

4. **Risk Assessment** → `ma-risk-assessor`
   - Multi-domain risk identification
   - Probability × impact scoring
   - Mitigation strategies

5. **Integration Planning** → `ma-integration-planner`
   - Post-merger integration roadmap
   - Synergy realization planning
   - Cultural integration assessment

---

## Workflow Auto-Activation

### Primary Workflows

**AUTOMATICALLY activate these workflows when M&A detected**:

1. **M&A Deal Lifecycle Workflow**
   - File: `.claude/workflows/ma-deal-lifecycle-workflow.md`
   - Phases: Preliminary → Due Diligence → Valuation → Negotiation → Integration
   - Duration: 90 days target
   - Decision Points: 3 go/no-go gates

2. **M&A Due Diligence Workflow**
   - File: `.claude/workflows/ma-due-diligence-workflow.md`
   - Workstreams: Financial, Technology, Market, Risk, Legal (parallel execution)
   - Duration: 45 days target
   - Deliverables: Comprehensive DD package (100+ pages)

### Secondary Workflows

**OPTIONALLY activate based on context**:

- **Technology Integration Workflow**: For tech stack mergers
- **Cultural Integration Workflow**: For post-merger integration
- **Synergy Tracking Workflow**: For synergy realization monitoring

---

## Command Integration Enforcement

### /presales Command

**WHEN** `/presales` detects M&A opportunity:
```bash
# AUTOMATIC enhancement
/presales analyze "TechCorp Inc acquisition opportunity"

# AUTO-TRIGGERS:
# 1. M&A detection algorithm
# 2. ma-deal-manager activation
# 3. Multi-workstream due diligence
# 4. M&A template application
```

### /investigate Command

**WHEN** `/investigate` targets potential acquisition:
```bash
# AUTOMATIC M&A routing
/investigate "TechCorp Inc" --purpose acquisition-due-diligence

# AUTO-TRIGGERS:
# 1. M&A context detection
# 2. OSINT + M&A specialist coordination
# 3. Comprehensive target analysis
# 4. Deal recommendation generation
```

### New M&A Commands

**DIRECT M&A operations**:
```bash
/ma-create --target "TechCorp Inc" --value 150000000 --rationale "AI capability acquisition"
/ma-analyze --deal-id deal_ma_2025_001 --workstreams all
/ma-report --deal-id deal_ma_2025_001 --type executive
/ma-dashboard --deal-id deal_ma_2025_001
/ma-status --deal-id deal_ma_2025_001 --level detailed
```

---

## Quality Gates for M&A Deliverables

### Mandatory Quality Standards

**ALL M&A deliverables MUST meet these standards**:

#### 1. Financial Analysis Quality
- ✅ **Historical Analysis**: Minimum 3 years of financial data
- ✅ **Valuation Models**: At least 2 methodologies (DCF + multiples/precedent)
- ✅ **Synergy Quantification**: Revenue + cost synergies with NPV
- ✅ **Quality of Earnings**: Normalized EBITDA with adjustments documented
- ✅ **Accuracy Target**: ±15% of final transaction value

#### 2. Technology Assessment Quality
- ✅ **Stack Analysis**: Complete inventory with versions and dependencies
- ✅ **Architecture Score**: Quantitative scoring (0-100) with methodology
- ✅ **Security Posture**: OSINT scan (Shodan) with vulnerability assessment
- ✅ **Technical Debt**: Quantification in USD and remediation timeline
- ✅ **Integration Complexity**: Effort estimate (USD + months) with confidence interval

#### 3. Market Analysis Quality
- ✅ **Market Sizing**: TAM/SAM/SOM with methodology and sources
- ✅ **Competitive Analysis**: Porter's Five Forces with positioning
- ✅ **Customer Analysis**: Segmentation with concentration metrics
- ✅ **Growth Projections**: 5-year forecast with assumptions
- ✅ **Pricing Power**: Competitive pricing analysis

#### 4. Risk Assessment Quality
- ✅ **Risk Identification**: Minimum 20 risks across 5 domains (financial, operational, market, technical, legal)
- ✅ **Risk Quantification**: Probability (%) × Impact (%) = Risk Score
- ✅ **Mitigation Strategies**: Documented for all high/critical risks
- ✅ **Contingency Plans**: Developed for deal-breaker scenarios
- ✅ **KRI Framework**: Key Risk Indicators with monitoring thresholds

#### 5. Integration Planning Quality
- ✅ **Integration Strategy**: Comprehensive master plan with 100-day roadmap
- ✅ **Synergy Roadmap**: Timeline with milestones and accountability
- ✅ **Cultural Assessment**: OCAI framework with integration approach
- ✅ **Organizational Design**: Complete org chart with roles and compensation
- ✅ **Change Management**: ADKAR framework with communication plan

### Quality Enforcement

**PRE-DELIVERY VALIDATION**:
```bash
# AUTOMATIC quality validation before report generation
mix ma.validate --deal-id deal_ma_2025_001

# Validates:
# - All required sections complete
# - Quality metrics met
# - Data sources documented
# - Deliverables generated
# - Executive summary prepared
```

**QUALITY SCORE CALCULATION**:
```elixir
Quality Score = (
  Financial Analysis Score (0-100) × 0.30 +
  Technology Assessment Score (0-100) × 0.25 +
  Market Analysis Score (0-100) × 0.20 +
  Risk Assessment Score (0-100) × 0.15 +
  Integration Planning Score (0-100) × 0.10
)

# MINIMUM REQUIRED: 80/100 for deal recommendation
# TARGET: 90/100 for executive presentation
```

---

## Automation Scripts

### 1. M&A Detection Script

**File**: `scripts/ma/detect-ma-context.sh`

```bash
#!/usr/bin/env bash
# Automatic M&A context detection

# Input: Investigation description or command context
# Output: Boolean (M&A detected) + confidence score (0-100)

detect_ma_keywords() {
  local context="$1"
  local confidence=0

  # Primary keywords (+40 points each)
  [[ "$context" =~ (acquisition|merger|M&A|due.diligence|deal.evaluation) ]] && confidence=$((confidence + 40))

  # Secondary keywords (+20 points each)
  [[ "$context" =~ (synergy|integration|valuation|target.company) ]] && confidence=$((confidence + 20))

  # Tertiary keywords (+10 points each)
  [[ "$context" =~ (strategic.rationale|competitive.bidding|earnout) ]] && confidence=$((confidence + 10))

  # Threshold: 50+ = M&A context detected
  if [[ $confidence -ge 50 ]]; then
    echo "MA_DETECTED:$confidence"
    return 0
  else
    echo "NO_MA:$confidence"
    return 1
  fi
}
```

### 2. M&A Agent Router

**File**: `scripts/ma/route-to-ma-agents.sh`

```bash
#!/usr/bin/env bash
# Automatic M&A agent routing

# When M&A detected, route to appropriate agents
route_ma_workflow() {
  local deal_id="$1"
  local workstreams="${2:-all}"  # Default: all workstreams

  echo "🎯 ROUTING TO M&A AGENTS: $deal_id"

  # L2 Strategic Coordinator
  echo "  └─ Activating ma-deal-manager (L2 Strategic Coordinator)"

  # L3 Domain Specialists (parallel execution)
  if [[ "$workstreams" == "all" ]] || [[ "$workstreams" =~ "financial" ]]; then
    echo "    ├─ ma-financial-analyst (Financial Analysis)"
  fi

  if [[ "$workstreams" == "all" ]] || [[ "$workstreams" =~ "technical" ]]; then
    echo "    ├─ ma-tech-assessor (Technology Assessment)"
  fi

  if [[ "$workstreams" == "all" ]] || [[ "$workstreams" =~ "market" ]]; then
    echo "    ├─ ma-market-analyst (Market Intelligence)"
  fi

  if [[ "$workstreams" == "all" ]] || [[ "$workstreams" =~ "risk" ]]; then
    echo "    ├─ ma-risk-assessor (Risk Assessment)"
  fi

  if [[ "$workstreams" == "all" ]] || [[ "$workstreams" =~ "integration" ]]; then
    echo "    └─ ma-integration-planner (Integration Planning)"
  fi
}
```

### 3. M&A Setup Script

**File**: `scripts/ma/setup-ma-platform.sh`

```bash
#!/usr/bin/env bash
# One-time M&A platform setup

set -euo pipefail

echo "🚀 SETTING UP M&A PLATFORM"

# 1. Create directory structure
echo "  ├─ Creating data directories..."
mkdir -p data/presales/ma/deals
mkdir -p data/presales/ma/templates
mkdir -p data/presales/ma/reports

# 2. Install external integrations
echo "  ├─ Configuring external integrations..."
# SEC EDGAR API setup
# Shodan API setup
# GitHub API setup

# 3. Initialize database schemas
echo "  ├─ Initializing database schemas..."
mix run -e "PrismaticPresales.MA.setup()"

# 4. Load M&A templates
echo "  ├─ Loading report templates..."
cp .aiad/templates/ma/*.md data/presales/ma/templates/

# 5. Configure MCP tools
echo "  ├─ Registering MCP tools..."
mix mcp.register ma_tools

# 6. Verify setup
echo "  └─ Verifying setup..."
mix ma.validate_setup

echo "✅ M&A PLATFORM READY"
```

---

## MCP Tools Auto-Registration

### Tool Registration Enforcement

**AUTOMATICALLY register all 34 M&A MCP tools on startup**:

```elixir
# apps/prismatic_mcp/lib/prismatic_mcp/tools/ma.ex

defmodule Prismatic.MCP.Tools.MA do
  @moduledoc """
  M&A platform MCP tools (34 tools across 6 agents)
  """

  # Deal Management Tools (6 tools)
  @ma_tools [
    "ma_create_deal",
    "ma_update_deal_status",
    "ma_start_due_diligence",
    "ma_get_deal_status",
    "ma_assign_team",
    "ma_track_milestones",

    # Financial Analysis Tools (6 tools)
    "ma_extract_financial_data",
    "ma_calculate_ratios",
    "ma_build_dcf",
    "ma_calculate_multiples",
    "ma_model_synergies",
    "ma_generate_financial_summary",

    # Technology Assessment Tools (5 tools)
    "ma_analyze_tech_stack",
    "ma_evaluate_architecture",
    "ma_assess_security",
    "ma_estimate_integration",
    "ma_identify_tech_synergies",

    # Market Analysis Tools (6 tools)
    "ma_calculate_market_size",
    "ma_analyze_competitors",
    "ma_segment_customers",
    "ma_analyze_trends",
    "ma_assess_opportunities",
    "ma_evaluate_pricing",

    # Risk Assessment Tools (6 tools)
    "ma_identify_risks",
    "ma_assess_risk",
    "ma_analyze_correlations",
    "ma_develop_mitigation",
    "ma_create_contingency",
    "ma_design_monitoring",

    # Integration Planning Tools (6 tools)
    "ma_develop_integration_strategy",
    "ma_plan_synergies",
    "ma_assess_culture",
    "ma_design_organization",
    "ma_plan_system_integration",
    "ma_design_change_management"
  ]

  def list_tools, do: @ma_tools

  def auto_register do
    Enum.each(@ma_tools, &register_tool/1)
  end

  defp register_tool(tool_name) do
    Prismatic.MCP.ToolRegistry.register(tool_name, __MODULE__)
  end
end
```

---

## Enforcement Levels

### Level 1: ADVISORY (Informational)
- **Trigger**: M&A keywords detected in investigation
- **Action**: Suggest M&A platform capabilities
- **User Control**: User can decline

### Level 2: RECOMMENDED (Strong Suggestion)
- **Trigger**: High confidence M&A context (70%+)
- **Action**: Automatically route to ma-deal-manager
- **User Control**: User can override with `--skip-ma-routing`

### Level 3: MANDATORY (Enforced)
- **Trigger**: Explicit M&A commands (`/ma-*`)
- **Action**: Full M&A platform activation (non-negotiable)
- **User Control**: None (mandatory for quality assurance)

---

## Compliance Monitoring

### Automatic Compliance Tracking

**Track M&A platform usage and compliance**:

```elixir
defmodule Prismatic.MA.ComplianceMonitor do
  @moduledoc """
  Monitor M&A platform compliance and enforcement
  """

  def track_ma_detection(context, confidence) do
    Prismatic.Telemetry.emit(
      [:prismatic, :ma, :detection, :triggered],
      %{confidence: confidence},
      %{context: context}
    )
  end

  def track_agent_routing(deal_id, agents) do
    Prismatic.Telemetry.emit(
      [:prismatic, :ma, :routing, :completed],
      %{agent_count: length(agents)},
      %{deal_id: deal_id, agents: agents}
    )
  end

  def track_quality_validation(deal_id, score) do
    Prismatic.Telemetry.emit(
      [:prismatic, :ma, :quality, :validated],
      %{quality_score: score},
      %{deal_id: deal_id}
    )
  end
end
```

---

## Success Metrics

### Platform Utilization Metrics

**Track M&A platform adoption and effectiveness**:

| Metric | Target | Measurement |
|--------|--------|-------------|
| **Auto-Detection Rate** | 95%+ | % of M&A cases auto-detected |
| **Agent Routing Accuracy** | 98%+ | % of correct agent assignments |
| **Quality Score** | 85/100+ | Average deal quality score |
| **Time to First Insight** | <24 hours | From deal creation to first analysis |
| **Deliverable Completeness** | 100% | % of required sections complete |

### Business Impact Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| **Deal Velocity** | 25% faster | Time to close vs traditional |
| **Valuation Accuracy** | ±15% | Predicted vs actual price |
| **Synergy Realization** | 80%+ | Year 1 actual vs predicted |
| **Customer Satisfaction** | 95%+ | Client satisfaction rating |

---

## Enforcement Authority

**Classification**: MANDATORY
**Priority**: P0 (Highest)
**Bypass Allowed**: false (no exceptions)
**Effective Date**: 2025-12-13

**Enforcement Mechanism**: Pre-commit hooks, CI/CD gates, MCP tool auto-registration, automatic agent routing

**Non-Compliance Consequences**:
- M&A deliverables rejected if quality gates not met
- Reports not generated if mandatory sections missing
- Deals cannot proceed to next phase without compliance

---

## Policy Maintenance

**Version Control**: Semantic versioning (MAJOR.MINOR.PATCH)
**Review Cycle**: Quarterly
**Update Authority**: Strategic Command + ECHO SQUAD
**Stakeholders**: M&A Agents, Presales Team, OSINT Specialists, Quality Assurance

---

**Last Updated**: 2025-12-13
**Version**: 1.0.0
**Status**: ACTIVE - MANDATORY ENFORCEMENT
**Authority**: ECHO SQUAD DEPLOYMENT

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
