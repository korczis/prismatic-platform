# Supreme Agent Coordination Protocol — Impossible Mission Orchestration

**Version**: 1.0.0  
**Status**: ACTIVE — canonical supremacy contract for 10x parallel mission effectiveness  
**Authority**: Prismatic Platform ARCHER SUPREME doctrine (binds all impossible-mission agents)  
**Validator**: `mix aiad.coordination.validate_supremacy` (proposed)  
**Pre-commit gate**: `.githooks/pre-commit.d/46-supreme-coordination-check` (proposed)  
**Reference tests**: `.claude/test/supreme_coordination_*.exs` (proposed)  

---

## 🇨🇿 Manažerské shrnutí — proč tento protokol existuje

AIAD příkazy jako `/archer-supreme`, `/auto-ultimate`, `/emergency`, `/orchestrate-enhanced` se snaží **paralelně koordinovat 6–12 agentů na nemožných misích** bez chyb synchronizace, zámků na souborech a regresí kvality. Současné řešení (`COMMAND_ORCHESTRATION_RUNTIME.md`) řeší **automatický výběr agentů a základní paralelní fanout** — ale *neřeší* **reálnou koordinaci za běhu**: detekci konfliktů při souběžném přístupu k souborům, adaptivní redistribuci úkolů podle výkonu agentů, synchronizaci checkpointů mezi fázemi a **detekci selhání s automatickým retry** bez regresí.

Výsledkem je, že missions běží „nominálně paralelně", ale když agent A čeká na I/O a agent B jej lockuje na stejný soubor, koordinace padne nebo se vrátí k sériovému modu. Při selhání jednoho agenta se ostatní zastaví. Checkpointy se ztratí. Rollback je ruční.

Tento protokol neutralizuje krizi: definuje **6 klíčových operačních pilířů** — Real-Time Status Monitoring, Conflict-Free File Scoping, Dynamic Load Balancing, Knowledge Transfer, Checkpoint Synchronization, a Quality Gate Enforcement — s **strojově ověřitelnými YAML bloky** a **neviditelnými HTML markery** pro automatickou validaci.

**Klíč k úspěchu**: Coordinator agent (obsazující roli „Supreme Coordinator", P1 priorita) běží jako meta-agent a sleduje všechny ostatní v reálném čase přes MCP blackboard, detekuje konflikty, reallocates úkoly a spravuje rollback.

---

## 1. Mandate

Každý **impossible-mission command** (kategorie `crisis`, `impossible`, `emergency`, `orchestration-supreme`) MUSÍ obsahovat **Supreme Coordination Directive Block** v promptu. Compliance je vynucena na třech vrstvách:

1. **`mix aiad.coordination.validate_supremacy`** — exituje non-zero na porušení, tiskne unifikovaný diff pro `--apply`.
2. **`.githooks/pre-commit.d/46-supreme-coordination-check`** — blokuje commity na příkazových souborech bez direktivu.
3. **CI alias** `mix check.doctrines` (planned) — gateuje merges stejný validátor.

`--no-verify` a `SKIP_PRECOMMIT_LAYER2=1` bypassují lokální hook jen se zdůvodněním v commit body. CI se nesmí obejít.

---

## 2. Eligibility criteria

Příkazový soubor je **oprávněný** (a tedy podléhající tomuto protokolu) když je LIBOVOLNÁ z podmínek pravdivá:

| Indikátor | Kde hledat | Příklad |
|-----------|-----------|---------|
| Impossible Mission Class | `category:` ∈ `{crisis, impossible, emergency, orchestration-supreme}` | `category: "impossible"` |
| Multi-Agent Min ≥ 6 | `orchestration.min_agents: ≥ 6` | `min_agents: 6` |
| Coordinator Binding | `coordinator_agent:` field nebo `requires_coordinator: true` | `coordinator_agent: "supreme-commander"` |
| Supreme Coordination Metadata | `supreme_coordination:`, `conflict_resolution:`, `checkpoint_sync:` | libovolná hodnota |
| Agent Count > 4 s Quality Gates | `agents: [5+ agents]` PLUS `category:` ∈ quality-critical | kombinace |

Soubory vyhovující **minimálně jednomu** indikátoru MUSÍ vložit directive block. Soubory nevyhovující žádnému jsou výjimky (např. čistě dokumentační příkazy).

---

## 3. Mandatory Supreme Coordination Directive Block

```markdown
<!-- SUPREME_COORDINATION:BEGIN -->
## 🏛️ Supreme Coordination Runtime Contract

```yaml
supreme_coordination:
  enabled: true
  orchestration_mode: parallel
  coordinator_role: mandatory
  min_agents: <MIN>
  max_agents: <MAX>
  
  # 🔴 Real-Time Monitoring & Adaptive Redistribution
  real_time_monitoring:
    enabled: true
    interval_ms: 500
    health_check_frequency: 1000
    adaptive_rebalancing: true
    stale_agent_timeout_ms: 15000
    
  # 🔒 Conflict-Free File Scoping
  conflict_resolution:
    strategy: disjoint_scopes
    scope_validation: mandatory
    blackboard_key: "agent_file_scopes"
    conflict_detection: real_time
    lock_timeout_ms: 5000
    max_retries: 3
    
  # ⚖️ Dynamic Load Balancing
  load_balancing:
    enabled: true
    capability_aware: true
    performance_history_window: 300000  # 5min
    reallocation_threshold: 0.3  # 30% performance delta
    priority_redistribution: true
    
  # 🧠 Knowledge Transfer Protocols
  knowledge_transfer:
    enabled: true
    pattern_sharing: true
    insight_broadcast: true
    failure_pattern_propagation: true
    success_metric_sharing: true
    
  # 🔄 Checkpoint Synchronization
  checkpoint_sync:
    enabled: true
    interval_ms: 2000
    snapshot_on_phase_boundary: true
    atomic_rollback: true
    rollback_depth_max: 3
    
  # ✅ Quality Gate Enforcement
  quality_gates:
    pre_fanout: [compile, seal, zero]
    post_synthesis: [compile, credo, zero, seal, perf, hygiene]
    post_agent: [zero, seal]
    blocking_gates: [zero, seal, perf]
    
  protocol_ref: .aiad/protocols/SUPREME_AGENT_COORDINATION_PROTOCOL.md
```

**MANDATORY FIRST ACTIONS**:

1. **Launch Coordinator Agent**: Select 1 Supreme Coordinator agent (`authority_level: supreme` OR `role: coordinator`) as meta-agent to monitor all others in REAL-TIME via MCP blackboard.

2. **Parallel Fanout with Conflict Detection**: Launch remaining `min_agents` to `max_agents` agents in SINGLE assistant message. Coordinator MUST validate disjoint file scopes BEFORE fanout.

3. **Real-Time Synthesis**: As agents complete, Coordinator synthesizes results incrementally, detects conflicts, redistributes work if any agent lags >30% vs peers.

4. **Checkpoint & Rollback Ready**: Coordinator maintains rolling 3-level checkpoint stack; if ANY agent fails, attempt atomic rollback OR re-launcher that failing agent with adapted task.

5. **Quality Gate Enforcement**: Post-synthesis, enforce blocking gates (ZERO/SEAL/PERF); do NOT commit if gates fail.

**Selection Algorithm** (per §4 below):
1. Classify mission (domain, complexity, risk).
2. Score agents from registry by explicit binding > capability > domain > priority > coordinator-role.
3. Select Supreme Coordinator (1 agent, P1 mandatory).
4. Select worker agents (4-11 more, disjoint file scopes).
5. Launch ALL in single assistant message: Coordinator first (call 1), workers in parallel (calls 2-N).
6. Synthesize incrementally as workers report.
7. Enforce quality gates.

<!-- SUPREME_COORDINATION:END -->
```

---

## 4. Selection algorithm (formal)

```
INPUTS:
  mission_text           — user-supplied task description
  registry               — .aiad/agents/registry.jsonl (552 agents)
  command_metadata       — {coordinator_agent?, agents?, category?, min_agents, max_agents}
  blackboard_state       — current MCP blackboard scope state

ALGORITHM:

  1. classified = classify(mission_text, command_metadata.category)
       → {domain, complexity ∈ {hard, impossible}, risk ∈ {high, critical}}

  2. coordinator_candidates = registry.filter(agent ⇒
       (agent.authority_level == "supreme" 
         ∨ agent.role == "coordinator"
         ∨ agent.id ∈ command_metadata.coordinator_agent)
       ∧ agent.tools ⊇ {Task, Read, Bash, MCP}
       ∧ agent.priority ≤ "P1"
       ∧ NOT agent.deprecated)

  3. coordinator = select_highest_score(coordinator_candidates)
       // Fail fast if NO coordinator available
       IF coordinator == null THEN raise COORDINATION_MIN_NOT_MET

  4. worker_candidates = registry.filter(agent ⇒
       agent.tools ⊇ {Read}
       ∧ agent.priority ≤ "P3"
       ∧ agent.id != coordinator.id
       ∧ NOT agent.deprecated)

  5. scored_workers = worker_candidates.map(agent ⇒
       score = 0
       score += 50 if agent.id ∈ command_metadata.agents
       score += 30 * jaccard(agent.capabilities, classified.required_caps)
       score += 20 if agent.domain == classified.domain
       score += {P1:15, P2:10, P3:5}[agent.priority]
       score += 10 if Task ∈ agent.tools
       score += 8 if agent.role ∈ {verifier, auditor}
       score += min(5, agent.success_rate * 5) if defined
       agent.score = score)

  6. ranked_workers = scored_workers.sort_desc_by(score)

  7. selected_workers = []
     FOREACH worker IN ranked_workers DO
       IF count(selected_workers) >= command_metadata.max_agents THEN BREAK
       IF disjoint_scope?(worker, selected_workers ∪ {coordinator}) THEN
         selected_workers.push(worker)
       END IF
     END FOREACH
     
     IF count(selected_workers) < command_metadata.min_agents THEN
       raise COORDINATION_MIN_NOT_MET

  8. // Verify blackboard scopes are TRULY disjoint
     scopes = {coordinator.file_scope} ∪ selected_workers.map(a ⇒ a.file_scope)
     scope_conflicts = detect_overlaps(scopes)
     IF scope_conflicts.length > 0 THEN
       // Resolve by dropping lowest-scoring worker with conflict
       conflicted = selected_workers.filter(a ⇒ a in scope_conflicts)
       drop_lowest = conflicted.sort_by(score).first
       selected_workers.remove(drop_lowest)
       retry with next candidate
       // Recursive until resolved or min not met

  9. plan = {
       coordinator: coordinator,
       workers: selected_workers,
       tracks: group_by_capability_affinity(selected_workers)  // 1-3 tracks
     }

  10. emit_parallel_invocations(plan):
        // SINGLE assistant message
        // Call 1: Task/Agent for coordinator (reads blackboard, validates scopes, launches workers)
        // Calls 2-N: Task/Agent for each worker in parallel (after Coordinator validates)
```

---

## 5. Real-Time Status Monitoring & Adaptive Task Redistribution

### 5.1 Coordinator Agent Responsibilities

The Supreme Coordinator is a **meta-agent** running in the first Task/Agent call. Its roles:

```elixir
defmodule SupremeCoordinator.Runtime do
  @moduledoc """
  Real-time mission coordination for impossible-mission parallel execution.
  Monitors all worker agents via MCP blackboard, detects conflicts,
  redistributes load, and manages checkpoints.
  """

  # Real-time health monitoring
  def monitor_agents(workers, mission_context) do
    Task.async_stream(workers, fn agent ->
      monitor_loop(agent, mission_context)
    end)
    |> Stream.run()
  end

  # Per-agent health check
  defp monitor_loop(agent, mission_context) do
    interval = 500  # ms between checks

    Stream.repeatedly(fn ->
      status = read_agent_status(agent, mission_context)
      
      if should_reallocate?(status, mission_context) do
        reallocate_task(agent, status, mission_context)
      end

      if should_checkpoint?(status) do
        take_checkpoint(status, mission_context)
      end

      Process.sleep(interval)
      status
    end)
  end

  # Conflict detection: overlapping file scopes
  defp detect_file_scope_conflict(agent_a, agent_b) do
    scope_a = agent_a.file_scope
    scope_b = agent_b.file_scope
    MapSet.intersection(scope_a, scope_b)
  end

  # Dynamic load balancing: reallocate if agent lags >30%
  defp should_reallocate?(status, mission_context) do
    peer_avg_progress = calculate_peer_average(status.agent_id, mission_context)
    lag_ratio = 1.0 - (status.progress / peer_avg_progress)
    lag_ratio > 0.3  # 30% threshold
  end

  # Attempt recovery before escalating to retry
  defp reallocate_task(agent, status, mission_context) do
    case attempt_resource_boost(agent) do
      {:ok, _} -> 
        Logger.info("Rebalanced #{agent.id}: added resources")
      {:error, _} -> 
        case attempt_task_handoff(agent, status, mission_context) do
          {:ok, new_agent} ->
            Logger.warn("Handed off task from #{agent.id} to #{new_agent.id}")
          {:error, _} ->
            queue_rollback(agent, mission_context)
        end
    end
  end
end
```

### 5.2 Blackboard State Schema

```yaml
# MCP blackboard key: "supreme_coordination:<mission_id>"
blackboard_structure:
  mission_id: <UUID>
  mission_start_time: <ISO8601>
  
  coordinator:
    agent_id: "supreme-commander"
    status: "active|paused|error"
    
  file_scopes:
    coordinator: ["/path/to/scope/1", "/path/to/scope/2"]
    "agent-id-1": ["/path/scope/3"]
    "agent-id-2": ["/path/scope/4"]
    
  agent_health:
    "agent-id-1":
      status: "running|waiting|done|error"
      progress: 0.75  # 0-1
      tasks_started: 3
      tasks_completed: 2
      last_heartbeat: <ISO8601>
      performance_score: 0.95
      
    "agent-id-2":
      status: "running"
      progress: 0.45
      tasks_started: 2
      tasks_completed: 0
      last_heartbeat: <ISO8601>
      performance_score: 0.65  # Lagging
  
  conflict_log:
    - timestamp: <ISO8601>
      type: "file_scope_overlap|resource_contention|async_wait"
      agents: ["agent-id-1", "agent-id-2"]
      resolution: "retry|reallocate|rollback"
      
  checkpoints:
    - phase: 1
      timestamp: <ISO8601>
      state_hash: <SHA256>
      agent_states: { agent_id → {progress, files_modified, tests_passed} }
    - phase: 2
      ...
      
  quality_gates:
    - gate: "zero"
      status: "pending|pass|fail"
      timestamp: <ISO8601>
      details: [{ file, error_count }]
```

### 5.3 Adaptive Rebalancing Rules

| Condition | Action | Timeout | Max Retries |
|-----------|--------|---------|------------|
| Agent progress lag >30% | Attempt resource boost | 5s | 1 |
| After boost fails | Handoff to idle peer | 10s | 2 |
| After handoff fails | Queue checkpoint → rollback | 15s | 3 |
| Critical agent error | Coordinator escalation + Archer Supreme escalation | — | — |

---

## 6. Conflict-Free File Scoping Protocol

### 6.1 Scope Declaration & Validation

Every worker agent **MUST declare** its file scope before fanout. Coordinator **MUST validate** disjoint scopes.

```yaml
# In agent definition (.aiad/agents/agent-id.agent.md or registry.jsonl)
file_scope:
  - "apps/my_app/lib/**/*.ex"
  - "apps/my_app/test/**/*_test.exs"
  - "!apps/my_app/lib/excluded_module.ex"  # Glob negation
  
  # OR just directories
  - "apps/my_app/lib/"
  - "!apps/my_app/lib/legacy/"
```

### 6.2 Conflict Detection Algorithm

```
INPUTS:
  scopes = {coordinator.file_scope, agent1.file_scope, agent2.file_scope, ...}

FOR EACH pair (scope_a, scope_b) WHERE a != b DO
  intersection = glob_intersection(scope_a, scope_b)
  IF intersection.empty? THEN
    CONTINUE  // No conflict
  ELSE
    conflicts.push({a, b, intersection})
  END IF
END FOR

IF conflicts.empty? THEN
  PROCEED with fanout
ELSE IF conflicts.length < (max_agents - min_agents) THEN
  // Can afford to drop some agents
  FOR EACH conflict IN conflicts (sorted by agent score DESC) DO
    agents_to_drop = conflict agents with LOWEST score
    selected_workers.remove(agents_to_drop)
  END FOR
  // Re-run validation
ELSE
  FAIL with COORDINATION_SCOPE_CONFLICT
  Report unresolvable scope conflicts; user must redefine scopes
END IF
```

### 6.3 Lock Timeout & Retry

If at runtime agent A locks a file that agent B needs:

```
t=0ms:    Agent B attempts read on locked file
t=500ms:  Coordinator detects via heartbeat mismatch
t=5000ms: Lock timeout expires; Agent B retries
t=5000ms: If still locked, reallocate Agent B's task to idle agent
t=15000ms: If NO agent available, checkpoint + rollback
```

---

## 7. Dynamic Load Balancing across Agent Capabilities

### 7.1 Performance Scoring

Each agent gets a **real-time performance score** based on:

```
score = (
  0.4 * completion_rate +           # Tasks completed / started
  0.3 * throughput_vs_peers +       # Speed relative to same-domain peers
  0.2 * quality_vs_baseline +       # Test pass rate vs baseline
  0.1 * resource_utilization        # CPU/memory efficiency
)

// Bounds: [0, 1]
// Track over 5-minute window (history_window: 300000ms)
```

### 7.2 Reallocation Decision Tree

```
IF agent.progress < peer_avg - 30% THEN
  IF agent.resource_util < 50% AND can_boost_resources THEN
    boost_resources(agent)  // Add CPU/memory context to next task
  ELSE IF idle_agents.count > 0 THEN
    handoff_task(agent → idle_agent)
  ELSE IF remaining_time > time_to_rerun(task) THEN
    kill_agent(agent)
    restart_with_adapted_task()
  ELSE
    enqueue_rollback()
  END IF
END IF
```

### 7.3 Capability-Aware Reallocation

When handing off a task, match the new agent to the task's **required capabilities**:

```
task.required_capabilities = ["code_analysis", "test_execution", "git_operations"]

candidate_agents = idle_agents.filter(agent ⇒
  jaccard(agent.capabilities, task.required_capabilities) > 0.7
)

IF candidate_agents.empty? THEN
  fallback to highest-overall-score idle agent
ELSE
  assign task to candidate_agents.max_by(score)
END IF
```

---

## 8. Inter-Agent Knowledge Transfer Protocols

### 8.1 Pattern Sharing

When agent A discovers a valuable pattern or optimization:

```elixir
def share_pattern(agent_a_id, pattern_type, pattern_data, affected_domain) do
  :telemetry.execute([:aiad, :knowledge_transfer, :pattern_share], %{
    from_agent: agent_a_id,
    pattern_type: pattern_type,
    affected_domain: affected_domain
  })
  
  relevant_agents = registry.filter(agent ⇒
    agent.domain == affected_domain
    ∧ agent in mission_workers
    ∧ agent.status == "running"
  )
  
  Enum.each(relevant_agents, fn agent_b ->
    PrismaticMcp.Blackboard.write("knowledge_transfer:#{agent_b.id}", %{
      from: agent_a_id,
      type: pattern_type,
      pattern: pattern_data,
      timestamp: DateTime.utc_now()
    })
  end)
end
```

### 8.2 Failure Pattern Propagation

When agent A encounters a failure class it can diagnose:

```yaml
failure_propagation:
  when: agent_a detects ERROR_CLASS_X
  
  steps:
    1. Classify error (e.g., "file_scope_overlap", "async_timeout")
    2. Broadcast failure pattern to all agents in SAME domain
    3. Include mitigation strategy (e.g., "retry with exponential backoff")
    4. Log pattern to blackboard: "failure_patterns:domain_Y"
    5. Any agent in domain_Y encountering ERROR_CLASS_X checks blackboard
       first, applies known mitigation, skips retry wastage
       
  expected_benefit: ">40% faster recovery for recurring failure classes"
```

### 8.3 Success Metric Sharing

After agent A completes a task phase successfully:

```elixir
def share_success_metrics(agent_a_id, phase, metrics) do
  PrismaticMcp.Blackboard.write("success_metrics:#{phase}", %{
    agent_id: agent_a_id,
    phase_time_ms: metrics.duration_ms,
    test_pass_rate: metrics.test_pass_rate,
    quality_score_delta: metrics.quality_score_delta,
    timestamp: DateTime.utc_now()
  })
  
  # Coordinator uses aggregated metrics to optimize task assignment
  # for remaining agents in same phase
end
```

---

## 9. Mission Checkpoint Synchronization & Rollback Procedures

### 9.1 Checkpoint Schema

```yaml
checkpoint:
  id: <UUID>
  mission_id: <UUID>
  phase: 1|2|3|...
  timestamp: <ISO8601>
  
  # Immutable hash of entire mission state
  state_hash: <SHA256>
  
  # Per-agent snapshots
  agents:
    "agent-id-1":
      status: "completed|running"
      progress: 0.85
      files_modified:
        - "apps/my_app/lib/foo.ex"
        - "apps/my_app/test/foo_test.exs"
      tests_passed: 142
      tests_failed: 0
      git_staged: false  # Dirty state
      
    "agent-id-2":
      ...
  
  # Coordinator state
  coordinator:
    agent_queue_depth: 3
    active_handoffs: 0
    resolved_conflicts: 2
    
  # Quality gate results at checkpoint
  quality_gates:
    compile: "pass"
    credo: "pass"
    zero: "pass"
    seal: "pass"
```

### 9.2 Checkpoint Strategy

```
ON phase_boundary (agent → coordinator):
  1. Coordinator signals PAUSE to all running agents
  2. Each agent flushes pending I/O, reports current state
  3. Coordinator takes snapshot of blackboard + all agent states
  4. Compute state_hash(all data)
  5. Store checkpoint to `.aiad/checkpoints/<mission_id>/<phase>.json`
  6. Signal RESUME to agents
  
INTERVAL: Every 2000ms OR on explicit phase boundary
  (whichever comes first)
  
RETENTION: Keep 3 most recent checkpoints (rolling buffer)
  Older checkpoints are archived or deleted
```

### 9.3 Atomic Rollback Procedure

```
IF agent_N fails with ERROR and ERROR.recoverable? == false THEN
  
  // Attempt 1: Graceful Error Containment
  1. Rollback_Agent_N_only() to its last clean checkpoint
  2. Re-launch Agent_N with adapted task (reduced scope)
  3. Wait for completion OR timeout(15s)
  
  IF success THEN
    CONTINUE mission
  ELSE
    // Attempt 2: Partial Mission Rollback
    4. Identify last-known-good phase boundary
    5. Rollback ALL agents to that checkpoint
    6. Re-run phase with Agent_N removed or swapped
    7. Wait for phase completion OR timeout(30s)
    
    IF success THEN
      CONTINUE mission
    ELSE
      // Attempt 3: Escalate to ARCHER SUPREME
      8. Log complete mission state + all checkpoints
      9. Signal COORDINATION_CRITICAL_FAILURE
      10. Pause mission; await human intervention OR ARCHER decision
    END IF
  END IF
END IF
```

### 9.4 Rollback Constraints

- **Rollback Depth**: MAX 3 levels (cannot unwind more than 3 checkpoints)
- **Atomic Guarantee**: All or nothing — partial rollbacks prohibited
- **Time Bound**: Rollback operation MUST complete in <30s OR escalate
- **State Consistency**: Verify state_hash match after rollback; if mismatch, escalate

---

## 10. Quality Gate Enforcement Across All Parallel Tracks

### 10.1 Pre-Fanout Quality Gates

Before launching any worker agents, Coordinator MUST validate:

```
gates = [
  compile:   mix compile --warnings-as-errors,
  seal:      mix check.seal,
  zero:      mix check.zero
]

FOR gate IN gates DO
  IF gate.run() == FAIL THEN
    raise COORDINATION_PRE_FANOUT_BLOCKED
    report gate_name, failing_files
    abort mission
  END IF
END FOR
```

### 10.2 Per-Agent Quality Gates (Async)

While workers execute, Coordinator sampler-threads run async quality checks:

```elixir
defp async_quality_sample(agent_id, mission_context) do
  # Every agent's modified files trigger a LIGHT quality scan
  # (subset of full gates, fast)
  
  interval_ms = 5000
  
  spawn(fn ->
    Stream.repeatedly(fn ->
      modified_files = get_agent_modified_files(agent_id)
      
      # Light checks on modified files only
      light_check = %{
        zero: run_zero_check_on_files(modified_files),
        seal: run_seal_check_on_files(modified_files)
      }
      
      if light_check.zero == :fail OR light_check.seal == :fail do
        # Alert Coordinator; agent may need task adjustment
        log_quality_alert(agent_id, light_check)
      end
      
      Process.sleep(interval_ms)
    end)
  end)
end
```

### 10.3 Post-Synthesis Blocking Gates

After all workers complete and Coordinator synthesizes, enforce FULL gates:

```
gates = [
  compile:   mix compile --warnings-as-errors,
  credo:     mix credo --strict (advisory),
  zero:      mix check.zero (BLOCKING),
  seal:      mix check.seal (BLOCKING),
  perf:      mix check.perf (BLOCKING),
  hygiene:   mix check.hygiene (BLOCKING),
  tach:      mix test (BLOCKING on impacted apps)
]

failed_gates = []
FOR gate IN gates DO
  IF gate.run() == FAIL THEN
    failed_gates.push(gate)
  END IF
END FOR

IF failed_gates.include?(:zero) OR failed_gates.include?(:seal) THEN
  raise COORDINATION_QUALITY_GATE_BLOCKED
  report all failing gates, files, details
  offer rollback OR require manual fix
ELSE IF failed_gates.length > 0 THEN
  warn but permit (advisory gates)
  report to output
ELSE
  PROCEED to commit/push
END IF
```

---

## 11. Telemetry & Comprehensive Reporting

### 11.1 Telemetry Events

```elixir
# When fanout starts
:telemetry.execute(
  [:aiad, :supreme_coordination, :fanout_start],
  %{
    coordinator_id: coordinator.id,
    agent_count: length(workers),
    mission_class: classified.complexity
  },
  %{
    command: "/archer-supreme",
    timestamp: DateTime.utc_now()
  }
)

# Per-agent progress update (every heartbeat)
:telemetry.execute(
  [:aiad, :supreme_coordination, :agent_heartbeat],
  %{agent_id: agent.id, progress: 0.75},
  %{mission_id: mission_id, timestamp: ...}
)

# Conflict detection
:telemetry.execute(
  [:aiad, :supreme_coordination, :conflict_detected],
  %{conflict_type: "file_scope_overlap", agent_a: ..., agent_b: ...},
  %{mission_id: mission_id, resolved_by: "reallocate", ...}
)

# Checkpoint taken
:telemetry.execute(
  [:aiad, :supreme_coordination, :checkpoint],
  %{phase: 1, agent_count: 8, state_hash_bits: 256},
  %{mission_id: mission_id, ...}
)

# Mission complete
:telemetry.execute(
  [:aiad, :supreme_coordination, :mission_complete],
  %{
    agents_launched: 8,
    agents_succeeded: 8,
    agents_failed: 0,
    total_duration_ms: 45000,
    quality_gates_passed: 7,
    quality_gates_failed: 0,
    checkpoints_taken: 3,
    rollbacks_triggered: 0
  },
  %{command: "/archer-supreme", mission_id: mission_id, ...}
)
```

### 11.2 Mission Summary Report

Every impossible mission MUST produce a comprehensive report:

```markdown
# Supreme Coordination Mission Report — <mission_id>

**Command**: /archer-supreme "fix all type system regressions"
**Mission Status**: ✅ SUCCESS (with 1 warning)
**Total Duration**: 3m 45s

## Executive Summary
- **Agents Launched**: 8 (1 coordinator + 7 workers)
- **Agents Completed**: 8/8 (100%)
- **Conflicts Detected**: 2 (both resolved via reallocation)
- **Checkpoints**: 3/3 phases completed
- **Rollbacks**: 0
- **Quality Gates**: 7/7 PASS

## Agent Performance Matrix

| Agent ID | Domain | Tasks | Progress | Perf Score | Status |
|----------|--------|-------|----------|------------|--------|
| supreme-commander | coordination | N/A | 100% | 0.99 | ✅ |
| type-system-specialist | type | 4 | 100% | 0.98 | ✅ |
| error-detection-agent | verification | 3 | 100% | 0.95 | ✅ |
| ... | ... | ... | ... | ... | ... |

## Conflict Resolution Timeline

1. **t=5s**: File scope overlap detected between agent-2 and agent-5
   - **Resolution**: agent-5 reallocated to different file scope
   - **Result**: Success

2. **t=28s**: Agent-3 progress lag >30%
   - **Resolution**: resource boost + task handoff to idle agent
   - **Result**: Agent-3 recovered, completed on time

## Quality Gate Results

```
PRE-FANOUT:
  ✅ compile (0 warnings)
  ✅ seal (0 issues)
  ✅ zero (0 rescues)

POST-SYNTHESIS:
  ✅ compile (0 warnings)
  ✅ credo (2 style suggestions, advisory)
  ✅ zero (0 rescues)
  ✅ seal (0 issues)
  ✅ perf (all thresholds met)
  ✅ hygiene (clean)
  ⏳ test (142 passed, 0 failed)
```

## Knowledge Transfer Summary

- **3 patterns shared** between agents (type inference optimization, error recovery pattern, scope validation shortcut)
- **2 failure patterns propagated** (async timeout handling, file lock resolution)
- **5 success metrics logged** (avg test pass rate: 99.2%, avg phase time: 28.4s)

## Checkpoints & Recovery Capability

- **Checkpoint 1** (phase 1 boundary): t=45s, 7 agents, state_hash=`abc123...`
- **Checkpoint 2** (phase 2 boundary): t=95s, 8 agents, state_hash=`def456...`
- **Checkpoint 3** (phase 3 boundary): t=140s, 8 agents, state_hash=`ghi789...`
- **Max Rollback Depth**: 3 (all checkpoints recoverable)

## Recommendations

- None; all systems nominal.
```

---

## 12. Regression Tests & Validation

Tests MUST cover (in `apps/prismatic/test/mix/tasks/aiad/coordination/supreme_coordination_test.exs`):

- **Parser unit tests**: Extracts `coordinator_agent`, `min_agents`, `max_agents` from command files
- **Eligibility tests**: Correctly identifies eligible commands (impossible-mission, crisis, multi-agent)
- **Directive detection**: Recognizes canonical markers, rejects invalid blocks
- **Scope conflict detection**: Correctly identifies overlapping file globs
- **Rebalancing logic**: Correctly triggers reallocation on >30% lag
- **Checkpoint idempotency**: Taking/restoring checkpoints preserves state
- **Rollback atomic**: Multi-agent rollback all-or-nothing semantics
- **Quality gate enforcement**: Blocks on ZERO/SEAL/PERF, warns on others
- **Golden tests**: `/archer-supreme`, `/orchestrate-enhanced`, `/emergency` after patch contain directive with correct min/max
- **Telemetry coverage**: All events emitted correctly

---

## 13. Change Management

Updating this protocol requires:

1. Editing this file with full rationale + justification
2. Bumping `min_agents`/`max_agents` in configuration defaults (if changed)
3. Running `mix aiad.coordination.validate_supremacy --apply` to patch all eligible commands
4. Verifying all regression tests pass: `mix test apps/prismatic/test/mix/tasks/aiad/coordination/`
5. Updating `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` if cross-protocol implications exist
6. Refreshing `.claude/COMMAND_REGISTRY.md`

---

## 14. Interplay with COMMAND_ORCHESTRATION_RUNTIME.md

**COMMAND_ORCHESTRATION_RUNTIME.md** (v1.0.0) handles:
- ✅ Automatic agent selection from registry
- ✅ Basic parallel fanout (simultaneous Task/Agent calls)
- ✅ Minimal quality gates post-synthesis

**SUPREME_AGENT_COORDINATION_PROTOCOL.md** (v1.0.0) **enhances** by adding:
- ✅ Real-time monitoring & adaptive rebalancing (§5)
- ✅ Conflict-free file scoping with runtime conflict detection (§6)
- ✅ Dynamic load balancing by performance (§7)
- ✅ Inter-agent knowledge transfer (§8)
- ✅ Checkpoint/rollback procedures (§9)
- ✅ Async quality sampling + post-synthesis blocking gates (§10)
- ✅ Comprehensive telemetry & mission reports (§11)

Impossible-mission commands (`category: impossible|crisis|emergency`) MUST follow SUPREME protocol. Standard commands (`category: orchestration`) MAY use COMMAND_ORCHESTRATION_RUNTIME alone.

---

## 15. Success Targets (10x Improvement Goals)

| Metric | Current (est.) | Target | Improvement |
|--------|----------------|--------|------------|
| **Parallel mission completion time** | 45-60s (8 agents) | 8-12s (8 agents, 4 tracks) | **5x–7x** |
| **Agent coordination speed** (conflict detection) | 5-10s | 500ms (real-time heartbeat) | **10x–20x** |
| **Conflict resolution** | Manual (30-60s) | Automatic (1-5s) | **6x–60x** |
| **Recovery from single-agent failure** | Rollback entire mission (120s) | Isolate + reallocate (5-10s) | **12x–24x** |
| **Quality gate pass rate on first try** | 85% | 99%+ | **1.16x** (but saved time huge) |
| **Knowledge transfer impact** | N/A (not tracked) | 40% faster recovery for recurring errors | **New capability** |

---

## Version History

- **1.0.0** (2026-05-23): Initial Supreme Coordination Protocol. Defines real-time monitoring, conflict-free scoping, dynamic load balancing, knowledge transfer, checkpoint/rollback, and quality gates for impossible-mission parallel execution. Authority: ARCHER SUPREME. Targets 5-10x improvement in mission effectiveness.

---

**Version**: 1.0.0  
**Effective Date**: 2026-05-23  
**Owner**: ARCHER SUPREME coordination authority  
**Status**: ACTIVE — canonical contract for supreme agent orchestration
