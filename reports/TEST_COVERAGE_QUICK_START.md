# TEST COVERAGE QUICK START GUIDE

**Immediate Action Plan for Test Coverage Improvement**

---

## PRIORITY 1: START TODAY

### Step 1: Create Critical Missing Test (15 minutes)

**Create**: `apps/prismatic/test/prismatic/graph/relationship_analyzer_test.exs`

```bash
cd /Users/korczis/dev/prismatic-platform

# Create the test file
cat > apps/prismatic/test/prismatic/graph/relationship_analyzer_test.exs << 'EOF'
defmodule Prismatic.Graph.RelationshipAnalyzerTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.Graph.RelationshipAnalyzer

  describe "basic initialization" do
    test "analyzer module exists and is accessible" do
      assert Code.ensure_loaded?(RelationshipAnalyzer)
    end
  end

  describe "pattern detection" do
    @tag :skip
    test "detects circular relationships" do
      # TODO: Implement - Week 1 Day 1
      assert false, "Not implemented yet"
    end

    @tag :skip
    test "identifies suspicious clusters" do
      # TODO: Implement - Week 1 Day 1
      assert false, "Not implemented yet"
    end
  end

  describe "temporal analysis" do
    @tag :skip
    test "detects temporal anomalies" do
      # TODO: Implement - Week 1 Day 2
      assert false, "Not implemented yet"
    end
  end
end
EOF

# Run the test
cd apps/prismatic && mix test test/prismatic/graph/relationship_analyzer_test.exs
```

**Expected Result**: Test file created, 1 test passing (basic initialization), 3 skipped

---

### Step 2: Create Consciousness System Tests (30 minutes)

```bash
# Create modality sandboxing test
cat > apps/prismatic/test/prismatic/consciousness/modality_sandboxing_test.exs << 'EOF'
defmodule Prismatic.Consciousness.ModalitySandboxingTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.Consciousness.ModalitySandboxing

  describe "basic functionality" do
    test "module exists and is accessible" do
      assert Code.ensure_loaded?(ModalitySandboxing)
    end
  end

  describe "sandbox operations" do
    @tag :skip
    test "creates sandbox" do
      # TODO: Implement - Week 1 Day 3
      assert false, "Not implemented yet"
    end
  end
end
EOF

# Create purification coordinator test
cat > apps/prismatic/test/prismatic/consciousness/purification_coordinator_test.exs << 'EOF'
defmodule Prismatic.Consciousness.PurificationCoordinatorTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.Consciousness.PurificationCoordinator

  describe "basic functionality" do
    test "module exists and is accessible" do
      assert Code.ensure_loaded?(PurificationCoordinator)
    end
  end

  describe "purification workflow" do
    @tag :skip
    test "coordinates purification" do
      # TODO: Implement - Week 1 Day 3
      assert false, "Not implemented yet"
    end
  end
end
EOF

# Create recursion guards test
cat > apps/prismatic/test/prismatic/consciousness/recursion_guards_test.exs << 'EOF'
defmodule Prismatic.Consciousness.RecursionGuardsTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.Consciousness.RecursionGuards

  describe "basic functionality" do
    test "module exists and is accessible" do
      assert Code.ensure_loaded?(RecursionGuards)
    end
  end

  describe "recursion detection" do
    @tag :skip
    test "detects infinite recursion" do
      # TODO: Implement - Week 1 Day 3
      assert false, "Not implemented yet"
    end
  end
end
EOF

# Run tests
cd apps/prismatic && mix test test/prismatic/consciousness/
```

**Expected Result**: 3 test files created, 3 basic tests passing

---

### Step 3: Create Intelligence Dashboard Tests (45 minutes)

```bash
# Create intelligence dashboard test
cat > apps/prismatic_web/test/prismatic_web/live/intelligence_dashboard_live_test.exs << 'EOF'
defmodule PrismaticWeb.IntelligenceDashboardLiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "basic rendering" do
    @tag :skip
    test "renders dashboard page", %{conn: conn} do
      # TODO: Implement - Week 1 Day 4
      # {:ok, view, html} = live(conn, "/intelligence")
      # assert html =~ "Intelligence Dashboard"
      assert false, "Not implemented yet"
    end
  end

  describe "real-time updates" do
    @tag :skip
    test "receives intelligence updates", %{conn: conn} do
      # TODO: Implement - Week 1 Day 4
      assert false, "Not implemented yet"
    end
  end
end
EOF

# Create agent coordination test
cat > apps/prismatic_web/test/prismatic_web/live/agent_coordination_live_test.exs << 'EOF'
defmodule PrismaticWeb.AgentCoordinationLiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "basic rendering" do
    @tag :skip
    test "renders coordination dashboard", %{conn: conn} do
      # TODO: Implement - Week 1 Day 4
      assert false, "Not implemented yet"
    end
  end
end
EOF

# Create system command center test
cat > apps/prismatic_web/test/prismatic_web/live/system_command_center_live_test.exs << 'EOF'
defmodule PrismaticWeb.SystemCommandCenterLiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "basic rendering" do
    @tag :skip
    test "renders command center", %{conn: conn} do
      # TODO: Implement - Week 1 Day 5
      assert false, "Not implemented yet"
    end
  end
end
EOF

# Run tests
cd apps/prismatic_web && mix test test/prismatic_web/live/intelligence_dashboard_live_test.exs
cd apps/prismatic_web && mix test test/prismatic_web/live/agent_coordination_live_test.exs
cd apps/prismatic_web && mix test test/prismatic_web/live/system_command_center_live_test.exs
```

**Expected Result**: 3 LiveView test files created, all tests skipped (ready for implementation)

---

## PRIORITY 2: THIS WEEK

### Day 1-2: Graph Intelligence Full Implementation

Use the templates from `TEST_COVERAGE_IMPLEMENTATION_ROADMAP.md` to:

1. Fully implement `relationship_analyzer_test.exs`
2. Create `relationship_analyzer_property_test.exs`
3. Create `graph_integration_test.exs`

**Goal**: RelationshipAnalyzer coverage from 0% → 85%

---

### Day 3: Consciousness Systems

Implement the three consciousness test files completely:

1. `modality_sandboxing_test.exs`
2. `purification_coordinator_test.exs`
3. `recursion_guards_test.exs`

**Goal**: Consciousness systems coverage from 0% → 75%

---

### Day 4-5: LiveView Dashboards

Implement the three dashboard test files:

1. `intelligence_dashboard_live_test.exs`
2. `agent_coordination_live_test.exs`
3. `system_command_center_live_test.exs`
4. `investigation_live_test.exs` (bonus)

**Goal**: Dashboard coverage from 0% → 70%

---

## MEASUREMENT & TRACKING

### Run Coverage Report Daily

```bash
# Generate HTML coverage report
cd /Users/korczis/dev/prismatic-platform
mix test --cover
mix coveralls.html

# Open in browser
open cover/excoveralls.html
```

### Check Specific Module Coverage

```bash
# Check coverage for specific module
mix test --cover test/prismatic/graph/relationship_analyzer_test.exs

# Check coverage for app
cd apps/prismatic && mix test --cover
```

### Track Progress

Create daily log in `.claude/todos/2025/10/18/`:

```markdown
# 2025-10-18 Test Coverage Progress

## Tests Created Today
- [ ] relationship_analyzer_test.exs
- [ ] modality_sandboxing_test.exs
- [ ] purification_coordinator_test.exs
- [ ] recursion_guards_test.exs

## Coverage Changes
- Overall: 45% → ?%
- Graph Intelligence: 55% → ?%
- Consciousness: 0% → ?%

## Blockers
- (none)

## Tomorrow
- Implement relationship analyzer tests fully
- Add property tests for graph operations
```

---

## COMMON PATTERNS

### Test File Structure

```elixir
defmodule MyModule.ComponentTest do
  use Prismatic.DataCase, async: true  # or async: false for DB tests

  alias MyModule.Component

  # Test module exists
  describe "module availability" do
    test "module is loaded" do
      assert Code.ensure_loaded?(Component)
    end
  end

  # Basic functionality
  describe "basic operations" do
    test "performs basic operation" do
      assert Component.basic_function() == expected_result
    end
  end

  # Error cases
  describe "error handling" do
    test "handles invalid input" do
      assert {:error, _} = Component.function_with_bad_input()
    end
  end

  # Edge cases
  describe "edge cases" do
    test "handles empty input" do
      assert Component.function([]) == []
    end

    test "handles nil input" do
      assert Component.function(nil) == {:error, :invalid_input}
    end
  end
end
```

### LiveView Test Structure

```elixir
defmodule PrismaticWeb.MyLiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "mount and initial render" do
    test "renders page", %{conn: conn} do
      {:ok, view, html} = live(conn, "/path")
      assert html =~ "Expected content"
    end
  end

  describe "user interactions" do
    test "handles button click", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/path")

      view
      |> element("#button-id")
      |> render_click()

      assert has_element?(view, "#result")
    end
  end

  describe "real-time updates" do
    test "receives PubSub messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/path")

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "topic",
        {:event, data}
      )

      assert has_element?(view, "#updated-content")
    end
  end
end
```

### Property Test Structure

```elixir
defmodule MyModule.ComponentPropertyTest do
  use ExUnit.Case, async: true
  use PropCheck

  alias MyModule.Component

  property "function never crashes" do
    forall input <- any() do
      result = Component.function(input)
      is_tuple(result)
    end
  end

  property "function is deterministic" do
    forall input <- term() do
      result1 = Component.function(input)
      result2 = Component.function(input)
      result1 == result2
    end
  end

  # Generators
  defp any do
    oneof([
      integer(),
      utf8(),
      list(integer()),
      map(utf8(), integer())
    ])
  end
end
```

---

## USEFUL COMMANDS

### Run Specific Tests

```bash
# Run single test file
mix test test/path/to/test.exs

# Run single test
mix test test/path/to/test.exs:42

# Run tests matching pattern
mix test --only pattern:value

# Run all tests except skipped
mix test --exclude skip

# Run only skipped tests
mix test --only skip
```

### Coverage Commands

```bash
# Basic coverage
mix test --cover

# HTML report
mix coveralls.html

# JSON report
mix coveralls.json

# Send to coveralls.io
mix coveralls.github

# Minimum threshold
mix test --cover --min-coverage 80
```

### Debugging Tests

```bash
# Run with trace
mix test --trace

# Run with max failures
mix test --max-failures 1

# Run with seed for reproducibility
mix test --seed 12345

# Verbose output
mix test --verbose
```

---

## TROUBLESHOOTING

### Tests Won't Compile

```bash
# Clean and recompile
mix clean
mix deps.get
mix compile --warnings-as-errors

# If still failing, check for:
# - Missing aliases
# - Typos in module names
# - Circular dependencies
```

### Tests Fail Randomly

```bash
# Run with same seed
mix test --seed 12345

# Disable async
# Change: use Prismatic.DataCase, async: true
# To:     use Prismatic.DataCase, async: false

# Check for:
# - Shared state between tests
# - Database race conditions
# - Timing issues
```

### Coverage Not Updating

```bash
# Remove old coverage
rm -rf cover/

# Run fresh
mix clean
mix test --cover
```

---

## RESOURCES

### Documentation
- **Main Coverage Report**: `/Users/korczis/dev/prismatic-platform/reports/TEST_COVERAGE_ANALYSIS_SUPREME_ARCHER.md`
- **Implementation Roadmap**: `/Users/korczis/dev/prismatic-platform/reports/TEST_COVERAGE_IMPLEMENTATION_ROADMAP.md`
- **ExUnit Docs**: https://hexdocs.pm/ex_unit/ExUnit.html
- **PropCheck Docs**: https://hexdocs.pm/propcheck/readme.html
- **Phoenix LiveView Test**: https://hexdocs.pm/phoenix_live_view/Phoenix.LiveViewTest.html

### Examples in Codebase
- **Good Test Examples**:
  - `apps/prismatic/test/prismatic/evidence/vault_test.exs`
  - `apps/prismatic/test/prismatic/mcp/tools_test.exs`
  - `apps/prismatic_web/test/prismatic_web/live/dashboard_live_test.exs`

- **Property Test Examples**:
  - `apps/prismatic/test/prismatic/mcp/state_property_test.exs`
  - `apps/prismatic/test/prismatic/mcp/tools_property_test.exs`

- **Integration Test Examples**:
  - `apps/prismatic/test/integration/application_registry_integration_test.exs`
  - `apps/prismatic_web/test/prismatic_web/integration/enterprise_integration_test.exs`

---

## DAILY CHECKLIST

### Before Starting
- [ ] Pull latest changes: `git pull origin main`
- [ ] Clean build: `mix clean && mix deps.get && mix compile`
- [ ] Run existing tests: `mix test`

### During Development
- [ ] Create test file from template
- [ ] Implement basic module availability test
- [ ] Add describe blocks for each feature area
- [ ] Implement test cases one by one
- [ ] Run tests frequently: `mix test path/to/test.exs`

### Before Committing
- [ ] All new tests passing
- [ ] Run full test suite: `mix test`
- [ ] Check coverage: `mix test --cover`
- [ ] No compilation warnings: `mix compile --warnings-as-errors`
- [ ] Code passes Credo: `mix credo --strict`

### End of Day
- [ ] Generate coverage report: `mix coveralls.html`
- [ ] Update progress log in `.claude/todos/`
- [ ] Commit work: `git add . && git commit -m "Add tests for X"`
- [ ] Push to remote: `git push`

---

## SUCCESS METRICS

### Week 1 Target
- **New test files**: 7+ files
- **Coverage increase**: 45% → 62% (+17%)
- **Critical gaps closed**: 3 (Graph, Consciousness, Dashboards)

### Daily Target
- **New test files**: 1-2 files/day
- **Coverage increase**: +2-3%/day
- **Tests written**: 5-10 tests/day

---

## GET HELP

### If Stuck on Test Implementation
1. Check existing similar tests in codebase
2. Review module source code to understand behavior
3. Start with simplest test case
4. Add complexity incrementally

### If Coverage Not Improving
1. Check which lines are uncovered: `mix coveralls.html`
2. Add tests for uncovered branches
3. Focus on error paths and edge cases

### If Tests Are Flaky
1. Identify shared state
2. Make tests independent
3. Use `async: false` if needed
4. Add explicit setup/teardown

---

**Quick Start Guide Prepared By**: Archer Supreme
**Status**: READY FOR IMMEDIATE ACTION
**Next Step**: Execute Step 1 NOW

---

START TESTING! 🎯

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
