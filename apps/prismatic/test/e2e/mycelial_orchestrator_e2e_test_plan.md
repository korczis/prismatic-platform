# Mycelial Orchestrator Integration - E2E Test Plan

**Date**: November 1, 2025
**Phase**: Week 3 - Enhancement & Testing
**Status**: In Progress
**Priority**: P0 - Critical for Production Deployment

---

## Overview

Comprehensive end-to-end test suite to verify that all 17 orchestrators correctly emit lifecycle events through `Prismatic.Runtime.Adapter` and that the mycelial event spine (Runtime.Coordinator, ReplayManager, Telemetry) correctly processes these events.

---

## Test Objectives

### Primary Objectives

1. **Event Emission Verification**: Confirm all 17 orchestrators emit correct lifecycle events
2. **Event Reception Verification**: Verify Runtime.Coordinator receives all emitted events
3. **Event Sourcing Verification**: Confirm ReplayManager captures events for replay
4. **Data Integrity Verification**: Validate event payload structure and content
5. **Performance Verification**: Ensure acceptable throughput and latency

### Secondary Objectives

6. **Error Handling**: Test failure scenarios and error propagation
7. **Concurrency**: Verify correct behavior under concurrent orchestrator execution
8. **Idempotency**: Ensure event emission doesn't cause side effects
9. **Integration**: Confirm proper integration with PubSub and telemetry systems

---

## Test Architecture

### Test Levels

```
┌─────────────────────────────────────────────────────────────┐
│                    E2E Test Suite                            │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  Level 1: Individual Orchestrator Tests                     │
│  ├── Test each orchestrator in isolation                    │
│  ├── Verify event emission (step_enqueued, started, etc.)   │
│  └── Validate event payload structure                       │
│                                                              │
│  Level 2: Runtime.Coordinator Integration Tests             │
│  ├── Test event reception via PubSub                        │
│  ├── Verify event processing and state updates              │
│  └── Test coordinator aggregation logic                     │
│                                                              │
│  Level 3: ReplayManager Integration Tests                   │
│  ├── Test event sourcing and persistence                    │
│  ├── Verify replay functionality                            │
│  └── Test timeline reconstruction                           │
│                                                              │
│  Level 4: End-to-End Workflow Tests                         │
│  ├── Test complete workflows across multiple orchestrators  │
│  ├── Verify cascading event propagation                     │
│  └── Test real-world scenarios                              │
│                                                              │
│  Level 5: Performance & Load Tests                          │
│  ├── Measure event throughput (events/second)               │
│  ├── Measure end-to-end latency (emission → processing)     │
│  └── Test under concurrent load                             │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### Test Infrastructure

**Components**:
1. **Test Helpers**: Common utilities for event assertion and orchestrator testing
2. **Event Capture**: PubSub event capturing for verification
3. **Mock Services**: Mock external dependencies (databases, APIs, etc.)
4. **Performance Profiler**: Timing and throughput measurement
5. **Test Fixtures**: Reusable test data and scenarios

---

## Test Patterns

### Pattern 1: Basic Event Emission Test

**Purpose**: Verify orchestrator emits expected lifecycle events

**Template**:
```elixir
defmodule Prismatic.MyOrchestratorE2ETest do
  use Prismatic.E2ECase

  alias Prismatic.Runtime.Coordinator

  test "emits complete lifecycle events for successful execution" do
    # Setup: Subscribe to runtime events
    :ok = subscribe_to_runtime_events()

    # Execute: Trigger orchestrator operation
    {:ok, result} = MyOrchestrator.execute(valid_params())

    # Assert: Verify event sequence
    assert_receive_event(:step_enqueued, fn event ->
      assert event.run_id != nil
      assert event.agent_module == :my_orchestrator
      assert is_map(event.metadata)
    end)

    assert_receive_event(:step_started, fn event ->
      assert event.run_id != nil
    end)

    assert_receive_event(:step_finished, fn event ->
      assert event.status == "ok"
      assert event.duration > 0
    end)

    # Verify: No unexpected events
    refute_receive_event(timeout: 100)
  end
end
```

### Pattern 2: Error Scenario Test

**Purpose**: Verify orchestrator emits step_failed on errors

**Template**:
```elixir
test "emits step_failed event on execution error" do
  :ok = subscribe_to_runtime_events()

  # Execute with invalid params to trigger error
  {:error, _reason} = MyOrchestrator.execute(invalid_params())

  # Assert: Should receive enqueued, started, then failed
  assert_receive_event(:step_enqueued)
  assert_receive_event(:step_started)
  assert_receive_event(:step_failed, fn event ->
    assert is_binary(event.error)
    assert is_map(event.metadata)
  end)
end
```

### Pattern 3: Runtime.Coordinator Integration Test

**Purpose**: Verify Runtime.Coordinator receives and processes events

**Template**:
```elixir
test "Runtime.Coordinator receives and processes orchestrator events" do
  # Get initial coordinator state
  {:ok, initial_state} = Coordinator.get_state()

  # Execute orchestrator
  {:ok, _result} = MyOrchestrator.execute(valid_params())

  # Wait for event processing
  :timer.sleep(100)

  # Get updated coordinator state
  {:ok, updated_state} = Coordinator.get_state()

  # Assert: State should reflect orchestrator execution
  assert updated_state.total_events > initial_state.total_events
  assert Map.has_key?(updated_state.active_runs, run_id)
end
```

### Pattern 4: ReplayManager Integration Test

**Purpose**: Verify ReplayManager captures events for replay

**Template**:
```elixir
test "ReplayManager captures events for replay" do
  # Execute orchestrator
  {:ok, result} = MyOrchestrator.execute(valid_params())
  run_id = extract_run_id(result)

  # Wait for event sourcing
  :timer.sleep(100)

  # Query replay timeline
  {:ok, timeline} = ReplayManager.get_timeline(run_id)

  # Assert: Timeline should contain all lifecycle events
  assert length(timeline) >= 3  # enqueued, started, finished
  assert Enum.any?(timeline, &(&1.event_type == :step_enqueued))
  assert Enum.any?(timeline, &(&1.event_type == :step_started))
  assert Enum.any?(timeline, &(&1.event_type == :step_finished))

  # Verify chronological ordering
  assert timeline == Enum.sort_by(timeline, & &1.timestamp)
end
```

### Pattern 5: Performance Benchmark Test

**Purpose**: Measure event throughput and latency

**Template**:
```elixir
test "measures event emission throughput" do
  # Warm-up
  MyOrchestrator.execute(valid_params())

  # Benchmark
  {duration_micros, results} = :timer.tc(fn ->
    Enum.map(1..100, fn _ ->
      MyOrchestrator.execute(valid_params())
    end)
  end)

  # Calculate metrics
  duration_ms = duration_micros / 1000
  throughput = 100 / (duration_ms / 1000)  # operations per second
  avg_latency = duration_ms / 100

  # Assert: Performance targets
  assert throughput > 10, "Throughput: #{throughput} ops/sec (target: >10)"
  assert avg_latency < 1000, "Avg latency: #{avg_latency}ms (target: <1000ms)"
end
```

---

## Test Coverage Matrix

| # | Orchestrator | Level 1 | Level 2 | Level 3 | Level 4 | Level 5 | Priority |
|---|-------------|---------|---------|---------|---------|---------|----------|
| 1 | Societies | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | High |
| 2 | Investigation | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | High |
| 3 | OSINT.Investigation | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | High |
| 4 | PropertyIntelligence | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | Medium |
| 5 | CzechLegal | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | Medium |
| 6 | OSINT | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | High |
| 7 | Crawler | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | Medium |
| 8 | AgentCoordination | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | High |
| 9 | TacticalOps | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | Medium |
| 10 | LLM | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | High |
| 11 | Blackboard | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | Medium |
| 12 | Storage | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | Medium |
| 13 | Email | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | Low |
| 14 | MCP | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | High |
| 15 | Validation | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | High |
| 16 | ADR | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | High |
| 17 | Coordination | ⬜ | ⬜ | ⬜ | ⬜ | ⬜ | High |

**Legend**:
- ⬜ Not Started
- 🟡 In Progress
- ✅ Complete
- ❌ Blocked

---

## Test Scenarios

### Scenario 1: Single Orchestrator Lifecycle

**Orchestrators**: All 17
**Objective**: Verify basic event emission for each orchestrator

**Steps**:
1. Start orchestrator with valid parameters
2. Verify `step_enqueued` event emitted
3. Verify `step_started` event emitted
4. Verify `step_finished` event emitted
5. Verify event payloads are well-formed

**Success Criteria**:
- All 4 events emitted in correct order
- All events have required fields (run_id, step_id, metadata, agent_module, agent_id)
- No unexpected events emitted

### Scenario 2: Error Handling

**Orchestrators**: All 17
**Objective**: Verify error scenarios emit `step_failed` events

**Steps**:
1. Start orchestrator with invalid parameters (or trigger error condition)
2. Verify `step_enqueued` event emitted
3. Verify `step_started` event emitted
4. Verify `step_failed` event emitted with error details

**Success Criteria**:
- `step_failed` event emitted instead of `step_finished`
- Error message is descriptive
- Metadata includes failure reason

### Scenario 3: Concurrent Execution

**Orchestrators**: Societies, Investigation, MCP, Coordination
**Objective**: Verify correct behavior under concurrent orchestrator execution

**Steps**:
1. Start 10 orchestrators concurrently (same type)
2. Verify each orchestrator emits independent event streams
3. Verify no event crosstalk between orchestrators
4. Verify all orchestrators complete successfully

**Success Criteria**:
- Each orchestrator has unique run_id
- Events are correctly attributed to orchestrators
- No race conditions or deadlocks

### Scenario 4: Multi-Orchestrator Workflow

**Orchestrators**: Investigation → OSINT → Analysis pipeline
**Objective**: Verify event propagation across orchestrator boundaries

**Steps**:
1. Start Investigation orchestrator
2. Investigation triggers OSINT orchestrator
3. OSINT results trigger Analysis orchestrator
4. Verify complete event timeline

**Success Criteria**:
- All 3 orchestrators emit complete lifecycle events
- Events are chronologically ordered
- Relationships between orchestrators are traceable
- ReplayManager captures complete workflow

### Scenario 5: High-Throughput Load Test

**Orchestrators**: All 17 (rotated)
**Objective**: Measure system performance under load

**Steps**:
1. Execute 1000 orchestrator operations (mixed types)
2. Measure event emission throughput (events/second)
3. Measure end-to-end latency (emission → coordinator processing)
4. Monitor system resources (CPU, memory, message queue depth)

**Success Criteria**:
- Throughput > 100 events/second
- P95 latency < 100ms
- P99 latency < 500ms
- No message queue saturation
- No memory leaks

---

## Test Data & Fixtures

### Fixture 1: Valid Orchestrator Parameters

**Purpose**: Standard valid parameters for each orchestrator type

**Location**: `test/fixtures/orchestrator_params.ex`

**Example**:
```elixir
defmodule Prismatic.Fixtures.OrchestratorParams do
  def societies_params do
    %{
      society_id: "test-society-#{:rand.uniform(10000)}",
      agents: ["agent1", "agent2", "agent3"],
      coordination_mode: :collaborative,
      timeout: 30_000
    }
  end

  def investigation_params do
    %{
      target: "example.com",
      depth: 2,
      include_subdomains: true,
      timeout: 60_000
    }
  end

  # ... more fixtures for each orchestrator
end
```

### Fixture 2: Invalid Parameters (Error Scenarios)

**Purpose**: Parameters that trigger validation or execution errors

**Example**:
```elixir
def invalid_societies_params do
  %{
    society_id: nil,  # Missing required field
    agents: [],       # Empty agents list
    timeout: -1       # Invalid timeout
  }
end
```

### Fixture 3: Mock External Services

**Purpose**: Mock responses for external dependencies

**Example**:
```elixir
defmodule Prismatic.Mocks.ExternalServices do
  def mock_database_response do
    {:ok, %{rows: [], count: 0}}
  end

  def mock_api_response do
    {:ok, %{status: 200, body: "{}"}}
  end
end
```

---

## Test Infrastructure Requirements

### 1. Event Capture Helper

**File**: `test/support/event_capture_helper.ex`

**Responsibilities**:
- Subscribe to PubSub runtime events
- Capture events in process mailbox
- Provide assertion helpers for event verification
- Timeout handling for async events

### 2. Orchestrator Test Case

**File**: `test/support/orchestrator_case.ex`

**Responsibilities**:
- Set up test environment for orchestrator testing
- Start necessary supervision trees
- Provide common fixtures and helpers
- Clean up after tests

### 3. Performance Profiler

**File**: `test/support/performance_profiler.ex`

**Responsibilities**:
- Measure execution time and throughput
- Collect system metrics (CPU, memory)
- Generate performance reports
- Compare against baseline metrics

### 4. Replay Verification Helper

**File**: `test/support/replay_verification_helper.ex`

**Responsibilities**:
- Query ReplayManager timeline
- Verify event ordering and completeness
- Test replay functionality
- Validate event sourcing integrity

---

## Metrics & Success Criteria

### Coverage Metrics

- **Orchestrator Coverage**: 100% (17/17 orchestrators tested)
- **Test Level Coverage**: 100% (all 5 test levels for each orchestrator)
- **Scenario Coverage**: 100% (all defined scenarios executed)
- **Code Coverage**: >90% for orchestrator event emission code paths

### Performance Metrics

- **Event Throughput**: >100 events/second (target: 500/sec)
- **P50 Latency**: <50ms (emission → coordinator processing)
- **P95 Latency**: <100ms
- **P99 Latency**: <500ms
- **Memory Growth**: <10MB per 1000 operations

### Quality Metrics

- **Test Pass Rate**: 100% (all tests passing)
- **Flakiness**: <1% (tests should be deterministic)
- **Execution Time**: <5 minutes for full suite
- **Maintainability**: Clear, documented test patterns

---

## Implementation Phases

### Phase 1: Infrastructure Setup (Day 1, 4 hours)

- [ ] Create test support files (event capture, orchestrator case, etc.)
- [ ] Set up fixtures and test data
- [ ] Create test helper modules
- [ ] Verify test infrastructure with one orchestrator

### Phase 2: Level 1 Tests (Day 1-2, 8 hours)

- [ ] Implement Level 1 tests for high-priority orchestrators (8)
- [ ] Implement Level 1 tests for medium-priority orchestrators (6)
- [ ] Implement Level 1 tests for low-priority orchestrators (3)

### Phase 3: Level 2-3 Tests (Day 2, 4 hours)

- [ ] Implement Runtime.Coordinator integration tests (Level 2)
- [ ] Implement ReplayManager integration tests (Level 3)
- [ ] Verify end-to-end event flow

### Phase 4: Level 4 Tests (Day 2-3, 4 hours)

- [ ] Implement multi-orchestrator workflow tests
- [ ] Test real-world scenarios
- [ ] Verify cascading event propagation

### Phase 5: Level 5 Tests (Day 3, 4 hours)

- [ ] Implement performance benchmarks
- [ ] Run load tests
- [ ] Generate performance reports
- [ ] Identify and address bottlenecks

### Phase 6: Documentation (Day 3, 2 hours)

- [ ] Document test patterns and best practices
- [ ] Create troubleshooting guide
- [ ] Document performance baseline
- [ ] Update E2E test plan with results

**Total Estimated Effort**: 3 days (26 hours)

---

## Risks & Mitigation

### Risk 1: Test Flakiness Due to Async Events

**Impact**: High
**Probability**: Medium
**Mitigation**:
- Use explicit event capture with timeouts
- Implement retry logic for async assertions
- Use deterministic test data
- Mock time-dependent operations

### Risk 2: Performance Test Variability

**Impact**: Medium
**Probability**: High
**Mitigation**:
- Run warm-up iterations before measurements
- Use statistical aggregation (median, percentiles)
- Control for external factors (system load)
- Establish baseline with multiple runs

### Risk 3: Mock Drift from Real Services

**Impact**: Medium
**Probability**: Medium
**Mitigation**:
- Periodically verify mocks against real services
- Use contract testing where possible
- Document mock assumptions
- Run integration tests against real services

### Risk 4: Test Suite Execution Time

**Impact**: Low
**Probability**: Medium
**Mitigation**:
- Parallelize test execution where possible
- Use test tags for selective execution
- Optimize slow tests
- Run full suite in CI only

---

## Success Criteria

This E2E test plan is considered successful when:

1. ✅ All 17 orchestrators have complete test coverage (Levels 1-5)
2. ✅ All tests pass with 100% success rate
3. ✅ Test execution completes in <5 minutes
4. ✅ Performance metrics meet or exceed targets
5. ✅ ReplayManager successfully captures all events
6. ✅ Runtime.Coordinator correctly processes all events
7. ✅ Documentation is complete and clear
8. ✅ CI/CD pipeline includes E2E tests

---

## Related Documentation

- [Mycelial Integration Progress](../../docs/MYCELIAL_ORCHESTRATOR_INTEGRATION_PROGRESS.md)
- [Session Context: Orchestrator Completion](../../.claude/session-context/2025-11-01-mycelial-orchestrator-completion-session.md)
- [Runtime.Adapter API](../../apps/prismatic/lib/prismatic/runtime/adapter.ex)
- [Runtime.Coordinator](../../apps/prismatic/lib/prismatic/runtime/coordinator.ex)
- [ReplayManager](../../apps/prismatic/lib/prismatic/runtime/replay_manager.ex)

---

*Generated by: Claude Code (Elixir Core Specialist)*
*Date: November 1, 2025*
*Status: Week 3 - Enhancement Phase*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
