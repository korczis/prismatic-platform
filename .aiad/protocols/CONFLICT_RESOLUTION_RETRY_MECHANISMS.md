# Conflict Resolution & Automatic Retry Mechanisms

**Version**: 1.0.0  
**Status**: SPECIFICATION — automatic conflict resolution for impossible missions  
**Authority**: ARCHER SUPREME coordination  
**Basis**: SUPREME_AGENT_COORDINATION_PROTOCOL.md §6 & §9  
**Implementation Target**: Elixir GenServer + exponential backoff + checkpoints  

---

## Overview

This document specifies **automatic conflict detection, resolution, and retry mechanisms** that keep parallel missions running without manual intervention. The goal is to **eliminate silent failures, recover gracefully from transient conflicts, and maintain quality gates** throughout.

Three conflict classes are addressed:

1. **File Scope Conflicts** — overlapping file access (primary)
2. **Resource Contention** — shared resources (CPU, memory, disk locks)
3. **Async Deadlocks** — circular wait chains between agents

For each class, we define:
- Real-time detection algorithm
- Automatic resolution strategy
- Retry protocol with exponential backoff
- Escalation path to human/ARCHER SUPREME

---

## 1. Conflict Classes & Detection

### 1.1 File Scope Overlap

**Definition**: Two agents attempt concurrent writes to overlapping file paths.

**Detection**:
```
Agent A:  file_scope = ["/apps/foo/lib/*.ex", "/apps/foo/test/*_test.exs"]
Agent B:  file_scope = ["/apps/foo/lib/bar.ex", "/apps/bar/lib/*.ex"]

Overlap = glob_intersection(A.scope, B.scope)
        = ["/apps/foo/lib/bar.ex"]

ACTION: Conflict detected
```

**Real-time Detection Mechanism**:
- **Pre-fanout static check** (§1.3 below) — blocks fanout if disjoint scopes cannot be guaranteed
- **Runtime dynamic check** — every 500ms, ConflictDetector re-checks file scopes from blackboard as agents report file modifications

### 1.2 Resource Contention

**Definition**: Two agents compete for the same resource (Ets table, git branch lock, disk file handle).

**Detection**:
```
Agent A acquires lock: Ets table "intelligence_cache"
Agent B waits: Same table
Agent A: progress stalls waiting for Agent C
Agent B: progress stalls waiting for Agent A

TIME: 5s passes
ACTION: Stall detection → Resource contention identified
```

**Real-time Detection Mechanism**:
- Health Monitor (§5 of real-time-coordination-monitoring.md) detects >30% progress lag
- ConflictDetector cross-references lag against resource lock table in blackboard
- If >2 agents waiting on same resource → **resource contention flagged**

### 1.3 Async Deadlock (Circular Waits)

**Definition**: Agent A waits for Agent B's result; Agent B waits for Agent C; Agent C waits for Agent A.

**Detection**:
```
Dependency graph from blackboard:
  A → B (A waits for B's result)
  B → C
  C → A

Cycle detected: [A → B → C → A]
ACTION: Deadlock detected
```

---

## 2. File Scope Conflict Resolution

### 2.1 Pre-Fanout Static Conflict Detection

Before launching any worker agents, Coordinator runs **disjoint scope validation**:

```elixir
def validate_disjoint_scopes(coordinator, workers) do
  all_agents = [coordinator | workers]
  
  scopes = Enum.map(all_agents, &{&1.id, &1.file_scope || []})
  
  conflicts = detect_scope_conflicts(scopes)
  
  case conflicts do
    [] ->
      :ok  # All scopes disjoint
    conflict_list when length(conflict_list) <= (length(workers) - length(workers)) ->
      # Can afford to drop some workers
      {:ok, drop_lowest_scoring(workers, conflict_list)}
    _ ->
      {:error, :COORDINATION_SCOPE_CONFLICT, conflict_list}
  end
end

defp detect_scope_conflicts(scopes) do
  # Return list of {agent_a, agent_b, overlapping_globs}
  for {agent_a, scope_a} <- scopes,
      {agent_b, scope_b} <- scopes,
      agent_a < agent_b,
      overlap = glob_intersection(scope_a, scope_b),
      not Enum.empty?(overlap) do
    {agent_a, agent_b, overlap}
  end
end

defp glob_intersection(scope_a, scope_b) do
  # Use pattern matching to find file paths that match both globs
  # Simplified: convert to sets, check intersection
  files_a = expand_glob_pattern(scope_a)
  files_b = expand_glob_pattern(scope_b)
  
  MapSet.intersection(files_a, files_b)
end
```

**Action if conflicts detected**:
1. **Attempt 1**: Drop lowest-scoring worker from conflicting pair (if > min_agents remaining)
2. **Attempt 2**: Re-validate remaining workers
3. **If all attempts fail**: Escalate to user with `COORDINATION_SCOPE_CONFLICT` error

### 2.2 Runtime File Scope Conflict Resolution

Even with pre-fanout validation, agents may dynamically create/modify files. Runtime conflict resolution handles this:

**Scenario**: Agent A & B both try to write `/apps/foo/lib/module.ex` at t=2.5s

**Resolution Steps**:
```
t=0s:    Agent A & B launched (no conflict detected pre-fanout)
t=2.5s:  Agent A attempts write to `/apps/foo/lib/module.ex`
t=2.6s:  Agent B attempts write to same file
t=2.7s:  ConflictDetector notices same file in both agents' modified list
         ACTION: CONFLICT DETECTED

RESOLUTION SEQUENCE:
  Step 1 [t=2.7s]: Identify which agent acquired lock first
           → Agent A (started write earlier)
           → Agent A = "lock holder"
           → Agent B = "blocked agent"

  Step 2 [t=2.8s]: Attempt lock timeout
           → Set lock.timeout = 5s from A's write start
           → B waits for timeout OR A releases lock

  Step 3a [t=5.8s, A releases]: B acquires lock, proceeds
           → Conflict RESOLVED via timeout
           → Log: "file_scope_conflict RESOLVED via timeout"

  Step 3b [t=5.8s, A still holds]: Lock timeout expired
           → ACTION: Escalate from TIMEOUT to RESOLUTION
           → Option 1: Re-allocate B's task to idle agent
           → Option 2: Rollback B to last checkpoint, retry with different scope
           → Option 3: Pause B, wait for A, resume B

           → Choose OPTION 2 (most resilient)
           → Rollback B to last checkpoint [t≈2.0s]
           → B's modified files reverted
           → B re-launched with REDUCED scope (exclude A's file)
           → B re-runs from t=2.0s checkpoint
```

### 2.3 Retry Policy for File Scope Conflicts

```yaml
retry_policy:
  max_retries: 3
  backoff:
    type: exponential
    base_ms: 500
    max_ms: 5000
    
  sequence:
    retry_1:
      delay_ms: 500
      action: "lock timeout wait"
      escalate_if: "timeout not released by t+5s"
      
    retry_2:
      delay_ms: 1000
      action: "re-allocate task to idle agent OR reduce scope"
      escalate_if: "no idle agents available"
      
    retry_3:
      delay_ms: 2000
      action: "rollback to checkpoint + reduce scope + re-run"
      escalate_if: "rollback fails OR >3 checkpoints unwound"
      
    escalate:
      action: "pause mission, alert Coordinator, escalate to ARCHER SUPREME"
      notify: "mission_critical_conflict"
```

---

## 3. Resource Contention Resolution

### 3.1 Lock Registry & Timeout

Every shared resource (Ets table, git branch, disk file handle) is registered in blackboard:

```elixir
defmodule Prismatic.Coordination.ResourceLockRegistry do
  @moduledoc """
  Centralized lock management for shared resources in missions.
  Prevents deadlocks via timeout + automatic escalation.
  """

  def acquire_lock(mission_id, resource_id, agent_id, timeout_ms \\ 5000) do
    key = "#{mission_id}:lock:#{resource_id}"
    
    case GenServer.call(__MODULE__, {:acquire, key, agent_id, timeout_ms}) do
      {:ok, lock_id} ->
        {:ok, lock_id}
      :timeout ->
        {:error, :lock_timeout}
    end
  end

  def release_lock(mission_id, resource_id, lock_id) do
    key = "#{mission_id}:lock:#{resource_id}"
    GenServer.cast(__MODULE__, {:release, key, lock_id})
  end

  # Handle lock acquisitions
  def handle_call({:acquire, key, agent_id, timeout_ms}, from, state) do
    case read_lock_table(key) do
      nil ->
        # Lock is free
        lock_id = UUID.uuid4()
        write_lock_entry(key, %{
          lock_id: lock_id,
          agent_id: agent_id,
          acquired_at: System.monotonic_time(:millisecond),
          timeout_ms: timeout_ms
        })
        {:reply, {:ok, lock_id}, state}
        
      %{agent_id: ^agent_id} ->
        # Same agent re-acquiring (reentrant lock) — allow
        {:reply, {:ok, lock_id}, state}
        
      %{acquired_at: acquired_at, timeout_ms: lock_timeout} ->
        # Lock held by another agent
        age_ms = System.monotonic_time(:millisecond) - acquired_at
        
        if age_ms > lock_timeout do
          # Lock is stale — forcibly release and re-acquire
          Logger.warn("Force-releasing stale lock: #{key}")
          forcibly_release_lock(key)
          {:reply, {:ok, UUID.uuid4()}, state}
        else
          # Lock is live — queue request for retry
          queue_lock_waiter(key, agent_id, from, timeout_ms)
          {:noreply, state}
        end
    end
  end
end
```

### 3.2 Automatic Lock Release on Timeout

```elixir
defp monitor_lock_timeout(mission_id, resource_id, lock_id, timeout_ms) do
  spawn(fn ->
    Process.sleep(timeout_ms)
    
    # Check if lock is still held
    case read_lock(mission_id, resource_id) do
      nil ->
        :ok  # Already released
        
      %{lock_id: ^lock_id} ->
        # Lock still held — force release
        Logger.error("Lock timeout on #{resource_id}: forcibly releasing")
        forcibly_release_lock(mission_id, resource_id, lock_id)
        
        :telemetry.execute(
          [:aiad, :coordination, :lock_timeout],
          %{resource_id: resource_id},
          %{mission_id: mission_id}
        )
    end
  end)
end
```

### 3.3 Deadlock Detection & Resolution

```elixir
defmodule Prismatic.Coordination.DeadlockDetector do
  @moduledoc """
  Detects circular wait chains and breaks them via agent termination + rollback.
  """

  def detect_deadlock(mission_id) do
    # Build dependency graph from blackboard
    waits = read_agent_wait_chains(mission_id)
    
    case find_cycle(waits) do
      nil ->
        :no_deadlock
        
      [agents | _rest] ->
        Logger.error("Deadlock detected: #{inspect(agents)}")
        resolve_deadlock(mission_id, agents)
    end
  end

  defp find_cycle(waits) do
    # DFS to find cycles in directed graph
    # Returns list of agent IDs forming a cycle
    Graph.find_cycle(waits)
  end

  defp resolve_deadlock(mission_id, agents_in_cycle) do
    # Strategy: terminate the agent with LOWEST priority in cycle
    to_terminate = agents_in_cycle
      |> Enum.sort_by(&priority/1)
      |> List.first()
    
    Logger.warn("Terminating agent to break deadlock: #{to_terminate}")
    
    # 1. Pause all agents in cycle
    Enum.each(agents_in_cycle, &pause_agent(mission_id, &1))
    
    # 2. Rollback terminated agent to last checkpoint
    rollback_agent(mission_id, to_terminate)
    
    # 3. Resume remaining agents
    agents_in_cycle
    |> Enum.filter(&(&1 != to_terminate))
    |> Enum.each(&resume_agent(mission_id, &1))
    
    # 4. Re-launch terminated agent with modified task
    relaunch_agent_with_adapted_task(mission_id, to_terminate)
    
    :telemetry.execute(
      [:aiad, :coordination, :deadlock_resolved],
      %{cycle_length: length(agents_in_cycle), terminated: to_terminate},
      %{mission_id: mission_id}
    )
  end
end
```

---

## 4. Retry Mechanism with Exponential Backoff

### 4.1 Unified Retry Framework

Every conflict resolution attempt uses a **unified retry state machine**:

```elixir
defmodule Prismatic.Coordination.RetryStateMachine do
  @moduledoc """
  Generic retry state machine for all conflict types.
  Implements exponential backoff + circuit breaker pattern.
  """

  defstruct [
    :agent_id,
    :conflict_type,
    :attempt_count,
    :max_attempts,
    :backoff_base_ms,
    :backoff_max_ms,
    :last_attempt_time,
    :status  # :pending | :running | :waiting | :success | :exhausted
  ]

  def new(agent_id, conflict_type, opts \\ []) do
    %__MODULE__{
      agent_id: agent_id,
      conflict_type: conflict_type,
      attempt_count: 0,
      max_attempts: Keyword.get(opts, :max_attempts, 3),
      backoff_base_ms: Keyword.get(opts, :backoff_base_ms, 500),
      backoff_max_ms: Keyword.get(opts, :backoff_max_ms, 5000),
      last_attempt_time: nil,
      status: :pending
    }
  end

  def can_retry?(state) do
    state.attempt_count < state.max_attempts && state.status != :exhausted
  end

  def next_backoff_ms(state) do
    base = state.backoff_base_ms
    max = state.backoff_max_ms
    
    # Exponential: base * 2^attempt, capped at max
    backoff = base * Integer.pow(2, state.attempt_count)
    min(backoff, max)
  end

  def advance_attempt(state) do
    %{state |
      attempt_count: state.attempt_count + 1,
      last_attempt_time: System.monotonic_time(:millisecond),
      status: if(state.attempt_count >= state.max_attempts - 1, do: :exhausted, else: :running)
    }
  end

  def escalate(state, reason) do
    Logger.error("Retry exhausted for #{state.agent_id}: #{reason}")
    
    :telemetry.execute(
      [:aiad, :coordination, :retry_exhausted],
      %{agent_id: state.agent_id, conflict_type: state.conflict_type, attempt_count: state.attempt_count},
      %{reason: reason}
    )
    
    %{state | status: :exhausted}
  end
end
```

### 4.2 Retry Loop Integration

```elixir
defmodule Prismatic.Coordination.RetryLoop do
  def execute_with_retry(agent_id, conflict_type, task_fn, opts \\ []) do
    state = RetryStateMachine.new(agent_id, conflict_type, opts)
    execute_retry_loop(state, task_fn)
  end

  defp execute_retry_loop(state, task_fn) do
    case can_retry?(state) do
      false ->
        escalate(state, "max retries exceeded")
        {:error, :retry_exhausted}
        
      true ->
        state = advance_attempt(state)
        
        case task_fn.(state) do
          :ok ->
            {:ok, state}
            
          {:error, :retry} ->
            backoff_ms = next_backoff_ms(state)
            Logger.info("Retry #{state.attempt_count} for #{state.agent_id}, backoff: #{backoff_ms}ms")
            Process.sleep(backoff_ms)
            execute_retry_loop(state, task_fn)
            
          {:error, reason} ->
            escalate(state, reason)
            {:error, reason}
        end
    end
  end

  defp can_retry?(state), do: RetryStateMachine.can_retry?(state)
  defp advance_attempt(state), do: RetryStateMachine.advance_attempt(state)
  defp next_backoff_ms(state), do: RetryStateMachine.next_backoff_ms(state)
  defp escalate(state, reason), do: RetryStateMachine.escalate(state, reason)
end
```

---

## 5. Escalation to ARCHER SUPREME

When automated conflict resolution fails after max retries:

```elixir
defmodule Prismatic.Coordination.ArrowToSupreme do
  @moduledoc """
  Escalates critical coordination failures to ARCHER SUPREME.
  Provides all context + recommendations for human decision.
  """

  def escalate(mission_id, conflict_reason, state_snapshot) do
    report = %{
      mission_id: mission_id,
      escalation_time: DateTime.utc_now(),
      conflict_reason: conflict_reason,
      retry_attempts: state_snapshot.attempt_count,
      retry_max: state_snapshot.max_attempts,
      agent_id: state_snapshot.agent_id,
      conflict_type: state_snapshot.conflict_type,
      
      # Full context for human decision
      blackboard_snapshot: capture_blackboard(mission_id),
      checkpoint_options: list_available_checkpoints(mission_id),
      recovery_recommendations: generate_recommendations(conflict_reason),
      
      # Pause mission; await decision
      mission_status: :paused
    }
    
    Logger.critical("Escalating to ARCHER SUPREME: #{conflict_reason}")
    
    # Notify ARCHER SUPREME agent
    send_to_archer_supreme(report)
    
    # Pause all agents
    pause_all_agents(mission_id)
    
    report
  end

  defp generate_recommendations(conflict_reason) do
    case conflict_reason do
      "file_scope_conflict_unresolvable" ->
        [
          "Manually split conflicting agents into sequential phases",
          "Redefine agent file scopes to be strictly disjoint",
          "Increase mission complexity class for stricter validation"
        ]
        
      "deadlock_detected" ->
        [
          "Review agent dependencies; eliminate circular waits",
          "Implement independent task decomposition",
          "Use checkpoint-based recovery instead of direct dependencies"
        ]
        
      "resource_contention_severe" ->
        [
          "Serialize access to contested resource via single gatekeeper agent",
          "Replicate contested resource (e.g., Ets cache replication)",
          "Increase resource capacity (CPU, memory, disk)"
        ]
        
      _ ->
        [
          "Review mission logs in detail",
          "Consider splitting mission into smaller independent sub-missions"
        ]
    end
  end

  defp capture_blackboard(mission_id) do
    # Snapshot current blackboard for ARCHER SUPREME review
    %{}
  end

  defp list_available_checkpoints(mission_id) do
    # List all available checkpoints for potential rollback
    []
  end
end
```

---

## 6. Retry Telemetry

All retry operations emit telemetry for monitoring:

```elixir
# Conflict detected
:telemetry.execute(
  [:aiad, :coordination, :conflict_detected],
  %{type: "file_scope_overlap", agents: [agent_a, agent_b]},
  %{mission_id: mission_id}
)

# Retry attempt
:telemetry.execute(
  [:aiad, :coordination, :retry_attempt],
  %{attempt: 1, backoff_ms: 500, conflict_type: "file_scope_overlap"},
  %{mission_id: mission_id, agent_id: agent_id}
)

# Retry success
:telemetry.execute(
  [:aiad, :coordination, :retry_success],
  %{attempt: 2, duration_ms: 1200},
  %{mission_id: mission_id, agent_id: agent_id}
)

# Retry exhausted
:telemetry.execute(
  [:aiad, :coordination, :retry_exhausted],
  %{conflict_type: "deadlock", max_attempts: 3},
  %{mission_id: mission_id, agent_id: agent_id}
)

# Escalation to ARCHER SUPREME
:telemetry.execute(
  [:aiad, :coordination, :escalation_to_archer],
  %{conflict_reason: "file_scope_conflict_unresolvable"},
  %{mission_id: mission_id}
)
```

---

## 7. Integration with Quality Gates

During retry operations, **quality gates remain enforced**:

```
RETRY ATTEMPT 1:
  ├─ Execute task with retry logic
  ├─ ON SUCCESS: Run light quality sample (ZERO/SEAL only)
  │   ├─ IF PASS: Continue mission
  │   └─ IF FAIL: {error, :quality_gate_failed} → retry loop
  └─ ON FAILURE: Backoff + retry

RETRY ATTEMPT 3 (last):
  ├─ Execute task
  ├─ ON SUCCESS: Run FULL quality gates (ZERO/SEAL/PERF/HYGIENE)
  │   ├─ IF PASS: Continue mission
  │   └─ IF FAIL: Escalate to ARCHER SUPREME with gate details
  └─ ON FAILURE: Escalate to ARCHER SUPREME
```

---

## 8. Testing & Validation

Regression tests MUST cover:

- **Scope conflict detection**: Pre-fanout + runtime (happy path + edge cases)
- **Lock timeout & forcible release**: Stale lock cleanup
- **Deadlock detection**: Circular waits identified + broken
- **Exponential backoff**: Correct delays for retry 1,2,3
- **Escalation**: Report generation + ARCHER SUPREME notification
- **Quality gate enforcement**: Gates run during retry attempts
- **Checkpoint consistency**: Rollback preserves state integrity

---

## Success Metrics

| Metric | Target |
|--------|--------|
| **Automatic conflict resolution rate** | >95% (without escalation) |
| **Mean time to conflict detection** | <500ms |
| **Mean time to retry decision** | <1s |
| **Successful retry rate** | >85% on 1st or 2nd attempt |
| **Escalation frequency** | <5% of missions |
| **Quality gate enforcement during retries** | 100% (no gate violations) |

---

**Version**: 1.0.0  
**Effective Date**: 2026-05-23  
**Status**: SPECIFICATION — ready for Elixir implementation with integration tests
