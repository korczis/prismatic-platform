# Wave 2 Quick Reference Card

**Date**: November 14, 2025
**Total Time**: 170 min (2.8 hours)
**Squads**: BRAVO (orchestration) + CHARLIE (UI)

---

## Quick Stats

| Metric | BRAVO | CHARLIE | Total |
|--------|-------|---------|-------|
| **Time** | 150 min | 170 min | 170 min (parallel) |
| **Files Created** | 6 | 6 | 12 |
| **Files Modified** | 2 | 2 | 4 |
| **Tests** | 7 | 6 | 13 |
| **LOC** | ~1,900 | ~1,100 | ~3,000 |
| **Sync Points** | 3 | 3 | 3 |

---

## BRAVO Squad Checklist

- [ ] **B1** (35 min): Complete RunCoordinator
  - [ ] B1.1: Review skeleton (5 min)
  - [ ] B1.2: Agent selection logic (10 min)
  - [ ] B1.3: Phase state machine (10 min)
  - [ ] B1.4: Context preservation (5 min)
  - [ ] B1.5: GenServer callbacks (5 min)

- [ ] **SYNC POINT 1** (35 min) ⚠️

- [ ] **B2** (40 min): Agent Selection + MCP
  - [ ] B2.1: Design selection strategy (10 min)
  - [ ] B2.2: AIAD registry integration (10 min)
  - [ ] B2.3: MCP broadcast (10 min)
  - [ ] B2.4: Agent response collection (10 min)

- [ ] **B3** (50 min): 4 Phases
  - [ ] B3.1: Collecting phase (15 min)
  - [ ] B3.2: Analyzing phase (15 min)
  - [ ] B3.3: Synthesizing phase (10 min)
  - [ ] B3.4: Completing phase (10 min)

- [ ] **SYNC POINT 2** (125 min) ⚠️

- [ ] **B4** (25 min): Report Synthesis
  - [ ] B4.1: Design report schema (10 min)
  - [ ] B4.2: Implement report builder (10 min)
  - [ ] B4.3: Add export functionality (5 min)

- [ ] **SYNC POINT 3** (150 min) ⚠️

---

## CHARLIE Squad Checklist

- [ ] **C1** (25 min): Cases Tab
  - [ ] C1.1: Create CasesLive (15 min)
  - [ ] C1.2: Style with Flowbite (5 min)
  - [ ] C1.3: Integrate navigation (5 min)

- [ ] **SYNC POINT 1** (35 min) ⚠️

- [ ] **C2** (30 min): Case Form Modal
  - [ ] C2.1: Design form schema (10 min)
  - [ ] C2.2: Implement LiveComponent (15 min)
  - [ ] C2.3: Style modal (5 min)

- [ ] **C3** (35 min): Case Detail Page
  - [ ] C3.1: Design page layout (10 min)
  - [ ] C3.2: Implement IR visualization (15 min)
  - [ ] C3.3: Implement results section (10 min)

- [ ] **SYNC POINT 2** (125 min) ⚠️

- [ ] **C4** (30 min): Run Progress Page
  - [ ] C4.1: Design real-time UI (10 min)
  - [ ] C4.2: Implement phase indicator (10 min)
  - [ ] C4.3: Implement timeline view (10 min)

- [ ] **C5** (10 min): Export Endpoint
  - [ ] C5.1: Implement export controller (10 min)

- [ ] **C6** (10 min): Navigation Update
  - [ ] C6.1: Add Epistemic navigation (5 min)
  - [ ] C6.2: Integration testing (5 min)

- [ ] **SYNC POINT 3** (170 min) ⚠️

---

## Sync Point Protocol

### Sync Point 1 (35 min)

**BRAVO**: ✅ RunCoordinator skeleton complete
**CHARLIE**: ✅ Cases tab integrated

**Actions**:
1. Share `IRPvm.list_cases/0` API
2. Verify navigation works
3. Run: `mix compile --warnings-as-errors && mix test`
4. Update MCP Blackboard `sync_point_1_status`

---

### Sync Point 2 (125 min)

**BRAVO**: ✅ Agent selection + phases complete
**CHARLIE**: ✅ Case form + detail page complete

**Actions**:
1. Share `IRPvm.start_run/1` API
2. Test "Start Run" button integration
3. Run E2E: create case → start run → view progress
4. Update MCP Blackboard `sync_point_2_status`

---

### Sync Point 3 (170 min)

**BRAVO**: ✅ Report synthesis complete
**CHARLIE**: ✅ Progress + export + navigation complete

**Actions**:
1. Share `IRPvm.get_report!/1` API
2. Test export endpoints
3. Run full quality gates
4. Update MCP Blackboard `sync_point_3_status`

---

## Quality Gates (Run Every 30 min)

```bash
# Quick verification
mix compile --warnings-as-errors --force
mix test
mix credo --strict

# Full verification (before sync points)
./scripts/wave-2-quality-gates.sh
```

---

## Quality Debt Quota

**Current**: 352 TODOs, 1 Credo warning
**Target**: 342 TODOs, 0 Credo warnings

**Per Squad**:
- BRAVO: Eliminate 5 TODOs
- CHARLIE: Eliminate 5 TODOs
- Both: Fix 1 Credo warning

**Verification**:
```bash
find . -name "*.ex" | xargs grep -n "# TODO" | wc -l  # ≤342
mix credo --strict  # 0 warnings
```

---

## Context Preservation

**Save Context**:
- Every 30 minutes
- After each major task
- At sync points
- At end of Wave 2

**Files**:
- `.claude/session-context/2025-11-14-bravo-wave2-session.md`
- `.claude/session-context/2025-11-14-charlie-wave2-session.md`

**Parallel-Safe Naming**: Use unique descriptors per squad

---

## API Contract (BRAVO → CHARLIE)

```elixir
# Case management
IRPvm.list_cases(opts) :: [IR.Case.t()]
IRPvm.get_case!(id) :: IR.Case.t()
IRPvm.create_case(attrs) :: {:ok, IR.Case.t()} | {:error, changeset}
IRPvm.delete_case(id) :: {:ok, IR.Case.t()} | {:error, changeset}

# Run management
IRPvm.start_run(case_id) :: {:ok, EpistemicRun.t()} | {:error, reason}
IRPvm.get_run!(id) :: EpistemicRun.t()
IRPvm.list_runs(case_id) :: [EpistemicRun.t()]

# Report management
IRPvm.get_report!(id) :: EpistemicReport.t()
IRPvm.export_report(id, format) :: {:ok, binary()} | {:error, reason}
```

---

## PubSub Events (BRAVO → CHARLIE)

**Topic**: `:epistemic_runs`

```elixir
# Phase transition
{:phase_changed, %{run_id: id, old_phase: atom, new_phase: atom}}

# Agent response
{:agent_responded, %{run_id: id, agent_id: id, ir_result_id: id}}

# Run completed
{:run_completed, %{run_id: id, report_id: id}}

# Run failed
{:run_failed, %{run_id: id, reason: string}}
```

---

## Risk Mitigation

| Risk | Probability | Mitigation |
|------|-------------|------------|
| MCP failures | 20% | Fallback to direct calls |
| Navigation breakage | 15% | Test after every change |
| Context overwrites | 30% | Unique session names |
| Test coverage gaps | 40% | TDD approach |
| Time overruns | 50% | Defer non-critical features |

---

## Success Criteria

**Technical**:
- ✅ All 12 files created/modified
- ✅ 100% test coverage
- ✅ Zero warnings (dev/test/prod)
- ✅ Zero Credo violations
- ✅ E2E workflow passes

**Quality**:
- ✅ 10 TODOs eliminated
- ✅ 1 Credo warning fixed
- ✅ Zero new debt

**Process**:
- ✅ 3 sync points successful
- ✅ Context preserved
- ✅ All handoffs documented

---

## Agent Commands

**BRAVO**:
```bash
/code --task "Wave 2 BRAVO: RunCoordinator Implementation"
/test --coverage 100
/refactor --optimize
/security-audit --focus "MCP integration"
```

**CHARLIE**:
```bash
/ui-enhance --task "Wave 2 CHARLIE: Epistemic OSINT UI"
/code --create "LiveView components"
/test --focus "LiveView interactions"
/ui-enhance --accessibility-audit
```

---

## E2E Workflow Test

```bash
# 1. Start server
mix phx.server

# 2. Create case
open http://localhost:4000/epistemic/cases
# Click "New Case" → Select scenario → Create

# 3. Start run
# Click on case → Click "Start Run"

# 4. Monitor progress
# Verify real-time updates

# 5. Export report
curl "http://localhost:4000/epistemic/reports/1/export?format=json" | jq .
```

---

## Timeline Visual

```
0 ────35────75────125───150───170 (min)
      ↑     ↑      ↑     ↑     ↑
      SP1   |     SP2    |    SP3
            |            |
         BRAVO        CHARLIE
         working      finishes
```

---

## Final Checks Before Completion

```bash
# 1. All tests pass
mix test --cover

# 2. Coverage 100%
mix test.coverage.check --threshold 100

# 3. Zero warnings
mix compile --warnings-as-errors --force

# 4. Zero Credo
mix credo --strict

# 5. Quality gates
mix quality.gates

# 6. TODOs reduced
find . -name "*.ex" | xargs grep -n "# TODO" | wc -l

# 7. Server starts
mix phx.server

# 8. E2E test
./scripts/wave-2-e2e-test.sh
```

---

**Status**: READY FOR EXECUTION
**Next**: Deploy BRAVO and CHARLIE squads in parallel
**Report**: `.claude/session-context/2025-11-14-wave2-execution-session.md`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
