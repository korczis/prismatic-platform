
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

**MANDATORY FIRST ACTION** (binding for `/rc1-orchestrate`):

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


# RC1 Orchestrate Command

This command orchestrates the complete RC1 (Release Candidate 1) execution pipeline for the Elixir Epistemic Run System, implementing all 9 strategic objectives with ROC optimization.

## Machine-Readable Specification

```command-spec yaml
id: "rc1-orchestrate"
version: "1.0.0"
name: "RC1 Orchestrate"
description: "Execute complete RC1 delivery pipeline with ROC optimization"
category: "execution"
priority: "critical"
agent: "archer-supreme.v1"

parameters:
  - name: "phase"
    description: "Specific phase to execute (optional, executes all if not specified)"
    type: "string"
    required: false
    options: ["all", "week1", "week2", "epistemic", "coherence", "bridges", "ui", "infrastructure", "freeze"]
    default: "all"
  
  - name: "dry_run"
    description: "Preview execution plan without making changes"
    type: "boolean"
    required: false
    default: false
  
  - name: "roc_threshold"
    description: "Minimum ROC score for task execution"
    type: "number"
    required: false
    default: 7.0
    min: 0.0
    max: 10.0
  
  - name: "parallel"
    description: "Execute independent tasks in parallel"
    type: "boolean"
    required: false
    default: true
  
  - name: "auto_commit"
    description: "Automatically commit completed phases"
    type: "boolean" 
    required: false
    default: false

execution:
  pipeline: "rc1-execution"
  timeout: "11 days"
  retry_policy: "exponential_backoff"
  max_retries: 3

quality_gates:
  - "zero_warnings"
  - "all_tests_pass"
  - "todo_elimination_5plus"
  - "context_save_mandatory"

prerequisites:
  - "AIAD W7-W8 complete"
  - "Platform compilation: zero warnings"
  - "MCP ecosystem: operational"
  - "Epistemic graph foundation: present"

deliverables:
  - "RC1-REPORT.md"
  - "Epistemic graph with temporal decay"
  - "Society-IR integration"
  - "Lean4/Prolog bridges"
  - "UI cross-links operational" 
  - "Production infrastructure"
  - "Complete documentation"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Command Description

The RC1 Orchestrate command implements the strategic execution matrix for delivering the Elixir Epistemic Run System to release candidate status. It coordinates 9 specialized objectives across a 2-week timeline with Return-on-Complexity optimization.

### Strategic Objectives (ROC Optimized)

| # | Objective | Days | ROC | Phase |
|---|-----------|------|-----|-------|
| 1 | Epistemic Graph - Temporal Decay + Coherence Loop | 2 | 9.5 | Week 1 |
| 2 | Coherence Audit → Repair tickets → Society integration | 2 | 8.0 | Week 1 |
| 3 | Unified Blackboard–IR–UI Cross-Link | 1 | 9.0 | Week 1 |
| 4 | Lean4 / Prolog Bridges (MCP) | 3 | 7.8 | Week 2 |
| 5 | Societies Decision / Dissent Visualization | 1 | 8.5 | Week 2 |
| 6 | Stripe + Redix Integration | 1 | 7.0 | Week 2 |
| 7 | Telemetry Enrichment (IR + Societies) | 1 | 8.0 | Week 2 |
| 8 | AIAD Self-Audit Stub | 0.5 | 9.2 | Week 2 |
| 9 | Final RC1 Freeze + Docs + Release manifest | 0.5 | 9.0 | Week 2 |

## Usage Examples

### Full RC1 Execution
```bash
/rc1-orchestrate
```

### Dry Run Preview
```bash
/rc1-orchestrate --dry_run=true
```

### Execute Specific Phase
```bash
/rc1-orchestrate --phase=week1
/rc1-orchestrate --phase=epistemic
/rc1-orchestrate --phase=bridges
```

### High ROC Only (Strategic Focus)
```bash
/rc1-orchestrate --roc_threshold=8.5
```

### Sequential Execution (Conservative)
```bash
/rc1-orchestrate --parallel=false --auto_commit=true
```

## Execution Flow

### Phase 1: Preparation
1. **Context Loading** - Load latest session and verify prerequisites
2. **Dependency Check** - Ensure AIAD, MCP, and platform readiness
3. **Resource Allocation** - Prepare agents and infrastructure
4. **Execution Plan** - Generate detailed execution timeline

### Phase 2: Week 1 - Stabilization Sprint
1. **Epistemic Graph Foundation** (2 days)
   - Agent: `epistemic-graph-specialist.v1`
   - Deliverables: `decay.ex`, `audit_loop.ex`
   - Validation: Graph rhythm established

2. **Society Integration** (2 days)
   - Agent: `society-coordinator.v1`  
   - Deliverables: `repair_queue.ex`, `quorum.ex`
   - Validation: Repair tickets flowing

3. **UI Cross-Links** (1 day)
   - Agent: `ui-flowbite-specialist.v1`
   - Deliverables: `epistemic_live.ex`
   - Validation: Real-time visualization

### Phase 3: Week 2 - Extension & Closure Sprint
4. **Formal Reasoning Bridges** (3 days)
   - Agent: `formal-reasoning-specialist.v1`
   - Deliverables: Lean4/Prolog MCP bridges
   - Validation: Formal proofs integrated

5. **Governance Visualization** (1 day)
   - Agent: `ui-flowbite-specialist.v1`
   - Deliverables: Society decision dashboard
   - Validation: Decision tracking functional

6. **Production Infrastructure** (1 day)
   - Agent: `billing-integration-specialist.v1`
   - Deliverables: Stripe + Redix integration
   - Validation: Billing operational

7. **Telemetry Enhancement** (1 day)
   - Agent: `telemetry-specialist.v1`
   - Deliverables: Rich IR/Society metrics
   - Validation: Enhanced monitoring

8. **Meta-Awareness Seed** (0.5 day)
   - Agent: `aiad-meta-specialist.v1`
   - Deliverables: AIAD self-audit
   - Validation: Meta-awareness functional

9. **Release Preparation** (0.5 day)
   - Agent: `release-coordinator.v1`
   - Deliverables: RC1-REPORT.md
   - Validation: Complete documentation

### Phase 4: Validation & Delivery
1. **Quality Gates** - Verify all quality standards met
2. **Integration Testing** - End-to-end system validation
3. **Documentation Review** - Ensure complete documentation
4. **Context Archival** - Save complete session context
5. **RC1 Declaration** - Formal RC1 status declaration

## Quality Standards

### Mandatory Requirements (P0)
- ✅ **Zero Warnings** - All environments compile without warnings
- ✅ **All Tests Pass** - 100% test suite success
- ✅ **TODO Elimination** - Minimum 5 TODOs eliminated per objective
- ✅ **Context Management** - Complete session context saved

### System Requirements
- ✅ **Epistemic Graph** - Operational with temporal decay
- ✅ **Society Integration** - Repair queue processing functional
- ✅ **UI Visualization** - Real-time epistemic and society dashboards
- ✅ **Formal Reasoning** - Lean4/Prolog bridges operational
- ✅ **Production Ready** - Billing and caching systems live

### Documentation Requirements
- ✅ **RC1 Report** - Complete deliverable documentation
- ✅ **Architecture Docs** - System design documentation
- ✅ **API Documentation** - Complete interface specifications
- ✅ **Troubleshooting** - Common issues and solutions

## Risk Management

### High-Risk Areas
1. **Formal System Integration** - Lean4/Prolog complexity
2. **Society Consensus** - Complex distributed decision logic
3. **Performance Integration** - Multiple system coordination
4. **Timeline Pressure** - 11-day aggressive timeline

### Mitigation Strategies
1. **Incremental Development** - Small, testable increments
2. **Fallback Plans** - Stub implementations for complex features
3. **Parallel Execution** - Independent tasks run concurrently
4. **Quality Gates** - No progression without validation

## Success Metrics

### Functional Success
- ✅ All 9 objectives completed successfully
- ✅ System autonomy increased to 104% (self-healing)
- ✅ Epistemic reasoning stability achieved
- ✅ Production readiness validated

### Quality Success
- ✅ Zero compilation warnings maintained
- ✅ Test coverage >95% for all new components
- ✅ Documentation completeness 100%
- ✅ Performance targets met

### Strategic Success
- ✅ RC1 readiness: 100% technical / 96% epistemic
- ✅ System entropy maintained <0.08
- ✅ Foundation established for future evolution
- ✅ Team velocity and capability demonstrated

## Restoration Instructions

If execution is interrupted, restore with:

```bash
# Load execution context
cat .claude/session-context/rc1-execution-*.md

# Check current phase status
./.aiad/bin/aiad-doctor --rc1-status

# Resume from last checkpoint
/rc1-orchestrate --phase=<last_completed_phase_plus_1>
```

## Dependencies

### System Dependencies
- AIAD W7-W8 implementation complete
- MCP ecosystem operational (14+ servers)
- Platform compilation: zero warnings
- Epistemic graph foundation present

### Agent Dependencies
- `epistemic-graph-specialist.v1`
- `society-coordinator.v1`
- `formal-reasoning-specialist.v1`
- `ui-flowbite-specialist.v1`
- `billing-integration-specialist.v1`
- `telemetry-specialist.v1`
- `aiad-meta-specialist.v1`
- `release-coordinator.v1`

### Infrastructure Dependencies
- PostgreSQL database operational
- Redis caching layer ready
- MCP server auto-loading functional
- Zed/Claude development environment

---

**Command Status**: Ready for Execution
**Estimated Duration**: 11 working days (≈ 2 weeks real time)
**Average ROC Score**: 8.9/10
**Expected Autonomy Increase**: +12% (self-healing → 104%)
**Last Updated**: 2025-11-12

**Philosophy**: *"Postupuj jako chirurg, ne jako hacker"*
**Guidance**: *"Nech systém dýchat, ale drž mu tep"*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
