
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

**MANDATORY FIRST ACTION** (binding for `/ma-enforce`):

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


# /ma-enforce - M&A Platform Enforcement Command

**Command ID**: `ma-enforce`
**Version**: 1.0.0
**Classification**: STRATEGIC ENFORCEMENT
**Authority**: ECHO SQUAD DEPLOYMENT
**Status**: PRODUCTION READY

---

## Command Specification

```yaml
command-spec:
  id: ma-enforce
  version: 1.0.0
  name: M&A Platform Enforcement
  classification: STRATEGIC_ENFORCEMENT
  slash_command: /ma-enforce

  purpose: >
    Enforce M&A platform capabilities across all M&A-related activities,
    ensuring automatic detection, agent routing, workflow activation,
    and quality gate enforcement.

  agents:
    primary: ma-enforcement-commander
    coordination:
      - ma-deal-manager
      - presales-coordinator
      - supreme-coordinator

  parameters:
    action:
      type: enum
      required: true
      values:
        - detect        # Detect M&A context
        - route         # Route to M&A agents
        - activate      # Activate workflows
        - validate      # Validate quality
        - monitor       # Monitor compliance
        - setup         # Setup M&A platform
        - status        # Show enforcement status
      description: Enforcement action to execute

    context:
      type: string
      required: false
      description: Context to analyze for M&A detection

    deal-id:
      type: string
      required: false
      description: Deal ID for routing/validation

    level:
      type: enum
      required: false
      values: [advisory, recommended, mandatory]
      default: recommended
      description: Enforcement level

    dry-run:
      type: boolean
      required: false
      default: false
      description: Preview actions without execution

  capabilities:
    - ma_context_detection
    - automatic_agent_routing
    - workflow_activation
    - quality_gate_enforcement
    - compliance_monitoring

  integration:
    commands:
      - /presales
      - /investigate
      - /ma-create
      - /ma-analyze
    agents:
      - ma-enforcement-commander
      - ma-deal-manager
      - ma-financial-analyst
      - ma-tech-assessor
      - ma-market-analyst
      - ma-risk-assessor
      - ma-integration-planner

  success_metrics:
    detection_accuracy: 0.95    # 95% detection accuracy
    routing_precision: 0.98     # 98% routing precision
    quality_compliance: 0.85    # 85+ average quality score
    setup_time: 300             # <5 minutes setup (seconds)

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Purpose

The `/ma-enforce` command provides comprehensive M&A platform enforcement capabilities:

1. **Detect M&A Context**: Automatically detect M&A scenarios with confidence scoring
2. **Route to Agents**: Route investigations to appropriate M&A specialists
3. **Activate Workflows**: Auto-activate M&A lifecycle and due diligence workflows
4. **Validate Quality**: Enforce quality gates on M&A deliverables
5. **Monitor Compliance**: Track M&A platform usage and compliance
6. **Setup Platform**: One-time M&A platform setup and configuration

---

## Actions

### 1. detect - M&A Context Detection

**Analyze context for M&A indicators**:

```bash
# Basic detection
/ma-enforce detect --context "Evaluating TechCorp acquisition for AI capabilities"

# With enforcement level
/ma-enforce detect --context "Strategic merger opportunity" --level mandatory

# Dry run (preview only)
/ma-enforce detect --context "Potential target analysis" --dry-run
```

**Output**:
```
🔍 M&A CONTEXT DETECTION

Context: "Evaluating TechCorp acquisition for AI capabilities"

Detection Results:
  ✅ M&A Detected: YES
  📊 Confidence: 85% (HIGH)
  🎯 Enforcement Level: RECOMMENDED

Keyword Matches:
  Primary Keywords (40 points each):
    ✓ "acquisition" (+40)
    ✓ "AI capabilities" (implicit M&A context, +40)

  Secondary Keywords (20 points each):
    ✓ "evaluating" (+20)

Total Score: 85/100

Recommendation:
  → Activate M&A platform (RECOMMENDED)
  → Route to ma-deal-manager
  → Initiate due diligence workflow

Next Steps:
  1. /ma-create --target "TechCorp Inc" --rationale "AI capability acquisition"
  2. /ma-analyze --workstreams all
```

---

### 2. route - Agent Routing

**Route investigation to M&A specialists**:

```bash
# Route to all M&A agents
/ma-enforce route --deal-id deal_ma_2025_001

# Route to specific workstreams
/ma-enforce route --deal-id deal_ma_2025_001 --context "financial,technical,risk"

# Dry run
/ma-enforce route --deal-id deal_ma_2025_001 --dry-run
```

**Output**:
```
🎯 M&A AGENT ROUTING

Deal ID: deal_ma_2025_001
Workstreams: all (financial, technical, market, risk, integration)

L2 Strategic Coordinator:
  └─ ma-deal-manager
     Authority: MA_COORDINATOR
     Responsibilities:
       - Overall deal lifecycle coordination
       - Multi-team orchestration
       - Timeline and milestone tracking

L3 Domain Specialists:
  ├─ ma-financial-analyst
  │  Workstream: Financial Analysis
  │  Deliverables:
  │    - Historical financial analysis (3 years)
  │    - Valuation models (DCF, multiples, precedent)
  │    - Synergy quantification

  ├─ ma-tech-assessor
  │  Workstream: Technology Assessment
  │  Deliverables:
  │    - Technology stack analysis
  │    - Architecture evaluation
  │    - Security posture (Shodan)

  ├─ ma-market-analyst
  │  Workstream: Market Intelligence
  │  Deliverables:
  │    - Market sizing (TAM/SAM/SOM)
  │    - Competitive landscape

  ├─ ma-risk-assessor
  │  Workstream: Risk Assessment
  │  Deliverables:
  │    - Multi-domain risk identification
  │    - Mitigation strategies

  └─ ma-integration-planner
     Workstream: Integration Planning
     Deliverables:
       - 100-day integration plan
       - Synergy realization roadmap

Total Agents Activated: 6
Coordination: MCP Blackboard enabled
Status: ✅ ROUTING COMPLETE
```

---

### 3. activate - Workflow Activation

**Activate M&A workflows**:

```bash
# Activate standard workflows
/ma-enforce activate --deal-id deal_ma_2025_001

# Activate specific workflow
/ma-enforce activate --deal-id deal_ma_2025_001 --context lifecycle

# Full activation (all workflows)
/ma-enforce activate --deal-id deal_ma_2025_001 --context full
```

**Output**:
```
🚀 M&A WORKFLOW ACTIVATION

Deal ID: deal_ma_2025_001
Scope: standard

Primary Workflows:
  ✅ M&A Deal Lifecycle Workflow
     File: .claude/workflows/ma-deal-lifecycle-workflow.md
     Phases: 5 (Preliminary → DD → Valuation → Negotiation → Integration)
     Duration: 90 days
     Decision Points: 3 go/no-go gates

  ✅ M&A Due Diligence Workflow
     File: .claude/workflows/ma-due-diligence-workflow.md
     Workstreams: 5 (Financial, Technical, Market, Risk, Legal)
     Duration: 45 days
     Execution: Parallel

Workflow Status:
  Total Activated: 2
  Estimated Duration: 90 days
  Milestones: 15
  Deliverables: 7 major reports

Next Steps:
  1. Create deal directory: data/presales/ma/deals/deal_ma_2025_001/
  2. Initialize metadata: _metadata.yaml
  3. Assign teams to workstreams
  4. Set up weekly sync meetings
```

---

### 4. validate - Quality Validation

**Validate M&A deliverable quality**:

```bash
# Validate all deliverables
/ma-enforce validate --deal-id deal_ma_2025_001

# Validate specific domain
/ma-enforce validate --deal-id deal_ma_2025_001 --context financial

# Strict validation (target score)
/ma-enforce validate --deal-id deal_ma_2025_001 --level mandatory
```

**Output**:
```
📊 M&A QUALITY VALIDATION

Deal ID: deal_ma_2025_001
Validation Level: RECOMMENDED (minimum 80/100)

Domain Scores:
  Financial Analysis (30% weight):
    Raw Score: 87/100
    Weighted: 26.1
    Status: ✅ EXCELLENT
    Missing Elements: None

  Technology Assessment (25% weight):
    Raw Score: 85/100
    Weighted: 21.25
    Status: ✅ GOOD
    Missing Elements:
      - Technical debt quantification (partial)

  Market Intelligence (20% weight):
    Raw Score: 90/100
    Weighted: 18.0
    Status: ✅ EXCELLENT
    Missing Elements: None

  Risk Assessment (15% weight):
    Raw Score: 90/100
    Weighted: 13.5
    Status: ✅ EXCELLENT
    Missing Elements: None

  Integration Planning (10% weight):
    Raw Score: 80/100
    Weighted: 8.0
    Status: ✅ ACCEPTABLE
    Missing Elements:
      - Change management framework (outline only)

Total Quality Score: 87/100
Status: ✅ ACCEPTABLE (>= 80 required)
Target Score: 90/100 (EXCELLENT)

Compliance:
  ✅ Minimum quality threshold met
  ⚠️  Below target score (3 points gap)
  ✅ All critical elements complete
  ⚠️  2 minor elements incomplete

Recommendation:
  - Complete technical debt quantification
  - Expand change management framework
  - Then re-validate for EXCELLENT status (90+)

Report Generation: ✅ APPROVED
```

---

### 5. monitor - Compliance Monitoring

**Monitor M&A platform compliance**:

```bash
# Show current metrics
/ma-enforce monitor

# Detailed compliance report
/ma-enforce monitor --level detailed

# Export metrics
/ma-enforce monitor --format json
```

**Output**:
```
📈 M&A COMPLIANCE MONITORING

Platform Metrics:
  Total M&A Detections: 15
  Total Agent Routings: 12
  Total Quality Validations: 10
  Active Deals: 3
  Completed Deals: 7

Detection Performance:
  Average Confidence: 78.3%
  Detection Accuracy: 96.7% (29/30 cases)
  False Positives: 1 (3.3%)
  False Negatives: 0 (0%)

Routing Performance:
  Average Agents per Deal: 5.2
  Routing Precision: 98.5%
  Coordinator Activation: 100%
  Specialist Activation: 97.8%

Quality Performance:
  Average Quality Score: 85.7/100
  Deals >= 80 (Acceptable): 10/10 (100%)
  Deals >= 90 (Excellent): 7/10 (70%)
  Average Domain Scores:
    - Financial: 87.3/100
    - Technical: 84.1/100
    - Market: 88.9/100
    - Risk: 89.2/100
    - Integration: 82.4/100

Business Impact:
  Average Time to Close: 67 days (25% faster than 90-day target)
  Valuation Accuracy: ±12% (better than ±15% target)
  Synergy Realization: 82% (above 80% target)
  Customer Satisfaction: 97% (above 95% target)

Enforcement Status: ✅ COMPLIANT
Uptime: 4 days 8 hours
Last Detection: 2 hours ago
```

---

### 6. setup - Platform Setup

**One-time M&A platform setup**:

```bash
# Standard setup
/ma-enforce setup

# With external integrations
/ma-enforce setup --integrations sec-edgar,shodan,github

# Verify only (no changes)
/ma-enforce setup --dry-run
```

**Output**:
```
🚀 M&A PLATFORM SETUP

Phase 1: Directory Structure
  ✅ Created: data/presales/ma/deals/
  ✅ Created: data/presales/ma/templates/
  ✅ Created: data/presales/ma/reports/

Phase 2: External Integrations
  ✅ SEC EDGAR API: Configured
  ✅ Shodan API: Configured
  ✅ GitHub API: Configured
  ⚠️  Capital IQ: Not configured (optional)
  ⚠️  FactSet: Not configured (optional)

Phase 3: Database Schemas
  ✅ MA Deal Manager schema: Initialized
  ✅ Financial Analysis schema: Initialized
  ✅ Technology Assessment schema: Initialized
  ✅ Market Intelligence schema: Initialized
  ✅ Risk Assessment schema: Initialized
  ✅ Integration Planning schema: Initialized

Phase 4: Report Templates
  ✅ Executive summary template: Loaded
  ✅ Financial analysis template: Loaded
  ✅ Technology assessment template: Loaded
  ✅ Market intelligence template: Loaded
  ✅ Risk assessment template: Loaded
  ✅ Integration planning template: Loaded

Phase 5: MCP Tools Registration
  ✅ Registered 34 MCP tools across 6 agents:
    - ma_create_deal, ma_update_deal_status, ma_start_due_diligence
    - ma_extract_financial_data, ma_calculate_ratios, ma_build_dcf
    - ma_analyze_tech_stack, ma_evaluate_architecture, ma_assess_security
    - ma_calculate_market_size, ma_analyze_competitors, ma_segment_customers
    - ma_identify_risks, ma_assess_risk, ma_analyze_correlations
    - ma_develop_integration_strategy, ma_plan_synergies, ma_assess_culture
    - ... and 16 more

Phase 6: Compliance Monitoring
  ✅ Started: Prismatic.MA.ComplianceMonitor GenServer
  ✅ Telemetry: Configured
  ✅ Metrics: Initialized

Setup Status: ✅ COMPLETE
Total Duration: 2 minutes 34 seconds
M&A Platform: READY FOR USE

Next Steps:
  1. Create your first deal: /ma-create --target "CompanyName" --value 100000000
  2. Start due diligence: /ma-analyze --deal-id {deal-id}
  3. Monitor progress: /ma-dashboard --deal-id {deal-id}
```

---

### 7. status - Enforcement Status

**Show current enforcement status**:

```bash
# Quick status
/ma-enforce status

# Detailed status with configuration
/ma-enforce status --level detailed

# JSON export for automation
/ma-enforce status --format json
```

**Output**:
```
🔧 M&A ENFORCEMENT STATUS

Platform Status: ✅ ACTIVE
Enforcement Level: RECOMMENDED
Compliance: ✅ COMPLIANT

Agents Status:
  ✅ ma-enforcement-commander: ACTIVE
  ✅ ma-deal-manager: STANDBY
  ✅ ma-financial-analyst: STANDBY
  ✅ ma-tech-assessor: STANDBY
  ✅ ma-market-analyst: STANDBY
  ✅ ma-risk-assessor: STANDBY
  ✅ ma-integration-planner: STANDBY

Commands Available:
  ✅ /ma-create: READY
  ✅ /ma-analyze: READY
  ✅ /ma-report: READY
  ✅ /ma-dashboard: READY
  ✅ /ma-status: READY
  ✅ /ma-enforce: READY

Workflows Status:
  ✅ ma-deal-lifecycle-workflow: AVAILABLE
  ✅ ma-due-diligence-workflow: AVAILABLE

MCP Tools: 34/34 REGISTERED

Configuration:
  Detection Threshold: 50% confidence
  Routing: Automatic (confidence >= 70%)
  Quality Enforcement: ENABLED (minimum 80/100)
  Compliance Monitoring: ACTIVE

Active Deals: 3
  - deal_ma_2025_001: Due Diligence phase (67% complete)
  - deal_ma_2025_002: Valuation phase (45% complete)
  - deal_ma_2025_003: Preliminary phase (12% complete)

Recent Activity:
  - 2 hours ago: M&A detected (85% confidence) → Routed to ma-deal-manager
  - 5 hours ago: Quality validation completed (87/100) → APPROVED
  - 1 day ago: Deal created (deal_ma_2025_003)

System Health: ✅ HEALTHY
Uptime: 4 days 8 hours 23 minutes
```

---

## Integration Examples

### Integration with /presales

```bash
# User runs presales analysis
/presales analyze "TechCorp Inc - potential AI acquisition target"

# AUTOMATIC M&A ENFORCEMENT:
# 1. ma-enforcement-commander detects M&A context (80% confidence)
# 2. Routes to ma-deal-manager
# 3. Activates M&A lifecycle workflow
# 4. User sees enhanced M&A analysis

# Equivalent explicit command:
/ma-enforce detect --context "TechCorp Inc - potential AI acquisition target"
/ma-create --target "TechCorp Inc" --rationale "AI capability acquisition"
```

### Integration with /investigate

```bash
# User investigates potential target
/investigate "TechCorp Inc" --purpose acquisition-due-diligence

# AUTOMATIC M&A ENHANCEMENT:
# 1. Detects acquisition context
# 2. Coordinates OSINT + M&A specialists
# 3. Comprehensive target intelligence
# 4. M&A-specific deliverables

# Equivalent explicit commands:
/ma-enforce route --context "TechCorp Inc investigation"
/ma-analyze --deal-id {auto-generated} --workstreams technical,market,risk
```

---

## Success Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| **Detection Accuracy** | 95%+ | True positives / total detections |
| **Routing Precision** | 98%+ | Correct agent assignments |
| **Quality Compliance** | 85/100+ | Average quality score |
| **Setup Time** | <5 min | Platform setup duration |
| **Time to First Insight** | <24 hrs | Detection to first analysis |

---

## Related Commands

- **`/ma-create`**: Create new M&A deal
- **`/ma-analyze`**: Comprehensive due diligence
- **`/ma-report`**: Generate reports
- **`/ma-dashboard`**: Real-time monitoring
- **`/ma-status`**: Progress tracking
- **`/presales`**: Presales analysis (auto-enhanced for M&A)
- **`/investigate`**: Target investigation (auto-enhanced for M&A)

---

## Related Agents

- **ma-enforcement-commander**: Enforcement orchestration
- **ma-deal-manager**: Deal lifecycle management
- **ma-financial-analyst**: Financial analysis
- **ma-tech-assessor**: Technology assessment
- **ma-market-analyst**: Market intelligence
- **ma-risk-assessor**: Risk assessment
- **ma-integration-planner**: Integration planning

---

## Related Documentation

- **Policy**: `.aiad/policies/ma-enforcement.md`
- **Agent**: `.aiad/agents/ma-enforcement-commander.agent.md`
- **Workflows**: `.claude/workflows/ma-*.workflow.md`
- **BRAVO Squad Session**: `.claude/session-context/2025-12-13-bravo-squad-ma-aiad-deployment-session.md`
- **CHARLIE Squad Session**: `.claude/session-context/2025-12-13-charlie-squad-ma-command-workflow-integration-session.md`

---

**Command Status**: PRODUCTION READY
**Enforcement**: MANDATORY
**Authority**: ECHO SQUAD DEPLOYMENT
**Version**: 1.0.0
**Last Updated**: 2025-12-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
