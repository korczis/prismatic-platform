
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

**MANDATORY FIRST ACTION** (binding for `/test`):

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


# /test - Command Specification

**Command**: `/test` **Agent**: `test-specialist` **Category**: intelligence **Priority**: normal

## Description

Intelligent test generation with high coverage, edge case detection, and comprehensive test suite
creation

## Command Specification

`command-spec yaml command-spec: id: "test" name: "/test" version: "1.0.0" agent: "test-specialist" invocation: prefix: "/" argument_hint: "[SCOPE]" model: "claude-opus-4.5" tools: [Task, Read, Grep, Glob, Write, Edit, Bash] parameters: - name: "arg1" position: 1 required: true type: "string" metadata: category: "intelligence" priority: "normal" source: ".claude/commands/test.md" migrated_at: "2025-11-13T20:33:00.131945Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **test-specialist** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required)

## Usage Examples

```bash
/test "apps/prismatic_storage_ets"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Original Documentation

# 🧪 /test - Test Generation Command

| Attribute | Value | |-----------|-------| | **Classification** | TESTING & QUALITY ASSURANCE | |
**Operational Authority** | Multi-Agent Test Generation | | **Mission Type** | Comprehensive Test
Suite Creation | | **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY | | **Output** | COMPLETE TEST
SUITE + COVERAGE REPORT |

AI-generated comprehensive test suites with ≥90% coverage, edge case detection, and property-based
testing.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Scope** | $1 (module, app, component, or system to
test) | | **Agent Discovery** | AUTOMATIC (QA specialists + domain experts) | | **Test Types** |
COMPREHENSIVE (unit + integration + property + performance) | | **Coverage Target** | ≥90% line
coverage, ≥80% branch coverage |

## Command Workflow

```
USER INPUT: /test "storage adapters"
    ↓
PHASE 1: CODE ANALYSIS & EXPERT DISCOVERY
    ├── Identify test scope (modules, functions)
    ├── Parse code structure and dependencies
    ├── Extract testable units
    ├── Discover QA specialists
    ├── Select domain experts
    └── Present test plan
    ↓
PHASE 2: TEST STRATEGY PLANNING
    ├── Identify test categories needed
    ├── Plan unit test coverage
    ├── Plan integration test scenarios
    ├── Identify property test candidates
    ├── Plan performance test cases
    └── Define coverage targets
    ↓
PHASE 3: UNIT TEST GENERATION
    ├── Generate tests for each function
    ├── Cover happy paths
    ├── Cover error paths
    ├── Cover edge cases
    ├── Add descriptive test names
    └── Include setup/teardown
    ↓
PHASE 4: INTEGRATION TEST GENERATION
    ├── Identify integration points
    ├── Generate cross-module tests
    ├── Test external dependencies
    ├── Test database interactions
    └── Test API endpoints
    ↓
PHASE 5: PROPERTY & PERFORMANCE TESTS
    ├── Generate property-based tests (StreamData)
    ├── Create test data generators
    ├── Add performance benchmarks
    ├── Add load tests (if applicable)
    └── Add stress tests (if applicable)
    ↓
PHASE 6: VALIDATION & COVERAGE
    ├── Run generated test suite
    ├── Measure coverage
    ├── Identify coverage gaps
    ├── Add tests for gaps
    └── Deliverable: Complete test package
```

## Agent Discovery Algorithm

**Testing Team Selection** based on scope analysis:

1. **QA Expertise** (50%): - Always include: qa-testing-specialist (test generation lead) - Always
include: qa-review-specialist (test quality validation) - Test architecture: qa-testing-specialist

2. **Domain Matching** (35%): - "storage" → storage-core-architect, database-core-specialist -
"LiveView" → phoenix-liveview-specialist, web-interface-supreme - "OSINT" → intel-osint-specialist,
analytics-intelligence-commander

3. **Technology Matching** (15%): - Elixir/OTP → elixir-core-specialist - Performance →
backend-performance-engineer - Database → database-core-specialist

## Usage Examples

### Example 1: Storage Adapter Tests

```bash
/test "apps/prismatic_storage_ets"
```

**Agent Discovery**: - `qa_testing_specialist` (test generation lead) - `storage_core_architect`
(storage patterns) - `elixir_core_specialist` (ExUnit patterns) - `qa_review_specialist` (test
quality)

**Generated Test Suite**:

```elixir
defmodule PrismaticStorageETS.AdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticStorageETS.Adapter

  setup do
    {:ok, adapter} = Adapter.start_link(name: :test_adapter)
    on_exit(fn -> GenServer.stop(adapter) end)
    %{adapter: adapter}
  end

  describe "put/3" do
    test "stores value successfully", %{adapter: adapter} do
      assert :ok = Adapter.put(adapter, "key", "value")
    end

    test "stores complex data structures", %{adapter: adapter} do
      data = %{nested: %{structure: [1, 2, 3]}}
      assert :ok = Adapter.put(adapter, "complex", data)
      assert {:ok, ^data} = Adapter.get(adapter, "complex")
    end

    test "overwrites existing key", %{adapter: adapter} do
      Adapter.put(adapter, "key", "old")
      Adapter.put(adapter, "key", "new")
      assert {:ok, "new"} = Adapter.get(adapter, "key")
    end

    test "handles nil values", %{adapter: adapter} do
      assert :ok = Adapter.put(adapter, "nil_key", nil)
      assert {:ok, nil} = Adapter.get(adapter, "nil_key")
    end

    test "returns error for invalid adapter", _context do
      assert {:error, _} = Adapter.put(:invalid, "key", "value")
    end
  end

  describe "get/2" do
    test "retrieves existing value", %{adapter: adapter} do
      Adapter.put(adapter, "key", "value")
      assert {:ok, "value"} = Adapter.get(adapter, "key")
    end

    test "returns error for missing key", %{adapter: adapter} do
      assert {:error, :not_found} = Adapter.get(adapter, "missing")
    end

    test "handles concurrent reads", %{adapter: adapter} do
      Adapter.put(adapter, "shared", "data")

      tasks = for _ <- 1..100 do
        Task.async(fn -> Adapter.get(adapter, "shared") end)
      end

      results = Task.await_many(tasks)
      assert Enum.all?(results, &(&1 == {:ok, "data"}))
    end
  end

  describe "delete/2" do
    test "removes existing key", %{adapter: adapter} do
      Adapter.put(adapter, "key", "value")
      assert :ok = Adapter.delete(adapter, "key")
      assert {:error, :not_found} = Adapter.get(adapter, "key")
    end

    test "returns ok for missing key", %{adapter: adapter} do
      assert :ok = Adapter.delete(adapter, "missing")
    end
  end

  describe "stream/2" do
    test "streams all records", %{adapter: adapter} do
      for i <- 1..10, do: Adapter.put(adapter, "key_#{i}", i)

      stream = Adapter.stream(adapter, :all)
      count = Enum.count(stream)

      assert count == 10
    end

    test "handles empty adapter", %{adapter: adapter} do
      stream = Adapter.stream(adapter, :all)
      assert Enum.empty?(stream)
    end
  end

  # Property-based tests
  describe "property tests" do
    use PropCheck

    property "put/get round trip preserves data", %{adapter: adapter} do
      forall {key, value} <- {binary(), term()} do
        Adapter.put(adapter, key, value)
        {:ok, retrieved} = Adapter.get(adapter, key)
        retrieved == value
      end
    end

    property "delete removes all traces", %{adapter: adapter} do
      forall key <- binary() do
        Adapter.put(adapter, key, "value")
        Adapter.delete(adapter, key)
        Adapter.get(adapter, key) == {:error, :not_found}
      end
    end
  end

  # Performance tests
  describe "performance" do
    @tag :performance
    test "handles 10K operations under 1 second", %{adapter: adapter} do
      {time, _} = :timer.tc(fn ->
        for i <- 1..10_000 do
          Adapter.put(adapter, "key_#{i}", i)
        end
      end)

      # Should complete in under 1 second (1_000_000 microseconds)
      assert time < 1_000_000
    end
  end
end
```

**Integration Tests**:

```elixir
defmodule PrismaticStorageETS.IntegrationTest do
  use ExUnit.Case

  alias PrismaticStorageETS.Adapter

  test "integrates with PrismaticStorage API" do
    {:ok, adapter} = Adapter.start_link(name: :integration_test)

    # Test through main API
    :ok = PrismaticStorage.put(:integration_test, "key", "value")
    {:ok, "value"} = PrismaticStorage.get(:integration_test, "key")

    GenServer.stop(adapter)
  end

  test "health check integration" do
    {:ok, adapter} = Adapter.start_link(name: :health_test)

    health = PrismaticStorage.Health.health_check(:health_test)
    assert health.status == :healthy

    GenServer.stop(adapter)
  end
end
```

**Coverage Report**:

```
Coverage Summary:
  Total: 95.2%

  lib/adapter.ex: 98.5%
  lib/config.ex: 100%
  lib/connection.ex: 92.3%

Tests:
  Unit: 42 passing
  Integration: 8 passing
  Property: 12 passing
  Performance: 3 passing

  Total: 65 tests, 0 failures
```

---

### Example 2: LiveView Component Tests

```bash
/test "PrismaticWeb.DashboardLive"
```

**Agent Discovery**: - `qa_testing_specialist` (test lead) - `phoenix_liveview_specialist` (LiveView
testing patterns) - `frontend_dashboard_specialist` (dashboard behavior)

**Generated Tests**:

```elixir
defmodule PrismaticWeb.DashboardLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "renders dashboard successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      assert html =~ "System Health"
      assert html =~ "Operations Analytics"
    end

    test "subscribes to telemetry updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Emit telemetry event
      :telemetry.execute([:storage, :operation], %{count: 1}, %{})

      # Should receive update
      assert render(view) =~ "Operations"
    end
  end

  describe "handle_info/2" do
    test "updates metrics on telemetry event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      send(view.pid, {:telemetry, :storage_update, %{latency: 100}})

      html = render(view)
      assert html =~ "100"
    end
  end

  describe "real-time updates" do
    test "chart updates every 5 seconds", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard")

      # Wait for auto-refresh
      Process.sleep(5100)

      # Should have triggered update
      assert_receive {:phoenix, :send_update, _}
    end
  end
end
```

---

### Example 3: OSINT Pipeline Tests

```bash
/test "Prismatic.OSINT.Enrichment.Pipeline"
```

**Generated Tests** include: - Unit tests for each pipeline stage - Integration tests for end-to-end
flow - Property tests for data transformations - Performance tests for throughput - Error handling
tests - Backpressure tests

---

## Test Types Generated

### 1. Unit Tests - Function-level testing - Happy path coverage - Error path coverage - Edge case
coverage - Setup/teardown helpers

### 2. Integration Tests - Cross-module interaction - External service integration - Database
integration - API endpoint testing - PubSub integration

### 3. Property-Based Tests - Data invariants - Round-trip properties - State machine properties -
Randomized input testing - Edge case discovery

### 4. Performance Tests - Throughput benchmarks - Latency measurements - Load testing - Stress
testing - Memory profiling

### 5. Contract Tests - Interface compliance - Behavior contracts - Protocol adherence - API
compatibility

---

## Test Quality Gates

Every generated test suite must pass:

```
GATE 1: COVERAGE
├── Line coverage ≥90%
├── Branch coverage ≥80%
├── Function coverage 100%
├── No untested critical paths
└── PASS/FAIL

GATE 2: COMPLETENESS
├── All public functions tested
├── Happy paths covered
├── Error paths covered
├── Edge cases covered
└── PASS/FAIL

GATE 3: TEST VALIDITY
├── All tests pass
├── No flaky tests
├── Proper assertions used
├── Descriptive test names
└── PASS/FAIL

GATE 4: PERFORMANCE
├── Tests run quickly (<5s for unit)
├── Performance tests included for critical paths
├── No memory leaks in tests
└── PASS/FAIL
```

---

## Deliverable Structure

```
test-deliverable-[scope]-[timestamp]/
├── unit/
│   ├── module1_test.exs
│   ├── module2_test.exs
│   └── module3_test.exs
├── integration/
│   ├── api_integration_test.exs
│   ├── database_integration_test.exs
│   └── pubsub_integration_test.exs
├── property/
│   ├── data_properties_test.exs
│   └── state_machine_test.exs
├── performance/
│   ├── throughput_test.exs
│   ├── latency_test.exs
│   └── load_test.exs
├── support/
│   ├── test_helpers.ex
│   ├── data_generators.ex
│   └── fixtures/
├── coverage/
│   ├── coverage-summary.txt
│   └── coverage-detailed.html
└── TEST-SUMMARY.md
```

---

## Test Summary Report

```markdown
# 🧪 Test Generation Summary: [Scope]

## Coverage Achieved
- **Line Coverage**: 95.2%
- **Branch Coverage**: 87.3%
- **Function Coverage**: 100%

## Tests Generated
- **Unit Tests**: 42 tests
- **Integration Tests**: 8 tests
- **Property Tests**: 12 tests
- **Performance Tests**: 3 tests
- **Total**: 65 tests

## Test Results
✅ All tests passing (65/65)
✅ No flaky tests detected
✅ Average test time: 0.03s per test
✅ Total suite time: 2.1s

## Edge Cases Covered
1. [Edge case 1]
2. [Edge case 2]
3. [Edge case 3]

## Performance Benchmarks
- Operation throughput: 10K ops/sec
- Average latency: 0.1ms
- P99 latency: 2.5ms

## Recommendations
- [Recommendation 1]
- [Recommendation 2]
```

---

## Test Data Generators

Auto-generated data generators using StreamData:

```elixir
defmodule TestDataGenerators do
  use PropCheck

  def valid_storage_key do
    oneof([binary(), atom(), integer()])
  end

  def storage_value do
    oneof([
      binary(),
      integer(),
      float(),
      boolean(),
      list(term()),
      map(atom(), term())
    ])
  end

  def storage_options do
    list_of(
      oneof([
        {:ttl, pos_integer()},
        {:metadata, map(atom(), binary())},
        {:priority, integer(1, 10)}
      ])
    )
  end
end
```

---

## Performance

- **Code Analysis**: 1-2s (identify testable units) - **Agent Discovery**: <500ms (QA + domain
experts) - **Test Generation**: 3-10s (unit + integration + property tests) - **Coverage Analysis**:
1-2s (identify gaps) - **Test Execution**: 2-5s (run generated tests) - **Total**: 7-20s for
complete test suite

---

## Related Commands

- `/test` → `/code` (test-driven development) - `/code` → `/test` (implement then test) -
`/refactor` → `/test` (ensure tests pass after refactor) - `/fix` → `/test` (add regression tests
after fix)

---

## Configuration

**Customize via flags**:

```bash
/test "module" --coverage=95 --types=unit,integration --property-tests=true
```

**Flags**: - `--coverage=N` - Target coverage percentage (default: 90) -
`--types=[unit|integration|property|performance|all]` - Test types - `--property-tests` - Include
property-based tests - `--performance` - Include performance benchmarks - `--fast` - Skip slow
tests, focus on unit tests

---

## Tips for Best Results

1. **Specific Scope**: Target specific modules or apps 2. **Clean Code**: Ensure code compiles
before generating tests 3. **Review Tests**: Always review generated tests for correctness 4. **Run
Tests**: Execute test suite to validate 5. **Iterate**: Add custom tests for domain-specific edge
cases

**Good Examples**:

```bash
/test "apps/prismatic_storage_ets"
/test "PrismaticWeb.DashboardLive"
/test "Prismatic.OSINT.Enrichment --coverage=95 --property-tests=true"
```

---

**Command Status**: ✅ Active **Version**: 1.0.0 **Last Updated**: 2025-10-02

---

**Migration Information**: - **Source**: .claude/commands/test.md - **Migrated**:
2025-11-13T20:33:00.133350Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
