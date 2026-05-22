# Infinite Scalability — Core Architectural Patterns

**Version**: 1.0.0 | **Focus**: Reusable patterns for unlimited growth | **Audience**: Architects, senior engineers

---

## 1. Multi-Tier Cache Pattern

**Problem**: Single cache (ETS) doesn't scale across nodes; invalidation is hard.

**Solution**: Three-tier caching with automatic promotion and coherency.

```
Request
  ↓
L1 Cache (Cachex)         [Hit → return in <1ms]
  ↓ Miss
L2 Cache (Memcache)       [Hit → promote to L1, return in <10ms]
  ↓ Miss
L3 Cache (PostgreSQL)     [Hit → promote to L1+L2, return in <100ms]
  ↓ Miss
Source (OSINT/API)        [Fetch, store in all 3 tiers, return in <1s]

Write Path:
  New/Updated Value
  ↓
  L1 (Cachex) + L2 (Memcache) + L3 (PostgreSQL)
  ↓
  Broadcast Invalidation (PubSub)
  ↓
  All nodes update L1 (Cachex)
```

**Implementation Pattern**:

```elixir
defmodule MyApp.Cache do
  @hit_weight_l1 10       # L1 hit = 10 points (fastest)
  @hit_weight_l2 5        # L2 hit = 5 points
  @hit_weight_l3 1        # L3 hit = 1 point (slowest)
  
  def get_with_stats(key, opts \\ []) do
    case try_all_tiers(key) do
      {:hit, :l1, value} ->
        {:ok, value}  # Fast path, already have it
      
      {:hit, :l2, value} ->
        # Promote to L1
        Cachex.put(:l1, key, value, opts)
        {:ok, value}
      
      {:hit, :l3, value} ->
        # Promote to both L1 and L2
        Cachex.put(:l1, key, value, opts)
        Memcache.set(key, value, opts)
        {:ok, value}
      
      :miss ->
        # Fetch from source
        case fetch_from_source(key) do
          {:ok, value} ->
            # Store in all tiers
            Cachex.put(:l1, key, value, opts)
            Memcache.set(key, value, opts)
            store_in_db(key, value)
            {:ok, value}
          
          {:error, _} = err ->
            err
        end
    end
  end
  
  defp try_all_tiers(key) do
    with :miss <- try_l1(key),
         :miss <- try_l2(key),
         :miss <- try_l3(key) do
      :miss
    end
  end
  
  defp try_l1(key) do
    case Cachex.get(:l1, key) do
      {:ok, value} when value != nil -> {:hit, :l1, value}
      _ -> :miss
    end
  end
  
  defp try_l2(key) do
    case Memcache.get(key) do
      {:ok, value} -> {:hit, :l2, value}
      _ -> :miss
    end
  end
  
  defp try_l3(key) do
    case Repo.query("SELECT value FROM cache WHERE key = ?", [key]) do
      {:ok, %{rows: [[value] | _]}} -> {:hit, :l3, value}
      _ -> :miss
    end
  end
end
```

**Coherency Strategy**:
- L1 invalidation: PubSub broadcast to all nodes
- L2 invalidation: Memcache TTL + explicit delete
- L3 consistency: Database transaction semantics
- Race condition handling: CAS (compare-and-swap) for concurrent writes

**When to Use**:
- High-traffic OSINT queries (10K+ req/sec)
- Frequently accessed agent metadata
- Search index caching (Meilisearch results)
- User session data

---

## 2. Distributed GenServer Registry Pattern

**Problem**: Single GenServer bottlenecks at scale; agent tasks scattered across nodes.

**Solution**: Distributed registry with automatic rebalancing.

```elixir
defmodule MyApp.AgentRegistry do
  @moduledoc """
  Horde-based distributed registry for agent processes.
  
  Guarantees:
  - Global uniqueness (agent_id → pid)
  - Automatic rebalancing on node failure
  - Load-aware process spawning
  - Remote procedure calls via registry
  """
  
  def spawn_agent(agent_id, module, args) do
    # Select node with lowest load
    target_node = select_least_loaded_node()
    
    # Spawn remotely and register globally
    case Horde.DynamicSupervisor.start_child(
      {:via, Horde.Registry, {__MODULE__, agent_id}},
      {module, args},
      target_node
    ) do
      {:ok, pid} ->
        Logger.info("Agent #{agent_id} spawned on #{target_node}")
        {:ok, pid}
      
      {:error, {:already_started, pid}} ->
        Logger.warn("Agent #{agent_id} already running on #{node(pid)}")
        {:ok, pid}
      
      {:error, reason} ->
        Logger.error("Failed to spawn agent #{agent_id}: #{reason}")
        {:error, reason}
    end
  end
  
  def call_agent(agent_id, function, args \\ []) do
    # Look up agent globally
    case Horde.Registry.lookup(__MODULE__, agent_id) do
      [] ->
        {:error, :not_found}
      
      [{pid, _} | _] ->
        # Call across network if needed
        GenServer.call(pid, {function, args}, 30_000)
    end
  end
  
  def alive_agents do
    Horde.Registry.select(__MODULE__, [{{:"$1", :"$2"}, [], [:"$1"]}])
  end
  
  defp select_least_loaded_node do
    nodes()
    |> Enum.map(fn node ->
      load = :rpc.call(node, Kernel, :length, [Horde.Registry.select(__MODULE__, [])])
      {node, load}
    end)
    |> Enum.min_by(&elem(&1, 1))
    |> elem(0)
  end
end
```

**Failure Handling**:
- Node crash: Horde automatically re-spawns on healthiest node
- Process crash: Supervisor restarts per-strategy
- Network partition: Both sides stay operational (eventual consistency)

**Metrics**:
- Track per-node agent count (load balancing)
- Track restart frequency (health indicator)
- Track cross-node calls (latency)

---

## 3. Distributed Workflow with GenStage

**Problem**: Agent pipelines execute sequentially; parallelism limited.

**Solution**: GenStage producer-consumer with backpressure.

```elixir
defmodule MyApp.AgentPipeline do
  @moduledoc """
  Multi-stage agent execution pipeline with automatic backpressure.
  
  Example: OSINT Investigation
  Stage 1: Producer      [enqueue agent tasks]
  Stage 2: Processor 1   [parallel agents 1-20]
  Stage 3: Processor 2   [parallel agents 21-40]
  Stage 4: Consumer      [aggregate results]
  """
  
  # ===== PRODUCER =====
  defmodule Producer do
    use GenStage
    
    def start_link(opts) do
      GenStage.start_link(__MODULE__, opts, name: __MODULE__)
    end
    
    def init(_opts) do
      {:producer, %{queue: :queue.new(), pending_demand: 0}}
    end
    
    def enqueue(task) do
      GenServer.call(__MODULE__, {:enqueue, task})
    end
    
    def handle_call({:enqueue, task}, from, state) do
      new_queue = :queue.in(task, state.queue)
      {:noreply, [], %{state | queue: new_queue}, from}
    end
    
    def handle_demand(demand, state) when demand > 0 do
      {items, new_queue} = extract_items(state.queue, demand, [])
      {:noreply, items, %{state | queue: new_queue}}
    end
    
    defp extract_items(queue, 0, acc) do
      {Enum.reverse(acc), queue}
    end
    
    defp extract_items(queue, demand, acc) do
      case :queue.out(queue) do
        {:empty, _} -> {Enum.reverse(acc), queue}
        {{:value, item}, new_queue} ->
          extract_items(new_queue, demand - 1, [item | acc])
      end
    end
  end
  
  # ===== PROCESSOR (Parallel) =====
  defmodule Processor do
    use GenStage
    
    def start_link(opts) do
      GenStage.start_link(__MODULE__, opts)
    end
    
    def init(stage_num: stage_num) do
      {:consumer, %{stage_num: stage_num}, 
       subscribe_to: [{Producer, max_demand: 10, min_demand: 5}]}
    end
    
    def handle_events(events, _from, state) do
      # Process agents in parallel
      results = events
        |> Enum.map(&execute_agent/1)
        |> Enum.map(&Task.await/1)
      
      {:noreply, results, state}
    end
    
    defp execute_agent(task) do
      Task.async(fn ->
        # Execute agent with timeout + error handling
        case Task.await(
          Task.async(fn -> apply_agent(task) end),
          30_000
        ) do
          {:ok, result} -> {:ok, result}
          {:error, reason} -> {:error, reason, task}
        end
      end)
    end
  end
  
  # ===== CONSUMER (Aggregate) =====
  defmodule Consumer do
    use GenStage
    
    def start_link(opts) do
      GenStage.start_link(__MODULE__, opts)
    end
    
    def init(_opts) do
      {:consumer, %{results: []}, 
       subscribe_to: [Processor]}
    end
    
    def handle_events(events, _from, state) do
      # Aggregate results
      new_results = state.results ++ events
      {:noreply, [], %{state | results: new_results}}
    end
  end
  
  # ===== API =====
  def run_investigation(investigation_id) do
    # 1. Enqueue agent tasks
    Enum.each(list_agent_tasks(investigation_id), &Producer.enqueue/1)
    
    # 2. Wait for completion
    # (Consumer will aggregate via ETS or callback)
    
    {:ok, investigation_id}
  end
end
```

**Backpressure Mechanics**:
- Producer limits demand (max_demand: 10, min_demand: 5)
- Processor processes 10 items at a time
- If Consumer slow, Processor pauses
- Memory bounded: never > max_demand items in flight

**Scaling Benefits**:
- 10x parallelism vs sequential
- Automatic load distribution
- Built-in error handling (dead-letter on crash)
- Metrics collection per stage

---

## 4. Event Sourcing for Agent Audit Trail

**Problem**: Agent actions not immutable; hard to replay failures.

**Solution**: Append-only event log with snapshots.

```elixir
defmodule MyApp.AgentEvents do
  @moduledoc """
  Immutable event log for agent execution.
  
  All agent actions stored as events:
  - agent:created
  - agent:started
  - agent:step:enqueued
  - agent:step:started
  - agent:step:completed
  - agent:step:failed
  - agent:stopped
  - agent:crashed
  
  Queries: replay from t0, derive state, temporal analysis.
  """
  
  def record_event(event_type, agent_id, data) do
    event = %{
      type: event_type,
      agent_id: agent_id,
      data: data,
      timestamp: DateTime.utc_now(),
      node: node()
    }
    
    # Append to immutable log
    Repo.insert!(%AgentEvent{
      type: event_type,
      agent_id: agent_id,
      data: data,
      inserted_at: event.timestamp
    })
    
    # Broadcast to subscribers
    Phoenix.PubSub.broadcast(
      MyApp.PubSub,
      "agent:events:#{agent_id}",
      event
    )
  end
  
  def replay_agent_state(agent_id, until_timestamp \\ DateTime.utc_now()) do
    # Fetch all events in order
    events = Repo.all(
      from e in AgentEvent,
      where: e.agent_id == ^agent_id and e.inserted_at <= ^until_timestamp,
      order_by: [asc: :inserted_at]
    )
    
    # Reduce to current state
    Enum.reduce(events, %{}, &apply_event/2)
  end
  
  defp apply_event(event, state) do
    case event.type do
      "agent:created" ->
        Map.merge(state, %{
          agent_id: event.agent_id,
          created_at: event.inserted_at,
          status: :created
        })
      
      "agent:started" ->
        Map.put(state, :status, :running)
      
      "agent:step:completed" ->
        update_in(state, [:completed_steps], fn s -> 
          (s || []) ++ [event.data.step_id] 
        end)
      
      "agent:step:failed" ->
        Map.update(state, :failed_steps, [event.data.step_id], fn s ->
          s ++ [event.data.step_id]
        end)
      
      "agent:stopped" ->
        Map.put(state, :status, :stopped)
      
      _ ->
        state
    end
  end
  
  def snapshot_state(agent_id) do
    # Periodic snapshots for faster replay
    state = replay_agent_state(agent_id)
    
    Repo.insert!(%AgentSnapshot{
      agent_id: agent_id,
      state: state,
      event_count: event_count(agent_id),
      timestamp: DateTime.utc_now()
    })
  end
end
```

**Benefits**:
- Complete audit trail (immutable)
- Replay failures to find root cause
- Temporal queries (agent state at time T)
- Compliance + debugging

---

## 5. Circuit Breaker Pattern for External APIs

**Problem**: External API failure cascades through all agents.

**Solution**: Circuit breaker with automatic recovery.

```elixir
defmodule MyApp.CircuitBreaker do
  @moduledoc """
  Circuit breaker state machine:
  
  CLOSED (normal) ──fail──→ OPEN (fail fast)
                             ↓ (timeout)
                          HALF-OPEN (test)
                             ↓ (success)
                          CLOSED
  """
  
  def call(service_name, fun, opts \\ []) do
    case get_state(service_name) do
      :closed ->
        execute(service_name, fun, opts)
      
      :open ->
        # Fail fast
        {:error, :service_unavailable}
      
      :half_open ->
        # Try one request to test recovery
        case execute(service_name, fun, opts) do
          {:ok, _} = success ->
            set_state(service_name, :closed)
            success
          
          {:error, _} = failure ->
            set_state(service_name, :open)
            failure
        end
    end
  end
  
  defp execute(service_name, fun, opts) do
    timeout = Keyword.get(opts, :timeout, 5_000)
    
    case Task.await(
      Task.async(fun),
      timeout
    ) do
      result ->
        record_success(service_name)
        result
    catch
      :exit, _ ->
        record_failure(service_name)
        {:error, :timeout}
    end
  end
  
  defp record_failure(service_name) do
    key = "cb:#{service_name}:failures"
    failure_count = get_counter(key) + 1
    increment_counter(key)
    
    if failure_count >= 5 do
      set_state(service_name, :open)
      schedule_recovery_check(service_name, 60_000)
    end
  end
  
  defp record_success(service_name) do
    key = "cb:#{service_name}:failures"
    delete_counter(key)
    set_state(service_name, :closed)
  end
  
  defp schedule_recovery_check(service_name, delay_ms) do
    Process.send_after(self(), {:check_recovery, service_name}, delay_ms)
  end
  
  def handle_info({:check_recovery, service_name}, state) do
    set_state(service_name, :half_open)
    {:noreply, state}
  end
end
```

**Usage**:

```elixir
# Wrap external API calls
result = MyApp.CircuitBreaker.call(:osint_api, fn ->
  HTTPClient.get("https://osint-service.com/data")
end, timeout: 5_000)
```

---

## 6. Saga Pattern for Distributed Transactions

**Problem**: Agent tasks span multiple services; can't use DB transactions.

**Solution**: Distributed saga with compensation.

```elixir
defmodule MyApp.InvestigationSaga do
  @moduledoc """
  Saga pattern: long-running transaction across multiple services.
  
  Example: Create Investigation Report
  Step 1: Fetch OSINT data (service A)
  Step 2: Analyze relationships (service B)
  Step 3: Generate report (service C)
  
  If step 2 fails, compensate step 1 (delete OSINT data).
  """
  
  def create_investigation_report(investigation_id) do
    saga_state = %{
      investigation_id: investigation_id,
      completed_steps: [],
      failed_step: nil
    }
    
    saga_state
    |> step_1_fetch_osint()
    |> step_2_analyze_relationships()
    |> step_3_generate_report()
    |> finalize()
  end
  
  defp step_1_fetch_osint(saga_state) do
    case OSINTService.fetch_data(saga_state.investigation_id) do
      {:ok, data} ->
        %{saga_state | completed_steps: [:fetch_osint | saga_state.completed_steps]}
      
      {:error, reason} ->
        %{saga_state | failed_step: {:fetch_osint, reason}}
        |> compensate()
    end
  end
  
  defp step_2_analyze_relationships(saga_state) do
    return_on_failure(saga_state, fn ->
      case AnalysisService.analyze(saga_state.investigation_id) do
        {:ok, results} ->
          %{saga_state | completed_steps: [:analyze | saga_state.completed_steps]}
        
        {:error, reason} ->
          {:error, reason}
      end
    end)
  end
  
  defp step_3_generate_report(saga_state) do
    return_on_failure(saga_state, fn ->
      case ReportService.generate(saga_state.investigation_id) do
        {:ok, report_id} ->
          %{saga_state | completed_steps: [:report | saga_state.completed_steps]}
        
        {:error, reason} ->
          {:error, reason}
      end
    end)
  end
  
  defp compensate(saga_state) do
    # Roll back completed steps in reverse order
    Enum.each(Enum.reverse(saga_state.completed_steps), fn step ->
      case step do
        :fetch_osint -> OSINTService.delete_data(saga_state.investigation_id)
        :analyze -> AnalysisService.cleanup(saga_state.investigation_id)
        :report -> ReportService.delete_report(saga_state.investigation_id)
      end
    end)
    
    %{saga_state | failed_step: nil, completed_steps: []}
  end
  
  defp return_on_failure(saga_state, fun) do
    if saga_state.failed_step do
      saga_state  # Already failed, skip
    else
      case fun.() do
        {:error, reason} ->
          %{saga_state | failed_step: reason} |> compensate()
        
        state when is_map(state) ->
          state
      end
    end
  end
  
  defp finalize(saga_state) do
    if saga_state.failed_step do
      {:error, saga_state.failed_step}
    else
      {:ok, saga_state}
    end
  end
end
```

---

## 7. Bulkhead Pattern for Resource Isolation

**Problem**: One slow agent monopolizes thread pool; starves other agents.

**Solution**: Separate thread pools by priority.

```elixir
defmodule MyApp.BulkheadSupervisor do
  @moduledoc """
  Separate thread pools for different agent types.
  
  High-Priority Pool:  Agents with SLA < 100ms
  Normal-Priority Pool: Standard agents
  Batch Pool:          Long-running analysis tasks
  
  If Normal-Priority stalls, High-Priority unaffected.
  """
  
  def start_link(_opts) do
    children = [
      # High-priority agents: 10 workers
      {DynamicSupervisor, 
        name: :high_priority_agents,
        strategy: :one_for_one,
        max_restarts: 10,
        max_children: 100},
      
      # Normal agents: 50 workers
      {DynamicSupervisor,
        name: :normal_agents,
        strategy: :one_for_one,
        max_children: 500},
      
      # Batch jobs: 5 workers
      {DynamicSupervisor,
        name: :batch_agents,
        strategy: :one_for_one,
        max_children: 50}
    ]
    
    Supervisor.start_link(children, strategy: :one_for_one)
  end
  
  def spawn_agent(agent_module, args, priority: :high) do
    DynamicSupervisor.start_child(
      :high_priority_agents,
      {agent_module, args}
    )
  end
  
  def spawn_agent(agent_module, args, priority: :normal) do
    DynamicSupervisor.start_child(
      :normal_agents,
      {agent_module, args}
    )
  end
  
  def spawn_agent(agent_module, args, priority: :batch) do
    DynamicSupervisor.start_child(
      :batch_agents,
      {agent_module, args}
    )
  end
end
```

**Benefit**: Isolation per SLA — high-priority agents never starved.

---

## 8. CQRS Pattern: Separation of Concerns

**Problem**: Agent coordination (command) mixed with agent queries.

**Solution**: Separate command (write) and query (read) models.

```elixir
defmodule MyApp.CQRS do
  @moduledoc """
  Command-Query Responsibility Segregation
  
  Commands (Write):
  - execute_agent
  - create_investigation
  - update_findings
  
  Queries (Read):
  - list_active_agents
  - get_investigation_status
  - search_findings
  
  Write model updated by events; Read model updated asynchronously.
  """
  
  # ===== COMMAND SIDE (Write) =====
  defmodule Commands do
    def execute_agent(agent_id, args) do
      event = %AgentExecutedEvent{
        agent_id: agent_id,
        args: args,
        timestamp: DateTime.utc_now()
      }
      
      # Append to event store (immutable)
      EventStore.append(event)
      
      # Publish for subscribers
      Phoenix.PubSub.broadcast(MyApp.PubSub, "commands", event)
      
      {:ok, agent_id}
    end
  end
  
  # ===== QUERY SIDE (Read) =====
  defmodule Queries do
    def list_active_agents do
      # Pre-computed read model (eventual consistency)
      Repo.all(from a in ReadModel.ActiveAgent, select: a)
    end
    
    def get_agent_metrics(agent_id) do
      # Denormalized for fast reads
      Repo.get(ReadModel.AgentMetrics, agent_id)
    end
  end
  
  # ===== PROJECTOR (Sync Write → Read) =====
  defmodule Projector do
    use GenServer
    
    def start_link(_opts) do
      GenServer.start_link(__MODULE__, [])
    end
    
    def init(_opts) do
      # Subscribe to all events
      :ok = Phoenix.PubSub.subscribe(MyApp.PubSub, "commands")
      {:ok, %{}}
    end
    
    def handle_info(%AgentExecutedEvent{agent_id: agent_id} = event, state) do
      # Update read model (denormalized)
      Repo.insert_or_update!(
        ReadModel.ActiveAgent.changeset(
          %ReadModel.ActiveAgent{},
          %{
            agent_id: agent_id,
            status: :running,
            last_activity: event.timestamp
          }
        )
      )
      
      {:noreply, state}
    end
  end
end
```

**Benefits**:
- Write optimized for events (fast append-only)
- Read optimized for queries (denormalized)
- Independent scaling (more read servers)
- Temporal queries (read model at time T)

---

## Summary: Pattern Selection Guide

| Problem | Pattern | Complexity | ROI |
|---------|---------|-----------|-----|
| Cache misses | Multi-Tier Cache | Medium | High |
| Agent distribution | Distributed Registry | High | Very High |
| Sequential bottleneck | GenStage Pipeline | Medium | High |
| Debugging failures | Event Sourcing | Medium | Very High |
| API cascade failures | Circuit Breaker | Low | High |
| Cross-service rollback | Saga | High | Very High |
| Resource starvation | Bulkhead | Low | High |
| Mixed read/write | CQRS | High | Very High |

**Recommendation**: Implement in order:
1. Multi-Tier Cache (quick win)
2. Distributed Registry (enables scaling)
3. Circuit Breaker (stability)
4. GenStage Pipeline (throughput)
5. Event Sourcing (debugging)
6. Saga + CQRS (advanced, optional)

---

*These patterns form the foundation of infinite scalability. Combine and extend as needed for specific use cases.*
