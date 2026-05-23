# Real-Time Coordination Monitoring System Design

**Version**: 1.0.0  
**Status**: SPECIFICATION — canonical monitoring architecture for parallel agent missions  
**Authority**: ARCHER SUPREME coordination  
**Basis**: SUPREME_AGENT_COORDINATION_PROTOCOL.md §5  
**Implementation Target**: Elixir GenServer + MCP blackboard  

---

## Overview

This document specifies the **real-time monitoring system** that enables the Supreme Coordinator to track all parallel worker agents, detect conflicts/stalls in <500ms, and drive adaptive rebalancing decisions in §5 of the Supreme Coordination Protocol.

The system comprises:

1. **Coordinator Supervisor** — boots the meta-agent and spawns monitoring subsystems
2. **Agent Health Monitor** — per-agent heartbeat + resource tracking
3. **Conflict Detector** — real-time file scope + resource contention detection
4. **Load Rebalancer** — adaptive task redistribution engine
5. **Blackboard Bridge** — MCP blackboard read/write with atomic semantics
6. **Telemetry Sink** — events for dashboards and post-mission analysis

---

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                    Mission Launch                               │
└──────────────────────┬──────────────────────────────────────────┘
                       │
                       v
        ┌──────────────────────────────┐
        │   Coordinator Supervisor     │
        │  (Prime GenServer)           │
        └──┬───────────────────────┬───┘
           │                       │
        ┌──v──────────────┐   ┌────v────────────────┐
        │ Health Monitor  │   │ Blackboard Bridge   │
        │ (async stream)  │   │ (atomic r/w)        │
        └──┬──────────────┘   └────┬─────────────────┘
           │                       │
        ┌──v──────────────┐   ┌────v────────────────┐
        │ Conflict        │   │ Checkpoint Writer   │
        │ Detector        │   │ (interval-driven)   │
        └──┬──────────────┘   └────┬─────────────────┘
           │                       │
        ┌──v──────────────────────v────┐
        │  Load Rebalancer             │
        │  (decision engine)           │
        └──┬───────────────────────────┘
           │
      ┌────v─────────────────────┐
      │ Telemetry Emitter        │
      │ (:telemetry.execute)     │
      └──────────────────────────┘
           │
      Worker Agents (async Tasks/Agents)
      [Agent 1] [Agent 2] ... [Agent N]
```

---

## 1. Coordinator Supervisor

### 1.1 Module Definition

```elixir
defmodule Prismatic.Coordination.CoordinatorSupervisor do
  @moduledoc """
  Boots the Supreme Coordinator and spins up all monitoring subsystems.
  
  Responsibilities:
    - Validate coordinator readiness
    - Initialize blackboard state
    - Spawn health monitor, conflict detector, rebalancer
    - Coordinate worker agent fanout
    - Orchestrate final synthesis + quality gates
  """

  use GenServer
  require Logger

  alias Prismatic.Coordination.HealthMonitor
  alias Prismatic.Coordination.ConflictDetector
  alias Prismatic.Coordination.LoadRebalancer
  alias Prismatic.Coordination.BlackboardBridge
  alias Prismatic.Coordination.CheckpointWriter

  defstruct [
    :mission_id,
    :mission_context,
    :coordinator_agent,
    :worker_agents,
    :health_monitor_pid,
    :conflict_detector_pid,
    :load_rebalancer_pid,
    :blackboard_bridge_pid,
    :checkpoint_writer_pid,
    :mission_start_time,
    :status  # :initializing | :running | :pausing | :resuming | :synthesis | :done
  ]

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(opts) do
    mission_id = Keyword.fetch!(opts, :mission_id)
    mission_context = Keyword.fetch!(opts, :mission_context)
    coordinator_agent = Keyword.fetch!(opts, :coordinator_agent)
    worker_agents = Keyword.fetch!(opts, :worker_agents)

    Logger.info("[Coordinator] Initializing mission #{mission_id}")
    Logger.info("[Coordinator] Coordinator: #{coordinator_agent.id}")
    Logger.info("[Coordinator] Workers: #{length(worker_agents)} agents")

    # Validate coordinator agent health
    case validate_coordinator(coordinator_agent) do
      :ok ->
        {:ok, state} =
          initialize_state(
            mission_id,
            mission_context,
            coordinator_agent,
            worker_agents
          )

        # Initialize blackboard
        BlackboardBridge.init_mission_state(mission_id, state)

        # Boot subsystems
        {:ok, hm_pid} = HealthMonitor.start_link(mission_id: mission_id, workers: worker_agents)
        {:ok, cd_pid} = ConflictDetector.start_link(mission_id: mission_id, workers: worker_agents)
        {:ok, lr_pid} = LoadRebalancer.start_link(mission_id: mission_id, workers: worker_agents)
        {:ok, bb_pid} = BlackboardBridge.start_link(mission_id: mission_id)
        {:ok, cw_pid} = CheckpointWriter.start_link(mission_id: mission_id)

        state = %{
          state
          | health_monitor_pid: hm_pid,
            conflict_detector_pid: cd_pid,
            load_rebalancer_pid: lr_pid,
            blackboard_bridge_pid: bb_pid,
            checkpoint_writer_pid: cw_pid,
            mission_start_time: System.monotonic_time(:millisecond),
            status: :running
        }

        :telemetry.execute(
          [:aiad, :supreme_coordination, :coordinator_boot],
          %{worker_count: length(worker_agents)},
          %{mission_id: mission_id, coordinator: coordinator_agent.id}
        )

        {:ok, state}

      {:error, reason} ->
        Logger.error("[Coordinator] Coordinator validation failed: #{reason}")
        {:error, reason}
    end
  end

  # Handle reports from subsystems
  def handle_info({:agent_stalled, agent_id, lag_ms}, state) do
    Logger.warn("[Coordinator] Agent stalled: #{agent_id} (lag: #{lag_ms}ms)")

    # Trigger load rebalancer decision
    LoadRebalancer.evaluate_rebalance(state.load_rebalancer_pid, agent_id, state)

    {:noreply, state}
  end

  def handle_info({:conflict_detected, agent_a, agent_b, conflict_type}, state) do
    Logger.warn("[Coordinator] Conflict: #{agent_a} ⚡ #{agent_b} (#{conflict_type})")

    :telemetry.execute(
      [:aiad, :supreme_coordination, :conflict_detected],
      %{type: conflict_type},
      %{mission_id: state.mission_id, agents: [agent_a, agent_b]}
    )

    # Mark in blackboard for later analysis
    BlackboardBridge.log_conflict(
      state.blackboard_bridge_pid,
      agent_a,
      agent_b,
      conflict_type
    )

    {:noreply, state}
  end

  def handle_info({:checkpoint_ready, phase}, state) do
    Logger.info("[Coordinator] Checkpoint phase #{phase} ready")

    CheckpointWriter.write_checkpoint(
      state.checkpoint_writer_pid,
      phase,
      state
    )

    {:noreply, state}
  end

  def handle_info({:mission_synthesis_request}, state) do
    Logger.info("[Coordinator] Synthesis phase initiated")

    # Pause all agents
    signal_all_workers(state.worker_agents, :pause)

    # Await final reports
    Process.sleep(2000)

    # Collect all results from blackboard
    results = BlackboardBridge.collect_mission_results(state.blackboard_bridge_pid)

    # Synthesize
    synthesized = synthesize_results(results, state)

    # Resume agents for final cleanup
    signal_all_workers(state.worker_agents, :resume)

    # Run quality gates
    gate_results = run_quality_gates(state)

    # Final report
    generate_mission_report(state, synthesized, gate_results)

    {:noreply, %{state | status: :done}}
  end

  # Private helpers
  defp validate_coordinator(agent) do
    cond do
      agent.authority_level != "supreme" && agent.role != "coordinator" ->
        {:error, "Coordinator must have authority_level=supreme or role=coordinator"}

      not Enum.member?(agent.tools || [], "Task") ->
        {:error, "Coordinator must have Task tool"}

      agent.status == "deprecated" ->
        {:error, "Coordinator agent is deprecated"}

      true ->
        :ok
    end
  end

  defp initialize_state(mission_id, mission_context, coordinator_agent, worker_agents) do
    state = %__MODULE__{
      mission_id: mission_id,
      mission_context: mission_context,
      coordinator_agent: coordinator_agent,
      worker_agents: worker_agents
    }

    {:ok, state}
  end

  defp signal_all_workers(workers, signal) do
    Enum.each(workers, fn agent ->
      Logger.info("[Coordinator] Signaling #{agent.id}: #{signal}")
      # In real implementation, signal via blackboard or agent message queue
      BlackboardBridge.signal_agent(agent.id, signal)
    end)
  end
end
```

---

## 2. Agent Health Monitor

### 2.1 Real-Time Heartbeat Tracking

```elixir
defmodule Prismatic.Coordination.HealthMonitor do
  @moduledoc """
  Monitors all worker agent health in real-time via blackboard updates.
  
  Emits agent_status updates to coordinator.
  Detects stalls (lag >30% vs peers).
  """

  use GenServer
  require Logger

  alias Prismatic.Coordination.BlackboardBridge

  @heartbeat_interval 500  # ms between checks
  @stall_threshold 0.30    # 30% lag = stall
  @stale_timeout 15000     # ms before agent marked dead

  defstruct [:mission_id, :workers, :performance_history, :last_check_time]

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: {:local, :"#{__MODULE__}_#{Keyword.fetch!(opts, :mission_id)}"})
  end

  def init(opts) do
    mission_id = Keyword.fetch!(opts, :mission_id)
    workers = Keyword.fetch!(opts, :workers)

    Logger.info("[HealthMonitor] Starting for mission #{mission_id}")

    state = %__MODULE__{
      mission_id: mission_id,
      workers: workers,
      performance_history: %{},
      last_check_time: System.monotonic_time(:millisecond)
    }

    # Schedule first check
    schedule_next_check()

    {:ok, state}
  end

  def handle_info(:check_health, state) do
    new_state = check_all_agents(state)
    schedule_next_check()
    {:noreply, new_state}
  end

  defp check_all_agents(state) do
    now = System.monotonic_time(:millisecond)

    agent_statuses =
      Enum.map(state.workers, fn agent ->
        status = read_agent_status(state.mission_id, agent.id)
        {agent.id, status}
      end)
      |> Map.new()

    # Compute peer average progress
    avg_progress =
      agent_statuses
      |> Enum.filter(fn {_, status} -> status.status == "running" end)
      |> Enum.map(fn {_, status} -> status.progress end)
      |> average()

    # Detect stalls
    Enum.each(agent_statuses, fn {agent_id, status} ->
      case detect_stall(status, avg_progress) do
        {:stalled, lag_ms} ->
          Logger.warn("[HealthMonitor] Stall detected: #{agent_id} (lag: #{lag_ms}ms)")
          send(:coordinator, {:agent_stalled, agent_id, lag_ms})

        {:dead, idle_ms} ->
          Logger.error("[HealthMonitor] Agent dead: #{agent_id} (idle: #{idle_ms}ms)")
          send(:coordinator, {:agent_dead, agent_id, idle_ms})

        :healthy ->
          nil
      end
    end)

    # Update history
    history = state.performance_history
    |> Map.put(:latest, agent_statuses)
    |> append_history(now, agent_statuses, 300000)  # 5min window

    %{state | performance_history: history, last_check_time: now}
  end

  defp read_agent_status(mission_id, agent_id) do
    BlackboardBridge.read("#{mission_id}:agent_health:#{agent_id}") ||
      %{status: "unknown", progress: 0, last_heartbeat: nil}
  end

  defp detect_stall(status, avg_progress) do
    case status.status do
      "dead" ->
        {:dead, System.monotonic_time(:millisecond) - (status.last_heartbeat || 0)}

      "running" ->
        lag_ratio = 1.0 - (status.progress / (avg_progress + 0.01))

        if lag_ratio > @stall_threshold do
          {:stalled, trunc(lag_ratio * 1000)}
        else
          :healthy
        end

      _ ->
        :healthy
    end
  end

  defp schedule_next_check do
    Process.send_after(self(), :check_health, @heartbeat_interval)
  end

  defp average([]), do: 0.5
  defp average(list), do: Enum.sum(list) / length(list)

  defp append_history(history, _now, _data, _window_ms) do
    # Keep rolling window of performance snapshots
    # Evict old entries older than window_ms
    history
  end
end
```

---

## 3. Conflict Detector

### 3.1 File Scope + Resource Contention Detection

```elixir
defmodule Prismatic.Coordination.ConflictDetector do
  @moduledoc """
  Detects overlapping file scopes and resource contention in real-time.
  Emits conflict_detected messages to coordinator.
  """

  use GenServer
  require Logger

  alias Prismatic.Coordination.BlackboardBridge

  @check_interval 1000  # ms between scope checks

  defstruct [:mission_id, :workers, :worker_scopes, :last_scopes]

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: {:local, :"#{__MODULE__}_#{Keyword.fetch!(opts, :mission_id)}"})
  end

  def init(opts) do
    mission_id = Keyword.fetch!(opts, :mission_id)
    workers = Keyword.fetch!(opts, :workers)

    # Pre-load static file scopes
    worker_scopes = Enum.map(workers, fn agent -> {agent.id, agent.file_scope || []} end) |> Map.new()

    Logger.info("[ConflictDetector] Starting for mission #{mission_id}")

    state = %__MODULE__{
      mission_id: mission_id,
      workers: workers,
      worker_scopes: worker_scopes,
      last_scopes: worker_scopes
    }

    schedule_next_check()
    {:ok, state}
  end

  def handle_info(:detect_conflicts, state) do
    new_state = check_for_conflicts(state)
    schedule_next_check()
    {:noreply, new_state}
  end

  defp check_for_conflicts(state) do
    # Check for file scope overlaps (static)
    detect_file_scope_overlaps(state)

    # Check for dynamic resource contention (from blackboard)
    detect_resource_contention(state)
  end

  defp detect_file_scope_overlaps(state) do
    agents = Enum.sort_by(state.worker_scopes, &elem(&1, 0))

    Enum.reduce(agents, [], fn {agent_a_id, scope_a}, conflicts ->
      overlapping =
        Enum.filter(agents, fn {agent_b_id, scope_b} ->
          agent_b_id > agent_a_id &&  # Avoid duplicate checks
            scopes_overlap?(scope_a, scope_b)
        end)

      Enum.each(overlapping, fn {agent_b_id, _} ->
        Logger.warn("[ConflictDetector] Scope overlap: #{agent_a_id} ⚡ #{agent_b_id}")

        send(:coordinator, {:conflict_detected, agent_a_id, agent_b_id, :file_scope_overlap})

        BlackboardBridge.log_conflict(
          state.mission_id,
          agent_a_id,
          agent_b_id,
          :file_scope_overlap
        )
      end)

      conflicts ++ overlapping
    end)
  end

  defp detect_resource_contention(state) do
    # Read locks from blackboard
    locks = BlackboardBridge.read("#{state.mission_id}:resource_locks") || %{}

    Enum.each(locks, fn {resource, holders} when is_list(holders) and length(holders) > 1 ->
      [agent_a | rest] = holders

      Enum.each(rest, fn agent_b ->
        Logger.warn("[ConflictDetector] Resource contention: #{agent_a} ⚡ #{agent_b} (#{resource})")

        send(:coordinator, {:conflict_detected, agent_a, agent_b, :resource_contention})
      end)
    end)
  end

  defp scopes_overlap?(scope_a, scope_b) do
    # Use glob matching to check file path overlap
    # Simplified: convert to sets and check intersection
    set_a = MapSet.new(scope_a)
    set_b = MapSet.new(scope_b)

    !MapSet.disjoint?(set_a, set_b)
  end

  defp schedule_next_check do
    Process.send_after(self(), :detect_conflicts, @check_interval)
  end
end
```

---

## 4. Load Rebalancer

### 4.1 Adaptive Task Redistribution Engine

```elixir
defmodule Prismatic.Coordination.LoadRebalancer do
  @moduledoc """
  Makes rebalancing decisions when agents lag or fail.
  
  Decisions:
    1. Boost resources to lagging agent
    2. Hand off task to idle agent
    3. Queue rollback if neither works
  """

  use GenServer
  require Logger

  alias Prismatic.Coordination.BlackboardBridge

  @resource_boost_timeout 5000
  @handoff_timeout 10000
  @rollback_trigger_timeout 15000

  defstruct [:mission_id, :workers, :idle_agents, :active_tasks]

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: {:local, :"#{__MODULE__}_#{Keyword.fetch!(opts, :mission_id)}"})
  end

  def init(opts) do
    mission_id = Keyword.fetch!(opts, :mission_id)
    workers = Keyword.fetch!(opts, :workers)

    Logger.info("[LoadRebalancer] Starting for mission #{mission_id}")

    state = %__MODULE__{
      mission_id: mission_id,
      workers: workers,
      idle_agents: MapSet.new(Enum.map(workers, & &1.id)),
      active_tasks: %{}
    }

    {:ok, state}
  end

  def evaluate_rebalance(pid, stalled_agent_id, _coordinator_state) do
    GenServer.cast(pid, {:evaluate_rebalance, stalled_agent_id})
  end

  def handle_cast({:evaluate_rebalance, stalled_agent_id}, state) do
    Logger.info("[LoadRebalancer] Evaluating rebalance for #{stalled_agent_id}")

    new_state =
      case attempt_resource_boost(stalled_agent_id, state) do
        {:ok, new_state} ->
          Logger.info("[LoadRebalancer] Boosted #{stalled_agent_id}")
          new_state

        :failed ->
          case attempt_task_handoff(stalled_agent_id, state) do
            {:ok, new_state} ->
              Logger.info("[LoadRebalancer] Handed off task from #{stalled_agent_id}")
              new_state

            :failed ->
              Logger.warn("[LoadRebalancer] Queueing rollback for #{stalled_agent_id}")
              queue_rollback(stalled_agent_id, state)
              state
          end
      end

    {:noreply, new_state}
  end

  defp attempt_resource_boost(agent_id, state) do
    # Attempt to allocate more CPU/memory context to agent
    # Implementation: write to blackboard requesting boost

    case BlackboardBridge.request_resource_boost(state.mission_id, agent_id) do
      :ok ->
        :telemetry.execute(
          [:aiad, :supreme_coordination, :resource_boost],
          %{agent_id: agent_id},
          %{mission_id: state.mission_id}
        )

        {:ok, state}

      :error ->
        :failed
    end
  end

  defp attempt_task_handoff(stalled_agent_id, state) do
    # Find idle agent with compatible capabilities
    idle = state.idle_agents
    task = state.active_tasks[stalled_agent_id]

    compatible_idle =
      Enum.filter(idle, fn idle_agent_id ->
        agent = Enum.find(state.workers, &(&1.id == idle_agent_id))
        capability_match?(agent, task)
      end)

    case compatible_idle do
      [recipient_id | _] ->
        :telemetry.execute(
          [:aiad, :supreme_coordination, :task_handoff],
          %{from: stalled_agent_id, to: recipient_id},
          %{mission_id: state.mission_id}
        )

        new_active = state.active_tasks
        |> Map.delete(stalled_agent_id)
        |> Map.put(recipient_id, task)

        new_idle = state.idle_agents
        |> MapSet.delete(recipient_id)
        |> MapSet.put(stalled_agent_id)

        {:ok, %{state | active_tasks: new_active, idle_agents: new_idle}}

      [] ->
        :failed
    end
  end

  defp queue_rollback(agent_id, state) do
    Logger.error("[LoadRebalancer] Queueing rollback for #{agent_id}")

    BlackboardBridge.queue_rollback(state.mission_id, agent_id)
  end

  defp capability_match?(agent, task) do
    # Check if agent's capabilities ⊇ task's required_capabilities
    agent_caps = MapSet.new(agent.capabilities || [])
    task_caps = MapSet.new(task.required_capabilities || [])

    MapSet.subset?(task_caps, agent_caps)
  end
end
```

---

## 5. Blackboard Bridge

### 5.1 Atomic MCP Blackboard Operations

```elixir
defmodule Prismatic.Coordination.BlackboardBridge do
  @moduledoc """
  Provides thread-safe access to MCP blackboard for mission state.
  Maintains atomic semantics for concurrent agent updates.
  """

  use GenServer
  require Logger

  @default_timeout 5000

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: {:local, :"#{__MODULE__}_#{Keyword.fetch!(opts, :mission_id)}"})
  end

  def init(opts) do
    mission_id = Keyword.fetch!(opts, :mission_id)
    Logger.info("[BlackboardBridge] Starting for mission #{mission_id}")

    {:ok, %{mission_id: mission_id}}
  end

  def init_mission_state(mission_id, state) do
    # Initialize top-level blackboard key with mission structure
    write(
      "#{mission_id}:state",
      %{
        mission_id: mission_id,
        status: "running",
        started_at: DateTime.utc_now(),
        checkpoints: [],
        conflicts: []
      }
    )
  end

  def read(key, timeout \\ @default_timeout) do
    case PrismaticMcp.Blackboard.read(key) do
      {:ok, value} -> value
      :error -> nil
      :timeout -> {:error, :timeout}
    end
  end

  def write(key, value, timeout \\ @default_timeout) do
    case PrismaticMcp.Blackboard.write(key, value) do
      :ok -> :ok
      :error -> {:error, :write_failed}
      :timeout -> {:error, :timeout}
    end
  end

  def signal_agent(agent_id, signal) do
    write("agent:#{agent_id}:signal", signal)
  end

  def log_conflict(mission_id, agent_a, agent_b, conflict_type) do
    key = "#{mission_id}:conflicts"
    conflicts = read(key) || []

    new_conflict = %{
      agent_a: agent_a,
      agent_b: agent_b,
      type: conflict_type,
      timestamp: DateTime.utc_now()
    }

    write(key, conflicts ++ [new_conflict])
  end

  def request_resource_boost(mission_id, agent_id) do
    # Async request; check response later
    write("#{mission_id}:resource_boost_request:#{agent_id}", true)
    :ok
  end

  def queue_rollback(mission_id, agent_id) do
    key = "#{mission_id}:rollback_queue"
    queue = read(key) || []
    write(key, queue ++ [agent_id])
  end

  def collect_mission_results(pid) do
    # Coordinator calls this during synthesis
    # Collects all blackboard entries for the mission
    {:ok, %{}}
  end
end
```

---

## 6. Checkpoint Writer

### 6.1 Periodic Checkpoint Persistence

```elixir
defmodule Prismatic.Coordination.CheckpointWriter do
  @moduledoc """
  Writes mission checkpoints at phase boundaries and periodic intervals.
  Maintains rolling 3-level checkpoint buffer.
  """

  use GenServer
  require Logger

  @checkpoint_interval 2000  # ms
  @checkpoint_dir ".aiad/checkpoints"

  defstruct [:mission_id, :checkpoint_dir, :checkpoint_queue, :phase]

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: {:local, :"#{__MODULE__}_#{Keyword.fetch!(opts, :mission_id)}"})
  end

  def init(opts) do
    mission_id = Keyword.fetch!(opts, :mission_id)
    checkpoint_dir = "#{@checkpoint_dir}/#{mission_id}"

    File.mkdir_p!(checkpoint_dir)

    Logger.info("[CheckpointWriter] Starting for mission #{mission_id}")

    state = %__MODULE__{
      mission_id: mission_id,
      checkpoint_dir: checkpoint_dir,
      checkpoint_queue: [],
      phase: 0
    }

    schedule_next_checkpoint()

    {:ok, state}
  end

  def handle_info(:write_checkpoint, state) do
    new_state = take_checkpoint(state)
    schedule_next_checkpoint()
    {:noreply, new_state}
  end

  defp take_checkpoint(state) do
    checkpoint = %{
      id: UUID.uuid4(),
      mission_id: state.mission_id,
      phase: state.phase,
      timestamp: DateTime.utc_now(),
      state_hash: compute_state_hash(state),
      agents: collect_agent_states(state)
    }

    path = "#{state.checkpoint_dir}/phase_#{state.phase}.json"
    File.write!(path, Jason.encode!(checkpoint))

    Logger.info("[CheckpointWriter] Checkpoint #{state.phase} written")

    :telemetry.execute(
      [:aiad, :supreme_coordination, :checkpoint],
      %{phase: state.phase},
      %{mission_id: state.mission_id}
    )

    # Keep only 3 most recent checkpoints
    prune_old_checkpoints(state)

    %{state | checkpoint_queue: [checkpoint | state.checkpoint_queue] |> Enum.take(3)}
  end

  defp compute_state_hash(state) do
    state
    |> Map.from_struct()
    |> Jason.encode!()
    |> (:crypto.hash(:sha256))
    |> Base.encode16()
  end

  defp collect_agent_states(state) do
    # Read all agent health from blackboard
    %{}
  end

  defp prune_old_checkpoints(state) do
    # Keep only 3 most recent
    File.ls!(state.checkpoint_dir)
    |> Enum.filter(&String.match?(&1, ~r/phase_\d+\.json/))
    |> Enum.sort()
    |> Enum.drop(-3)
    |> Enum.each(&File.rm!("#{state.checkpoint_dir}/#{&1}"))
  end

  defp schedule_next_checkpoint do
    Process.send_after(self(), :write_checkpoint, @checkpoint_interval)
  end
end
```

---

## 7. Integration with AIAD Task Tool

When `/archer-supreme` or `/orchestrate-enhanced` is invoked:

```elixir
# In the orchestration command handler:

def execute_impossible_mission(mission_text, opts) do
  mission_id = UUID.uuid4()
  mission_context = classify_mission(mission_text)

  # Select coordinator + workers (§4 of Supreme Coordination Protocol)
  {:ok, coordinator} = select_coordinator(mission_context)
  {:ok, workers} = select_workers(mission_context, coordinator)

  # Boot coordinator supervisor + monitoring
  {:ok, _coord_sup} = CoordinatorSupervisor.start_link(
    mission_id: mission_id,
    mission_context: mission_context,
    coordinator_agent: coordinator,
    worker_agents: workers
  )

  # Launch coordinator first
  {:ok, coord_result} = Task.await(
    Task.async(fn ->
      invoke_agent(coordinator, mission_text, mission_context)
    end)
  )

  # Coordinator orchestrates worker fanout + monitoring
  # (rest handled by monitoring subsystems)

  # Wait for mission completion
  wait_for_mission_completion(mission_id)
end
```

---

## Success Metrics

| Metric | Target | Measurement |
|--------|--------|------------|
| **Conflict detection latency** | <500ms | Time from conflict occurrence to detection |
| **Stall detection latency** | <1000ms | Time from agent stall to coordinator awareness |
| **Reallocation decision time** | <2000ms | Time from detection to executing rebalance |
| **Checkpoint write time** | <500ms | Duration of atomic checkpoint snapshot |
| **Telemetry event latency** | <50ms | Time from event to emission |
| **False positive rate** | <2% | Incorrectly flagged stalls/conflicts |

---

**Version**: 1.0.0  
**Effective Date**: 2026-05-23  
**Status**: SPECIFICATION — ready for Elixir implementation
