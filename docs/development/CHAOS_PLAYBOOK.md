# Chaos Engineering Playbook

**Prismatic Platform Resilience Testing Framework**

## Overview

This playbook documents the chaos testing scenarios for the Prismatic Platform, designed to verify system resilience under adverse conditions. All tests are deterministic, fast (<1s per scenario), and use no `Process.sleep` calls.

## Philosophy

> **"Let it crash"** - Erlang/OTP design philosophy

Our chaos tests verify that:
1. **Supervisors restart crashed processes** automatically
2. **Circuit breakers prevent cascading failures**
3. **Backpressure mechanisms** prevent resource exhaustion
4. **Timeout patterns** prevent deadlocks
5. **Telemetry events** provide observability during chaos

## Test Scenarios

### Scenario 1: Process Kill & Recovery

**Location**: `test/chaos/scenario_1_process_kill_recovery_test.exs`

**Objective**: Verify supervised processes restart automatically after crashes.

**Tests**:
- ✅ MCP Exec Server restart after kill
- ✅ RealtimeIntelligenceGenerator restart with state recovery
- ✅ DynamicSupervisor child restart (or isolation)
- ✅ Circuit breaker restart maintains configuration
- ✅ Registry re-registration after restart

**Expected Behavior**:
```elixir
# Kill process
Process.exit(pid, :kill)

# Supervisor restarts immediately (< 100ms)
new_pid = Process.whereis(ProcessName)
assert new_pid != pid
assert Process.alive?(new_pid)

# Process is functional
{:ok, state} = GenServer.call(new_pid, :get_state)
```

**Rollback**: If supervisor doesn't restart, check:
- Supervisor strategy (`:permanent` vs `:temporary`)
- Max restart intensity not exceeded
- Application supervision tree configuration

**Telemetry Events**:
- `[:prismatic, :process, :crash]` - Process terminated
- `[:prismatic, :process, :restart]` - Process restarted
- `[:prismatic, :supervisor, :child_started]` - New child started

---

### Scenario 2: Adapter Failure & Exponential Backoff

**Location**: `test/chaos/scenario_2_adapter_failure_backoff_test.exs`

**Objective**: Verify circuit breakers and exponential backoff prevent cascading failures.

**Tests**:
- ✅ Circuit breaker opens after failure threshold
- ✅ Circuit breaker half-opens after recovery timeout
- ✅ Circuit breaker closes after successful recovery
- ✅ Exponential backoff delays increase (100ms → 200ms → 400ms → 800ms)
- ✅ No timer explosion from burst failures

**Expected Behavior**:
```elixir
# Circuit breaker states
:closed -> :open (after N failures)
:open -> :half_open (after timeout)
:half_open -> :closed (after M successes)

# Exponential backoff
attempt 1: 100ms delay
attempt 2: 200ms delay
attempt 3: 400ms delay
attempt 4: 800ms delay
attempt 5: 1600ms delay (capped at max_delay)
```

**Configuration**:
```elixir
CircuitBreaker.start_link(
  failure_threshold: 5,      # Open after 5 failures
  recovery_timeout: 30_000,  # Try half-open after 30s
  success_threshold: 3       # Close after 3 successes
)
```

**Rollback**: If circuit breaker doesn't work:
- Check failure counting logic
- Verify timer scheduling for half-open transition
- Ensure state transitions are atomic

**Telemetry Events**:
- `[:prismatic, :circuit_breaker, :open]` - Circuit opened
- `[:prismatic, :circuit_breaker, :half_open]` - Testing recovery
- `[:prismatic, :circuit_breaker, :closed]` - Circuit closed

---

### Scenario 3: PubSub Deadlock Prevention

**Location**: `test/chaos/scenario_3_pubsub_deadlock_prevention_test.exs`

**Objective**: Verify slow consumers don't deadlock publishers or other consumers.

**Tests**:
- ✅ Slow consumer doesn't block publisher
- ✅ Message queue remains bounded
- ✅ Crashed consumer doesn't affect publisher
- ✅ Consumer timeout prevents indefinite blocking
- ✅ Task timeout unblocks blocking operations

**Expected Behavior**:
```elixir
# Publisher returns immediately
PubSub.broadcast(pubsub, topic, message)  # < 50ms

# Slow consumer processes in background
# Fast consumer not affected

# Bounded queue
{:message_queue_len, queue_len} = Process.info(pid, :message_queue_len)
assert queue_len < 1000  # Reasonable bound
```

**Timeout Patterns**:

**GenServer Timeout**:
```elixir
def init(state) do
  {:ok, state, timeout_ms}  # Timeout if no message
end

def handle_info(:timeout, state) do
  # Handle timeout
  {:noreply, state, timeout_ms}
end
```

**Task Timeout**:
```elixir
task = Task.async(fn -> blocking_operation() end)

result = try do
  Task.await(task, 5000)  # 5s timeout
catch
  :exit, {:timeout, _} ->
    Task.shutdown(task, :brutal_kill)
    {:error, :timeout}
end
```

**Rollback**: If deadlock occurs:
- Add GenServer timeout to idle consumers
- Wrap blocking operations in Task with timeout
- Implement message queue monitoring and shedding

**Telemetry Events**:
- `[:prismatic, :pubsub, :consumer_timeout]` - Consumer timed out
- `[:prismatic, :pubsub, :queue_full]` - Message queue full

---

### Scenario 4: Event Burst & Backpressure

**Location**: `test/chaos/scenario_4_event_burst_backpressure_test.exs`

**Objective**: Verify system handles event bursts without resource exhaustion.

**Tests**:
- ✅ Burst of 1000+ events doesn't crash consumer
- ✅ Message queues remain bounded
- ✅ Multiple consumers share load
- ✅ Bounded queue drops/rejects events when full
- ✅ Task.async_stream applies backpressure
- ✅ No timer explosion from burst

**Expected Behavior**:
```elixir
# Send burst
for i <- 1..1000 do
  PubSub.broadcast(pubsub, topic, {:event, i})
end

# Consumer processes with bounded queue
max_queue_size = 50

if queue_len >= max_queue_size do
  # Drop event (backpressure)
  {:error, :queue_full}
else
  # Queue event
  :ok
end
```

**Backpressure Mechanisms**:

**1. Bounded Queue with Drop**:
```elixir
if :queue.len(state.queue) < @max_queue_size do
  new_queue = :queue.in(event, state.queue)
  {:noreply, %{state | queue: new_queue}}
else
  # Drop event
  {:noreply, state}
end
```

**2. Task.async_stream with Concurrency Limit**:
```elixir
events
|> Task.async_stream(&process_event/1,
  max_concurrency: 10,  # Only 10 concurrent tasks
  timeout: 5000
)
|> Enum.to_list()
```

**3. GenStage Demand-Based**:
```elixir
# Producer sends only what consumer can handle
def handle_demand(demand, state) do
  events = fetch_events(demand)  # Fetch exactly 'demand' events
  {:noreply, events, state}
end
```

**Rollback**: If burst causes crash:
- Implement bounded queue with backpressure
- Add `max_concurrency` to parallel operations
- Monitor process memory and queue length
- Consider GenStage for producer-consumer patterns

**Telemetry Events**:
- `[:prismatic, :backpressure, :queue_full]` - Queue full
- `[:prismatic, :backpressure, :event_dropped]` - Event dropped
- `[:prismatic, :burst, :completed]` - Burst processed

---

### Scenario 5: Scheduler Resilience (Event-Driven Scheduling)

**Location**: `test/chaos/scheduler_resilience_test.exs`

**Objective**: Verify Support.Scheduler handles chaos without blocking or resource exhaustion.

**Tests**:
- ✅ Scheduled messages survive process death via message queue
- ✅ Supervised worker recovers and reschedules operations
- ✅ Rate limiting prevents memory exhaustion from attack (100 rapid requests)
- ✅ Rate limiting recovers after attack stops
- ✅ Exponential backoff prevents retry storm (gaps: 1s→2s→4s→8s→16s)
- ✅ Backoff cap prevents infinite delays (max 30s with jitter)
- ✅ Backoff jitter prevents thundering herd (variance in delays)
- ✅ Periodic timers can be cancelled cleanly
- ✅ Rate limit state cleanup works correctly
- ✅ ETS table survives process crashes
- ✅ High-concurrency scheduling (50 processes × 20 messages)
- ✅ Recovery time measurement (<30s for all scenarios)

**Expected Behavior**:
```elixir
# Process death: Messages lost without supervision
# Supervised worker: Rescheduling on restart

# Rate limiting: Throttled but not rejected
{:ok, ref} = Scheduler.schedule_with_rate_limit(self(), :request, :bucket, 100)

# Exponential backoff with jitter
attempt 0: ~1000ms (±250ms jitter)
attempt 1: ~2000ms (±500ms jitter)
attempt 2: ~4000ms (±1000ms jitter)
attempt 3: ~8000ms (±2000ms jitter)
attempt 4: capped at 30000ms (±7500ms jitter)
```

**Recovery Metrics**:
- Process restart: < 2 seconds
- Rate limit recovery: ~100ms (min_interval)
- Backoff total duration: Measured and validated
- Concurrency success rate: ≥95%

**Rollback**:
```elixir
# Clear stuck rate limit state
Support.Scheduler.clear_all_rate_limits()

# Cancel runaway periodic timers
{:ok, ref} = Scheduler.schedule_periodic(self(), :msg, 100)
Scheduler.cancel_periodic(ref)
```

**Telemetry Events**:
- `[:prismatic, :support, :scheduler, :timer_cancelled]`
- `[:prismatic, :support, :scheduler, :message_delivered]`
- `[:prismatic, :support, :scheduler, :process_died]`

---

### Scenario 6: AtomValidator Resilience (Memory Safety)

**Location**: `test/chaos/validator_resilience_test.exs`

**Objective**: Verify Support.AtomValidator prevents atom table exhaustion attacks.

**Tests**:
- ✅ Massive invalid atom attempts (10,000) don't create new atoms (<10 atoms)
- ✅ Concurrent atom validation attacks (50 processes × 100 attempts) safe
- ✅ Existing atom validation is fast and safe
- ✅ Large whitelist (1000 atoms) remains performant (<100ms for 1000 validations)
- ✅ Validation with misses remains performant
- ✅ Handles nil, non-string, non-atom input with type guards
- ✅ Empty whitelist rejects all inputs
- ✅ Very long strings (10KB) don't create atoms
- ✅ Special characters and XSS attempts safe
- ✅ Whitelist validation detects invalid configurations
- ✅ List validation efficient and fails fast
- ✅ Large list validation (100 items) without memory issues (<1MB increase)

**Expected Behavior**:
```elixir
# Attack defense
initial_atoms = :erlang.system_info(:atom_count)
# ... 10,000 invalid atom attempts ...
final_atoms = :erlang.system_info(:atom_count)
new_atoms = final_atoms - initial_atoms
assert new_atoms < 10  # CRITICAL: No atom leak

# Performance
avg_validation = 0.1ms  # Even with 1000-atom whitelist
throughput = 10,000 validations/sec

# Memory bounds
memory_increase < 1MB for 100-item list validation
```

**Security Thresholds**:
- **CRITICAL**: Atom count increase > 10 during attack
- **WARNING**: Validation time > 1ms average
- **ALERT**: Memory increase > 10MB during stress test

**Recovery**:
- **Time**: Immediate (stateless validation)
- **Action**: No recovery needed (stateless)
- **Escalation**: If atom count > 900,000, prepare for VM restart

**Rollback**:
```elixir
# No rollback needed - stateless
# If VM crashes due to atom exhaustion:
# 1. Restart VM (atom table resets)
# 2. Audit code for String.to_atom/1 usage
# 3. Deploy whitelist validation
```

**Telemetry Events**:
- `[:prismatic, :atom_validator, :attack_blocked]`
- `[:prismatic, :atom_validator, :validation_success]`
- `[:prismatic, :atom_validator, :memory_check]`

---

### Scenario 7: Quality Gates Resilience (Static Analysis)

**Location**: `test/chaos/quality_gates_resilience_test.exs`

**Objective**: Verify quality gate infrastructure handles file system chaos gracefully.

**Tests**:
- ✅ Quality gates handle missing files gracefully (no crash)
- ✅ Binary files skipped safely (no grep errors)
- ✅ Very large files (1MB) scanned within timeout (<5s)
- ✅ Multiple concurrent scans return consistent results
- ✅ Clear error reporting for invalid patterns
- ✅ Syntax errors in source files don't prevent pattern detection
- ✅ Deeply nested directories (20 levels) handled efficiently
- ✅ Many small files (100) scanned efficiently (<2s)
- ✅ Pre-commit hook handles staged file list correctly
- ✅ Pre-commit hook handles empty staged list gracefully

**Expected Behavior**:
```bash
# Handle missing files
grep -r "String.to_atom" /tmp/deleted_file
# Exit code 1 (no match) - not 2 (error)

# Handle large files
file_size: 1MB
scan_duration: <5s

# Concurrent scans
scans: 5 concurrent
results: identical violations found
consistency: 100%

# Pattern detection
String.to_atom: ✓ Found
Process.sleep: ✓ Found
Decimal in guard: ✓ Found
```

**Performance Metrics**:
- Large file scan: < 5s for 1MB file
- Many files: < 2s for 100 files
- Deep nesting: < 5s for 20-level depth
- Concurrent scans: Consistent results

**Recovery**:
- **Time**: Immediate (stateless grep)
- **Action**: No recovery needed
- **Rollback**: Reinstall pre-commit hooks if corrupted

**Rollback**:
```bash
# Reinstall pre-commit hooks
cp .githooks/pre-commit .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit

# Rebuild if mix tasks broken
mix deps.get
mix compile --force
```

**Telemetry Events**:
- `[:prismatic, :quality_gates, :scan_complete]`
- `[:prismatic, :quality_gates, :violation_found]`
- `[:prismatic, :quality_gates, :scan_error]`

---

### Scenario 8: Telemetry Resilience (Event Bursts)

**Location**: `test/chaos/telemetry_resilience_test.exs`

**Objective**: Verify telemetry system handles chaos without degradation or memory leaks.

**Tests**:
- ✅ Crashing handler doesn't affect other handlers (isolation)
- ✅ Multiple handler crashes (3 types) don't affect stable handlers
- ✅ Large event bursts (1000 events) delivered without drops (≥99%)
- ✅ Memory remains bounded during event storm (10,000 events, <50MB increase)
- ✅ Slow handler doesn't block event emission (<100ms emission time)
- ✅ Concurrent handler attach/detach thread-safe (50 processes)
- ✅ Concurrent events with same handler safe (100 processes × 10 events)
- ✅ Span handles function crashes and emits exception events
- ✅ Nested spans work correctly (outer + inner)
- ✅ Complete system resilience under mixed chaos (stable + slow + crashy handlers)

**Expected Behavior**:
```elixir
# Handler isolation
handler_1: crashes
handler_2: still receives events  # ✓ Isolated

# Event burst metrics
burst_size: 1000 events
delivery_rate: ≥99%
throughput: >1000 events/sec
memory_increase: <50MB

# Slow handler non-blocking
emit_duration: <100ms  # Fast emission
handler_duration: seconds  # Slow processing (doesn't block)

# Concurrent operations
processes: 50
operations: attach + emit + detach
success_rate: 100%
```

**Performance Targets**:
- Event delivery: ≥99% delivery rate
- Throughput: >1000 events/sec
- Memory: <50MB increase for 10k events
- Emission time: <100ms (non-blocking)

**Recovery**:
- **Time**: Immediate (handler crashes isolated)
- **Handler restart**: <100ms
- **Action**: Automatic handler isolation

**Rollback**:
```elixir
# Emergency handler cleanup
:telemetry.list_handlers([])
|> Enum.each(fn %{id: id} -> :telemetry.detach(id) end)

# Re-attach critical handlers only
PrismaticCore.Telemetry.attach_essential_handlers()
```

**Telemetry Events** (meta):
- `[:prismatic, :telemetry, :handler_crash]`
- `[:prismatic, :telemetry, :event_dropped]`
- `[:prismatic, :telemetry, :memory_warning]`

---

## Running Chaos Tests

### Run All Scenarios

```bash
# Run all chaos tests
mix test test/chaos/

# Run with detailed output
mix test test/chaos/ --trace

# Run specific scenario
mix test test/chaos/scenario_1_process_kill_recovery_test.exs

# Run in watch mode (development)
mix test.watch test/chaos/
```

### Expected Output

```
Chaos.Scenario1ProcessKillRecoveryTest
  ✓ killing MCP Exec Server triggers supervisor restart (52ms)
  ✓ killing RealtimeIntelligenceGenerator triggers restart (78ms)
  ✓ killing child in DynamicSupervisor triggers automatic restart (41ms)
  ✓ Circuit breaker process restart maintains configuration (63ms)

Chaos.Scenario2AdapterFailureBackoffTest
  ✓ circuit breaker opens after failure threshold (105ms)
  ✓ circuit breaker half-opens after recovery timeout (1156ms)
  ✓ circuit breaker closes after successful recovery (1203ms)
  ✓ retry helper implements exponential backoff delays (3ms)

Chaos.Scenario3PubSubDeadlockPreventionTest
  ✓ slow consumer with timeout doesn't block publisher (687ms)
  ✓ consumer message queue doesn't grow unbounded (234ms)
  ✓ crashed consumer doesn't affect publisher (152ms)
  ✓ consumer with GenServer timeout prevents indefinite blocking (612ms)

Chaos.Scenario4EventBurstBackpressureTest
  ✓ burst of 1000 events doesn't crash consumer (423ms)
  ✓ multiple consumers share load without timer explosion (2134ms)
  ✓ bounded queue drops or rejects events when full (287ms)
  ✓ burst doesn't create unbounded Process.send_after timers (356ms)

Finished in 8.2 seconds (0.1s async, 8.1s sync)
16 tests, 0 failures
```

---

## Observability During Chaos

### Telemetry Integration

All chaos scenarios emit telemetry events for monitoring:

```elixir
# Subscribe to chaos events
:telemetry.attach_many(
  "chaos-observer",
  [
    [:prismatic, :process, :crash],
    [:prismatic, :process, :restart],
    [:prismatic, :circuit_breaker, :open],
    [:prismatic, :backpressure, :queue_full]
  ],
  fn event_name, measurements, metadata, _config ->
    Logger.warning("Chaos event: #{inspect(event_name)}",
      measurements: measurements,
      metadata: metadata
    )
  end,
  nil
)
```

### Monitoring Dashboards

**LiveView Dashboard**: `http://localhost:4000/admin/chaos-metrics`

**Metrics**:
- Process restart rate (per minute)
- Circuit breaker state changes
- Backpressure events (dropped events)
- Message queue depths (P50, P95, P99)
- Consumer lag (time between publish and process)

### Alerting Thresholds

**Critical**:
- Process restart rate > 10/min
- Circuit breaker open for > 5 minutes
- Message queue depth > 10,000
- Event drop rate > 10%

**Warning**:
- Process restart rate > 5/min
- Circuit breaker transitions > 20/hour
- Message queue depth > 1,000
- Event drop rate > 1%

---

## Best Practices

### ✅ DO

1. **Use assert_receive with timeouts** instead of `Process.sleep`
   ```elixir
   # ✅ Good
   assert_receive {:message, _}, 1000

   # ❌ Bad
   Process.sleep(1000)
   assert_received {:message, _}
   ```

2. **Monitor processes** to detect termination
   ```elixir
   ref = Process.monitor(pid)
   Process.exit(pid, :kill)
   assert_receive {:DOWN, ^ref, :process, ^pid, :killed}, 1000
   ```

3. **Verify functional recovery** after restart
   ```elixir
   new_pid = Process.whereis(ProcessName)
   assert {:ok, _state} = GenServer.call(new_pid, :get_state)
   ```

4. **Use `async: false`** for chaos tests (affect shared resources)
   ```elixir
   use ExUnit.Case, async: false  # Tests modify global state
   ```

5. **Cleanup in on_exit** callbacks
   ```elixir
   setup do
     {:ok, pid} = start_supervised(MyWorker)
     on_exit(fn ->
       if Process.alive?(pid), do: GenServer.stop(pid)
     end)
     %{worker: pid}
   end
   ```

### ❌ DON'T

1. **Don't use Process.sleep** in tests (flaky)
2. **Don't test without timeout** (infinite wait)
3. **Don't assume PID validity** after restart
4. **Don't test production systems** (use staging)
5. **Don't run chaos during peak hours**

---

## Troubleshooting

### Test Failures

**"Supervisor didn't restart process"**
- Check supervision strategy (`:permanent` required)
- Verify max restart intensity not exceeded
- Check supervisor is running

**"Circuit breaker didn't open"**
- Verify failure counting logic
- Check failure threshold configuration
- Ensure failures are properly detected

**"Consumer deadlocked"**
- Add GenServer timeout
- Wrap blocking operations in Task with timeout
- Check for synchronous calls in wrong direction

**"Timer explosion"**
- Implement bounded retry count
- Cancel old timers before scheduling new ones
- Use GenServer timeout instead of send_after when possible

### Performance Issues

**"Tests too slow"**
- Reduce timeout values (1000ms → 500ms)
- Use smaller burst sizes (1000 → 100)
- Run tests in parallel where possible

**"Flaky tests"**
- Replace `Process.sleep` with `assert_receive`
- Increase timeouts for slower CI environments
- Ensure proper test isolation

---

## Production Deployment

### Pre-deployment Checklist

- [ ] All chaos tests passing
- [ ] Circuit breakers configured for all external services
- [ ] Backpressure mechanisms in place
- [ ] Telemetry events emitting correctly
- [ ] Monitoring dashboards configured
- [ ] Alert thresholds defined
- [ ] Rollback procedures documented

### Post-deployment Validation

```bash
# Run chaos tests against staging
MIX_ENV=staging mix test test/chaos/

# Monitor telemetry events
iex -S mix
iex> :telemetry.list_handlers([:prismatic, :process, :crash])

# Check circuit breaker status
iex> Prismatic.CircuitBreaker.status(:all)
```

### Incident Response

**Process Restart Loop** (> 10/min):
1. Check logs for root cause
2. Identify failing component
3. Disable circuit breaker temporarily
4. Deploy hotfix or rollback
5. Re-enable circuit breaker

**Circuit Breaker Stuck Open**:
1. Check external service health
2. Verify recovery timeout configured
3. Manually transition to half-open if service healthy
4. Investigate why auto-recovery failed

**Backpressure Overwhelming**:
1. Check event production rate
2. Scale consumer capacity (add workers)
3. Increase queue size temporarily
4. Implement rate limiting on producers

---

## Future Enhancements

### Hygiene Infrastructure Scenarios

- **Scenario 5**: Scheduler resilience (event-driven scheduling under chaos)
- **Scenario 6**: AtomValidator resilience (memory safety under attack)
- **Scenario 7**: Quality gates resilience (static analysis under file system stress)
- **Scenario 8**: Telemetry resilience (event bursts and handler crashes)

### Planned Scenarios

- **Scenario 9**: Network partition simulation (split-brain)
- **Scenario 10**: Database connection pool exhaustion
- **Scenario 11**: Memory pressure under load
- **Scenario 12**: CPU saturation handling

### Advanced Patterns

- **Bulkhead Pattern**: Isolate failures to subsystems
- **Saga Pattern**: Distributed transaction rollback
- **CQRS Pattern**: Read/write separation for resilience
- **Event Sourcing**: Replay events after failures

---

## References

- [Elixir Supervisor Documentation](https://hexdocs.pm/elixir/Supervisor.html)
- [GenServer Timeout Patterns](https://hexdocs.pm/elixir/GenServer.html#c:handle_info/2)
- [Phoenix PubSub Best Practices](https://hexdocs.pm/phoenix_pubsub/Phoenix.PubSub.html)
- [Telemetry Events Guide](https://hexdocs.pm/telemetry/readme.html)
- [Circuit Breaker Pattern](https://martinfowler.com/bliki/CircuitBreaker.html)
- [Backpressure in Elixir](https://hexdocs.pm/gen_stage/GenStage.html)

---

**Last Updated**: 2025-10-19
**Maintained By**: Chaos Orchestrator Agent
**Review Frequency**: Quarterly

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
