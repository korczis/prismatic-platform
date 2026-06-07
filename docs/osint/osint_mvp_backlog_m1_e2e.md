# OSINT MVP Backlog: M1 E2E Implementation Tasks

**Datum**: 2025-11-17
**Verze**: 1.0 (Run #3 Output)
**Typ**: Implementation Backlog (READY FOR EXECUTION)
**Source**: Run #2 E2E Flow Analysis
**Target**: Email/URL OSINT MVP (< 5s response)

---

## 🎯 Executive Summary

**Total Implementation Gap**: ~1,050 LOC across 11 tasks
**Estimated Time**: 9.5-13.5 hours (per Wave 2-4 plan)
**Priority Distribution**: 6 P1 tasks (Wave 2), 3 P2 tasks (Wave 3), 2 P3 tasks (Wave 4)

**Critical Path**:
```
RunCoordinator → MCP Integration → 4 LiveView Pages → E2E Test → Detection Integration
```

---

## 📋 Backlog Structure

**Task Naming Convention**: `M1.OSINT.E2E.StepX.TaskY`
- **M1**: Milestone 1 (Email/URL OSINT MVP)
- **OSINT**: Domain identifier
- **E2E**: End-to-end flow category
- **StepX**: Maps to E2E flow step (0-7)
- **TaskY**: Sequential task number

**Priority Levels**:
- **P1 (CRITICAL)**: Wave 2 blockers, must complete for MVP
- **P2 (HIGH)**: Wave 3 quality improvements
- **P3 (POLISH)**: Wave 4 enhancements

**Task Size Constraint**: Each task ≤ 200-300 LOC (per CLAUDE.md mandate)

---

## 🔥 WAVE 2: Critical Path (P1 - MUST COMPLETE)

### M1.OSINT.E2E.Step2.Task1: Create RunCoordinator Module

**Priority**: P1 - CRITICAL
**Wave**: Wave 2 (BRAVO Squad - 90 minutes)
**Estimated LOC**: ~200 lines
**Depends On**: None (can start immediately)

**File to Create**: `apps/prismatic/lib/prismatic/run_coordinator.ex`

**Purpose**: Wire Modern Epistemic system to MCP Blackboard for real-time multi-instance coordination

**Implementation Requirements**:

```elixir
defmodule Prismatic.RunCoordinator do
  @moduledoc """
  Coordinates epistemic investigation runs with MCP Blackboard integration.

  Bridges the gap between:
  - Database-backed EpistemicRun records
  - Legacy InvestigationOrchestrator (GenServer)
  - MCP Blackboard (real-time coordination)
  - Phoenix.PubSub (LiveView updates)
  """

  alias Prismatic.Investigations
  alias Prismatic.OSINT.InvestigationOrchestrator
  alias PrismaticBlackboard

  # Public API (4-5 functions, ~50 LOC)
  def start_run(case_id, run_id, opts \\ [])
  def handle_progress(run_id, progress_data)
  def complete_run(run_id, results)
  def cancel_run(run_id)

  # Private helpers (~150 LOC)
  defp post_to_blackboard(frame)
  defp update_database(run_id, updates)
  defp broadcast_event(topic, event)
  defp build_orchestrator_params(run)
end
```

**Key Functions**:

1. **`start_run/3`** (~40 LOC):
   ```elixir
   - Update EpistemicRun status to :initializing
   - Create MCP Blackboard frame
   - Trigger InvestigationOrchestrator
   - Subscribe to PubSub progress events
   - Return {:ok, run_id}
   ```

2. **`handle_progress/2`** (~30 LOC):
   ```elixir
   - Update EpistemicRun.progress (JSONB)
   - Update MCP Blackboard frame
   - Broadcast to PubSub topic
   - Log progress via telemetry
   ```

3. **`complete_run/2`** (~40 LOC):
   ```elixir
   - Store final results to ir_results table
   - Update EpistemicRun status to :completed
   - Update MCP Blackboard (final state)
   - Broadcast completion event
   - Trigger report generation
   ```

4. **`cancel_run/1`** (~20 LOC):
   ```elixir
   - Stop InvestigationOrchestrator
   - Update status to :cancelled
   - Clean up blackboard frames
   ```

**Integration Points**:
- `Prismatic.Investigations` context (database operations)
- `Prismatic.OSINT.InvestigationOrchestrator` (legacy orchestrator)
- `PrismaticBlackboard` (MCP coordination)
- `Phoenix.PubSub` (real-time broadcasting)

**Definition of Done**:
- ✅ Module compiles with zero warnings
- ✅ All 4 public functions implemented
- ✅ Unit tests for each function (4 tests minimum)
- ✅ Integration test: start_run → progress → complete
- ✅ MCP Blackboard frames verified
- ✅ PubSub events broadcasted correctly
- ✅ Documentation complete (@moduledoc, @doc)

**Test File**: `apps/prismatic/test/prismatic/run_coordinator_test.exs` (~100 LOC)

**Success Criteria**:
```elixir
# Can start a run and verify MCP coordination
{:ok, run_id} = RunCoordinator.start_run(case_id, run_id)
{:ok, frame} = PrismaticBlackboard.get(blackboard_pid, "run-#{run_id}")
assert frame.content.status == "initializing"
```

---

### M1.OSINT.E2E.Step0.Task1: Create Investigation Form Component

**Priority**: P1 - CRITICAL
**Wave**: Wave 2 (CHARLIE Squad - 15 minutes)
**Estimated LOC**: ~100 lines
**Depends On**: None

**File to Create**: `apps/prismatic_web/lib/prismatic_web/components/osint_investigation_form.ex`

**Purpose**: Reusable form component for creating OSINT investigations

**Implementation Requirements**:

```elixir
defmodule PrismaticWeb.Components.OsintInvestigationForm do
  use PrismaticWeb, :live_component

  # Form fields
  attr :identifier, :string, required: true
  attr :identifier_type, :atom, required: true
  attr :title, :string
  attr :priority, :atom, default: :normal
  attr :on_submit, :any, required: true

  def render(assigns)
  def handle_event("validate", params, socket)
  def handle_event("submit", params, socket)
end
```

**Form Fields**:
- Identifier (text input) - email, URL, IČO, etc.
- Identifier Type (select) - :email, :url, :ico, :person, :organization
- Title (optional text input)
- Priority (select) - :low, :normal, :high, :critical
- Operation Profile (select) - :stealth, :balanced, :comprehensive, :aggressive

**Definition of Done**:
- ✅ Form renders with TailwindCSS + Flowbite styling
- ✅ Client-side validation (email format, required fields)
- ✅ Server-side validation via changeset
- ✅ Submit triggers parent LiveView callback
- ✅ Accessible (ARIA labels, keyboard navigation)
- ✅ Component test covering render + submit

**Test File**: `apps/prismatic_web/test/prismatic_web/components/osint_investigation_form_test.exs`

---

### M1.OSINT.E2E.Step7.Task1: Create Cases List LiveView

**Priority**: P1 - CRITICAL
**Wave**: Wave 2 (CHARLIE Squad - 25 minutes)
**Estimated LOC**: ~150 lines
**Depends On**: M1.OSINT.E2E.Step0.Task1 (form component)

**File to Create**: `apps/prismatic_web/lib/prismatic_web/live/osint_cases_live.ex`

**Purpose**: Main dashboard listing all investigation cases with filters

**Implementation Requirements**:

```elixir
defmodule PrismaticWeb.OsintCasesLive do
  use PrismaticWeb, :live_view

  alias Prismatic.Investigations
  alias PrismaticWeb.Components.OsintInvestigationForm

  @impl true
  def mount(_params, _session, socket)

  @impl true
  def handle_params(params, _url, socket)

  @impl true
  def handle_event("filter", %{"filter" => filter}, socket)
  def handle_event("create_case", params, socket)
  def handle_event("delete_case", %{"id" => id}, socket)

  @impl true
  def handle_info({:case_created, case}, socket)
  def handle_info({:case_updated, case}, socket)
end
```

**UI Components**:
- Header with "New Investigation" button
- Filter bar (status, priority, identifier type)
- Table with columns:
  - Identifier
  - Type
  - Status (badge with color)
  - Priority (badge)
  - Created At
  - Actions (View, Delete)
- Pagination (25 per page)
- Modal for creating new case (uses form component)

**Real-Time Features**:
- Subscribe to `Phoenix.PubSub` topic: "investigations:cases"
- Auto-update when cases created/updated
- Flash messages for user actions

**Definition of Done**:
- ✅ Page renders with Flowbite components
- ✅ Filter functionality works
- ✅ Create case modal opens/closes
- ✅ Delete case with confirmation
- ✅ Real-time updates via PubSub
- ✅ Pagination works
- ✅ LiveView test covering all events
- ✅ Route configured in router.ex

**Route**: `/osint/cases`

**Test File**: `apps/prismatic_web/test/prismatic_web/live/osint_cases_live_test.exs`

---

### M1.OSINT.E2E.Step7.Task2: Create Case Detail LiveView

**Priority**: P1 - CRITICAL
**Wave**: Wave 2 (CHARLIE Squad - 30 minutes)
**Estimated LOC**: ~180 lines
**Depends On**: M1.OSINT.E2E.Step7.Task1

**File to Create**: `apps/prismatic_web/lib/prismatic_web/live/osint_case_detail_live.ex`

**Purpose**: Display case details and all associated runs

**Implementation Requirements**:

```elixir
defmodule PrismaticWeb.OsintCaseDetailLive do
  use PrismaticWeb, :live_view

  alias Prismatic.Investigations

  @impl true
  def mount(%{"id" => case_id}, _session, socket)

  @impl true
  def handle_event("start_run", _params, socket)
  def handle_event("cancel_run", %{"id" => run_id}, socket)
  def handle_event("view_results", %{"id" => run_id}, socket)

  @impl true
  def handle_info({:run_progress, run_id, progress}, socket)
  def handle_info({:run_completed, run_id}, socket)
end
```

**UI Sections**:

1. **Case Header** (~30 LOC):
   - Identifier (large text)
   - Type badge
   - Status badge
   - Priority badge
   - Created/Updated timestamps
   - "Start New Run" button

2. **Runs Table** (~80 LOC):
   - Columns: Run ID, Status, Progress %, Started At, Duration, Actions
   - Status badges with colors
   - Progress bar (real-time updates)
   - Actions: View Results, Cancel (if running)
   - Sort by: started_at (desc)

3. **Real-Time Progress** (~40 LOC):
   - WebSocket subscription to run progress
   - Auto-update progress bars
   - Flash notifications on completion

4. **Results Preview** (~30 LOC):
   - Click "View Results" → navigate to results page
   - Or inline preview (collapsible section)

**Definition of Done**:
- ✅ Case details display correctly
- ✅ Runs table shows all runs for case
- ✅ Start run creates new EpistemicRun
- ✅ Real-time progress updates via PubSub
- ✅ Cancel run functionality works
- ✅ Navigate to results page
- ✅ LiveView test covering all scenarios
- ✅ Route configured

**Route**: `/osint/cases/:id`

**Test File**: `apps/prismatic_web/test/prismatic_web/live/osint_case_detail_live_test.exs`

---

### M1.OSINT.E2E.Step7.Task3: Create Run Progress LiveView

**Priority**: P1 - CRITICAL
**Wave**: Wave 2 (CHARLIE Squad - 30-60 minutes)
**Estimated LOC**: ~220 lines
**Depends On**: M1.OSINT.E2E.Step2.Task1 (RunCoordinator)

**File to Create**: `apps/prismatic_web/lib/prismatic_web/live/osint_run_progress_live.ex`

**Purpose**: Real-time investigation run monitoring dashboard

**Implementation Requirements**:

```elixir
defmodule PrismaticWeb.OsintRunProgressLive do
  use PrismaticWeb, :live_view

  alias Prismatic.Investigations
  alias Prismatic.RunCoordinator

  @impl true
  def mount(%{"id" => run_id}, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation:#{run_id}")
    end
    # Load run details
  end

  @impl true
  def handle_event("cancel_run", _params, socket)

  @impl true
  def handle_info({:progress, progress_data}, socket)
  def handle_info({:investigation_completed, run_id}, socket)
  def handle_info({:source_result, source, result}, socket)
end
```

**UI Components** (~220 LOC total):

1. **Header Section** (~30 LOC):
   - Run ID
   - Case identifier (link back to case)
   - Status badge (live updating)
   - Cancel button (if running)

2. **Overall Progress** (~40 LOC):
   - Large progress bar (0-100%)
   - Current phase indicator
   - Time elapsed / estimated remaining
   - Completion percentage

3. **Phase Timeline** (~50 LOC):
   - Visual timeline of investigation phases:
     - :pending → :initializing → :collecting → :analyzing → :validating → :synthesizing → :completed
   - Highlight current phase
   - Show timestamps for completed phases

4. **Active Sources Panel** (~60 LOC):
   - Grid of source cards
   - Each card shows:
     - Source name
     - Status (pending/active/completed/failed)
     - Progress indicator
     - Findings count (if completed)
   - Auto-update as sources complete

5. **Findings Stream** (~40 LOC):
   - Real-time stream of findings as they arrive
   - Each finding: Source, Confidence, Preview
   - Auto-scroll to latest
   - Color-coded by confidence level

**Real-Time Features**:
- Subscribe to investigation-specific PubSub topic
- Update progress bar every second
- Stream findings as they arrive
- Show phase transitions
- Flash notification on completion

**Definition of Done**:
- ✅ Real-time progress updates (< 100ms latency)
- ✅ All phases displayed correctly
- ✅ Sources grid updates live
- ✅ Findings stream works
- ✅ Cancel run functionality
- ✅ Redirect to results on completion
- ✅ LiveView test with PubSub mocks
- ✅ Route configured

**Route**: `/osint/runs/:id/progress`

**Test File**: `apps/prismatic_web/test/prismatic_web/live/osint_run_progress_live_test.exs`

**Technical Note**: This is the most complex UI component due to real-time requirements. Consider using `Phoenix.LiveView.stream/3` for efficient findings rendering.

---

### M1.OSINT.E2E.Step7.Task4: Create Results Display LiveView

**Priority**: P1 - CRITICAL
**Wave**: Wave 2 (CHARLIE Squad - 30 minutes)
**Estimated LOC**: ~180 lines
**Depends On**: M1.OSINT.E2E.Step7.Task3

**File to Create**: `apps/prismatic_web/lib/prismatic_web/live/osint_run_results_live.ex`

**Purpose**: Display completed investigation results with export options

**Implementation Requirements**:

```elixir
defmodule PrismaticWeb.OsintRunResultsLive do
  use PrismaticWeb, :live_view

  alias Prismatic.Investigations

  @impl true
  def mount(%{"id" => run_id}, _session, socket)

  @impl true
  def handle_event("export_markdown", _params, socket)
  def handle_event("export_json", _params, socket)
  def handle_event("filter_findings", %{"filter" => filter}, socket)
end
```

**UI Sections**:

1. **Results Header** (~30 LOC):
   - Run summary (case, duration, status)
   - Export buttons (Markdown, JSON, PDF)
   - Back to case link

2. **Statistics Panel** (~40 LOC):
   - Total findings count
   - Sources queried
   - Success rate
   - Average confidence score
   - Threat level (if applicable)

3. **Findings Table** (~80 LOC):
   - Columns: Source, Type, Confidence, Timestamp, Details
   - Filter by: source, confidence level, type
   - Sort by: confidence, timestamp
   - Pagination (50 per page)
   - Expandable rows for full details

4. **Actions** (~30 LOC):
   - Export to Markdown (download)
   - Export to JSON (download)
   - Generate PDF report (future)

**Definition of Done**:
- ✅ Results display correctly
- ✅ Findings table filterable/sortable
- ✅ Markdown export works
- ✅ JSON export works
- ✅ Statistics accurate
- ✅ LiveView test
- ✅ Route configured

**Route**: `/osint/runs/:id/results`

**Test File**: `apps/prismatic_web/test/prismatic_web/live/osint_run_results_live_test.exs`

---

### M1.OSINT.E2E.Test.Task1: Create E2E Integration Test

**Priority**: P1 - CRITICAL
**Wave**: Wave 2 (DELTA Squad - 30 minutes)
**Estimated LOC**: ~150 lines
**Depends On**: All Wave 2 tasks above

**File to Create**: `apps/prismatic_web/test/integration/osint_e2e_test.exs`

**Purpose**: Verify complete E2E flow from UI to report

**Test Scenarios**:

```elixir
defmodule PrismaticWeb.Integration.OsintE2ETest do
  use PrismaticWeb.ConnCase, async: false

  alias Prismatic.Investigations
  alias Prismatic.RunCoordinator

  describe "Complete OSINT E2E Flow" do
    test "email investigation from creation to results", %{conn: conn} do
      # 1. Navigate to cases list
      {:ok, view, html} = live(conn, "/osint/cases")
      assert html =~ "Investigation Cases"

      # 2. Click "New Investigation" button
      view |> element("button", "New Investigation") |> render_click()

      # 3. Fill form and submit
      view
      |> form("#investigation-form", %{
        identifier: "test@example.com",
        identifier_type: "email",
        title: "E2E Test Investigation",
        priority: "high"
      })
      |> render_submit()

      # 4. Verify case created in database
      assert {:ok, [case | _]} = Investigations.list_cases()
      assert case.identifier == "test@example.com"

      # 5. Navigate to case detail
      {:ok, view, html} = live(conn, "/osint/cases/#{case.id}")
      assert html =~ "test@example.com"

      # 6. Start investigation run
      view |> element("button", "Start Run") |> render_click()

      # 7. Verify run created
      assert {:ok, [run | _]} = Investigations.list_runs_for_case(case.id)
      assert run.status == :pending

      # 8. Navigate to progress page
      {:ok, view, html} = live(conn, "/osint/runs/#{run.id}/progress")
      assert html =~ "Progress"

      # 9. Wait for completion (with mocks)
      :timer.sleep(2000)  # Mock investigation takes ~2s

      # 10. Verify run completed
      {:ok, updated_run} = Investigations.get_run(run.id)
      assert updated_run.status == :completed

      # 11. Navigate to results
      {:ok, view, html} = live(conn, "/osint/runs/#{run.id}/results")
      assert html =~ "Results"
      assert html =~ "Findings:"

      # 12. Verify MCP Blackboard coordination
      {:ok, frame} = PrismaticBlackboard.get(blackboard_pid, "run-#{run.id}")
      assert frame.content.status == "completed"

      # 13. Test export functionality
      view |> element("button", "Export Markdown") |> render_click()
      # Verify download triggered
    end

    test "real-time progress updates via PubSub", %{conn: conn} do
      # Test that progress updates appear in LiveView without refresh
    end

    test "cancel running investigation", %{conn: conn} do
      # Test cancel functionality
    end
  end
end
```

**Mock Setup**:
- Mock OSINT sources (return canned data)
- Mock MCP Blackboard (in-memory)
- Mock detection engine (fast analysis)

**Definition of Done**:
- ✅ E2E test passes (create → run → results)
- ✅ Real-time updates tested
- ✅ Cancel functionality tested
- ✅ MCP coordination verified
- ✅ Test runs in < 5 seconds (with mocks)
- ✅ All quality gates pass

**Success Criteria**: Test demonstrates complete user journey without manual intervention.

---

## 🔧 WAVE 3: Quality & Integration (P2 - HIGH)

### M1.OSINT.E2E.Step4.Task1: Integrate Detection Engine

**Priority**: P2 - HIGH
**Wave**: Wave 3 (2-3 hours)
**Estimated LOC**: ~50 lines (integration glue)
**Depends On**: M1.OSINT.E2E.Step2.Task1 (RunCoordinator)

**File to Modify**: `apps/prismatic/lib/prismatic/osint/investigation_orchestrator.ex`

**Purpose**: Wire DetectionEngine into orchestration workflow for analysis & scoring

**Implementation Requirements**:

Modify `handle_info({:execute_investigation, id}, state)` to call DetectionEngine after source collection:

```elixir
# Current flow (simplified):
def handle_info({:execute_investigation, id}, state) do
  # 1. Select sources
  # 2. Query sources in parallel
  # 3. Collect raw findings
  # 4. Aggregate results
  # 5. Broadcast completion
end

# New flow with Detection Engine:
def handle_info({:execute_investigation, id}, state) do
  # 1. Select sources
  # 2. Query sources in parallel
  # 3. Collect raw findings

  # NEW: 4. Analyze with Detection Engine
  analyzed_findings = DetectionEngine.analyze_findings(%{
    investigation_id: id,
    findings: raw_findings,
    target: investigation.target,
    type: investigation.type
  })
  # => %{
  #   findings: enhanced_findings,
  #   threats: threat_scores,
  #   correlations: entity_links,
  #   confidence: confidence_scores
  # }

  # 5. Aggregate analyzed results
  # 6. Broadcast completion with enhanced data
end
```

**DetectionEngine API to Implement**:

```elixir
defmodule PrismaticDetectionEngine do
  def analyze_findings(input) do
    findings = input.findings

    # 1. Universal pattern detection
    patterns = UniversalDetector.detect_patterns(findings)

    # 2. Threat analysis
    threats = ThreatAnalyzer.analyze_threats(findings, patterns)

    # 3. Entity correlation
    correlations = EntityCorrelator.correlate(findings)

    # 4. Quality validation
    validated = QualityValidator.validate(findings)

    # 5. Confidence scoring
    scored = assign_confidence_scores(validated, patterns, threats)

    {:ok, %{
      findings: scored,
      threats: threats,
      correlations: correlations,
      confidence: calculate_overall_confidence(scored)
    }}
  end
end
```

**Definition of Done**:
- ✅ DetectionEngine.analyze_findings/1 implemented
- ✅ Integration in InvestigationOrchestrator works
- ✅ Enhanced findings stored with scores
- ✅ Threat analysis appears in results
- ✅ Unit tests for DetectionEngine functions
- ✅ Integration test: orchestration → detection → storage
- ✅ No performance regression (< 10% overhead)

**Test Files**:
- `apps/prismatic_detection_engine/test/prismatic_detection_engine_test.exs`
- `apps/prismatic/test/prismatic/osint/investigation_orchestrator_detection_test.exs`

---

### M1.OSINT.E2E.Test.Task2: Expand Test Coverage

**Priority**: P2 - HIGH
**Wave**: Wave 3 (2-3 hours)
**Estimated LOC**: ~300 lines (tests)
**Depends On**: All Wave 2 tasks

**Purpose**: Achieve >90% test coverage on critical paths

**Test Files to Create/Expand**:

1. **RunCoordinator Unit Tests** (~100 LOC):
   - File: `apps/prismatic/test/prismatic/run_coordinator_test.exs`
   - Coverage:
     - start_run/3 with all parameter combinations
     - handle_progress/2 with various progress states
     - complete_run/2 with different result types
     - cancel_run/1 with edge cases
     - MCP integration (mocked blackboard)
     - PubSub broadcasting (verify events)

2. **LiveView Integration Tests** (~120 LOC):
   - Files: Expand existing LiveView test files
   - Coverage:
     - Form validation (client + server)
     - Filter/sort functionality
     - Real-time updates (PubSub)
     - Navigation between pages
     - Error handling (404, server errors)
     - Accessibility (keyboard navigation, ARIA)

3. **Property-Based Tests** (~80 LOC):
   - File: `apps/prismatic/test/property/osint_properties_test.exs`
   - Use PropCheck/StreamData
   - Properties:
     - Any valid identifier → valid case creation
     - Any run → eventually reaches terminal state
     - Progress always monotonically increases
     - Confidence scores always 0.0-1.0

**Definition of Done**:
- ✅ Overall test coverage >90% for new code
- ✅ All LiveView events covered
- ✅ Property tests pass with 100 examples
- ✅ CI pipeline green
- ✅ No flaky tests

---

### M1.OSINT.E2E.Quality.Task1: Fix Quality Debt

**Priority**: P2 - HIGH
**Wave**: Wave 3 (2-3 hours)
**Estimated LOC**: ~200 lines (fixes)
**Depends On**: None (can run in parallel)

**Purpose**: Address quality violations in OSINT modules

**Target Violations** (from Run #1):

1. **Process.sleep violations** (~25 in OSINT modules):
   - Replace with exponential backoff
   - Use `Process.send_after/3` for retries
   - Example fix:
     ```elixir
     # BAD
     Process.sleep(1000)
     retry_request()

     # GOOD
     schedule_retry(attempt) do
       backoff = :math.pow(2, attempt) * 1000
       Process.send_after(self(), :retry, backoff)
     end
     ```

2. **String.to_atom violations** (~15 in OSINT modules):
   - Use `String.to_existing_atom/1` with whitelist
   - Example fix:
     ```elixir
     # BAD
     type = String.to_atom(user_input)

     # GOOD
     @valid_types [:email, :url, :ico, :person, :organization]
     type = String.to_existing_atom(user_input)
     unless type in @valid_types, do: raise ArgumentError
     ```

3. **TODO comments** (~15 TODOs):
   - Convert to JIRA tickets or implement
   - Remove stale TODOs
   - Format remaining: `# TODO(TICKET-123): Description`

**Definition of Done**:
- ✅ Zero `Process.sleep` in `lib/` directories
- ✅ Zero unsafe `String.to_atom` calls
- ✅ All TODOs have tickets or removed
- ✅ `mix credo --strict` passes
- ✅ `mix quality.gates` passes

---

## 🎨 WAVE 4: Polish & Enhancement (P3 - OPTIONAL)

### M1.OSINT.E2E.Mock.Task1: Create Mock OSINT Agents

**Priority**: P3 - POLISH
**Wave**: Wave 4 (45 minutes)
**Estimated LOC**: ~150 lines
**Depends On**: None

**Files to Create**:
- `apps/prismatic/lib/prismatic/osint/mock_agents/email_agent.ex`
- `apps/prismatic/lib/prismatic/osint/mock_agents/social_agent.ex`
- `apps/prismatic/lib/prismatic/osint/mock_agents/business_agent.ex`

**Purpose**: Fast testing without external API calls

**Implementation**:

```elixir
defmodule Prismatic.OSINT.MockAgents.EmailAgent do
  @behaviour Prismatic.OSINT.Sources.SourceBehaviour

  @canned_response %{
    email: "test@example.com",
    valid: true,
    disposable: false,
    mx_records: ["mail.example.com"],
    smtp_valid: true,
    breaches: [
      %{source: "LinkedIn 2021", date: "2021-06-01"},
      %{source: "Adobe 2013", date: "2013-10-03"}
    ],
    social_profiles: [
      %{platform: "LinkedIn", url: "https://linkedin.com/in/test", confidence: 0.85}
    ]
  }

  @impl true
  def search(query, _opts) do
    # Return canned response after short delay
    Process.sleep(100)  # Simulate API latency
    {:ok, [@canned_response]}
  end

  @impl true
  def health_check, do: :ok

  @impl true
  def rate_limit_info, do: %{remaining: 1000, limit: 1000}
end
```

**Definition of Done**:
- ✅ 3 mock agents implemented
- ✅ Canned responses realistic
- ✅ Configurable via env var (USE_MOCK_AGENTS=true)
- ✅ Tests run in < 2 seconds with mocks

---

### M1.OSINT.E2E.UI.Task1: UI Polish & Responsiveness

**Priority**: P3 - POLISH
**Wave**: Wave 4 (30 minutes)
**Estimated LOC**: ~100 lines (CSS + templates)
**Depends On**: All Wave 2 UI tasks

**Purpose**: Improve UX, mobile responsiveness, accessibility

**Improvements**:

1. **Mobile Responsiveness** (~40 LOC):
   - Responsive tables (stack on mobile)
   - Hamburger menu for filters
   - Touch-friendly buttons (larger tap targets)
   - Test on viewport widths: 320px, 768px, 1024px

2. **Loading States** (~30 LOC):
   - Skeleton screens while loading
   - Spinner for async operations
   - Disabled buttons during submission

3. **Accessibility** (~30 LOC):
   - ARIA labels for all interactive elements
   - Keyboard navigation (Tab, Enter, Esc)
   - Focus indicators
   - Screen reader announcements for live updates

**Definition of Done**:
- ✅ Mobile-friendly (tested on 3 viewport sizes)
- ✅ Loading states for all async ops
- ✅ WCAG 2.1 Level AA compliance
- ✅ Lighthouse accessibility score >90

---

## 📊 Dependency Matrix

```
┌─────────────────────────────────────────────────────────────────┐
│                    Task Dependency Graph                        │
└─────────────────────────────────────────────────────────────────┘

                    START
                      │
        ┌─────────────┼─────────────┐
        │             │             │
        ▼             ▼             ▼
   Task: Form    Task: Run    Task: Cases
   Component    Coordinator    List
   (Step0.1)     (Step2.1)    (Step7.1)
        │             │             │
        └─────────────┼─────────────┘
                      │
                      ▼
                Task: Case Detail
                   (Step7.2)
                      │
                      ▼
                Task: Run Progress
                   (Step7.3)
                      │
                      ▼
                Task: Results View
                   (Step7.4)
                      │
                      ▼
                Task: E2E Test
                  (Test.1)
                      │
        ┌─────────────┼─────────────┐
        │             │             │
        ▼             ▼             ▼
   Detection     Test Coverage  Quality Fixes
   Integration    Expansion      (Step4.1)
   (Step4.1)     (Test.2)       (Quality.1)
        │             │             │
        └─────────────┼─────────────┘
                      │
                      ▼
                   WAVE 3
                  COMPLETE
                      │
        ┌─────────────┼─────────────┐
        │             │             │
        ▼             ▼
   Mock Agents    UI Polish
   (Mock.1)       (UI.1)
        │             │
        └─────────────┘
                │
                ▼
            WAVE 4
           COMPLETE
                │
                ▼
           MVP READY
```

**Critical Path** (longest dependency chain):
```
RunCoordinator (90m)
  → Case Detail (30m)
    → Run Progress (60m)
      → Results View (30m)
        → E2E Test (30m)
          → Detection Integration (2-3h)

Total Critical Path: 5-6 hours
```

**Parallelizable Tasks**:
- Form Component + Cases List (can run in parallel)
- Mock Agents + UI Polish (Wave 4 parallel)
- Test Coverage + Quality Fixes (Wave 3 parallel)

---

## ⏱️ Implementation Timeline

### Wave 2: Critical Path (3-3.5 hours)

**BRAVO Squad** (90 minutes):
- M1.OSINT.E2E.Step2.Task1: RunCoordinator (90 min)

**CHARLIE Squad** (85-115 minutes):
- M1.OSINT.E2E.Step0.Task1: Form Component (15 min)
- M1.OSINT.E2E.Step7.Task1: Cases List (25 min)
- M1.OSINT.E2E.Step7.Task2: Case Detail (30 min)
- M1.OSINT.E2E.Step7.Task3: Run Progress (30-60 min)
- M1.OSINT.E2E.Step7.Task4: Results View (30 min)

**DELTA Squad** (30 minutes):
- M1.OSINT.E2E.Test.Task1: E2E Test (30 min)

**Total Wave 2**: 3-3.5 hours (parallelizable)

### Wave 3: Quality & Integration (5-8 hours)

**Parallel Track A** (2-3 hours):
- M1.OSINT.E2E.Step4.Task1: Detection Integration

**Parallel Track B** (2-3 hours):
- M1.OSINT.E2E.Test.Task2: Test Coverage Expansion

**Parallel Track C** (2-3 hours):
- M1.OSINT.E2E.Quality.Task1: Quality Fixes

**Total Wave 3**: 5-8 hours (parallelizable)

### Wave 4: Polish (1.5-2 hours)

**Parallel Track A** (45 minutes):
- M1.OSINT.E2E.Mock.Task1: Mock Agents

**Parallel Track B** (30 minutes):
- M1.OSINT.E2E.UI.Task1: UI Polish

**Sequential** (15-45 minutes):
- Documentation updates
- Final QA review

**Total Wave 4**: 1.5-2 hours

### Grand Total: 9.5-13.5 hours

---

## 🎯 Success Metrics

### Completion Criteria

**MVP Ready** when ALL of the following are true:

✅ **Wave 2 Complete** (3-3.5 hours):
- [ ] RunCoordinator implemented and tested
- [ ] 4 LiveView pages functional
- [ ] E2E test passing
- [ ] Routes configured
- [ ] Zero compilation warnings

✅ **Wave 3 Complete** (5-8 hours):
- [ ] Detection Engine integrated
- [ ] Test coverage >90%
- [ ] All quality gates pass
- [ ] Zero Credo violations
- [ ] CI pipeline green

✅ **Wave 4 Complete** (1.5-2 hours):
- [ ] Mock agents available
- [ ] UI polished and responsive
- [ ] Documentation updated
- [ ] QA sign-off received

### Quality Gates

**Gate 1** (After Wave 2):
```bash
mix compile --warnings-as-errors --force  # Must pass
mix test                                  # All new tests pass
mix credo --strict                        # Zero violations
```

**Gate 2** (After Wave 3):
```bash
mix test --cover                          # >90% coverage
mix quality.gates                         # All gates pass
mix benchmark.compare baseline            # No >10% regression
```

**Gate 3** (Final):
```bash
mix test.integration                      # E2E tests pass
mix security.audit                        # No critical issues
mix deploy.staging                        # Staging deployment succeeds
```

---

## 📝 Implementation Notes

### Code Style Guidelines

**Follow CLAUDE.md mandates**:
- ✅ TailwindCSS + Flowbite only (NO custom CSS, NO inline styles)
- ✅ Zero warnings in all environments (dev/test/prod)
- ✅ Test-first approach (write tests before implementation)
- ✅ Each task ≤ 200-300 LOC
- ✅ TODO format: `# TODO(TICKET-123): Description [priority:high]`

### Testing Strategy

**Per Task**:
1. Write unit tests first (TDD)
2. Implement functionality
3. Write integration tests
4. Verify quality gates
5. Mark task complete

**Before Marking Complete**:
- Run full test suite
- Check compilation (all envs)
- Run Credo strict
- Verify no regressions

### Git Workflow

**Branch Naming**: `claude/osint-mvp-wave-X-taskY`

**Commit Format**:
```
feat(osint): M1.OSINT.E2E.StepX.TaskY - Brief description

Detailed description of changes.

Closes: M1.OSINT.E2E.StepX.TaskY
Wave: Wave 2
LOC: ~200
```

**Pull Request**:
- Create PR after each Wave completion
- Link to backlog task
- Include test coverage report
- QA review required

---

## 🚀 Quick Start Guide

### For Developers Starting Implementation

1. **Read Context**:
   ```bash
   cat docs/osint/osint_mvp_high_level_map.md
   cat docs/osint/osint_mvp_e2e_flow.md
   cat docs/osint/osint_mvp_backlog_m1_e2e.md  # This file
   ```

2. **Pick a Task**:
   - Start with Wave 2 P1 tasks
   - Follow dependency order
   - Coordinate with team on parallel tasks

3. **Create Branch**:
   ```bash
   git checkout -b claude/osint-mvp-wave-2-step2-task1
   ```

4. **Implement (TDD)**:
   ```bash
   # 1. Write test first
   vim apps/prismatic/test/prismatic/run_coordinator_test.exs

   # 2. Run test (should fail)
   mix test apps/prismatic/test/prismatic/run_coordinator_test.exs

   # 3. Implement
   vim apps/prismatic/lib/prismatic/run_coordinator.ex

   # 4. Run test (should pass)
   mix test apps/prismatic/test/prismatic/run_coordinator_test.exs

   # 5. Verify quality gates
   mix compile --warnings-as-errors --force
   mix credo --strict
   mix quality.gates
   ```

5. **Commit & Push**:
   ```bash
   git add .
   git commit -m "feat(osint): M1.OSINT.E2E.Step2.Task1 - Create RunCoordinator"
   git push origin claude/osint-mvp-wave-2-step2-task1
   ```

6. **Create PR**:
   - Link to backlog task
   - Request QA review
   - Merge after approval

---

## 📚 References

**Related Documents**:
- [Run #1: Architecture Map](./osint_mvp_high_level_map.md)
- [Run #2: E2E Flow](./osint_mvp_e2e_flow.md)
- [CLAUDE.md](../../CLAUDE.md) - Platform mandates
- [Quality Gates](../../.claude/docs/QUALITY_GATES.md)
- [Testing Guide](../../apps/prismatic_ir_pvm/docs/TESTING.md)

**API Documentation**:
- `Prismatic.Investigations` context
- `Prismatic.OSINT.InvestigationOrchestrator`
- `PrismaticBlackboard` API
- `Phoenix.LiveView` guides

---

## ✅ Backlog Status

**Generated**: 2025-11-17 (Run #3)
**Status**: READY FOR IMPLEMENTATION
**Total Tasks**: 11 tasks
**Total Effort**: 9.5-13.5 hours
**Priority**: P1 (6 tasks), P2 (3 tasks), P3 (2 tasks)

**Next Action**: Begin Wave 2 implementation with BRAVO Squad (RunCoordinator)

---

**Konec Run #3 Output**

**Autor**: Claude Code (Backlog Architect Mode)
**Datum**: 2025-11-17
**Typ**: Implementation Backlog (ACTIONABLE)
**Verze**: 1.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
