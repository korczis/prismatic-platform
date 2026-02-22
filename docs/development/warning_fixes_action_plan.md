# Compilation Warnings - Action Plan & Fixes

**Date**: 2025-10-04
**Total Warnings**: 160
**Critical (P0)**: 33 | **High (P1)**: 6 | **Medium (P2)**: 64 | **Low (P3)**: 31 | **Info (P4)**: 6

---

## Phase 1: Critical Fixes (Week 1) - 12-18 hours

### Day 1: Undefined Modules & Functions (4-6 hours)

#### 1.1 Implement PromptLibrary Module (2-3 hours)

**File**: Create `apps/prismatic_web/lib/prismatic_web/llm/prompt_library.ex`

```elixir
defmodule PrismaticWeb.LLM.PromptLibrary do
  @moduledoc """
  Prompt library management for LLM Hub.
  Provides search, versioning, and retrieval of prompt templates.
  """

  alias PrismaticWeb.Repo
  alias PrismaticWeb.LLM.Prompt

  @doc """
  Search prompts by keyword, tags, or category.
  """
  def search(opts) when is_list(opts) do
    query = opts[:query] || ""
    tags = opts[:tags] || []
    category = opts[:category]

    # Implementation
    # TODO: Query database/ETS for prompts
    {:ok, []}
  end

  @doc """
  Get a specific prompt by slug and version.
  Returns the exact version or latest if version is nil.
  """
  def get_by_slug_version(%{slug: slug, version: version}) do
    # Implementation
    # TODO: Query by slug and version
    {:ok, nil}
  end

  def get_by_slug_version(slug) when is_binary(slug) do
    get_by_slug_version(%{slug: slug, version: nil})
  end
end
```

**Tests**: Create `test/prismatic_web/llm/prompt_library_test.exs`

---

#### 1.2 Add CSV Dependency (5 minutes)

**File**: `apps/prismatic_web/mix.exs`

```elixir
defp deps do
  [
    # ... existing deps ...
    {:csv, "~> 3.0"}
  ]
end
```

**Run**: `mix deps.get`

---

#### 1.3 Fix Modal Functions (30 minutes)

**Option A**: Add functions to CoreComponents

**File**: `apps/prismatic_web/lib/prismatic_web/components/core_components.ex`

```elixir
@doc """
Show a modal dialog by ID using LiveView JS commands.
"""
def show_modal(modal_id) when is_binary(modal_id) do
  JS.show(
    to: "##{modal_id}",
    transition: {"ease-out duration-300", "opacity-0", "opacity-100"}
  )
  |> JS.show(
    to: "##{modal_id} .modal-content",
    transition: {"ease-out duration-300", "translate-y-4 opacity-0", "translate-y-0 opacity-100"}
  )
end

@doc """
Hide a modal dialog by ID using LiveView JS commands.
"""
def hide_modal(modal_id) when is_binary(modal_id) do
  JS.hide(
    to: "##{modal_id}",
    transition: {"ease-in duration-200", "opacity-100", "opacity-0"}
  )
  |> JS.hide(
    to: "##{modal_id} .modal-content",
    transition: {"ease-in duration-200", "translate-y-0 opacity-100", "translate-y-4 opacity-0"}
  )
end
```

**Option B**: Fix BlackboardLive to use correct function names

**File**: `apps/prismatic_web/lib/prismatic_web/live/blackboard_live.ex`

```elixir
# Search for: PrismaticWeb.CoreComponents.show_modal
# Replace with: JS.show (if using Phoenix.LiveView.JS)
# Or: Use modal component from ModalsAndForms module
```

---

#### 1.4 Add Repo.paginate/2 (1 hour)

**Option A**: Use existing pagination library

**File**: `apps/prismatic_web/mix.exs`

```elixir
{:scrivener_ecto, "~> 2.7"}
```

**File**: `apps/prismatic_web/lib/prismatic_web/repo.ex`

```elixir
defmodule PrismaticWeb.Repo do
  use Ecto.Repo,
    otp_app: :prismatic_web,
    adapter: Ecto.Adapters.Postgres

  use Scrivener, page_size: 25
end
```

**Option B**: Implement simple paginate/2

**File**: `apps/prismatic_web/lib/prismatic_web/repo.ex`

```elixir
def paginate(query, opts \\ []) do
  page = opts[:page] || 1
  page_size = opts[:page_size] || 25

  offset = (page - 1) * page_size

  results = query
    |> limit(^page_size)
    |> offset(^offset)
    |> __MODULE__.all()

  total = query |> __MODULE__.aggregate(:count, :id)

  %{
    entries: results,
    page_number: page,
    page_size: page_size,
    total_entries: total,
    total_pages: ceil(total / page_size)
  }
end
```

---

#### 1.5 Fix PromptLibrary.create_version/3 (30 minutes)

**File**: `apps/prismatic_web/lib/prismatic_web/llm/prompt_library.ex`

```elixir
@doc """
Create a new version of an existing prompt.
"""
def create_version(prompt_id, version_data, creator_id) do
  # Implementation
  # TODO: Create new prompt version record
  {:ok, version} = create_prompt_version(%{
    prompt_id: prompt_id,
    version: version_data.version,
    content: version_data.content,
    creator_id: creator_id,
    changelog: version_data.changelog
  })

  {:ok, version}
end
```

---

#### 1.6 Remove Dead Routes (15 minutes)

**File**: `apps/prismatic_web/lib/prismatic_web/router.ex`

**Lines 124-125**: Remove or implement OsintInvestigateLive

```elixir
# Option A: Remove dead route
# Delete these lines if OsintInvestigateLive doesn't exist

# Option B: Implement the LiveView
# Create apps/prismatic_web/lib/prismatic_web/live/osint_investigate_live.ex
```

**Lines 308-309**: Remove or implement InvestigationsController

```elixir
# Option A: Remove dead routes
# Delete these lines if InvestigationsController doesn't exist

# Option B: Implement the controller
# Create apps/prismatic_web/lib/prismatic_web/controllers/investigations_controller.ex
```

---

### Day 2: Type Mismatches & Component Attributes (2-3 hours)

#### 2.1 Fix Modal Component Size Type (5 minutes)

**File**: `apps/prismatic_web/lib/prismatic_web/components/modals_forms.ex`

**Line 164**: Change atom to string

```elixir
# Before:
<.modal size={:small} ...>

# After:
<.modal size="small" ...>
```

---

#### 2.2 Add stat_card Color Attribute (30 minutes)

**File**: `apps/prismatic_web/lib/prismatic_web/components/core_components.ex`

```elixir
@doc """
Renders a statistic card with optional color theming.
"""
attr :color, :string, default: "blue", values: ~w(blue green red yellow purple gray)
attr :title, :string, required: true
attr :value, :any, required: true
attr :icon, :string, default: nil
attr :change, :string, default: nil

def stat_card(assigns) do
  ~H"""
  <div class={"rounded-lg border border-#{@color}-200 bg-white p-6 shadow-sm"}>
    <div class="flex items-center justify-between">
      <div>
        <p class="text-sm font-medium text-gray-600"><%= @title %></p>
        <p class={"text-2xl font-bold text-#{@color}-600"}><%= @value %></p>
        <%= if @change do %>
          <p class="text-xs text-gray-500"><%= @change %></p>
        <% end %>
      </div>
      <%= if @icon do %>
        <.icon name={@icon} class={"h-8 w-8 text-#{@color}-500"} />
      <% end %>
    </div>
  </div>
  """
end
```

---

#### 2.3 Add icon aria-hidden Attribute (5 minutes)

**File**: `apps/prismatic_web/lib/prismatic_web/components/core_components.ex`

Find `def icon(assigns)` and add attribute:

```elixir
attr :name, :string, required: true
attr :class, :string, default: nil
attr :"aria-hidden", :string, default: "true"  # Add this line

def icon(assigns) do
  ~H"""
  <span class={[@name, @class]} aria-hidden={assigns[:"aria-hidden"]} />
  """
end
```

---

#### 2.4 Fix Task.shutdown Type Issue (15 minutes)

**File**: `apps/prismatic_web/lib/prismatic_web/live/sync_manager.ex`

**Line 162**: Review and fix

```elixir
# Before (problematic):
Task.shutdown(task, :brutal_kill)  # If task is wrong type

# After (correct):
# Ensure task is a Task struct or pid
case task do
  %Task{} = t -> Task.shutdown(t, :brutal_kill)
  pid when is_pid(pid) -> Task.shutdown(pid, :brutal_kill)
  _ -> :ok  # Invalid task, skip
end
```

---

#### 2.5 Fix Map Access in LinkAnalysisLive (10 minutes)

**File**: `apps/prismatic_web/lib/prismatic_web/live/link_analysis_live.ex`

**Line 178**: Add nil safety

```elixir
# Before:
paths = socket.assigns.data.paths

# After:
paths = get_in(socket.assigns, [:data, :paths]) || []
# Or:
paths = socket.assigns[:data][:paths] || []
# Or with pattern matching:
case socket.assigns do
  %{data: %{paths: paths}} -> paths
  _ -> []
end
```

---

### Day 3: Unreachable Clauses - Part 1 (4-6 hours)

#### 3.1 Fix DueDiligenceLive Duplicates (30 minutes)

**File**: `apps/prismatic_web/lib/prismatic_web/live/due_diligence_live.ex`

**Action**: Remove duplicate function definitions

```elixir
# Keep ONLY the first definitions at lines 764, 771
# DELETE the duplicates at lines 811, 822, 823

# After cleanup, verify only one definition exists for each:
defp display_investigation_subject(%Investigation{type: type, subject: subject}) do
  # ... implementation ...
end

defp format_datetime(nil), do: "N/A"
defp format_datetime(datetime) when is_struct(datetime, DateTime) do
  # ... implementation ...
end
```

**Test**: `mix test test/prismatic_web/live/due_diligence_live_test.exs`

---

#### 3.2 Fix AdapterCreationLive (30 minutes)

**File**: `apps/prismatic_web/lib/prismatic_web/live/adapter_creation_live.ex`

**Line 163**: Review handle_info/2 pattern matching

```elixir
# Find the unreachable clause
# Ensure specific patterns come BEFORE catch-all patterns

# Example fix:
# Before (wrong order):
def handle_info(_msg, socket), do: {:noreply, socket}  # Catch-all first
def handle_info({:specific, data}, socket), do: # ... # UNREACHABLE!

# After (correct order):
def handle_info({:specific, data}, socket), do: # ... # Specific first
def handle_info(_msg, socket), do: {:noreply, socket}  # Catch-all last
```

---

#### 3.3 Fix OsintLive handle_event/3 (1 hour)

**File**: `apps/prismatic_web/lib/prismatic_web/live/osint_live.ex`

**Line 96**: Review pattern matching order

**Strategy**:
1. List all handle_event/3 clauses
2. Order from most specific to least specific
3. Ensure catch-all is last
4. Remove or consolidate duplicates

---

#### 3.4 Fix BlackboardFramesLive (30 minutes)

**File**: `apps/prismatic_web/lib/prismatic_web/live/blackboard_frames_live.ex`

**Line 143**: Same pattern - specific before general

---

#### 3.5 Fix PromptManagerLive (1 hour)

**File**: `apps/prismatic_web/lib/prismatic_web/live/prompt_manager_live.ex`

**Lines 612, 651, 665**: Review unreachable clauses

```elixir
# load_prompts/1 - line 612
# load_versions/1 - line 651
# maybe_load_tab_data/2 - line 665

# For each function, ensure pattern matching order is correct
```

---

#### 3.6 Fix PromptIdeLive (1 hour)

**File**: `apps/prismatic_web/lib/prismatic_web/live/prompt_ide_live.ex`

**Lines 120, 140, 153**: Fix handle_event/3 clauses

---

### Day 4: Unreachable Clauses - Part 2 (2 hours)

#### 4.1 Fix IdeLive.Inspector (1 hour)

**File**: `apps/prismatic_web/lib/prismatic_web/live/ide/inspector_live.ex`

**Lines 126, 144, 148, 157, 161, 317**: Multiple unreachable clauses

---

#### 4.2 Fix LinkAnalysisLive (1 hour)

**File**: `apps/prismatic_web/lib/prismatic_web/live/link_analysis_live.ex`

**Lines 51, 116, 152, 186, 221, 232, 305**: Multiple unreachable clauses

---

### Day 5: Testing & Validation (2-3 hours)

#### 5.1 Create Regression Tests

**Create test files**:
- `test/prismatic_web/llm/prompt_library_test.exs`
- `test/prismatic_web/components/core_components_test.exs`
- Update all affected LiveView tests

#### 5.2 Run Full Test Suite

```bash
mix test
```

#### 5.3 Manual Testing

- Test all navigation flows
- Test modal dialogs
- Test component rendering
- Test pagination
- Test CSV export

---

## Phase 2: High Priority (Week 2) - 1-2 hours

### Routing Fixes (1 hour)

#### 2.1 Add Facebook Intelligence Routes

**File**: `apps/prismatic_web/lib/prismatic_web/router.ex`

```elixir
scope "/osint/social", PrismaticWeb do
  pipe_through [:browser, :require_authenticated_user]

  live "/facebook", FacebookIntelligenceLive
  # Supports query params: ?section=profiles&profile_id=123
end
```

---

#### 2.2 Add PromptIDE Execution Route

**File**: `apps/prismatic_web/lib/prismatic_web/router.ex`

```elixir
# Option A: Update existing route to handle query params
live "/prompt-ide", PromptIdeLive
# Query params automatically handled: ?execution_id=123

# Option B: Add specific route
live "/prompt-ide/:execution_id", PromptIdeLive
```

---

#### 2.3 Add Investigation Report Route

**File**: `apps/prismatic_web/lib/prismatic_web/router.ex`

```elixir
scope "/investigations", PrismaticWeb.Investigations do
  pipe_through [:browser, :require_authenticated_user]

  live "/:id/report", ReportLive
end
```

**Create LiveView**: `apps/prismatic_web/lib/prismatic_web/live/investigations/report_live.ex`

---

### Duplicate Routes Cleanup (30 minutes)

**File**: `apps/prismatic_web/lib/prismatic_web/router.ex`

```elixir
# Review and consolidate:
# Line 109 vs Line 207
# Line 255 vs Line 308
# Line 256 vs Line 309

# Keep only one definition of each route
# Ensure no duplicate patterns exist
```

---

## Phase 3: Medium Priority (Week 3) - 2-4 hours

### Unused Functions Cleanup

#### 3.1 OsintLive Cleanup (2 hours)

**File**: `apps/prismatic_web/lib/prismatic_web/live/osint_live.ex`

**Strategy**: Review each of 28 unused functions

**Categories**:
1. **Dead code from refactoring** → DELETE
2. **Placeholder for future features** → Keep with `@doc false` and TODO
3. **Should be private** → Change to `defp`

**Example**:

```elixir
# Option 1: Delete dead code
# DELETE: start_email_investigation/4 (replaced by modular system)

# Option 2: Mark as placeholder
@doc false
def investigate_domain(domain) do
  # TODO: Implement domain investigation
  # Part of future OSINT enhancement sprint
  {:error, :not_implemented}
end

# Option 3: Make private
defp extract_domain(url) do  # Changed from def to defp
  # ... implementation ...
end
```

---

#### 3.2 LegalPerformanceAnalyticsLive Cleanup (1 hour)

**File**: `apps/prismatic_web/lib/prismatic_web/live/legal_performance_analytics_live.ex`

Same strategy for 12 unused functions.

---

#### 3.3 Other Modules Cleanup (1 hour)

Clean up remaining 22 unused functions across various modules.

---

#### 3.4 Update Deprecated APIs (5 minutes)

```elixir
# File: apps/prismatic_web/lib/prismatic_web/api_spec.ex
# Line 41: Update OpenApiSpex
OpenApiSpex.Server.from_endpoint(PrismaticWeb.Endpoint)  # New API

# File: config/config.exs
# Add Tesla config
config :tesla, disable_deprecated_builder_warning: true
```

---

## Phase 4: Low Priority (Ongoing) - 30-60 minutes

### Quick Cleanup

#### 4.1 Fix Underscore Variables (10 minutes)

```bash
# Find all _old_vsn usages
rg "_old_vsn" --type elixir

# Change to old_vsn (remove underscore) in:
# - apps/prismatic/lib/prismatic/agents/memory.ex:544
# - apps/prismatic/lib/prismatic/mcp/exec/server.ex:320
# - apps/prismatic_web/lib/prismatic_web/llm/chat_session.ex:221
# - apps/prismatic_web/lib/prismatic_web/llm/memory_manager.ex:482
# - apps/prismatic_web/lib/prismatic_web/llm/orchestrator.ex:391
```

---

#### 4.2 Remove Unused Aliases/Imports (5 minutes)

```bash
# Automated with mix format or manual cleanup
# Remove all 7 unused aliases/imports listed in warnings
```

---

#### 4.3 Formatting Fixes (5 minutes)

```bash
mix format

# Manual fixes:
# - LlmHubLive:823 - heredoc indentation
# - AgentManagementLive:35 - form name/id conflict
# - DueDiligenceLive - group functions together
```

---

## CI/CD Integration

### Enable Warnings-as-Errors

**File**: `.github/workflows/ci.yml`

```yaml
- name: Check compilation warnings
  run: mix compile --warnings-as-errors

- name: Run Credo
  run: mix credo --strict

- name: Run Dialyzer
  run: mix dialyzer --halt-exit-status
```

---

### Pre-commit Hook

**File**: `.git/hooks/pre-commit`

```bash
#!/bin/bash
mix compile --warnings-as-errors
if [ $? -ne 0 ]; then
  echo "Compilation warnings detected. Fix before committing."
  exit 1
fi
```

---

## Validation Checklist

After each phase, verify:

### Compilation
- [ ] `mix clean && mix compile` succeeds with zero warnings
- [ ] `mix compile --warnings-as-errors` passes

### Testing
- [ ] `mix test` passes all tests
- [ ] New tests added for fixed functions
- [ ] Property-based tests for complex pattern matching

### Manual Testing
- [ ] Navigation works for all routes
- [ ] Modal dialogs open/close correctly
- [ ] Components render with correct attributes
- [ ] CSV export works
- [ ] Pagination works
- [ ] All LiveView interactions functional

### Static Analysis
- [ ] `mix credo --strict` passes
- [ ] `mix dialyzer` passes with no errors

---

## Tracking Progress

Create TODO files after each phase:

```bash
# Phase 1 complete
.claude/todos/2025/10/04/2025-10-04-21-00-warnings-phase1-critical-fixes.md

# Phase 2 complete
.claude/todos/2025/10/04/2025-10-04-22-00-warnings-phase2-routing.md

# Phase 3 complete
.claude/todos/2025/10/05/2025-10-05-20-00-warnings-phase3-cleanup.md

# Phase 4 complete
.claude/todos/2025/10/05/2025-10-05-21-00-warnings-phase4-final.md
```

---

## Success Criteria

**Phase 1 (Critical)**:
- Zero P0 warnings (33 → 0)
- All runtime crashes eliminated
- All tests passing

**Phase 2 (High)**:
- Zero P1 warnings (6 → 0)
- All navigation working
- No duplicate routes

**Phase 3 (Medium)**:
- Zero P2 warnings (64 → 0)
- Clean codebase
- No deprecated APIs

**Phase 4 (Low)**:
- Zero P3 warnings (31 → 0)
- Perfect code quality
- CI enforcing zero warnings

**Final Goal**: **0 warnings** out of 160, with CI prevention of new warnings.

---

## Estimated Timeline

| Week | Phase | Hours | Warnings Fixed | Cumulative |
|------|-------|-------|----------------|------------|
| 1 | P0 Critical | 12-18 | 33 | 33 (21%) |
| 2 | P1 High | 1-2 | 6 | 39 (24%) |
| 3 | P2 Medium | 2-4 | 64 | 103 (64%) |
| Ongoing | P3 Low | 0.5-1 | 31 | 134 (84%) |
| - | P4 Info | 0 | 0 | 134 (100% actionable) |

**Total Effort**: 16-25 hours over 3 weeks for complete zero-warning state.

---

**Prepared by**: Elixir Core Specialist
**For**: Prismatic Platform Development Team
**Priority**: Critical - Start Phase 1 immediately

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
