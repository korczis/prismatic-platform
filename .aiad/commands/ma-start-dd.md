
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

**MANDATORY FIRST ACTION** (binding for `/ma-start-dd`):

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


# /ma-start-dd

Initiate comprehensive due diligence process for M&A deal with multi-workstream coordination.

## Command Specification

`command-spec yaml command-spec: name: "ma-start-dd" version: "1.0.0" description: "Initiate comprehensive due diligence process" agents: primary: "ma-deal-manager" supporting: - "ma-financial-analyst" - "ma-tech-assessor" - "ma-market-analyst" - "ma-risk-assessor" parameters: deal-id: type: "string" required: true description: "Deal ID to start due diligence for" example: "deal_ma_2025_001" workstreams: type: "array" required: false default: ["financial", "technical", "market", "risk", "legal"] description: "Workstreams to include in due diligence" options: ["financial", "technical", "market", "risk", "legal", "operational"] timeline: type: "number" required: false default: 45 description: "Due diligence timeline in days" example: 60 parallel: type: "boolean" required: false default: true description: "Execute workstreams in parallel" workflow: - step: "Validate deal exists and status" agent: "ma-deal-manager" - step: "Coordinate workstream assignments" agent: "ma-deal-manager" - step: "Initiate financial analysis" agent: "ma-financial-analyst" parallel: true - step: "Initiate technology assessment" agent: "ma-tech-assessor" parallel: true - step: "Initiate market analysis" agent: "ma-market-analyst" parallel: true - step: "Initiate risk assessment" agent: "ma-risk-assessor" parallel: true - step: "Consolidate findings and generate summary" agent: "ma-deal-manager" returns: type: "object" properties: due_diligence_id: "string" workstreams: "array" status: "string" completion_date: "date" examples: - command: "/ma-start-dd --deal-id deal_ma_2025_001" description: "Start comprehensive due diligence with all workstreams" - command: "/ma-start-dd --deal-id deal_ma_2025_001 --workstreams financial,technical,market" description: "Start due diligence with specific workstreams only" - command: "/ma-start-dd --deal-id deal_ma_2025_001 --timeline 60 --parallel false" description: "Start sequential due diligence with 60-day timeline" metadata: category: "m&a" classification: "strategic" requires_approval: false audit_log: true`

## Usage

Start comprehensive due diligence with all workstreams:

```bash
/ma-start-dd --deal-id deal_ma_2025_001

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Start due diligence with specific workstreams:

```bash
/ma-start-dd --deal-id deal_ma_2025_001 --workstreams financial,technical,market,risk
```

Start sequential (non-parallel) due diligence:

```bash
/ma-start-dd --deal-id deal_ma_2025_001 --timeline 60 --parallel false
```

## Workflow

1. **Validation** - Verify deal exists and is in appropriate status 2. **Workstream Coordination** -
Assign teams to each workstream 3. **Parallel Execution** (if enabled): - Financial analysis
(valuation, QoE, synergies) - Technology assessment (stack, architecture, security) - Market
analysis (TAM/SAM/SOM, competition) - Risk assessment (financial, operational, market, tech, legal)
4. **Findings Consolidation** - Collect and synthesize all workstream findings 5. **Summary
Generation** - Create executive summary with recommendations

## Returns

```json
{
  "due_diligence_id": "dd_2025_001",
  "deal_id": "deal_ma_2025_001",
  "workstreams": [
    {
      "name": "financial",
      "agent": "ma-financial-analyst",
      "status": "in_progress",
      "completion_date": "2025-01-15"
    },
    {
      "name": "technical",
      "agent": "ma-tech-assessor",
      "status": "in_progress",
      "completion_date": "2025-01-20"
    },
    {
      "name": "market",
      "agent": "ma-market-analyst",
      "status": "in_progress",
      "completion_date": "2025-01-25"
    },
    {
      "name": "risk",
      "agent": "ma-risk-assessor",
      "status": "in_progress",
      "completion_date": "2025-01-30"
    }
  ],
  "status": "in_progress",
  "expected_completion": "2025-02-01",
  "coordination_url": "https://prismatic.com/ma/dd/dd_2025_001"
}
```

## Workstream Details

### Financial Analysis - Extract financial data from SEC filings - Build DCF and comparable company
valuation - Assess quality of earnings - Model revenue and cost synergies - **Deliverable**:
Financial analysis report with valuation range

### Technology Assessment - Analyze technology stack and architecture - Assess security posture
(Shodan, vulnerability scanning) - Review IP portfolio and patents - Estimate integration complexity
- **Deliverable**: Technology assessment report with integration roadmap

### Market Analysis - Calculate TAM/SAM/SOM - Analyze competitive landscape (Porter's Five Forces) -
Segment customers and identify growth opportunities - Evaluate pricing power - **Deliverable**:
Market analysis report with growth opportunities

### Risk Assessment - Identify risks across all categories - Assess probability and impact - Develop
mitigation strategies - Create contingency plans - **Deliverable**: Risk assessment matrix with
mitigation plans

## Integration

Integrates with: - `ma-deal-manager` for workflow coordination - All specialist agents for parallel
execution - `PrismaticPresales.MA.DealManager` GenServer - LiveView dashboard for real-time progress
tracking

## See Also

- `/ma-create-deal` - Create new M&A deal - `/ma-generate-report` - Generate due diligence reports -
`/ma-update-status` - Update due diligence status

---

**AIAD Version**: 1.0.0 **Created**: 2025-12-13 **Status**: Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
