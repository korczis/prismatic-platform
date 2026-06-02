# OSINT Integration Test Guide

**Version**: 1.0  
**Created**: 2026-06-02  
**Test Categories**: 15 Integration + 10 E2E Playwright + 4 Cross-Component validation suites

---

## Overview

This guide documents the comprehensive integration test strategy for the Prismatic OSINT infrastructure (Phases ALPHA through DELTA). The test suite validates all component boundaries, data flows, and error handling across the OSINT execution pipeline.

## Test Organization

### 1. Integration Tests (5 files, 15 scenarios)

Located in `apps/prismatic_osint_core/test/integration/`:

#### `registry_executor_integration_test.exs` (Scenarios 1-3)

**Boundary**: Registry ↔ Executor

- **Scenario 1**: `tool_not_found` → execute returns error, no run created
  - Validates: Non-existent tool lookup
  - Expected: Error response + zero runs in storage
  
- **Scenario 2**: Stale tool config (module unloaded) → execute returns error
  - Validates: Module unloading during execution
  - Expected: Execution failure recorded in ToolRunStore
  
- **Scenario 3**: Concurrent refresh + execution → no TOCTOU race
  - Validates: Race condition immunity
  - Expected: Concurrent operations complete successfully

#### `executor_storage_integration_test.exs` (Scenarios 4-6)

**Boundary**: Executor ↔ Storage

- **Scenario 4**: ETS overflow (101 runs) → LRU eviction with persistence
  - Validates: Memory management
  - Expected: ETS size ≤ limit, runs still accessible via store
  
- **Scenario 5**: PostgreSQL unavailable → execution succeeds in ETS
  - Validates: Degradation without PG
  - Expected: Runs stored in ETS, fallback behavior
  
- **Scenario 6**: Concurrent updates → status monotonic advance
  - Validates: Status consistency
  - Expected: Final status never regresses

#### `storage_dashboard_integration_test.exs` (Scenarios 7-9)

**Boundary**: Storage ↔ Dashboard

- **Scenario 7**: LiveView subscribes → receives `:started`, `:completed`
  - Validates: PubSub event ordering
  - Expected: Events received in sequence
  
- **Scenario 8**: Circuit open during execution → error reaches LiveView
  - Validates: Error propagation
  - Expected: Error status accessible via run store
  
- **Scenario 9**: PubSub restart mid-execution → ETS state correct
  - Validates: Resilience
  - Expected: Execution completes, state consistent

#### `circuit_breaker_state_machine_test.exs` (Scenarios 12-13)

**Component**: Circuit Breaker State Machine

- **Scenario 12**: Open circuit path (5 failures + 6th call)
  - Validates: Failure threshold detection
  - Expected: Circuit returns `:circuit_open`
  
- **Scenario 13**: Recovery (open → wait → half-open → closed)
  - Validates: State transitions
  - Expected: Circuit transitions through all states

#### `health_correlation_test.exs` (Scenarios 14-15)

**Component**: Health Status Correlation

- **Scenario 14**: Unhealthy tool → visible without affecting others
  - Validates: Isolation
  - Expected: Unhealthy tool fails, others succeed
  
- **Scenario 15**: Registry.ready? false → execute handles gracefully
  - Validates: Startup race conditions
  - Expected: Delayed tools eventually available

### 2. Cross-Component Validation Tests (4 files)

Located in `apps/prismatic_osint_core/test/cross_component/`:

#### `pubsub_topic_audit_test.exs`

**Purpose**: Verify PubSub topic naming and usage patterns

- Confirms `osint:*` topic usage
- Verifies no `epistemic_run:*` leakage
- Validates topic naming conventions
- Checks registry broadcast topics

**Key Assertions**:
```elixir
# Correct topic format
Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:run:#{run_id}")
Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:execution")
Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:tool_registry")

# Incorrect (legacy) topics should NOT appear
# "epistemic_run:#{run_id}"  ← NEVER USE
# "investigation:execution"   ← NEVER USE
```

#### `ets_lifecycle_test.exs`

**Purpose**: Validate ETS table creation, usage, and cleanup

**Tables Monitored**:
- `:osint_tools` - Tool metadata (3-tuple format)
- `:osint_runs` - Execution history (LRU managed)
- `:osint_search` - Full-text search index
- `:osint_categories` - Category index

**Lifecycle Phases**:
1. **Startup**: All tables created with `read_concurrency: true`
2. **Operations**: Concurrent read/write without contention
3. **Cleanup**: LRU eviction of old runs, table persistence across restarts
4. **Shutdown**: Safe teardown without data loss

#### `supervision_tree_validation_test.exs`

**Purpose**: Verify supervision hierarchy and process management

**Required Services**:
- `PrismaticOsintCore.ToolRegistry` - Tool metadata and registry
- `PrismaticOsintCore.ToolRunStore` - Execution history
- `PrismaticOsintCore.PerformanceMonitor` - Telemetry and metrics
- `PrismaticOsintCore.TaskSupervisor` - Async execution tasks

**Validations**:
- All services are supervised and restartable
- No duplicate supervision entries
- Cross-service communication works
- Restart behavior is consistent

#### `circuit_breaker_metrics_integration_test.exs` (Future)

**Purpose**: Validate circuit breaker integration with PerformanceMonitor

**Metrics Tracked**:
- Circuit state transitions
- Failure counts per tool
- Recovery success rates
- Half-open state tests

### 3. E2E Playwright Tests (1 file, 10 scenarios)

Located in `e2e-playwright/tests/osint-monitoring.spec.ts`

**Test Categories**:

1. **Page Load & Discovery** - Toolbox navigation
2. **Search & Filtering** - Category and text filtering
3. **Form & Execution** - Dynamic form generation
4. **Real-Time Updates** - WebSocket/LiveView streaming
5. **Run History** - Execution record display
6. **Dashboard** - Monitoring dashboard rendering
7. **Error Handling** - Validation and API errors
8. **Result Viewer** - JSON formatting and display
9. **Responsive Design** - Mobile/tablet viewports
10. **Navigation** - Route transitions

---

## Test Execution

### Running All Integration Tests

```bash
# Run all integration tests
mix test apps/prismatic_osint_core/test/integration/

# Run specific suite
mix test apps/prismatic_osint_core/test/integration/registry_executor_integration_test.exs

# With coverage
mix test apps/prismatic_osint_core/test/integration/ --cover
```

### Running Cross-Component Tests

```bash
# All cross-component tests
mix test apps/prismatic_osint_core/test/cross_component/

# PubSub audit only
mix test apps/prismatic_osint_core/test/cross_component/pubsub_topic_audit_test.exs
```

### Running E2E Playwright Tests

```bash
# All E2E tests
cd e2e-playwright
npm test -- osint-monitoring.spec.ts

# Specific test
npx playwright test osint-monitoring.spec.ts -g "Toolbox page load"

# With UI mode
npx playwright test osint-monitoring.spec.ts --ui

# Debug mode
npx playwright test osint-monitoring.spec.ts --debug
```

### Quick Validation

```bash
# All OSINT core tests (unit + integration + cross-component)
mix test apps/prismatic_osint_core/test/

# With strict warnings
mix test apps/prismatic_osint_core/test/ --warnings-as-errors

# Concurrency check (find race conditions)
mix test apps/prismatic_osint_core/test/ --max-cases 50
```

---

## Test Failure Handling

### Integration Test Failures

When an integration test fails:

1. **Identify the boundary**: Check which component pair failed
   - Registry ↔ Executor: Check tool lookup and execution
   - Executor ↔ Storage: Check ETS and persistence
   - Storage ↔ Dashboard: Check PubSub subscriptions

2. **Review the scenario**: Each scenario is documented with expected behavior

3. **Check logs**: 
   ```bash
   # View logs for failed test
   tail -f tmp/logs/test.log
   
   # Search for errors
   grep -i "error\|failed" tmp/logs/test.log
   ```

4. **Run in isolation**:
   ```bash
   # Run single scenario
   mix test apps/prismatic_osint_core/test/integration/registry_executor_integration_test.exs:RegistryExecutorIntegrationTest."Scenario 1"
   ```

5. **Fix and re-test**:
   ```bash
   # After fix, re-run
   mix test apps/prismatic_osint_core/test/integration/
   ```

### E2E Test Failures

When Playwright tests fail:

1. **Enable debug mode**: Use `--debug` to step through
2. **Capture screenshots**: Tests auto-capture on failure in `e2e-playwright/test-results/`
3. **Check page state**: Use browser DevTools to inspect elements
4. **Verify selectors**: Update test selectors if DOM changed

```bash
# Debug mode with UI
npx playwright test osint-monitoring.spec.ts --debug --ui

# Generate report
npx playwright test osint-monitoring.spec.ts --reporter=html

# View report
npx playwright show-report
```

---

## Quality Gates

### Coverage Targets

```
Component           Target    Current
────────────────────────────────────
Registry            100%      Tracked
Executor            100%      Tracked  
Storage             100%      Tracked
PerformanceMonitor  100%      Achieved
Dashboard           90%       Tracked
Deployment Tasks    80%       Tracked
Doctrine Modules    85%       Tracked
```

### Regression Test Protocol

Every `fix()` commit requires:

1. **Test file matching scope**:
   ```bash
   fix(osint): ...
   → test/osint/*_test.exs or
   → apps/*/test/*_test.exs
   ```

2. **Test must fail on original code**:
   ```bash
   git stash
   mix test path/to/test.exs  # Should FAIL
   git stash pop
   mix test path/to/test.exs  # Should PASS
   ```

3. **Test documents the regression**:
   ```elixir
   test "tool execution with nonexistent tool returns error, not crash" do
     # Regression: Previously would crash without error handling
     result = ToolExecutor.execute("nonexistent", %{query: "test"}, %{})
     assert {:error, :tool_not_found} = result
   end
   ```

### Pre-Commit Validation

All tests must pass before commit:

```bash
# Run full test suite
mix test

# Check code quality
mix credo --strict

# Validate formatting
mix format --check-formatted

# Run doctrine checks
mix check.doctrines
```

---

## Continuous Integration

### CI Pipeline Integration

Tests are automatically run on:

1. **Pull Requests**: All suites (unit + integration + E2E)
2. **Main Branch**: Nightly + on-commit (fast path)
3. **Staging Deploy**: Full validation before deployment
4. **Production Deploy**: Smoke tests + monitoring

### Test Sharding

For faster CI:

```bash
# Run 4 shards in parallel
mix test --failed
mix test apps/prismatic_osint_core/test/integration/ --shard 1:4
mix test apps/prismatic_osint_core/test/integration/ --shard 2:4
mix test apps/prismatic_osint_core/test/integration/ --shard 3:4
mix test apps/prismatic_osint_core/test/integration/ --shard 4:4
```

---

## Debugging Tests

### Enabling Verbose Output

```bash
# Show all assertions
mix test --verbose

# Show telemetry events
export DEBUG=prismatic_osint
mix test

# Show ETS operations
mix test --trace
```

### Adding Debug Prints

```elixir
test "debug example" do
  IO.inspect("Starting test")
  
  {:ok, run_id} = ToolExecutor.execute("test-tool", %{query: "debug"}, %{})
  IO.inspect(run_id, label: "Run ID")
  
  {:ok, run} = ToolRunStore.get_run(run_id)
  IO.inspect(run, pretty: true, label: "Run Details")
end
```

### Interacting with Tests

```bash
# Start IEx with test environment
iex -S mix test --no-start

# Or use interactive breakpoints
iex> ToolRegistry.list_tools()
iex> ToolRunStore.list_runs()
iex> :ets.tab2list(:osint_runs)
```

---

## Test Maintenance

### When to Update Tests

1. **API changes**: Update test assertions
2. **New scenarios**: Add to appropriate suite
3. **Bug fixes**: Add regression test
4. **Performance improvements**: Update timing expectations

### Test Organization Best Practices

```elixir
# Group related tests
describe "Registry ↔ Executor boundary" do
  test "scenario 1: ..." do
    # Clear setup/teardown
    # Single responsibility
    # Meaningful assertions
  end
end

# Use factories for mock tools
defmodule __MODULE__.MockValidSource do
  use PrismaticOsintCore.Tool
  register_tool(%{...})
  @impl true
  def search(query, _opts), do: {:ok, %{...}}
end
```

---

## Future Enhancements

### Planned Test Additions

- [ ] Circuit breaker + PerformanceMonitor metrics correlation
- [ ] Chaos engineering tests (failures, latency injection)
- [ ] Load testing (concurrent execution scaling)
- [ ] Security tests (input validation, auth boundaries)
- [ ] Performance benchmarks (execution time SLAs)

### Continuous Improvement

- Monitor test flakiness (target: 0%)
- Track coverage evolution
- Analyze failure patterns
- Optimize execution time

---

## Support

**Questions?** See [Core Platform Module](.claude/modules/core/core-platform.md)

**Bug reports?** File issue in [GitHub Issues](https://github.com/korczis/prismatic-platform/issues)

**Contributions?** Follow regression test protocol above

---

**Built with precision. Tested for resilience. Ready for production.**

*Last Updated: 2026-06-02*
