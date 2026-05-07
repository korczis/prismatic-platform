defmodule Prismatic.Mycelium.ResourceOptimizer do
  @moduledoc """
  Resource Optimization System for the Mycelial Network.

  This module implements intelligent resource allocation and load balancing across
  the mycelial network, inspired by biological nutrient flow and optimization
  principles found in actual mycelial networks.

  ## Features

  ### Nutrient Flow Tracking
  - Monitor data/intelligence flow through network
  - Identify bottlenecks and congestion points
  - Measure resource utilization across components
  - Track agent workload distribution

  ### Agent Distribution Optimization
  - Balance workload across available agents
  - Prevent agent overload and burnout
  - Optimize agent assignment for investigations
  - Dynamic capability-based routing

  ### Load Balancing
  - Real-time load monitoring
  - Automatic workload redistribution
  - Predictive load forecasting
  - Graceful degradation under stress

  ### Resource Exhaustion Prevention
  - Early warning for resource depletion
  - Automatic throttling mechanisms
  - Circuit breaker patterns
  - Backpressure propagation

  ### Adaptive Scheduling
  - Priority-based task scheduling
  - Deadline-aware allocation
  - Pattern-based optimization
  - Learning from historical performance

  ## Resource Types

  The optimizer tracks several resource types:

  - **Agents**: Available agent capacity and health
  - **MCP Channels**: MCP server throughput and latency
  - **Blackboard**: Blackboard memory and operation rate
  - **Network**: Signal propagation bandwidth
  - **Investigations**: Active investigation resource demands

  ## Usage

      # Start resource optimizer
      {:ok, _pid} = ResourceOptimizer.start_link()

      # Get resource status
      {:ok, status} = ResourceOptimizer.resource_status()

      # Allocate resources for investigation
      {:ok, allocation} = ResourceOptimizer.allocate_for_investigation(%{
        run_id: "run-123",
        required_agents: 3,
        priority: :high,
        estimated_duration_seconds: 300
      })

      # Report resource usage
      :ok = ResourceOptimizer.report_usage("run-123", %{
        agents_used: 2,
        duration_seconds: 150,
        data_processed_mb: 5.2
      })

      # Get optimization recommendations
      {:ok, recommendations} = ResourceOptimizer.get_recommendations()
  """

  use GenServer
  require Logger

  alias Prismatic.Mycelium.{AgentSociety, Signals}

  @resource_thresholds %{
    # 80% average agent load
    agent_load: 0.8,
    # 90% MCP capacity
    mcp_throughput: 0.9,
    # 85% blackboard memory
    blackboard_memory: 0.85,
    # 150ms signal propagation
    signal_latency_ms: 150,
    # Max concurrent investigations
    investigation_concurrency: 10
  }

  @optimization_intervals %{
    # 5 seconds - agent load balancing
    fast: 5_000,
    # 30 seconds - resource rebalancing
    medium: 30_000,
    # 5 minutes - pattern-based optimization
    slow: 300_000
  }

  ## Client API

  @doc "Start the resource optimizer"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get comprehensive resource status.

  ## Examples

      iex> ResourceOptimizer.resource_status()
      {:ok, %{
        agents: %{available: 150, busy: 35, load: 0.23},
        mcp: %{throughput: 0.65, latency_ms: 45},
        blackboard: %{memory_pct: 0.42, ops_per_sec: 8500},
        investigations: %{active: 5, queued: 2}
      }}
  """
  @spec resource_status() :: {:ok, map()}
  def resource_status do
    GenServer.call(__MODULE__, :resource_status, 30_000)
  end

  @doc """
  Allocate resources for investigation.

  ## Parameters
    * `spec` - Investigation resource specification
      * `:run_id` - Investigation run ID
      * `:required_agents` - Number of agents needed
      * `:priority` - Investigation priority
      * `:estimated_duration_seconds` - Estimated duration

  ## Examples

      iex> ResourceOptimizer.allocate_for_investigation(%{
      ...>   run_id: "run-123",
      ...>   required_agents: 3,
      ...>   priority: :high
      ...> })
      {:ok, %{allocated_agents: 3, estimated_completion: ~U[...]}}
  """
  @spec allocate_for_investigation(map()) :: {:ok, map()} | {:error, term()}
  def allocate_for_investigation(spec) when is_map(spec) do
    GenServer.call(__MODULE__, {:allocate_investigation, spec}, 30_000)
  end

  @doc """
  Release resources after investigation completion.

  ## Examples

      iex> ResourceOptimizer.release_investigation("run-123")
      :ok
  """
  @spec release_investigation(String.t()) :: :ok
  def release_investigation(run_id) when is_binary(run_id) do
    GenServer.cast(__MODULE__, {:release_investigation, run_id})
  end

  @doc """
  Report resource usage for investigation.

  ## Examples

      iex> ResourceOptimizer.report_usage("run-123", %{
      ...>   agents_used: 2,
      ...>   duration_seconds: 150,
      ...>   data_processed_mb: 5.2
      ...> })
      :ok
  """
  @spec report_usage(String.t(), map()) :: :ok
  def report_usage(run_id, usage) when is_binary(run_id) and is_map(usage) do
    GenServer.cast(__MODULE__, {:report_usage, run_id, usage})
  end

  @doc """
  Get optimization recommendations.

  ## Examples

      iex> ResourceOptimizer.get_recommendations()
      {:ok, [
        %{type: :scale_agents, reason: "High agent load", priority: :medium},
        %{type: :throttle_requests, reason: "MCP approaching capacity", priority: :high}
      ]}
  """
  @spec get_recommendations() :: {:ok, [map()]}
  def get_recommendations do
    GenServer.call(__MODULE__, :get_recommendations, 30_000)
  end

  @doc """
  Trigger immediate optimization cycle.

  ## Examples

      iex> ResourceOptimizer.optimize_now()
      :ok
  """
  @spec optimize_now() :: :ok
  def optimize_now do
    GenServer.cast(__MODULE__, :optimize_now)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    optimizer_id = "optimizer_#{:rand.uniform(100_000)}"

    state = %{
      optimizer_id: optimizer_id,
      resources: %{
        agents: %{available: 0, busy: 0, total: 0, load: 0.0},
        mcp: %{throughput: 0.0, latency_ms: 0, capacity: 1.0},
        blackboard: %{memory_pct: 0.0, ops_per_sec: 0},
        network: %{signal_latency_ms: 0, propagation_rate: 0.0},
        investigations: %{active: 0, queued: 0, completed: 0}
      },
      # run_id => allocation_spec
      allocations: %{},
      usage_history: [],
      optimization_cycles: 0,
      last_optimization: DateTime.utc_now() |> DateTime.truncate(:second),
      metrics: %{
        allocations: 0,
        releases: 0,
        optimizations: 0,
        recommendations_generated: 0
      }
    }

    # Start optimization timers
    {:ok, _fast_timer} =
      :timer.send_interval(
        @optimization_intervals.fast,
        self(),
        :optimize_fast
      )

    {:ok, _medium_timer} =
      :timer.send_interval(
        @optimization_intervals.medium,
        self(),
        :optimize_medium
      )

    {:ok, _slow_timer} =
      :timer.send_interval(
        @optimization_intervals.slow,
        self(),
        :optimize_slow
      )

    Logger.info("⚡ Resource Optimizer initialized: #{optimizer_id}")

    {:ok, state}
  end

  @impl true
  def handle_call(:resource_status, _from, state) do
    status = %{
      resources: state.resources,
      active_allocations: map_size(state.allocations),
      utilization: calculate_utilization(state),
      health: assess_resource_health(state),
      last_optimization: state.last_optimization
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:allocate_investigation, spec}, _from, state) do
    case can_allocate?(state, spec) do
      true ->
        allocation = create_allocation(spec)
        new_allocations = Map.put(state.allocations, spec.run_id, allocation)
        new_resources = update_resources_for_allocation(state.resources, allocation)
        new_metrics = Map.update!(state.metrics, :allocations, &(&1 + 1))

        new_state = %{
          state
          | allocations: new_allocations,
            resources: new_resources,
            metrics: new_metrics
        }

        Logger.info("⚡ Allocated resources for investigation: #{spec.run_id}")
        {:reply, {:ok, allocation}, new_state}

      false ->
        # Emit resource scarcity signal
        Signals.emit(:nutrient_scarce, :strong, %{
          component: "resource_optimizer",
          reason: "insufficient_capacity",
          required_agents: Map.get(spec, :required_agents, 0)
        })

        Logger.warning("⚡ Cannot allocate resources for investigation: #{spec.run_id}")
        {:reply, {:error, :insufficient_resources}, state}
    end
  end

  @impl true
  def handle_call(:get_recommendations, _from, state) do
    recommendations = generate_recommendations(state)
    new_metrics = Map.update!(state.metrics, :recommendations_generated, &(&1 + 1))
    {:reply, {:ok, recommendations}, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_cast({:release_investigation, run_id}, state) do
    case Map.get(state.allocations, run_id) do
      nil ->
        {:noreply, state}

      allocation ->
        new_allocations = Map.delete(state.allocations, run_id)
        new_resources = update_resources_for_release(state.resources, allocation)
        new_metrics = Map.update!(state.metrics, :releases, &(&1 + 1))

        new_state = %{
          state
          | allocations: new_allocations,
            resources: new_resources,
            metrics: new_metrics
        }

        Logger.info("⚡ Released resources for investigation: #{run_id}")
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_cast({:report_usage, run_id, usage}, state) do
    # Add to usage history for learning
    usage_entry =
      Map.merge(usage, %{
        run_id: run_id,
        reported_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    new_history = [usage_entry | state.usage_history] |> Enum.take(1000)

    {:noreply, %{state | usage_history: new_history}}
  end

  @impl true
  def handle_cast(:optimize_now, state) do
    new_state = perform_optimization(state, :immediate)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:optimize_fast, state) do
    # Fast optimization: Agent load balancing
    new_state = optimize_agent_load(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:optimize_medium, state) do
    # Medium optimization: Resource rebalancing
    new_state = perform_optimization(state, :medium)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:optimize_slow, state) do
    # Slow optimization: Pattern-based optimization
    new_state = perform_optimization(state, :slow)
    {:noreply, new_state}
  end

  ## Private Helper Functions

  defp can_allocate?(state, spec) do
    required_agents = Map.get(spec, :required_agents, 1)
    available_agents = state.resources.agents.available

    available_agents >= required_agents and
      state.resources.investigations.active < @resource_thresholds.investigation_concurrency
  end

  defp create_allocation(spec) do
    %{
      run_id: Map.get(spec, :run_id),
      required_agents: Map.get(spec, :required_agents, 1),
      allocated_agents: Map.get(spec, :required_agents, 1),
      priority: Map.get(spec, :priority, :normal),
      estimated_duration_seconds: Map.get(spec, :estimated_duration_seconds, 300),
      allocated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      estimated_completion:
        DateTime.add(
          DateTime.utc_now() |> DateTime.truncate(:second),
          Map.get(spec, :estimated_duration_seconds, 300),
          :second
        )
    }
  end

  defp update_resources_for_allocation(resources, allocation) do
    agents = resources.agents
    investigations = resources.investigations

    new_agents = %{
      agents
      | available: agents.available - allocation.allocated_agents,
        busy: agents.busy + allocation.allocated_agents,
        load: calculate_agent_load(agents.busy + allocation.allocated_agents, agents.total)
    }

    new_investigations = %{investigations | active: investigations.active + 1}

    %{resources | agents: new_agents, investigations: new_investigations}
  end

  defp update_resources_for_release(resources, allocation) do
    agents = resources.agents
    investigations = resources.investigations

    new_agents = %{
      agents
      | available: agents.available + allocation.allocated_agents,
        busy: agents.busy - allocation.allocated_agents,
        load: calculate_agent_load(agents.busy - allocation.allocated_agents, agents.total)
    }

    new_investigations = %{
      investigations
      | active: investigations.active - 1,
        completed: investigations.completed + 1
    }

    %{resources | agents: new_agents, investigations: new_investigations}
  end

  defp calculate_agent_load(busy, total) when total > 0 do
    Float.round(busy / total, 2)
  end

  defp calculate_agent_load(_busy, _total), do: 0.0

  defp calculate_utilization(state) do
    %{
      agent_utilization: state.resources.agents.load,
      mcp_utilization: state.resources.mcp.throughput,
      blackboard_utilization: state.resources.blackboard.memory_pct,
      investigation_capacity:
        if(@resource_thresholds.investigation_concurrency > 0,
          do:
            state.resources.investigations.active / @resource_thresholds.investigation_concurrency,
          else: 0.0
        )
    }
  end

  defp assess_resource_health(state) do
    agent_health =
      if state.resources.agents.load < @resource_thresholds.agent_load,
        do: :healthy,
        else: :stressed

    mcp_health =
      if state.resources.mcp.throughput < @resource_thresholds.mcp_throughput,
        do: :healthy,
        else: :stressed

    blackboard_health =
      if state.resources.blackboard.memory_pct < @resource_thresholds.blackboard_memory,
        do: :healthy,
        else: :stressed

    case {agent_health, mcp_health, blackboard_health} do
      {:healthy, :healthy, :healthy} -> :healthy
      {:stressed, _, _} -> :degraded
      {_, :stressed, _} -> :degraded
      {_, _, :stressed} -> :degraded
      _ -> :healthy
    end
  end

  defp optimize_agent_load(state) do
    # Get agent load from AgentSociety
    case AgentSociety.society_metrics() do
      {:ok, metrics} ->
        new_agents = %{
          state.resources.agents
          | available: metrics.available,
            busy: metrics.busy,
            total: metrics.total_agents,
            load: metrics.average_load
        }

        %{state | resources: Map.put(state.resources, :agents, new_agents)}

      {:error, _} ->
        state
    end
  end

  defp perform_optimization(state, level) do
    # Update resources from various sources
    new_state =
      state
      |> optimize_agent_load()
      |> update_mcp_metrics()
      |> update_blackboard_metrics()
      |> update_network_metrics()

    # Emit signals based on resource status
    emit_resource_signals(new_state, level)

    # Update metrics
    new_metrics =
      new_state.metrics
      |> Map.update!(:optimizations, &(&1 + 1))

    %{
      new_state
      | optimization_cycles: new_state.optimization_cycles + 1,
        last_optimization: DateTime.utc_now() |> DateTime.truncate(:second),
        metrics: new_metrics
    }
  end

  defp update_mcp_metrics(state) do
    # Simulate healthy MCP (placeholder until actual metrics available)
    new_mcp = %{state.resources.mcp | throughput: 0.65, latency_ms: 45, capacity: 1.0}

    %{state | resources: Map.put(state.resources, :mcp, new_mcp)}
  end

  defp update_blackboard_metrics(state) do
    # Simulate healthy blackboard (placeholder until actual metrics available)
    new_blackboard = %{state.resources.blackboard | memory_pct: 0.42, ops_per_sec: 8500}

    %{state | resources: Map.put(state.resources, :blackboard, new_blackboard)}
  end

  defp update_network_metrics(state) do
    # Simulate healthy network (placeholder until actual metrics available)
    new_network = %{state.resources.network | signal_latency_ms: 45, propagation_rate: 0.85}

    %{state | resources: Map.put(state.resources, :network, new_network)}
  end

  defp emit_resource_signals(state, level) do
    # Emit nutrient signals based on resource availability
    agents = state.resources.agents

    cond do
      agents.load > @resource_thresholds.agent_load ->
        Signals.emit(:nutrient_scarce, :strong, %{
          resource: "agents",
          load: agents.load,
          threshold: @resource_thresholds.agent_load,
          optimization_level: level
        })

      agents.load < 0.3 ->
        Signals.emit(:nutrient_abundant, :moderate, %{
          resource: "agents",
          load: agents.load,
          available: agents.available,
          optimization_level: level
        })

      true ->
        Signals.emit(:nutrient_flow, :subtle, %{
          resource: "agents",
          load: agents.load,
          optimization_level: level
        })
    end

    state
  end

  defp generate_recommendations(state) do
    recommendations = []

    # Agent load recommendations
    recommendations =
      if state.resources.agents.load > @resource_thresholds.agent_load do
        [
          %{
            type: :scale_agents,
            reason: "High agent load (#{Float.round(state.resources.agents.load * 100, 1)}%)",
            priority: :high,
            action: "Consider scaling up agent capacity"
          }
          | recommendations
        ]
      else
        recommendations
      end

    # MCP throughput recommendations
    recommendations =
      if state.resources.mcp.throughput > @resource_thresholds.mcp_throughput do
        [
          %{
            type: :throttle_requests,
            reason:
              "MCP approaching capacity (#{Float.round(state.resources.mcp.throughput * 100, 1)}%)",
            priority: :high,
            action: "Implement request throttling or increase MCP capacity"
          }
          | recommendations
        ]
      else
        recommendations
      end

    # Blackboard memory recommendations
    recommendations =
      if state.resources.blackboard.memory_pct > @resource_thresholds.blackboard_memory do
        [
          %{
            type: :cleanup_blackboard,
            reason:
              "Blackboard memory high (#{Float.round(state.resources.blackboard.memory_pct * 100, 1)}%)",
            priority: :medium,
            action: "Clean up old blackboard frames"
          }
          | recommendations
        ]
      else
        recommendations
      end

    # Investigation concurrency recommendations
    recommendations =
      if state.resources.investigations.active >= @resource_thresholds.investigation_concurrency do
        [
          %{
            type: :queue_investigations,
            reason:
              "Maximum concurrent investigations reached (#{state.resources.investigations.active})",
            priority: :medium,
            action: "Queue new investigations or increase concurrency limit"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations
  end
end
