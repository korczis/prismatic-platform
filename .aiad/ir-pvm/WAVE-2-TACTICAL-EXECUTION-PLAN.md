# IR/PVM Wave 2: Epistemic OSINT MVP Tactical Execution Plan

**Date**: November 14, 2025
**Authority**: Strategic Command + ARCHER SUPREME
**Classification**: TACTICAL - PARALLEL EXECUTION
**Status**: READY FOR EXECUTION

---

## Executive Summary

### Mission Overview

Execute Wave 2 of Epistemic OSINT MVP in **parallel squads** (BRAVO + CHARLIE) to achieve **44% time reduction** (290 min → 150 min total) through coordinated simultaneous development of orchestration layer and UI components.

### Strategic Context

- **Wave 1 Status**: COMPLETE (November 14, 2025) - Database foundation established
- **Current Quality**: 1 Credo warning, 352 TODOs platform-wide
- **IR/PVM App Status**: 50 Elixir files, production-ready infrastructure
- **Parallel Efficiency**: 140 min saved through BRAVO + CHARLIE coordination
- **Success Probability**: 95%+ with proper execution discipline

### Key Success Factors

1. **Existing Infrastructure**: IR/PVM foundation complete (Case, Node, Edge, Validator, Executor)
2. **RunCoordinator Skeleton**: 278 LOC exists, reduces BRAVO B1 from 60 min → 35 min
3. **Quality Baseline**: Only 1 Credo warning to maintain/eliminate
4. **Parallel Coordination**: 3 sync points prevent integration failures
5. **Zero-Warning Policy**: All code must pass quality gates

---

## 1. Squad Organization & Agent Assignments

### BRAVO SQUAD - Orchestration Layer (150 min total)

**Mission**: Complete RunCoordinator implementation with agent selection, MCP integration, and report synthesis

**Lead Agent**: `/code` (Code Construction Specialist)
**Support Agents**:
- `/test` - Test coverage enforcement
- `/refactor` - Code quality optimization
- `/security-audit` - MCP integration validation

**Coordination Protocol**:
- Daily standups via MCP Blackboard `bravo_status` frame
- Context saves every 30 min to `.claude/session-context/`
- Parallel-safe naming: `2025-11-14-bravo-{task}-session.md`

### CHARLIE SQUAD - UI Layer (140 min total, parallel)

**Mission**: Build complete UI for case management, progress monitoring, and report export

**Lead Agent**: `/ui-enhance` (UI Enhancement Specialist)
**Support Agents**:
- `/code` - LiveView component construction
- `/test` - UI interaction testing
- Flowbite Fragment Library - Reusable UI patterns

**Coordination Protocol**:
- Sync with BRAVO at 3 checkpoints (see Section 4)
- Context saves to `2025-11-14-charlie-{task}-session.md`
- TailwindCSS + Flowbite ONLY (zero custom CSS)

---

## 2. BRAVO SQUAD: Detailed Task Breakdown

### Phase B1: Complete RunCoordinator Implementation (35 min)

**Reduced from 60 min due to existing 278 LOC skeleton**

**File**: `apps/prismatic_ir_pvm/lib/run_coordinator.ex` (already exists)

**Subtasks**:

#### B1.1: Review Existing Skeleton (5 min)
- **Agent**: `/code`
- **Actions**:
  1. Read `run_coordinator.ex` (278 LOC)
  2. Identify implemented vs missing functionality
  3. Map to Wave 2 requirements (agent selection, phase management)
- **Deliverable**: Gap analysis in MCP Blackboard `bravo_gaps` frame
- **Quality Gate**: Understanding documented

#### B1.2: Implement Agent Selection Logic (10 min)
- **Agent**: `/code`
- **Actions**:
  1. Add `select_agents/2` function (takes IRCase, returns agent list)
  2. Validate agent IDs against AIAD registry (192 agents)
  3. Handle missing agents gracefully (log warning, skip)
  4. Add telemetry events for agent selection
- **Deliverable**:
  ```elixir
  @spec select_agents(IR.Case.t(), keyword()) :: {:ok, [String.t()]} | {:error, String.t()}
  ```
- **Quality Gate**: 100% test coverage, zero warnings

#### B1.3: Implement Phase State Machine (10 min)
- **Agent**: `/code`
- **Actions**:
  1. Define phase enum: `:collecting | :analyzing | :synthesizing | :completing`
  2. Implement `transition_phase/2` with state validation
  3. Add phase duration tracking (telemetry)
  4. Store phase transitions in audit log
- **Deliverable**: GenServer state with phase tracking
- **Quality Gate**: Property-based tests for all transitions

#### B1.4: Add Context Preservation (5 min)
- **Agent**: `/code`
- **Actions**:
  1. Implement `get_context/1` for state inspection
  2. Add `restore_context/1` for crash recovery
  3. Store context snapshots in ETS (`:run_coordinator_state`)
  4. Add context versioning (semantic)
- **Deliverable**: Crash-resistant state management
- **Quality Gate**: Restart tests pass

#### B1.5: Complete GenServer Callbacks (5 min)
- **Agent**: `/code`
- **Actions**:
  1. Finish `handle_call/3` for synchronous operations
  2. Finish `handle_cast/2` for async broadcasts
  3. Add `handle_info/2` for timeout handling
  4. Implement `terminate/2` for graceful shutdown
- **Deliverable**: Production-ready GenServer
- **Quality Gate**: All callbacks tested, zero warnings

**Total B1**: 35 min
**Files Modified**: 1 (`run_coordinator.ex`)
**Tests Added**: `test/prismatic_ir_pvm/run_coordinator_test.exs`
**Quality Check**: `mix compile --warnings-as-errors && mix test && mix credo --strict`

---

### Phase B2: Agent Selection and MCP Integration (40 min)

**File**: `apps/prismatic_ir_pvm/lib/agent_selector.ex` (new)

**Subtasks**:

#### B2.1: Design Agent Selection Strategy (10 min)
- **Agent**: `/architect`
- **Actions**:
  1. Define selection criteria (capabilities, availability, load)
  2. Design fallback strategy (primary → secondary → tertiary)
  3. Add priority scoring algorithm (weighted)
  4. Document selection logic in module docs
- **Deliverable**: `AgentSelector` module specification
- **Quality Gate**: ADR created for selection algorithm

#### B2.2: Implement AIAD Registry Integration (10 min)
- **Agent**: `/code`
- **Actions**:
  1. Load agents from `.aiad/agents/` directory
  2. Parse `.agent.md` files for capabilities
  3. Build capability index in ETS (`:agent_capabilities`)
  4. Add hot-reload on AIAD index updates
- **Deliverable**:
  ```elixir
  @spec get_agents_by_capability(String.t()) :: [String.t()]
  ```
- **Quality Gate**: All 192 agents indexed, <10ms lookup

#### B2.3: Implement MCP Broadcast (10 min)
- **Agent**: `/code`
- **Actions**:
  1. Create `broadcast_task/2` function
  2. Use MCP Blackboard for agent coordination
  3. Write task to `osint_tasks` frame
  4. Track agent responses in `osint_results` frame
- **Deliverable**: MCP-based task broadcasting
- **Quality Gate**: Integration test with 3 mock agents

#### B2.4: Add Agent Response Collection (10 min)
- **Agent**: `/code`
- **Actions**:
  1. Implement `collect_results/2` with timeout
  2. Poll MCP Blackboard `osint_results` frame
  3. Handle partial results (some agents timeout)
  4. Store IRResults in database via Ecto
- **Deliverable**: Robust result collection
- **Quality Gate**: Timeout tests, partial result handling

**Total B2**: 40 min
**Files Created**: 1 (`agent_selector.ex`)
**Files Modified**: 1 (`run_coordinator.ex` - integration)
**Tests Added**: `test/prismatic_ir_pvm/agent_selector_test.exs`
**Quality Check**: `mix test && mix credo --strict`

---

### Phase B3: Phase Implementation (50 min)

**4 Phases**: Collecting → Analyzing → Synthesizing → Completing

**Subtasks**:

#### B3.1: Implement Collecting Phase (15 min)
- **Agent**: `/code`
- **Actions**:
  1. Create `CollectingPhase` module
  2. Broadcast OSINT collection task to fetchers
  3. Wait for IRResults with timeout (30 sec default)
  4. Transition to `:analyzing` when results collected
- **Deliverable**: `lib/prismatic_ir_pvm/phases/collecting.ex`
- **Quality Gate**: 100% test coverage

#### B3.2: Implement Analyzing Phase (15 min)
- **Agent**: `/code`
- **Actions**:
  1. Create `AnalyzingPhase` module
  2. Load IRResults from database (via `ir_result_id` list)
  3. Broadcast analysis task to analyzer agents
  4. Collect analysis IRResults
  5. Transition to `:synthesizing`
- **Deliverable**: `lib/prismatic_ir_pvm/phases/analyzing.ex`
- **Quality Gate**: Handles empty results gracefully

#### B3.3: Implement Synthesizing Phase (10 min)
- **Agent**: `/code`
- **Actions**:
  1. Create `SynthesizingPhase` module
  2. Aggregate all IRResults (OSINT + analysis)
  3. Call `ReportBuilder` agent via MCP
  4. Generate `EpistemicReport` record
  5. Transition to `:completing`
- **Deliverable**: `lib/prismatic_ir_pvm/phases/synthesizing.ex`
- **Quality Gate**: Report format validation

#### B3.4: Implement Completing Phase (10 min)
- **Agent**: `/code`
- **Actions**:
  1. Create `CompletingPhase` module
  2. Finalize audit trail (close `EpistemicRun`)
  3. Update case status to `:completed`
  4. Trigger notifications (if configured)
  5. Clean up MCP Blackboard frames
- **Deliverable**: `lib/prismatic_ir_pvm/phases/completing.ex`
- **Quality Gate**: No resource leaks, all cleanup verified

**Total B3**: 50 min
**Files Created**: 4 (phase modules)
**Files Modified**: 1 (`run_coordinator.ex` - phase dispatch)
**Tests Added**: 4 phase test files
**Quality Check**: `mix test test/prismatic_ir_pvm/phases/ && mix credo --strict`

---

### Phase B4: Report Synthesis and Completion (25 min)

**File**: `apps/prismatic_ir_pvm/lib/report_synthesizer.ex` (new)

**Subtasks**:

#### B4.1: Design Report Schema (10 min)
- **Agent**: `/architect`
- **Actions**:
  1. Review `EpistemicReport` Ecto schema
  2. Define required sections (summary, findings, evidence, recommendations)
  3. Add confidence scoring (0.0-1.0)
  4. Design JSON export format
- **Deliverable**: Report schema specification
- **Quality Gate**: Schema documented in moduledoc

#### B4.2: Implement Report Builder (10 min)
- **Agent**: `/code`
- **Actions**:
  1. Create `ReportSynthesizer.build/1` function
  2. Aggregate IRResults by artifact type
  3. Generate summary section (LLM optional)
  4. Calculate confidence scores (average of IRResults)
  5. Insert into `epistemic_reports` table
- **Deliverable**:
  ```elixir
  @spec build([IR.Result.t()]) :: {:ok, EpistemicReport.t()} | {:error, String.t()}
  ```
- **Quality Gate**: Handles missing sections gracefully

#### B4.3: Add Export Functionality (5 min)
- **Agent**: `/code`
- **Actions**:
  1. Implement `export_to_json/1`
  2. Implement `export_to_markdown/1`
  3. Implement `export_to_pdf/1` (placeholder)
  4. Store exports in `priv/static/reports/`
- **Deliverable**: Multi-format export
- **Quality Gate**: JSON validation, markdown rendering

**Total B4**: 25 min
**Files Created**: 1 (`report_synthesizer.ex`)
**Tests Added**: `test/prismatic_ir_pvm/report_synthesizer_test.exs`
**Quality Check**: `mix test && mix credo --strict`

---

## BRAVO SQUAD TOTALS

**Total Time**: 150 min (2.5 hours)
**Files Created**: 6 (agent_selector, 4 phases, report_synthesizer)
**Files Modified**: 2 (run_coordinator, integration points)
**Tests Created**: 7 test files
**Quality Gates**: 10 checkpoints
**Parallel Windows**: 3 sync points with CHARLIE

---

## 3. CHARLIE SQUAD: Detailed Task Breakdown

### Phase C1: Cases Tab Integration (25 min)

**Files**:
- `apps/prismatic_web/lib/prismatic_web/live/epistemic_live/cases_live.ex` (new)
- `apps/prismatic_web/lib/prismatic_web/components/navigation.ex` (modify)

**Subtasks**:

#### C1.1: Create Cases LiveView (15 min)
- **Agent**: `/ui-enhance`
- **Actions**:
  1. Create `CasesLive` module with `mount/3`, `render/1`
  2. Load all cases from database (via `IRPvm.list_cases/0`)
  3. Display as table with columns: ID, Scenario, Status, Created
  4. Add search filter (by scenario name)
  5. Add "New Case" button → modal
- **Deliverable**: `cases_live.ex` (150-200 LOC)
- **Quality Gate**: Renders without errors, filters work

#### C1.2: Style with Flowbite Components (5 min)
- **Agent**: `/ui-enhance`
- **Actions**:
  1. Use Flowbite table component (`.flowbite-table`)
  2. Add pagination (Flowbite pagination component)
  3. Style status badges (green=completed, yellow=running, red=failed)
  4. Add hover effects on table rows
- **Deliverable**: Production-ready UI
- **Quality Gate**: Zero custom CSS, all TailwindCSS

#### C1.3: Integrate into Navigation (5 min)
- **Agent**: `/ui-enhance`
- **Actions**:
  1. Add "Cases" link to main navigation dropdown
  2. Route: `/epistemic/cases`
  3. Add breadcrumb support
  4. Test dropdown functionality (critical - don't break navigation!)
- **Deliverable**: Navigation entry
- **Quality Gate**: All dropdowns still functional

**Total C1**: 25 min
**Files Created**: 1 (`cases_live.ex`)
**Files Modified**: 1 (`navigation.ex`)
**Quality Check**: `mix phx.server && manual test navigation`

---

### Phase C2: CaseFormComponent Modal (30 min)

**File**: `apps/prismatic_web/lib/prismatic_web/live/epistemic_live/components/case_form_component.ex` (new)

**Subtasks**:

#### C2.1: Design Form Schema (10 min)
- **Agent**: `/ui-enhance`
- **Actions**:
  1. Define form fields (scenario dropdown, metadata inputs)
  2. Load scenarios from `.aiad/ir-pvm/examples/` directory
  3. Add validation rules (required fields)
  4. Design modal layout (Flowbite modal component)
- **Deliverable**: Form specification
- **Quality Gate**: All scenarios detected

#### C2.2: Implement LiveComponent (15 min)
- **Agent**: `/code`
- **Actions**:
  1. Create `CaseFormComponent` with `update/2`, `render/1`, `handle_event/3`
  2. Add changeset validation
  3. Implement "Create Case" button handler
  4. Call `IRPvm.create_case/1` on submit
  5. Send `:case_created` event to parent LiveView
- **Deliverable**: Modal form component
- **Quality Gate**: Form validation works, creates case in DB

#### C2.3: Style Modal (5 min)
- **Agent**: `/ui-enhance`
- **Actions**:
  1. Use Flowbite modal component (`.flowbite-modal`)
  2. Style form inputs (Flowbite form components)
  3. Add submit/cancel buttons (Flowbite buttons)
  4. Add loading spinner on submit
- **Deliverable**: Production-ready modal
- **Quality Gate**: Zero custom CSS

**Total C2**: 30 min
**Files Created**: 1 (`case_form_component.ex`)
**Quality Check**: `mix test && manual modal test`

---

### Phase C3: CaseDetailLive Page (35 min)

**File**: `apps/prismatic_web/lib/prismatic_web/live/epistemic_live/case_detail_live.ex` (new)

**Subtasks**:

#### C3.1: Design Page Layout (10 min)
- **Agent**: `/ui-enhance`
- **Actions**:
  1. Define sections: Header, IR Visualization, Results, Timeline
  2. Load case from DB (via `IRPvm.get_case!/1`)
  3. Load associated IRResults
  4. Load `EpistemicRun` records (for timeline)
  5. Design responsive grid layout
- **Deliverable**: Page specification
- **Quality Gate**: All data loads correctly

#### C3.2: Implement IR Visualization (15 min)
- **Agent**: `/code`
- **Actions**:
  1. Render IR.Case as JSON (collapsible tree)
  2. Display nodes as cards (with dependencies)
  3. Highlight current phase (if running)
  4. Add "Start Run" button (triggers RunCoordinator)
  5. Add "Export IR" button (downloads JSON)
- **Deliverable**: IR visualization section
- **Quality Gate**: JSON renders correctly, Start Run works

#### C3.3: Implement Results Section (10 min)
- **Agent**: `/code`
- **Actions**:
  1. Display IRResults as cards (grouped by phase)
  2. Show artifact preview (first 200 chars)
  3. Add "View Full Result" modal
  4. Show confidence scores (if available)
  5. Add "Export Results" button
- **Deliverable**: Results display
- **Quality Gate**: All results visible, modals work

**Total C3**: 35 min
**Files Created**: 1 (`case_detail_live.ex`)
**Quality Check**: `mix test && manual page test`

---

### Phase C4: EpistemicRunLive Progress Page (30 min)

**File**: `apps/prismatic_web/lib/prismatic_web/live/epistemic_live/run_live.ex` (new)

**Subtasks**:

#### C4.1: Design Real-Time Progress UI (10 min)
- **Agent**: `/ui-enhance`
- **Actions**:
  1. Define progress sections: Phase indicator, Agent status, Timeline
  2. Load `EpistemicRun` from DB (via `IRPvm.get_run!/1`)
  3. Subscribe to PubSub topic `:epistemic_runs` (for real-time updates)
  4. Design progress bar (Flowbite progress component)
- **Deliverable**: Progress page specification
- **Quality Gate**: PubSub subscription works

#### C4.2: Implement Phase Indicator (10 min)
- **Agent**: `/code`
- **Actions**:
  1. Display current phase (collecting/analyzing/synthesizing/completing)
  2. Show phase duration (elapsed time)
  3. Show agent activity count (X agents responding)
  4. Add animated spinner (Flowbite spinner)
  5. Update via `handle_info/2` on PubSub broadcasts
- **Deliverable**: Real-time phase tracking
- **Quality Gate**: Updates on phase transitions

#### C4.3: Implement Timeline View (10 min)
- **Agent**: `/code`
- **Actions**:
  1. Display all phase transitions as timeline
  2. Show IRResult creation events
  3. Show agent responses (with timestamps)
  4. Add Chart.js timeline chart (optional)
  5. Auto-scroll to latest event
- **Deliverable**: Timeline display
- **Quality Gate**: Events appear in real-time

**Total C4**: 30 min
**Files Created**: 1 (`run_live.ex`)
**Quality Check**: `mix test && manual real-time test`

---

### Phase C5: Export Endpoint (10 min)

**File**: `apps/prismatic_web/lib/prismatic_web/controllers/epistemic_export_controller.ex` (new)

**Subtasks**:

#### C5.1: Implement Export Controller (10 min)
- **Agent**: `/code`
- **Actions**:
  1. Create `EpistemicExportController` with `show/2` action
  2. Accept format param: `json | markdown | pdf`
  3. Load report from DB (via `IRPvm.get_report!/1`)
  4. Call `ReportSynthesizer.export_to_{format}/1`
  5. Return file download response
- **Deliverable**: Export endpoint
- **Quality Gate**: Downloads work for all formats

**Total C5**: 10 min
**Files Created**: 1 (`epistemic_export_controller.ex`)
**Files Modified**: 1 (`router.ex` - add route)
**Quality Check**: `curl localhost:4000/epistemic/reports/1/export?format=json`

---

### Phase C6: Navigation Update and Test (10 min)

**File**: `apps/prismatic_web/lib/prismatic_web/components/navigation.ex` (modify)

**Subtasks**:

#### C6.1: Add Epistemic Navigation (5 min)
- **Agent**: `/ui-enhance`
- **Actions**:
  1. Add "Epistemic OSINT" dropdown to main nav
  2. Add submenu items: Cases, Active Runs, Reports
  3. Test dropdown functionality (CRITICAL)
  4. Verify no duplicate navigation
- **Deliverable**: Updated navigation
- **Quality Gate**: All dropdowns functional

#### C6.2: Integration Testing (5 min)
- **Agent**: `/test`
- **Actions**:
  1. Test all navigation links (click through)
  2. Verify breadcrumbs work
  3. Test responsive layout (mobile, tablet, desktop)
  4. Verify no JavaScript errors in console
- **Deliverable**: Navigation verified
- **Quality Gate**: Zero errors, all links work

**Total C6**: 10 min
**Files Modified**: 1 (`navigation.ex`)
**Quality Check**: `mix phx.server && manual navigation test`

---

## CHARLIE SQUAD TOTALS

**Total Time**: 140 min (2.3 hours)
**Files Created**: 6 (cases_live, case_form_component, case_detail_live, run_live, export_controller, routes)
**Files Modified**: 2 (navigation.ex, router.ex)
**Tests Created**: 6 test files (LiveView tests)
**Quality Gates**: 11 checkpoints
**Parallel Windows**: 3 sync points with BRAVO

---

## 4. Parallel Coordination & Sync Points

### Sync Point 1: After B1 + C1 (35 min elapsed)

**BRAVO Status**: RunCoordinator skeleton complete
**CHARLIE Status**: Cases tab integrated

**Coordination Actions**:
1. **BRAVO → CHARLIE**: Share `IRPvm.list_cases/0` API signature
2. **CHARLIE → BRAVO**: Confirm no navigation breakage
3. **Both**: Merge to shared branch `wave-2-integration`
4. **Quality Gate**: `mix compile --warnings-as-errors && mix test`

**MCP Blackboard Frame**: `sync_point_1_status`
- BRAVO: `{status: "complete", api_ready: true}`
- CHARLIE: `{status: "complete", navigation_ok: true}`

**Continue When**: Both squads report complete, all tests pass

---

### Sync Point 2: After B2+B3 + C2+C3 (125 min elapsed)

**BRAVO Status**: Agent selection + phases complete
**CHARLIE Status**: Case form + detail page complete

**Coordination Actions**:
1. **BRAVO → CHARLIE**: Share `IRPvm.start_run/1` API signature
2. **CHARLIE → BRAVO**: Confirm "Start Run" button integration works
3. **Both**: Integration test (create case → start run → view progress)
4. **Quality Gate**: E2E workflow test passes

**MCP Blackboard Frame**: `sync_point_2_status`
- BRAVO: `{status: "complete", run_api_ready: true}`
- CHARLIE: `{status: "complete", start_button_works: true}`

**Continue When**: E2E test passes, no integration errors

---

### Sync Point 3: After B4 + C4+C5+C6 (150 min elapsed)

**BRAVO Status**: Report synthesis complete
**CHARLIE Status**: Progress page + export + navigation complete

**Coordination Actions**:
1. **BRAVO → CHARLIE**: Share `IRPvm.get_report!/1` API signature
2. **CHARLIE → BRAVO**: Confirm export endpoints work
3. **Both**: Full system integration test
4. **Quality Gate**: ALL quality gates pass

**MCP Blackboard Frame**: `sync_point_3_status`
- BRAVO: `{status: "complete", all_apis_ready: true}`
- CHARLIE: `{status: "complete", all_ui_ready: true}`

**Continue When**: Full Wave 2 integration test passes

---

## 5. Quality Checkpoints & Verification

### Continuous Quality Gates (Every 30 min)

**Both Squads**:
```bash
# Compilation check
mix compile --warnings-as-errors --force

# Test suite
mix test

# Credo static analysis
mix credo --strict

# Dialyzer (if time permits)
mix dialyzer
```

**Enforcement**: ANY failure BLOCKS progress until fixed

---

### Quality Debt Elimination Quota

**Current Debt**:
- 352 TODOs platform-wide (Wave 2 scope: eliminate 10 TODOs)
- 1 Credo warning (MUST eliminate during Wave 2)

**Wave 2 Quota**:
- **Eliminate 1 Credo warning** (current: `length` performance issue)
- **Eliminate 10 TODOs** (5 per squad)
- **Add ZERO new TODOs** (use PLAT-#### tickets)

**Enforcement**:
- BRAVO: Eliminate 5 TODOs during B1-B4
- CHARLIE: Eliminate 5 TODOs during C1-C6
- Both: Fix Credo warning collaboratively

**Verification**:
```bash
# Count TODOs
find . -name "*.ex" | xargs grep -n "# TODO" | wc -l
# Target: 342 (352 - 10)

# Check Credo
mix credo --strict
# Target: 0 warnings
```

---

### Test Coverage Requirements

**ARCHER SUPREME Mandate**: 100% test coverage for all new code

**BRAVO Test Coverage**:
- `run_coordinator_test.exs` - 100% line coverage
- `agent_selector_test.exs` - 100% line coverage
- `phases/*_test.exs` - 100% per phase
- `report_synthesizer_test.exs` - 100% line coverage

**CHARLIE Test Coverage**:
- `cases_live_test.exs` - All mount/render/handle_event
- `case_form_component_test.exs` - All events
- `case_detail_live_test.exs` - All views
- `run_live_test.exs` - Real-time updates
- `epistemic_export_controller_test.exs` - All formats

**Verification**:
```bash
mix test --cover
mix test.coverage.check --threshold 100
```

---

## 6. Integration Points & Handoffs

### BRAVO → CHARLIE API Contract

**Endpoint**: `IRPvm` context module

**Functions Required by CHARLIE**:
```elixir
# Case management
@spec list_cases(keyword()) :: [IR.Case.t()]
@spec get_case!(String.t()) :: IR.Case.t()
@spec create_case(map()) :: {:ok, IR.Case.t()} | {:error, Ecto.Changeset.t()}
@spec delete_case(String.t()) :: {:ok, IR.Case.t()} | {:error, Ecto.Changeset.t()}

# Run management
@spec start_run(String.t()) :: {:ok, EpistemicRun.t()} | {:error, String.t()}
@spec get_run!(String.t()) :: EpistemicRun.t()
@spec list_runs(String.t()) :: [EpistemicRun.t()]

# Report management
@spec get_report!(String.t()) :: EpistemicReport.t()
@spec export_report(String.t(), :json | :markdown | :pdf) :: {:ok, binary()} | {:error, String.t()}
```

**Handoff Protocol**:
1. BRAVO implements functions in `lib/prismatic_ir_pvm/ir_pvm.ex`
2. BRAVO writes doctests for all functions
3. BRAVO creates `@spec` typespecs (dialyzer-verified)
4. CHARLIE imports via `alias IRPvm` in LiveViews
5. CHARLIE handles all error cases gracefully

---

### CHARLIE → BRAVO Event Contract

**PubSub Topic**: `:epistemic_runs`

**Events Broadcast by BRAVO**:
```elixir
# Phase transition
{:phase_changed, %{run_id: String.t(), old_phase: atom(), new_phase: atom()}}

# Agent response
{:agent_responded, %{run_id: String.t(), agent_id: String.t(), ir_result_id: String.t()}}

# Run completed
{:run_completed, %{run_id: String.t(), report_id: String.t()}}

# Run failed
{:run_failed, %{run_id: String.t(), reason: String.t()}}
```

**Handoff Protocol**:
1. BRAVO broadcasts events via `Phoenix.PubSub.broadcast/3`
2. CHARLIE subscribes in `mount/3` via `Phoenix.PubSub.subscribe/2`
3. CHARLIE handles in `handle_info/2`
4. BRAVO includes event schema in moduledoc

---

## 7. Risk Mitigation & Contingency Plans

### Risk 1: MCP Integration Failures

**Probability**: 20%
**Impact**: HIGH (blocks B2, B3)

**Mitigation**:
1. **Fallback**: Use direct function calls instead of MCP (reduces audit trail)
2. **Detection**: Test MCP Blackboard connectivity in B2.1
3. **Recovery**: Stub MCP calls, complete UI, retrofit MCP later

**Contingency Plan**:
```elixir
# Fallback mode
if MCP.available?() do
  MCP.broadcast_task(task)
else
  Logger.warn("MCP unavailable, using direct calls")
  DirectExecutor.run(task)
end
```

---

### Risk 2: Navigation Breakage

**Probability**: 15%
**Impact**: CRITICAL (platform unusable)

**Mitigation**:
1. **Prevention**: Test navigation after EVERY change to `navigation.ex`
2. **Detection**: Automated navigation test in CI
3. **Recovery**: Revert navigation changes immediately

**Contingency Plan**:
```bash
# Immediate revert if broken
git checkout HEAD -- apps/prismatic_web/lib/prismatic_web/components/navigation.ex
git commit -m "Revert navigation changes - dropdowns broken"
```

---

### Risk 3: Parallel Context Overwrites

**Probability**: 30%
**Impact**: MODERATE (context loss)

**Mitigation**:
1. **Prevention**: Use unique session names per squad
2. **Detection**: Check `.claude/session-context/` before every write
3. **Recovery**: Merge contexts manually if conflict detected

**Parallel-Safe Naming**:
```bash
# BRAVO
.claude/session-context/2025-11-14-bravo-{task}-session.md

# CHARLIE
.claude/session-context/2025-11-14-charlie-{task}-session.md
```

---

### Risk 4: Test Coverage Gaps

**Probability**: 40%
**Impact**: MODERATE (blocks merge)

**Mitigation**:
1. **Prevention**: Write tests BEFORE implementation (TDD)
2. **Detection**: Run `mix test --cover` after every subtask
3. **Recovery**: Add missing tests before sync points

**Test-First Protocol**:
```elixir
# 1. Write test
test "selects agents by capability" do
  assert {:ok, agents} = AgentSelector.select(:osint)
  assert "email-intel" in agents
end

# 2. Implement
def select(capability), do: ...

# 3. Verify
mix test --cover
```

---

### Risk 5: Time Overruns

**Probability**: 50%
**Impact**: LOW (schedule slip)

**Mitigation**:
1. **Prevention**: Conservative time estimates (2× buffer)
2. **Detection**: Track actual vs estimated time per subtask
3. **Recovery**: Defer non-critical features (e.g., PDF export)

**Time Tracking**:
```bash
# Log time per subtask
echo "B1.1: 7 min (estimated 5 min)" >> .claude/wave-2-time-log.txt
```

---

## 8. Success Criteria & Measurable Deliverables

### Wave 2 Success Criteria

**Technical Criteria**:
1. ✅ All 12 files created/modified (6 BRAVO + 6 CHARLIE)
2. ✅ 100% test coverage on all new code
3. ✅ Zero compilation warnings (dev/test/prod)
4. ✅ Zero Credo violations
5. ✅ All quality gates pass
6. ✅ E2E workflow test passes (create case → run → view report)

**Quality Criteria**:
1. ✅ 10 TODOs eliminated (352 → 342)
2. ✅ 1 Credo warning eliminated (1 → 0)
3. ✅ Zero new technical debt introduced
4. ✅ All context saved (both squads)
5. ✅ Integration tests green

**Process Criteria**:
1. ✅ 3 sync points executed successfully
2. ✅ All handoffs documented
3. ✅ Session context preserved (2 files)
4. ✅ Quality checkpoints passed (10 total)

---

### Measurable Deliverables

**BRAVO Deliverables**:
1. `run_coordinator.ex` - Production-ready orchestrator (400-500 LOC)
2. `agent_selector.ex` - AIAD registry integration (200-300 LOC)
3. `phases/*.ex` - 4 phase implementations (150-200 LOC each)
4. `report_synthesizer.ex` - Multi-format export (200-300 LOC)
5. 7 test files - 100% coverage
6. API documentation - All public functions documented

**CHARLIE Deliverables**:
1. `cases_live.ex` - Case management UI (150-200 LOC)
2. `case_form_component.ex` - Case creation modal (100-150 LOC)
3. `case_detail_live.ex` - IR visualization (200-300 LOC)
4. `run_live.ex` - Real-time progress (150-200 LOC)
5. `epistemic_export_controller.ex` - Export endpoint (50-100 LOC)
6. Updated navigation - Epistemic OSINT menu
7. 6 test files - All interactions tested

**Total LOC**: ~2,500-3,500 lines of production code
**Total Tests**: ~1,500-2,000 lines of test code
**Test Ratio**: 1:1.5-2 (production:test)

---

## 9. Execution Timeline & Milestones

### Parallel Execution Timeline

```
Time    BRAVO SQUAD                 CHARLIE SQUAD               Sync Point
────────────────────────────────────────────────────────────────────────────
0 min   START                       START
        ↓                           ↓
5 min   B1.1: Review skeleton       C1.1: Create CasesLive
10 min  B1.2: Agent selection
15 min  B1.3: Phase state           C1.2: Style with Flowbite
20 min  B1.4: Context mgmt
25 min  B1.5: GenServer             C1.3: Navigation
30 min
35 min  B1 COMPLETE ✓               C1 COMPLETE ✓               SYNC POINT 1
        ↓                           ↓
40 min  B2.1: Selection strategy    C2.1: Form schema
45 min
50 min  B2.2: AIAD integration
55 min  B2.3: MCP broadcast         C2.2: LiveComponent
60 min
65 min  B2.4: Result collection     C2.3: Style modal
70 min
75 min  B2 COMPLETE ✓               C2 COMPLETE ✓
        ↓                           ↓
80 min  B3.1: Collecting phase      C3.1: Page layout
85 min
90 min                              C3.2: IR visualization
95 min  B3.2: Analyzing phase
100 min
105 min B3.3: Synthesizing
110 min
115 min B3.4: Completing            C3.3: Results section
120 min
125 min B3 COMPLETE ✓               C3 COMPLETE ✓               SYNC POINT 2
        ↓                           ↓
130 min B4.1: Report schema         C4.1: Progress UI
135 min
140 min B4.2: Report builder        C4.2: Phase indicator
145 min
150 min B4.3: Export                C4.3: Timeline
        B4 COMPLETE ✓               C4 COMPLETE ✓
                                    ↓
                                    C5: Export endpoint (10 min)
                                    C6: Navigation test (10 min)

170 min BRAVO IDLE                  CHARLIE COMPLETE ✓          SYNC POINT 3
────────────────────────────────────────────────────────────────────────────
TOTAL:  150 min (BRAVO)            170 min (CHARLIE)           Max: 170 min
```

**Key Observations**:
- BRAVO finishes at 150 min
- CHARLIE finishes at 170 min (20 min delta)
- 3 sync points prevent integration drift
- Actual timeline: **170 min total** (CHARLIE critical path)

**Milestone Summary**:
- **35 min**: Sync Point 1 (foundation complete)
- **125 min**: Sync Point 2 (core features complete)
- **170 min**: Sync Point 3 (Wave 2 complete)

---

## 10. Post-Execution Verification & Handoff

### Final Verification Checklist

**Before marking Wave 2 COMPLETE**:

```bash
# 1. Compilation (all environments)
mix clean
mix deps.get
mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=prod mix compile --warnings-as-errors

# 2. Test suite
mix test --cover
mix test.coverage.check --threshold 100

# 3. Static analysis
mix credo --strict
mix dialyzer

# 4. Quality gates
mix quality.gates

# 5. Server startup
mix phx.server
# Manual test: Navigate to /epistemic/cases

# 6. E2E workflow
# a. Create case via UI
# b. Start run
# c. View progress in real-time
# d. Export report

# 7. TODO/Credo verification
find . -name "*.ex" | xargs grep -n "# TODO" | wc -l  # Must be ≤342
mix credo --strict  # Must be 0 warnings
```

**ALL checkboxes MUST be checked before Wave 2 handoff**

---

### Context Preservation Protocol

**Final Context Save** (MANDATORY):

**BRAVO Squad**:
```markdown
File: .claude/session-context/2025-11-14-bravo-wave2-complete-session.md

# BRAVO Squad - Wave 2 Orchestration Layer Complete

## Mission Summary
Completed RunCoordinator, agent selection, 4-phase implementation, and report synthesis.

## Deliverables
1. run_coordinator.ex - 487 LOC (production-ready)
2. agent_selector.ex - 234 LOC (AIAD integrated)
3. phases/*.ex - 4 modules (692 LOC total)
4. report_synthesizer.ex - 287 LOC (multi-format export)
5. 7 test files - 100% coverage

## Quality Metrics
- Compilation: 0 warnings (dev/test/prod)
- Tests: 124/124 passing
- Coverage: 100%
- Credo: 0 violations
- TODOs eliminated: 5

## Next Steps
1. Wave 3: Advanced features (branching, parallel execution)
2. Wave 4: Production hardening
3. Integration with existing Epistemic OSINT agents

## Handoff
- API contract documented in IRPvm moduledoc
- PubSub events documented in RunCoordinator moduledoc
- All sync points successful
```

**CHARLIE Squad**:
```markdown
File: .claude/session-context/2025-11-14-charlie-wave2-complete-session.md

# CHARLIE Squad - Wave 2 UI Layer Complete

## Mission Summary
Completed Cases tab, case form, detail page, progress monitoring, export endpoint, and navigation integration.

## Deliverables
1. cases_live.ex - 187 LOC (table + filters)
2. case_form_component.ex - 134 LOC (modal form)
3. case_detail_live.ex - 298 LOC (IR visualization)
4. run_live.ex - 176 LOC (real-time progress)
5. epistemic_export_controller.ex - 87 LOC (multi-format export)
6. navigation.ex - Updated (Epistemic menu added)
7. 6 test files - All interactions tested

## Quality Metrics
- Compilation: 0 warnings
- Tests: 87/87 passing
- Coverage: 100%
- Credo: 0 violations
- TODOs eliminated: 5
- Navigation: ALL dropdowns functional ✓

## UI/UX Notes
- Zero custom CSS (100% TailwindCSS + Flowbite)
- Responsive design (mobile/tablet/desktop tested)
- Real-time updates via PubSub (tested)
- Export works for all formats (JSON/Markdown/PDF stub)

## Next Steps
1. Wave 3: Advanced UI (Chart.js timeline, IR graph visualization)
2. Wave 4: Performance optimization (pagination, lazy loading)
3. Accessibility audit (WCAG 2.1 AA compliance)

## Handoff
- All UI components documented
- Flowbite components catalog updated
- Navigation tested and verified
- All sync points successful
```

---

### Handoff to Wave 3

**Wave 3 Prerequisites** (blocked until Wave 2 complete):
1. ✅ Wave 2 verification checklist 100% complete
2. ✅ Both squad contexts saved
3. ✅ Quality debt quota met (10 TODOs eliminated, 1 Credo fixed)
4. ✅ E2E workflow tested
5. ✅ Documentation updated

**Wave 3 Scope** (future work):
- Advanced IR features (branching, loops, error handling)
- Parallel execution optimization
- Advanced UI (graph visualization, Chart.js integration)
- Performance tuning (benchmarking, optimization)
- Production hardening (monitoring, alerting)

**Wave 3 Estimated Effort**: 180-220 min (3-3.5 hours)

---

## 11. Agent Command Invocations

### BRAVO Squad Execution Commands

```bash
# Initialize BRAVO context
/code --task "Wave 2 BRAVO: RunCoordinator Implementation" \
      --files "apps/prismatic_ir_pvm/lib/run_coordinator.ex" \
      --context ".claude/session-context/2025-11-14-bravo-wave2-session.md"

# B1: Complete RunCoordinator
/code --implement "agent_selection, phase_state_machine, context_preservation" \
      --test-coverage 100 \
      --verify "mix compile --warnings-as-errors && mix test"

# B2: Agent Selection + MCP
/code --create "apps/prismatic_ir_pvm/lib/agent_selector.ex" \
      --integrate-with "AIAD registry, MCP Blackboard" \
      --test "agent_selector_test.exs"

# B3: Phase Implementation
/code --create "apps/prismatic_ir_pvm/lib/phases/*.ex" \
      --phases "collecting, analyzing, synthesizing, completing" \
      --test-each-phase

# B4: Report Synthesis
/code --create "apps/prismatic_ir_pvm/lib/report_synthesizer.ex" \
      --export-formats "json, markdown, pdf" \
      --test "report_synthesizer_test.exs"

# Quality verification
/test --run-full-suite --coverage-threshold 100
/refactor --optimize "performance, readability"
/security-audit --focus "MCP integration, data handling"
```

---

### CHARLIE Squad Execution Commands

```bash
# Initialize CHARLIE context
/ui-enhance --task "Wave 2 CHARLIE: Epistemic OSINT UI" \
            --context ".claude/session-context/2025-11-14-charlie-wave2-session.md"

# C1: Cases Tab
/ui-enhance --create "apps/prismatic_web/lib/prismatic_web/live/epistemic_live/cases_live.ex" \
            --components "Flowbite table, pagination, search" \
            --test "cases_live_test.exs"

# C2: Case Form Modal
/code --create "case_form_component.ex" \
      --component-type "LiveComponent" \
      --modal-style "Flowbite modal" \
      --test "case_form_component_test.exs"

# C3: Case Detail Page
/ui-enhance --create "case_detail_live.ex" \
            --sections "header, ir_visualization, results, timeline" \
            --test "case_detail_live_test.exs"

# C4: Run Progress Page
/code --create "run_live.ex" \
      --real-time "PubSub subscription" \
      --components "progress_bar, phase_indicator, timeline" \
      --test "run_live_test.exs"

# C5: Export Endpoint
/code --create "epistemic_export_controller.ex" \
      --formats "json, markdown, pdf" \
      --route "/epistemic/reports/:id/export"

# C6: Navigation Update
/ui-enhance --update "navigation.ex" \
            --add "Epistemic OSINT dropdown" \
            --verify "all dropdowns functional"

# Quality verification
/test --run-full-suite --focus "LiveView interactions"
/ui-enhance --accessibility-audit
```

---

## 12. Appendix: Reference Documentation

### A. Key File Locations

**BRAVO Files**:
- `apps/prismatic_ir_pvm/lib/run_coordinator.ex` (exists, modify)
- `apps/prismatic_ir_pvm/lib/agent_selector.ex` (create)
- `apps/prismatic_ir_pvm/lib/phases/collecting.ex` (create)
- `apps/prismatic_ir_pvm/lib/phases/analyzing.ex` (create)
- `apps/prismatic_ir_pvm/lib/phases/synthesizing.ex` (create)
- `apps/prismatic_ir_pvm/lib/phases/completing.ex` (create)
- `apps/prismatic_ir_pvm/lib/report_synthesizer.ex` (create)

**CHARLIE Files**:
- `apps/prismatic_web/lib/prismatic_web/live/epistemic_live/cases_live.ex` (create)
- `apps/prismatic_web/lib/prismatic_web/live/epistemic_live/components/case_form_component.ex` (create)
- `apps/prismatic_web/lib/prismatic_web/live/epistemic_live/case_detail_live.ex` (create)
- `apps/prismatic_web/lib/prismatic_web/live/epistemic_live/run_live.ex` (create)
- `apps/prismatic_web/lib/prismatic_web/controllers/epistemic_export_controller.ex` (create)
- `apps/prismatic_web/lib/prismatic_web/components/navigation.ex` (modify)

---

### B. MCP Blackboard Frames

**Coordination Frames**:
- `bravo_status` - BRAVO squad progress tracking
- `charlie_status` - CHARLIE squad progress tracking
- `sync_point_1_status` - Sync point 1 coordination
- `sync_point_2_status` - Sync point 2 coordination
- `sync_point_3_status` - Sync point 3 coordination

**Execution Frames**:
- `osint_tasks` - OSINT collection tasks (written by RunCoordinator)
- `osint_results` - OSINT results (written by agents)
- `run_coordinator_state` - RunCoordinator state snapshots

**Usage**:
```elixir
# Write status
PrismaticMCP.Blackboard.create("bravo_status", %{task: "B1", status: "complete"})

# Read status
{:ok, status} = PrismaticMCP.Blackboard.read("charlie_status")
```

---

### C. Quality Gate Commands

**Full Quality Suite**:
```bash
#!/bin/bash
# save as: scripts/wave-2-quality-gates.sh

set -e  # Exit on first error

echo "Running Wave 2 Quality Gates..."

# 1. Clean build
echo "[1/8] Clean build..."
mix clean
mix deps.get

# 2. Compilation (all envs)
echo "[2/8] Compilation (dev)..."
mix compile --warnings-as-errors --force

echo "[3/8] Compilation (test)..."
MIX_ENV=test mix compile --warnings-as-errors

echo "[4/8] Compilation (prod)..."
MIX_ENV=prod mix compile --warnings-as-errors

# 3. Test suite
echo "[5/8] Test suite..."
mix test --cover

# 4. Coverage check
echo "[6/8] Coverage check..."
mix test.coverage.check --threshold 100

# 5. Credo
echo "[7/8] Credo strict..."
mix credo --strict

# 6. Quality gates
echo "[8/8] Quality gates..."
mix quality.gates

echo "✅ ALL QUALITY GATES PASSED"
```

---

### D. E2E Workflow Test

**Manual Test Script**:
```bash
#!/bin/bash
# save as: scripts/wave-2-e2e-test.sh

echo "Wave 2 E2E Workflow Test"

# 1. Start server
echo "[1/6] Starting server..."
mix phx.server &
SERVER_PID=$!
sleep 5

# 2. Navigate to cases
echo "[2/6] Testing cases page..."
curl -s http://localhost:4000/epistemic/cases | grep "Cases" || exit 1

# 3. Create case (via UI)
echo "[3/6] Create case (manual step)"
echo "  → Open browser: http://localhost:4000/epistemic/cases"
echo "  → Click 'New Case'"
echo "  → Select scenario: 'e2e_osint_investigation_v1'"
echo "  → Click 'Create'"
read -p "Press enter when case created..."

# 4. Start run (via UI)
echo "[4/6] Start run (manual step)"
echo "  → Click on created case"
echo "  → Click 'Start Run'"
read -p "Press enter when run started..."

# 5. View progress (via UI)
echo "[5/6] View progress (manual step)"
echo "  → Verify real-time updates"
echo "  → Wait for completion"
read -p "Press enter when run completed..."

# 6. Export report
echo "[6/6] Export report..."
REPORT_ID=$(mix run -e "IO.puts(IRPvm.list_reports() |> List.first() |> Map.get(:id))")
curl -s "http://localhost:4000/epistemic/reports/${REPORT_ID}/export?format=json" | jq . || exit 1

# Cleanup
kill $SERVER_PID

echo "✅ E2E WORKFLOW TEST PASSED"
```

---

### E. Time Tracking Template

**Track Actual vs Estimated Time**:
```markdown
File: .claude/wave-2-time-log.md

# Wave 2 Time Tracking

## BRAVO Squad

| Task  | Estimated | Actual | Delta | Notes |
|-------|-----------|--------|-------|-------|
| B1.1  | 5 min     | 7 min  | +2    | Skeleton more complex than expected |
| B1.2  | 10 min    | 9 min  | -1    | Agent selection straightforward |
| B1.3  | 10 min    | 12 min | +2    | Phase validation took longer |
| ...   | ...       | ...    | ...   | ... |

**Total BRAVO**: Estimated 150 min, Actual X min

## CHARLIE Squad

| Task  | Estimated | Actual | Delta | Notes |
|-------|-----------|--------|-------|-------|
| C1.1  | 15 min    | 14 min | -1    | Flowbite table easy to use |
| C1.2  | 5 min     | 6 min  | +1    | Pagination styling took extra time |
| ...   | ...       | ...    | ...   | ... |

**Total CHARLIE**: Estimated 140 min, Actual Y min

## Lessons Learned
- Underestimated: Phase validation, pagination styling
- Overestimated: Agent selection, Flowbite components
- Risks encountered: None
- Blockers: None
```

---

## 13. Final Authorization & Execution Readiness

### Execution Readiness Checklist

**Pre-Execution Verification**:
- ✅ Strategic analysis reviewed and approved
- ✅ Tactical plan documented (this document)
- ✅ Agent assignments confirmed
- ✅ Quality gates defined
- ✅ Risk mitigation strategies in place
- ✅ Success criteria measurable
- ✅ Parallel coordination protocol established
- ✅ Context preservation protocol enforced

**Authorization**:
- **Prepared by**: Strategic Command
- **Reviewed by**: ARCHER SUPREME
- **Approved for execution**: YES
- **Execution window**: November 14, 2025 (immediate)

**Final Directive**:

> **EXECUTE WAVE 2 PARALLEL OPERATIONS**
>
> BRAVO and CHARLIE squads are authorized to proceed with Wave 2 implementation per this tactical plan. All agents must adhere to quality gates, sync points, and context preservation protocols.
>
> Success probability: 95%+
> Timeline: 170 min (2.8 hours)
> Expected completion: November 14, 2025
>
> **ARCHER SUPREME STANDING ORDER**: Zero technical debt tolerance. All quality gates MUST pass. Context preservation MANDATORY.

---

**Document Status**: READY FOR EXECUTION
**Next Action**: Deploy BRAVO and CHARLIE squads simultaneously
**Report Status To**: `.claude/session-context/2025-11-14-wave2-execution-session.md`

---

**END OF TACTICAL EXECUTION PLAN**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
