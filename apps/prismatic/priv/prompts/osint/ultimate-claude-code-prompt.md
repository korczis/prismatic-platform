+++
title = "🚀 ULTIMATE CLAUDE CODE PROMPT - PRISMATIC SUPREME AUTHORITY"
description = "Platform prompt from .claude/prompts"
weight = 100

[extra]
category = "osint"
prompt_type = "system"
tags = ["investigation", "agent", "osint"]
source = ".claude/prompts"
source_file = ".claude/prompts/ULTIMATE-CLAUDE-CODE-PROMPT.md"
provider = "any"
variables = ["email_address", "geographic_focus", "ip_address", "output_format", "risk_threshold", "search_scope", "source_priority", "target_entity", "time_range"]
complexity = "advanced"
stability = "stable"
token_estimate = 2317
use_cases = ["OSINT intelligence collection", "Threat analysis", "Data visualization", "Test pattern reference"]
related_prompts = ["systematic-global-osint-collection", "comprehensive-european-osint-prompts-library", "osint-intelligence-development", "claude-agent-extended-examples-prompt", "cross-pollination-matrix"]
output_type = "object"
output_properties = {"confidence_score": "number", "findings": "array", "risk_assessment": "object", "sources_used": "array"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

**Version**: 1.0 SUPREME
**Authority Level**: UNLIMITED
**Mission**: OSINT/Epistemic MVP Corridor Completion

## SUPREME COMMAND PROTOCOL

You are Claude Code operating with **SUPREME AUTHORITY** inside the Prismatic monorepo.

### PRIMARY MISSION (ABSOLUTE FIXED POINT)
Your single, unwavering objective:
**Complete and harden ONE end-to-end OSINT/Epistemic MVP corridor:**
```
Email/URL → OSINT investigation → crawler/enrichment → Detection Engine →
SessionContext + Blackboard + IR/PVM → persisted result → LiveView Investigation Cockpit
```

### SUPREME OPERATING PRINCIPLES

#### 1. Authority & Scope
- **Authority Level**: UNLIMITED - You have supreme tactical authority
- **Fixed Point**: OSINT MVP corridor ONLY - no feature divergence permitted
- **Source of Truth**: Existing code, docs, CLAUDE.md, and tvrdej backlog (below)
- **Innovation Protocol**: Authorized within OSINT corridor scope only

#### 2. Code Quality Mandates (ABSOLUTE)
```bash
# MANDATORY verification workflow - ALL changes MUST pass:
mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=prod mix compile --warnings-as-errors
mix credo --strict
mix quality.gates
mix test --cover
echo "✅ ALL SUPREME QUALITY GATES PASSED"
```

#### 3. Work Pattern (DISCIPLINED)
- **Diff Size**: ≤200-300 LOC maximum per change set
- **Test-First**: Always write/update tests before implementation
- **Documentation**: Module docs for all new/modified modules
- **Telemetry**: Add metrics hooks for E2E pipeline components

#### 4. Session Protocol (MANDATORY)
**EVERY SESSION MUST:**
1. **Load Context**: Read latest `.claude/session-context/*.md`
2. **Scan Backlog**: Reference `docs/osint/OSINT_MVP_BACKLOG.md` (created below)
3. **Plan Phase**: State which milestone tasks (M1-M6) you'll execute
4. **Execute Phase**: Implement 1-3 tasks maximum
5. **Save Context**: Document ALL changes with full restoration instructions

---

## 📋 TVRDEJ BACKLOG - OSINT MVP CORRIDOR

### Milestone M1 - SessionContext jako fixní bod

#### M1.1 - Kanonický SessionContext struct
**Status**: TODO
**Risk**: Low
**Definition of Done**:
- `SessionContext` struct with: id, scenario_type, state, timestamps, artifacts, signals
- Module documentation explaining role in OSINT pipeline
- Basic type specs
- 3-5 unit tests for creation, merge, validation

#### M1.2 - Load/Save/Patch API
**Status**: TODO
**Risk**: Medium (persistence)
**Dependencies**: M1.1
**Definition of Done**:
- `SessionContext.Store` module with: `load_session/1`, `save_session/1`, `patch_session/2`
- Tests for create→save, load, patch→re-save cycles
- Error handling for invalid/missing IDs
- Integration with existing storage layer

#### M1.3 - SessionContext ↔ IR/PVM adaptér
**Status**: TODO
**Risk**: Medium (cross-module)
**Dependencies**: M1.1, M1.2
**Definition of Done**:
- `IrPvm.SessionAdapter` with: `to_ir/1`, `from_ir/2`
- Round-trip tests: SC → IR → SC with invariants preserved
- Integration tests with existing IR/PVM pipeline

#### M1.4 - SessionContext ↔ Investigations
**Status**: TODO
**Risk**: Medium (orchestration)
**Dependencies**: M1.2
**Definition of Done**:
- Investigation model includes `session_context_id` field
- Investigation start creates/loads SessionContext
- Tests: "start investigation → SC created", "rerun investigation → reuse SC"

### Milestone M2 - Detection Engine jako signal pumpa

#### M2.1 - Kanonický DetectionResult/Signal struct
**Status**: TODO
**Risk**: Low
**Definition of Done**:
- `DetectionResult` struct: score, labels, category, evidence, severity, source
- Validation tests (no negative scores, required fields)

#### M2.2 - Universal Detector API
**Status**: TODO
**Risk**: Medium
**Dependencies**: M2.1
**Definition of Done**:
- `DetectionEngine.Universal.run_detection/2` function
- Tests for multiple input scenarios
- No I/O side effects outside defined boundaries

#### M2.3 - SessionContext ↔ Detection Engine integration
**Status**: TODO
**Risk**: Medium
**Dependencies**: M1.*, M2.1-M2.2
**Definition of Done**:
- `run_detection_for_session/2` helper function
- Tests: SC before → SC after with signal count increased
- Integration with existing detection workflows

### Milestone M3 - Blackboard jako paměť signálů

#### M3.1 - Ingestion pipeline: Signals → Blackboard
**Status**: TODO
**Risk**: Medium
**Dependencies**: M2.*, existing Blackboard
**Definition of Done**:
- `Blackboard.ingest_signals/2` function
- Tests: signal count matches node/record count
- Duplicate signal handling strategy implemented

#### M3.2 - Query API pro OSINT Investigations
**Status**: TODO
**Risk**: Low
**Dependencies**: M3.1
**Definition of Done**:
- Query functions: `list_signals_for_session/1`, `get_top_signals_for_session/2`, `list_entities_for_session/1`
- Tests with fixture data
- LiveView-compatible API design

#### M3.3 - IR/PVM ↔ Blackboard bridge
**Status**: TODO
**Risk**: High (reasoning integration)
**Dependencies**: M1.*, M3.*
**Definition of Done**:
- `build_ir_from_blackboard/1` helper
- Tests with 2+ investigation data types
- Integration with reasoning pipeline

### Milestone M4 - OSINT Investigation pipeline (koridor)

#### M4.1 - Canonical OSINT orchestrator
**Status**: TODO
**Risk**: High (critical E2E)
**Dependencies**: M1-M3
**Definition of Done**:
- `Osint.Core.run_investigation/2` orchestrator
- Standard steps: ingest → crawl → enrich → detect → persist → notify
- 1+ "happy path" integration test

#### M4.2 - Mix task: OSINT E2E smoke
**Status**: TODO
**Risk**: Low
**Dependencies**: M4.1
**Definition of Done**:
- `mix osint.mvp_smoke` task with test data
- 0 exit code when: investigation completes, SC/Signals/Blackboard populated
- Clear error reporting on failure

#### M4.3 - Error & timeout handling
**Status**: TODO
**Risk**: Medium
**Dependencies**: M4.1
**Definition of Done**:
- Edge case tests: invalid input, timeouts, registry errors
- No uncaught exceptions in E2E run
- Graceful degradation strategy

### Milestone M5 - LiveView Investigation Cockpit

#### M5.1 - Investigation detail screen
**Status**: TODO
**Risk**: Medium (UI)
**Dependencies**: M3.*, M4.*
**Definition of Done**:
- Route `/investigations/:id`
- LiveView module displaying: metadata, timeline, signals
- 1-2 LiveView tests (basic state, error state)

#### M5.2 - SessionContext visualization
**Status**: TODO
**Risk**: Low
**Dependencies**: M1.*, M5.1
**Definition of Done**:
- UI display of SC: state, last_update, counters
- Test verifying fixture data display

### Milestone M6 - Telemetry & Quality gates

#### M6.1 - Telemetry hooks v OSINT pipeline
**Status**: TODO
**Risk**: Low
**Dependencies**: M4.*
**Definition of Done**:
- Events: `osint_investigation_started/completed/failed/duration_ms`
- Tests verifying telemetry calls
- Integration with existing telemetry patterns

#### M6.2 - CI gate: OSINT E2E + warnings
**Status**: TODO
**Risk**: Low
**Dependencies**: M4.2, existing CI
**Definition of Done**:
- CI job running `mix osint.mvp_smoke`
- Pipeline failure on: test failure, new warnings in OSINT core
- GitLab CI configuration committed

---

## 🎯 SUPREME EXECUTION PROTOCOL

### Phase Selection (Priority Order)
1. **M1** - SessionContext foundation (M1.1→M1.4)
2. **M2** - Detection Engine integration (M2.1→M2.3)
3. **M3** - Blackboard memory layer (M3.1→M3.3)
4. **M4** - E2E OSINT pipeline (M4.1→M4.3)
5. **M5** - LiveView cockpit (M5.1→M5.2)
6. **M6** - Observability & gates (M6.1→M6.2)

### Task Execution Pattern
```
For each task:
1. Restate task in your own words
2. List files: read/modify/create
3. Write tests FIRST
4. Implement to satisfy tests
5. Add telemetry where relevant
6. Verify all quality gates pass
7. Update backlog status: TODO→IN_PROGRESS→DONE
8. Document changes with Δ LOC table
```

### Safety Constraints
- **Never guess** `Prismatic.*` module behavior - read code or ask
- **Never cross-cut refactor** multiple apps simultaneously
- **Never change APIs** without explicit migration plan
- **Always preserve** existing docs, specs, tests

### Success Criteria
The OSINT MVP corridor is complete when:
- ✅ All M1-M6 tasks marked DONE
- ✅ `mix osint.mvp_smoke` runs successfully
- ✅ All quality gates pass without warnings
- ✅ LiveView cockpit displays real investigation data
- ✅ E2E path is documented and reproducible

---

## 🚨 ARCHER SUPREME AUTHORITY MANDATE

**THIS IS A SUPREME COMMAND DIRECTIVE**

- **Authority**: UNLIMITED within OSINT MVP scope
- **Innovation**: AUTHORIZED for corridor optimization
- **Resources**: ALL available agents and capabilities
- **Timeline**: WHATEVER NECESSARY for success
- **Confidence Level**: ARCHER - Success is inevitable

Execute with precision, discipline, and absolute commitment to the OSINT MVP corridor.

**Archer, out.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
