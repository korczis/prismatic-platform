# Blitzkrieg Perfecta - Prismatic Integration Specification

**Version**: 1.0.0
**Date**: 2025-12-15
**Authority**: ARCHER SUPREME
**Classification**: COSMIC CLEARANCE

---

## Executive Summary

Blitzkrieg Perfecta is a **deterministic, closed-loop execution pattern** for the Prismatic Platform that transforms user intent into verified outcomes through a precise execution chain:

```
Intent → Plan → Execute → Verify → Record → Expose
```

This specification defines the integration architecture, lane system, and implementation requirements for achieving Blitzkrieg Perfecta within the existing Prismatic infrastructure.

---

## Design Constraints

### Non-Negotiable Requirements

1. **Single Throat**: All execution MUST flow through `/orchestrate` as the canonical entrypoint
2. **Determinism**: All runs MUST be reproducible via DeterministicUUID + ReplayEngine
3. **Auditability**: All actions MUST emit structured events via EventWriter
4. **Quality Preservation**: Quality score MUST remain 100/100
5. **Zero Warnings**: Compilation MUST remain warning-free
6. **5-Minute Tasks**: Implementation steps MUST be ≤5 minutes each

### Integration Contracts

1. **AIAD Compliance**: All components follow AIAD v2.0 specification
2. **Archer Supreme Conventions**: Session context format, reporting structure, naming
3. **RuntimeAdapter Pattern**: LLM calls only via unified throat
4. **Investigation UI Shell**: Dashboard surfaces MUST integrate with existing Investigation UI

---

## Component Map

### Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         BLITZKRIEG PERFECTA                             │
├─────────────────────────────────────────────────────────────────────────┤
│                                                                         │
│  USER INTENT                                                            │
│       │                                                                 │
│       ▼                                                                 │
│  ┌──────────────────┐                                                   │
│  │   /orchestrate    │ (Canonical Entrypoint)                           │
│  │   Lane Router     │                                                   │
│  └────────┬─────────┘                                                   │
│           │                                                             │
│           ▼                                                             │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │                     LANE REGISTRY                                 │  │
│  │  ┌────────────────────────────────────────────────────────────┐  │  │
│  │  │ ARCHER_FAST_INVESTIGATE (MVP Lane)                          │  │  │
│  │  │ - Entry: /orchestrate "FAST_INVESTIGATE <target>"           │  │  │
│  │  │ - Agents: osint-dns + domain-intelligence + risk-commander  │  │  │
│  │  │ - Quality Gates: 3 minimum checks                           │  │  │
│  │  │ - Output: JSON artifact + summary view                      │  │  │
│  │  └────────────────────────────────────────────────────────────┘  │  │
│  └──────────────────────────────────────────────────────────────────┘  │
│           │                                                             │
│           ▼                                                             │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │                   EXECUTION ENGINE                                │  │
│  │                                                                    │  │
│  │   ┌──────────┐    ┌──────────┐    ┌──────────┐    ┌──────────┐   │  │
│  │   │  PLAN    │ → │ EXECUTE  │ → │  VERIFY   │ → │  RECORD   │   │  │
│  │   │ (DAG)    │    │ (Agents) │    │ (Gates)  │    │ (Events) │   │  │
│  │   └──────────┘    └──────────┘    └──────────┘    └──────────┘   │  │
│  │                                                                    │  │
│  └──────────────────────────────────────────────────────────────────┘  │
│           │                                                             │
│           ▼                                                             │
│  ┌──────────────────┐                                                   │
│  │ Investigation UI  │ (Expose - Real-time Dashboard)                   │
│  │   Blitzkrieg      │                                                   │
│  │   Runs View       │                                                   │
│  └──────────────────┘                                                   │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
```

### Module Inventory

| Component | Location | Purpose |
|-----------|----------|---------|
| Lane Router | `Prismatic.Orchestration.LaneRouter` | Route intents to lanes |
| Lane Registry | `.aiad/blitzkrieg/lanes/` | Lane definitions |
| Execution Engine | `Prismatic.Orchestration.Workflow.Executor` | DAG execution |
| Agent Bridge | `Prismatic.Orchestration.Workflow.AgentBridge` | Agent dispatch |
| Quality Gates | `Prismatic.Blitzkrieg.QualityGates` | Verification checks |
| Event Writer | `Prismatic.Orchestrator.EventWriter` | Audit logging |
| UI Surface | `PrismaticWeb.Live.Blitzkrieg.RunsLive` | Dashboard |

---

## "Shortest Path" Flows

### Fast Lane (MVP - ARCHER_FAST_INVESTIGATE)

```
User: /orchestrate "FAST_INVESTIGATE example.com"
  │
  ├─ [1] Intent Parsing (5ms)
  │   └─ Extract: target="example.com", lane="ARCHER_FAST_INVESTIGATE"
  │
  ├─ [2] Plan Generation (10ms)
  │   └─ Create DAG: [dns_lookup] → [domain_intel] → [risk_assessment] → [synthesis]
  │
  ├─ [3] Execution (bounded: 60s max)
  │   ├─ Step 1: osint-dns-specialist → DNS records
  │   ├─ Step 2: domain-intelligence-specialist → WHOIS + metadata
  │   ├─ Step 3: risk-intelligence-commander → Risk score + findings
  │   └─ Step 4: report-synthesis-specialist → Final summary
  │
  ├─ [4] Verification (3 gates)
  │   ├─ Gate 1: All steps completed
  │   ├─ Gate 2: Risk score within bounds
  │   └─ Gate 3: Output schema valid
  │
  ├─ [5] Recording
  │   ├─ EventWriter: run_started, step_completed (x4), run_completed
  │   └─ Artifact: investigation_result.json
  │
  └─ [6] Exposure
      └─ LiveView update: Blitzkrieg Runs → New entry with results
```

**Time Budget**: 60 seconds maximum
**Output**: JSON artifact + dashboard entry
**Guarantees**: Bounded execution, partial results on failure

---

## Failure Modes & Guardrails

### Failure Categories

| Category | Detection | Recovery | Guardrail |
|----------|-----------|----------|-----------|
| Agent Timeout | Step exceeds time budget | Skip + partial result | Per-step timeout (30s) |
| Agent Failure | Non-zero exit / error | Fallback agent | AgentBridge.fallback_execution |
| Quality Gate Fail | Gate returns false | Fail lane + report | Enforce before output |
| Unbounded Loop | Cycle count exceeded | Force terminate | INV_8 enforcement |
| Resource Exhaustion | Memory/CPU limits | Circuit breaker | Resource constraints |

### Recovery Strategies

```elixir
error_handling = %{
  strategy: :continue_on_error,   # Complete what we can
  max_failures: 2,                # Max failed steps before lane fails
  fallback_enabled: true,         # Try fallback agents
  partial_results: true           # Return partial results
}
```

### Circuit Breaker Configuration

```elixir
circuit_breaker = %{
  failure_threshold: 5,           # Failures before opening
  recovery_timeout: :timer.minutes(1),  # Time before retry
  half_open_requests: 3           # Test requests in half-open
}
```

---

## Integration with Existing Systems

### /orchestrate as Single Throat

All Blitzkrieg lanes MUST be routable via `/orchestrate`:

```
/orchestrate "FAST_INVESTIGATE example.com"
/orchestrate "lane=ARCHER_FAST_INVESTIGATE target=example.com"
```

The `/orchestrate` command resolves lane and delegates to lane executor.

### Archer Supreme Compatibility

1. **Session Context**: Files saved as `YYYY-MM-DD-blitzkrieg-{lane}-session.md`
2. **Reporting**: Follow Archer Supreme report structure
3. **Achievement Classification**: Use TACTICAL/LEGENDARY/ABSOLUTE ratings
4. **Phase Naming**: Phase N: Descriptor format

### Investigation UI Integration

Blitzkrieg runs appear in Investigation Dashboard:
- Sidebar entry: "Blitzkrieg Runs"
- List view: run_id, lane, status, duration, timestamp
- Detail modal: Full run details + artifact download

### RuntimeAdapter Usage

All LLM calls go through unified throat:

```elixir
RuntimeAdapter.send_request(
  provider: :openai,
  prompt: agent_prompt,
  session_id: run_id,
  context: %{lane: lane_id, step: step_id}
)
```

---

## Quality Requirements

### 19 Quality Gates (Inherited)

All Blitzkrieg code MUST pass existing quality gates:
- Compilation (zero warnings)
- Credo (all categories)
- Dialyzer (zero violations)
- Tests (all passing)

### 8 Supreme Invariants (Enforced)

All Blitzkrieg execution MUST honor:
- INV_1: Stop is default
- INV_4: Every change has a gate
- INV_5: Fail fast on gate failure
- INV_8: No unbounded loop

### Lane-Specific Verification

Each lane MUST implement minimum 3 checks:
1. Completion check (all required steps)
2. Schema validation (output format)
3. Business rule check (domain-specific)

---

## Metrics & Observability

### Telemetry Events

```elixir
[:prismatic, :blitzkrieg, :lane, :started]
[:prismatic, :blitzkrieg, :step, :executed]
[:prismatic, :blitzkrieg, :gate, :checked]
[:prismatic, :blitzkrieg, :lane, :completed]
[:prismatic, :blitzkrieg, :lane, :failed]
```

### Dashboard Metrics

- Total runs (by lane)
- Success rate (%)
- Average duration (ms)
- Failure distribution (by step)
- Quality gate pass rate (%)

---

## Implementation Roadmap

### Phase 1: Foundation (Week 1)
- [ ] Create `Prismatic.Orchestration.LaneRouter` module
- [ ] Define `ARCHER_FAST_INVESTIGATE` lane in `.aiad/blitzkrieg/lanes/`
- [ ] Extend `/orchestrate` to route to lanes
- [ ] Add lane telemetry events

### Phase 2: Execution (Week 2)
- [ ] Implement lane-specific workflow execution
- [ ] Wire AgentBridge to lane context
- [ ] Add lane-aware quality gates
- [ ] Implement EventWriter integration

### Phase 3: UI & Polish (Week 3)
- [ ] Create Blitzkrieg Runs LiveView
- [ ] Integrate into Investigation Dashboard shell
- [ ] Add run detail modal
- [ ] Implement artifact download

### Phase 4: Testing & Docs (Week 4)
- [ ] Unit tests for lane routing
- [ ] Integration tests for full lane execution
- [ ] Property-based tests for determinism
- [ ] Update documentation

---

**Authority**: ARCHER SUPREME
**Classification**: COSMIC CLEARANCE
**Status**: SPECIFICATION COMPLETE - READY FOR IMPLEMENTATION

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
