---
name: test
description: Intelligent test generation with high coverage, edge case detection, and comprehensive test suite creation
argument-hint: [SCOPE]
allowed-tools: Task, Read, Grep, Glob, Write, Edit, Bash
version: 1.0.0
category: developer-experience
classification: TESTING & QUALITY ASSURANCE
operational-authority: Multi-Agent Test Generation + Coverage Analysis
mission-type: Comprehensive Test Suite Creation with ≥90% Coverage
auto-routing: INTELLIGENT EXPERT DISCOVERY
output: UNIT TESTS + INTEGRATION TESTS + PROPERTY TESTS + COVERAGE REPORT
requires-user-input: false
interactive: false
estimated-duration: 3-8 minutes
success-metrics: ≥90% test coverage, all edge cases covered, property tests included
quality-gates: Test validity, coverage threshold, edge case detection, performance tests
---

## Core Workflow

When `/test` is invoked with "$ARGS" (a module name, file path, or description):

### Step 1: Identify Target
- Parse $ARGS to determine what to test
- If a module name: find the source file with Glob
- If a file path: read it directly
- If a description: search for relevant modules with Grep

### Step 2: Read the Source
- Read the target module's source code
- Identify all public functions (def, not defp)
- Note @spec types, @doc examples, and edge cases

### Step 3: Find Existing Tests
- Check for existing test file at the conventional path (test/app_name/module_name_test.exs)
- If exists, read it to understand current coverage and avoid duplicates

### Step 4: Generate Tests
- For each untested public function, generate ExUnit test cases:
  - Happy path (valid inputs -> expected output)
  - Edge cases (nil, empty list, empty string, boundary values)
  - Error cases (invalid inputs -> expected error tuple)
- Use `describe "function_name/arity" do` blocks
- Follow project patterns: `use ExUnit.Case, async: true` when no shared state

### Step 5: Write & Verify
- Write the test file (create new or append to existing)
- Run `mix test <test_file>` to verify all tests pass
- If tests fail, fix them (not the source code)

### Step 6: Report
Output: N tests generated, N passing, coverage of public functions.

---

### Example 2: LiveView Component Tests
```bash
/test "PrismaticWeb.DashboardLive"
```

**Agent Discovery**:
- `qa_testing_specialist` (test lead)
- `phoenix_liveview_specialist` (LiveView testing patterns)
- `frontend_dashboard_specialist` (dashboard behavior)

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

**Generated Tests** include:
- Unit tests for each pipeline stage
- Integration tests for end-to-end flow
- Property tests for data transformations
- Performance tests for throughput
- Error handling tests
- Backpressure tests

---

## Test Types Generated

### 1. Unit Tests
- Function-level testing
- Happy path coverage
- Error path coverage
- Edge case coverage
- Setup/teardown helpers

### 2. Integration Tests
- Cross-module interaction
- External service integration
- Database integration
- API endpoint testing
- PubSub integration

### 3. Property-Based Tests
- Data invariants
- Round-trip properties
- State machine properties
- Randomized input testing
- Edge case discovery

### 4. Performance Tests
- Throughput benchmarks
- Latency measurements
- Load testing
- Stress testing
- Memory profiling

### 5. Contract Tests
- Interface compliance
- Behavior contracts
- Protocol adherence
- API compatibility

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

- **Code Analysis**: 1-2s (identify testable units)
- **Agent Discovery**: <500ms (QA + domain experts)
- **Test Generation**: 3-10s (unit + integration + property tests)
- **Coverage Analysis**: 1-2s (identify gaps)
- **Test Execution**: 2-5s (run generated tests)
- **Total**: 7-20s for complete test suite

---

## Related Commands

- `/test` → `/code` (test-driven development)
- `/code` → `/test` (implement then test)
- `/refactor` → `/test` (ensure tests pass after refactor)
- `/fix` → `/test` (add regression tests after fix)

---

## Configuration

**Customize via flags**:
```bash
/test "module" --coverage=95 --types=unit,integration --property-tests=true
```

**Flags**:
- `--coverage=N` - Target coverage percentage (default: 90)
- `--types=[unit|integration|property|performance|all]` - Test types
- `--property-tests` - Include property-based tests
- `--performance` - Include performance benchmarks
- `--fast` - Skip slow tests, focus on unit tests

---

## Tips for Best Results

1. **Specific Scope**: Target specific modules or apps
2. **Clean Code**: Ensure code compiles before generating tests
3. **Review Tests**: Always review generated tests for correctness
4. **Run Tests**: Execute test suite to validate
5. **Iterate**: Add custom tests for domain-specific edge cases

**Good Examples**:
```bash
/test "apps/prismatic_storage_ets"
/test "PrismaticWeb.DashboardLive"
/test "Prismatic.OSINT.Enrichment --coverage=95 --property-tests=true"
```

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-02

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
