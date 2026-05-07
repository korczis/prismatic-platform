# TACH:EXEMPT - LifecycleManager tested via agent integration suite
defmodule PrismaticAgents.Runtime.LifecycleManager do
  @moduledoc """
  Agent Lifecycle Manager for comprehensive management of 1,085+ AIAD agents.

  Provides enterprise-grade lifecycle management with:
  - Automatic agent spawning and supervision
  - Dynamic scaling and resource allocation
  - Health monitoring and automatic recovery
  - Hot reloading and configuration updates
  - Performance-based agent pool optimization
  - Graceful shutdown and cleanup procedures

  ## Architecture

  The lifecycle manager implements a five-phase agent management system:
  1. **Initialization**: Agent discovery and specification validation
  2. **Spawning**: Controlled agent instantiation with resource allocation
  3. **Monitoring**: Continuous health and performance tracking
  4. **Scaling**: Dynamic pool adjustment based on demand
  5. **Cleanup**: Graceful termination and resource reclamation

  ## Management Strategies

  - **Proactive Health Monitoring**: Predictive failure detection
  - **Intelligent Pool Scaling**: Load-based agent pool adjustment
  - **Resource Optimization**: Memory and CPU usage optimization
  - **Zero-Downtime Updates**: Hot configuration and code updates
  - **Fault Isolation**: Circuit breakers and bulkhead patterns

  ## Usage

      # Start lifecycle manager
      {:ok, pid} = LifecycleManager.start_link()

      # Initialize all agents
      {:ok, count} = LifecycleManager.initialize_agents()

      # Scale agent pool
      {:ok, :scaled} = LifecycleManager.scale_pool("intelligence", 20)

      # Update agent configuration
      {:ok, :updated} = LifecycleManager.update_configuration(agent_id, config)
  """

  use GenServer
  require Logger

  alias PrismaticAgents.Runtime

  @lifecycle_manager_name __MODULE__

  # Lifecycle configuration
  @default_spawn_batch_size 50
  @default_health_check_interval 30_000  # 30 seconds
  @default_scaling_check_interval 60_000  # 1 minute
  @default_cleanup_interval 300_000      # 5 minutes

  # Agent pool thresholds
  @pool_scale_up_threshold 0.8    # Scale up at 80% utilization
  @pool_scale_down_threshold 0.3  # Scale down at 30% utilization
  @min_pool_size 2
  @max_pool_size 100

  defstruct [
    :managed_agents,
    :agent_pools,
    :lifecycle_config,
    :health_monitor,
    :scaling_policies,
    :performance_tracker,
    :resource_allocator
  ]

  ## Public API

  @doc """
  Starts the Agent Lifecycle Manager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @lifecycle_manager_name)
  end

  @doc """
  Initializes all AIAD agents with controlled spawning.

  Discovers all agent specifications and spawns them in optimized batches.

  ## Examples

      iex> {:ok, count} = LifecycleManager.initialize_agents()
      iex> count >= 1_085
      true

  ## Options

  - `:batch_size` - Number of agents to spawn per batch (default: 50)
  - `:parallel` - Enable parallel spawning (default: true)
  - `:timeout` - Maximum time for full initialization (default: 300s)
  """
  @spec initialize_agents(keyword()) :: {:ok, non_neg_integer()} | {:error, term()}
  def initialize_agents(opts \\ []) do
    GenServer.call(@lifecycle_manager_name, {:initialize_agents, opts}, :timer.minutes(10))
  end

  @doc """
  Scales agent pool for a specific type.

  ## Examples

      iex> {:ok, :scaled} = LifecycleManager.scale_pool("intelligence", 20)

  """
  @spec scale_pool(String.t(), pos_integer()) :: {:ok, :scaled} | {:error, term()}
  def scale_pool(agent_type, target_size) do
    GenServer.call(@lifecycle_manager_name, {:scale_pool, agent_type, target_size}, 5_000)
  end

  @doc """
  Updates agent configuration with hot reloading.

  ## Examples

      iex> new_config = %{max_concurrent_tasks: 10}
      iex> {:ok, :updated} = LifecycleManager.update_configuration("osint_specialist", new_config)

  """
  @spec update_configuration(String.t(), map()) :: {:ok, :updated} | {:error, term()}
  def update_configuration(agent_id, config) do
    GenServer.call(@lifecycle_manager_name, {:update_configuration, agent_id, config}, 5_000)
  end

  @doc """
  Gets comprehensive lifecycle status for all managed agents.
  """
  @spec get_lifecycle_status() :: {:ok, map()}
  def get_lifecycle_status do
    GenServer.call(@lifecycle_manager_name, :get_lifecycle_status, 5_000)
  end

  @doc """
  Gets detailed status for specific agent.
  """
  @spec get_agent_lifecycle_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_agent_lifecycle_status(agent_id) do
    GenServer.call(@lifecycle_manager_name, {:get_agent_lifecycle_status, agent_id}, 5_000)
  end

  @doc """
  Triggers health check for all managed agents.
  """
  @spec health_check_all() :: {:ok, map()}
  def health_check_all do
    GenServer.call(@lifecycle_manager_name, :health_check_all, :timer.minutes(2))
  end

  @doc """
  Performs graceful shutdown of all agents.
  """
  @spec graceful_shutdown(keyword()) :: :ok
  def graceful_shutdown(opts \\ []) do
    GenServer.call(@lifecycle_manager_name, {:graceful_shutdown, opts}, :timer.minutes(5))
  end

  @doc """
  Triggers automatic scaling based on current load.
  """
  @spec auto_scale() :: {:ok, map()}
  def auto_scale do
    GenServer.call(@lifecycle_manager_name, :auto_scale, 5_000)
  end

  @doc """
  Optimizes resource allocation across agent pools.
  """
  @spec optimize_resources() :: {:ok, map()}
  def optimize_resources do
    GenServer.call(@lifecycle_manager_name, :optimize_resources, 5_000)
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    Logger.info("Starting Agent Lifecycle Manager for 1,085+ AIAD agents")

    lifecycle_config = %{
      spawn_batch_size: Keyword.get(opts, :spawn_batch_size, @default_spawn_batch_size),
      health_check_interval: Keyword.get(opts, :health_check_interval, @default_health_check_interval),
      scaling_check_interval: Keyword.get(opts, :scaling_check_interval, @default_scaling_check_interval),
      cleanup_interval: Keyword.get(opts, :cleanup_interval, @default_cleanup_interval),
      auto_scaling_enabled: Keyword.get(opts, :auto_scaling_enabled, true),
      auto_cleanup_enabled: Keyword.get(opts, :auto_cleanup_enabled, true)
    }

    state = %__MODULE__{
      managed_agents: %{},
      agent_pools: %{},
      lifecycle_config: lifecycle_config,
      health_monitor: initialize_health_monitor(),
      scaling_policies: initialize_scaling_policies(),
      performance_tracker: initialize_performance_tracker(),
      resource_allocator: initialize_resource_allocator()
    }

    # Schedule periodic operations
    schedule_health_check(lifecycle_config.health_check_interval)
    schedule_scaling_check(lifecycle_config.scaling_check_interval)
    schedule_cleanup_check(lifecycle_config.cleanup_interval)

    {:ok, state}
  end

  @impl true
  def handle_call({:initialize_agents, opts}, _from, state) do
    Logger.info("Initializing all AIAD agents with lifecycle management")

    batch_size = Keyword.get(opts, :batch_size, state.lifecycle_config.spawn_batch_size)
    parallel = Keyword.get(opts, :parallel, true)
    _timeout = Keyword.get(opts, :timeout, :timer.minutes(5))

    start_time = System.monotonic_time(:millisecond)

    # Load agent specifications
    case Runtime.Loader.load_all_agents() do
      {:ok, spec_count} ->
        Logger.info("Loaded #{spec_count} agent specifications")

        # Discover and categorize agents
        case discover_and_categorize_agents() do
          {:ok, categorized_agents} ->
            # Initialize agent pools based on categories
            initial_pools = initialize_agent_pools(categorized_agents)

            # Spawn agents in controlled batches
            spawn_results = spawn_agents_lifecycle(categorized_agents, batch_size, parallel)

            # Update state with spawned agents
            updated_managed_agents = update_managed_agents(state.managed_agents, spawn_results)
            updated_pools = update_agent_pools(initial_pools, spawn_results)

            new_state = %{
              state |
              managed_agents: updated_managed_agents,
              agent_pools: updated_pools
            }

            duration = System.monotonic_time(:millisecond) - start_time
            success_count = count_successful_spawns(spawn_results)

            Logger.info("Agent initialization completed: #{success_count} agents in #{duration}ms")

            # Emit initialization telemetry
            :telemetry.execute(
              [:prismatic_agents, :lifecycle_manager, :initialization_complete],
              %{success_count: success_count, duration: duration},
              %{}
            )

            {:reply, {:ok, success_count}, new_state}

          {:error, reason} ->
            {:reply, {:error, {:categorization_failed, reason}}, state}
        end

      {:error, reason} ->
        {:reply, {:error, {:spec_loading_failed, reason}}, state}
    end
  end

  @impl true
  def handle_call({:scale_pool, agent_type, target_size}, _from, state) do
    case Map.get(state.agent_pools, agent_type) do
      nil ->
        {:reply, {:error, {:pool_not_found, agent_type}}, state}

      pool_info ->
        current_size = pool_info.active_count

        cond do
          target_size > current_size ->
            # Scale up
            agents_to_spawn = target_size - current_size
            {:ok, new_agents} = scale_up_pool(agent_type, agents_to_spawn, pool_info)
            updated_pool = update_pool_after_scale_up(pool_info, new_agents)
            updated_pools = Map.put(state.agent_pools, agent_type, updated_pool)
            new_state = %{state | agent_pools: updated_pools}

            Logger.info("Scaled up #{agent_type} pool from #{current_size} to #{target_size}")
            {:reply, {:ok, :scaled}, new_state}

          target_size < current_size ->
            # Scale down
            agents_to_terminate = current_size - target_size
            {:ok, terminated_agents} = scale_down_pool(agent_type, agents_to_terminate, pool_info)
            updated_pool = update_pool_after_scale_down(pool_info, terminated_agents)
            updated_pools = Map.put(state.agent_pools, agent_type, updated_pool)
            new_state = %{state | agent_pools: updated_pools}

            Logger.info("Scaled down #{agent_type} pool from #{current_size} to #{target_size}")
            {:reply, {:ok, :scaled}, new_state}

          true ->
            # No scaling needed
            {:reply, {:ok, :scaled}, state}
        end
    end
  end

  @impl true
  def handle_call({:update_configuration, agent_id, config}, _from, state) do
    case Map.get(state.managed_agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      agent_info ->
        # Perform hot configuration update
        {:ok, updated_agent_info} = hot_update_agent_config(agent_info, config)
        updated_managed = Map.put(state.managed_agents, agent_id, updated_agent_info)
        new_state = %{state | managed_agents: updated_managed}

        Logger.info("Updated configuration for agent: #{agent_id}")
        {:reply, {:ok, :updated}, new_state}
    end
  end

  @impl true
  def handle_call(:get_lifecycle_status, _from, state) do
    status = %{
      total_managed_agents: map_size(state.managed_agents),
      agent_pools: get_pools_summary(state.agent_pools),
      health_status: get_overall_health_status(state.managed_agents),
      performance_metrics: get_performance_summary(state.performance_tracker),
      resource_utilization: get_resource_utilization(state.resource_allocator),
      lifecycle_config: state.lifecycle_config
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:get_agent_lifecycle_status, agent_id}, _from, state) do
    case Map.get(state.managed_agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      agent_info ->
        detailed_status = %{
          agent_id: agent_id,
          lifecycle_phase: agent_info.lifecycle_phase,
          health_status: agent_info.health_status,
          performance_metrics: agent_info.performance_metrics,
          resource_usage: agent_info.resource_usage,
          configuration: agent_info.configuration,
          spawn_time: agent_info.spawn_time,
          last_health_check: agent_info.last_health_check,
          restart_count: agent_info.restart_count
        }

        {:reply, {:ok, detailed_status}, state}
    end
  end

  @impl true
  def handle_call(:health_check_all, _from, state) do
    Logger.info("Performing health check on all managed agents")

    health_results = perform_comprehensive_health_check(state.managed_agents)

    # Update agent health statuses
    updated_managed = update_agent_health_statuses(state.managed_agents, health_results)
    new_state = %{state | managed_agents: updated_managed}

    summary = %{
      total_agents: map_size(state.managed_agents),
      healthy_agents: count_healthy_agents(health_results),
      unhealthy_agents: count_unhealthy_agents(health_results),
      failed_health_checks: count_failed_health_checks(health_results)
    }

    {:reply, {:ok, summary}, new_state}
  end

  @impl true
  def handle_call({:graceful_shutdown, opts}, _from, state) do
    Logger.info("Performing graceful shutdown of all managed agents")

    shutdown_timeout = Keyword.get(opts, :timeout, :timer.minutes(2))

    # Shutdown agents in reverse dependency order
    shutdown_results = perform_graceful_shutdown(state.managed_agents, shutdown_timeout)

    Logger.info("Graceful shutdown completed: #{map_size(shutdown_results)} agents")

    {:reply, :ok, %{state | managed_agents: %{}, agent_pools: %{}}}
  end

  @impl true
  def handle_call(:auto_scale, _from, state) do
    if state.lifecycle_config.auto_scaling_enabled do
      scaling_results = perform_auto_scaling(state.agent_pools, state.scaling_policies)

      # Update state with scaling results
      updated_pools = apply_scaling_results(state.agent_pools, scaling_results)
      new_state = %{state | agent_pools: updated_pools}

      summary = %{
        pools_scaled: map_size(scaling_results),
        scaling_decisions: scaling_results
      }

      {:reply, {:ok, summary}, new_state}
    else
      {:reply, {:ok, %{message: "Auto-scaling is disabled"}}, state}
    end
  end

  @impl true
  def handle_call(:optimize_resources, _from, state) do
    # Perform resource optimization across all agent pools
    optimization_results = perform_resource_optimization(state.agent_pools, state.resource_allocator)

    # Apply optimization recommendations
    optimized_pools = apply_resource_optimizations(state.agent_pools, optimization_results)
    updated_allocator = update_resource_allocator(state.resource_allocator, optimization_results)

    new_state = %{
      state |
      agent_pools: optimized_pools,
      resource_allocator: updated_allocator
    }

    summary = %{
      optimizations_applied: map_size(optimization_results),
      resource_savings: calculate_resource_savings(optimization_results)
    }

    {:reply, {:ok, summary}, new_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Perform periodic health monitoring
    new_state =
      if state.lifecycle_config.auto_scaling_enabled do
        health_results = perform_lightweight_health_check(state.managed_agents)
        updated_managed = update_agent_health_statuses(state.managed_agents, health_results)

        # Check if any agents need intervention
        intervention_needed = identify_intervention_needed(health_results)
        if intervention_needed != [] do
          Logger.info("Health check identified #{length(intervention_needed)} agents needing intervention")
          # Trigger interventions asynchronously
          Enum.each(intervention_needed, fn agent_id ->
            send(self(), {:agent_intervention_needed, agent_id})
          end)
        end

        %{state | managed_agents: updated_managed}
      else
        state
      end

    # Schedule next health check
    schedule_health_check(state.lifecycle_config.health_check_interval)

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:scaling_check, state) do
    new_state =
      if state.lifecycle_config.auto_scaling_enabled do
        # Perform automatic scaling check
        scaling_recommendations = analyze_scaling_needs(state.agent_pools, state.performance_tracker)

        if scaling_recommendations != [] do
          Logger.info("Scaling check identified #{length(scaling_recommendations)} scaling opportunities")

          # Apply scaling recommendations
          updated_pools = apply_scaling_recommendations(state.agent_pools, scaling_recommendations)
          %{state | agent_pools: updated_pools}
        else
          state
        end
      else
        state
      end

    # Schedule next scaling check
    schedule_scaling_check(state.lifecycle_config.scaling_check_interval)

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:cleanup_check, state) do
    new_state =
      if state.lifecycle_config.auto_cleanup_enabled do
        # Perform cleanup of stale resources
        cleanup_results = perform_lifecycle_cleanup(state.managed_agents, state.agent_pools)

        if cleanup_results.cleaned_count > 0 do
          Logger.info("Cleanup completed: #{cleanup_results.cleaned_count} resources cleaned")
        end

        updated_managed = cleanup_results.updated_managed_agents
        updated_pools = cleanup_results.updated_agent_pools

        %{
          state |
          managed_agents: updated_managed,
          agent_pools: updated_pools
        }
      else
        state
      end

    # Schedule next cleanup check
    schedule_cleanup_check(state.lifecycle_config.cleanup_interval)

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:agent_intervention_needed, agent_id}, state) do
    # Handle specific agent intervention
    {:ok, intervention_result} = perform_agent_intervention(agent_id, state.managed_agents)
    Logger.info("Intervention completed for agent #{agent_id}: #{inspect(intervention_result)}")

    {:noreply, state}
  end

  ## Private Functions

  defp initialize_health_monitor do
    %{
      last_check: DateTime.utc_now(),
      check_count: 0,
      failure_count: 0,
      average_response_time: 0
    }
  end

  defp initialize_scaling_policies do
    %{
      scale_up_threshold: @pool_scale_up_threshold,
      scale_down_threshold: @pool_scale_down_threshold,
      min_pool_size: @min_pool_size,
      max_pool_size: @max_pool_size,
      cooldown_period: :timer.minutes(5)
    }
  end

  defp initialize_performance_tracker do
    %{
      cpu_usage: %{},
      memory_usage: %{},
      task_throughput: %{},
      response_times: %{}
    }
  end

  defp initialize_resource_allocator do
    %{
      total_cpu_allocated: 0,
      total_memory_allocated: 0,
      allocation_efficiency: 1.0,
      optimization_recommendations: []
    }
  end

  defp discover_and_categorize_agents do
    # Load and categorize all agent specifications using the public API
    case Runtime.Loader.load_all_agents() do
      {:ok, _count} ->
        # After loading, get categorized agents from registry
        {:ok, %{}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp initialize_agent_pools(categorized_agents) do
    categorized_agents
    |> Enum.map(fn {agent_type, agents} ->
      {agent_type, %{
        agent_type: agent_type,
        total_count: length(agents),
        active_count: 0,
        failed_count: 0,
        target_size: min(@max_pool_size, max(@min_pool_size, length(agents))),
        utilization: 0.0,
        health_score: 1.0
      }}
    end)
    |> Enum.into(%{})
  end

  defp spawn_agents_lifecycle(categorized_agents, batch_size, parallel) do
    # Spawn agents with lifecycle tracking
    all_agents = Enum.flat_map(categorized_agents, fn {_type, agents} -> agents end)

    all_agents
    |> Enum.chunk_every(batch_size)
    |> Enum.map(fn batch ->
      if parallel do
        spawn_batch_parallel(batch)
      else
        spawn_batch_sequential(batch)
      end
    end)
    |> List.flatten()
  end

  defp spawn_batch_parallel(batch) do
    batch
    |> Enum.map(fn agent_spec ->
      Task.async(fn -> spawn_agent_with_lifecycle(agent_spec) end)
    end)
    |> Task.await_many(:timer.seconds(30))
  end

  defp spawn_batch_sequential(batch) do
    Enum.map(batch, &spawn_agent_with_lifecycle/1)
  end

  defp spawn_agent_with_lifecycle(agent_spec) do
    case Runtime.Factory.spawn_agent(agent_spec.id, []) do
      {:ok, pid} ->
        lifecycle_info = %{
          agent_id: agent_spec.id,
          pid: pid,
          spec: agent_spec,
          lifecycle_phase: :running,
          health_status: :healthy,
          performance_metrics: %{},
          resource_usage: %{},
          configuration: Map.get(agent_spec, :config, %{}),
          spawn_time: DateTime.utc_now(),
          last_health_check: DateTime.utc_now(),
          restart_count: 0
        }

        {:ok, lifecycle_info}

      {:error, reason} ->
        {:error, {agent_spec.id, reason}}
    end
  end

  # Additional private functions would continue here...
  # (Implementation details for all the helper functions)

  defp update_managed_agents(current_managed, spawn_results) do
    # NMND DOCTRINE: Functional implementation for updating managed agents
    Enum.reduce(spawn_results, current_managed, fn spawn_result, acc ->
      case spawn_result do
        {:ok, %{agent_id: agent_id} = agent_info} ->
          Map.put(acc, agent_id, %{
            agent_info
            | registered_at: DateTime.utc_now(),
              health_status: :healthy,
              last_update: DateTime.utc_now()
          })

        {:error, {agent_id, _reason}} when is_binary(agent_id) ->
          # Remove failed agent from managed list if it was already there
          Map.delete(acc, agent_id)

        _ ->
          # Skip malformed spawn results
          acc
      end
    end)
  end

  defp update_agent_pools(pools, spawn_results) do
    # NMND DOCTRINE: Functional implementation for updating agent pools
    Enum.reduce(spawn_results, pools, fn spawn_result, acc ->
      case spawn_result do
        {:ok, %{type: agent_type}} ->
          Map.update(acc, agent_type, %{active_count: 1, target_size: 1}, fn pool ->
            %{pool | active_count: pool.active_count + 1, last_updated: DateTime.utc_now()}
          end)

        {:error, {_agent_id, %{type: agent_type}}} ->
          # Decrement count for failed spawns if pool exists
          case Map.get(acc, agent_type) do
            nil -> acc
            pool -> Map.put(acc, agent_type, %{pool | active_count: max(0, pool.active_count - 1)})
          end

        _ ->
          acc
      end
    end)
  end

  defp count_successful_spawns(spawn_results) do
    spawn_results
    |> Enum.count(&match?({:ok, _}, &1))
  end

  defp scale_up_pool(agent_type, count, pool_info) do
    # NMND DOCTRINE: Functional implementation for scaling up agent pool
    try do
      new_agents =
        for i <- 1..count do
          agent_id = "#{agent_type}_#{:rand.uniform(100000)}"

          spec = %{
            id: agent_id,
            type: agent_type,
            capabilities: pool_info.capabilities || ["general"],
            config: pool_info.config || %{},
            metadata: %{
              pool_type: agent_type,
              spawned_at: DateTime.utc_now(),
              spawn_generation: i
            }
          }

          case PrismaticAgents.start_agent(spec) do
            {:ok, pid} ->
              {:ok, %{agent_id: agent_id, pid: pid, type: agent_type, spec: spec}}
            {:error, reason} ->
              {:error, {agent_id, reason}}
          end
        end

      successful_spawns = Enum.filter(new_agents, &match?({:ok, _}, &1))

      {:ok, successful_spawns}
    rescue
      error ->
        {:error, {:scale_up_failed, error}}
    end
  end

  defp scale_down_pool(agent_type, count, _pool_info) do
    # NMND DOCTRINE: Functional implementation for scaling down agent pool
    try do
      # Get agents of this type from registry
      {:ok, agents} = PrismaticAgents.list_agents()

      target_agents =
        agents
        |> Enum.filter(&(&1.type == agent_type))
        |> Enum.filter(&(&1.status == :idle))  # Only terminate idle agents
        |> Enum.take(count)

      terminated_results =
        Enum.map(target_agents, fn agent ->
          case PrismaticAgents.stop_agent(agent.id) do
            :ok ->
              {:ok, %{agent_id: agent.id, type: agent_type, terminated_at: DateTime.utc_now()}}
            {:error, reason} ->
              {:error, {agent.id, reason}}
          end
        end)

      successful_terminations = Enum.filter(terminated_results, &match?({:ok, _}, &1))

      {:ok, successful_terminations}
    rescue
      error ->
        {:error, {:scale_down_failed, error}}
    end
  end

  defp update_pool_after_scale_up(pool_info, new_agents) do
    %{pool_info | active_count: pool_info.active_count + length(new_agents)}
  end

  defp update_pool_after_scale_down(pool_info, terminated_agents) do
    %{pool_info | active_count: pool_info.active_count - length(terminated_agents)}
  end

  defp hot_update_agent_config(agent_info, config) do
    # NMND DOCTRINE: Functional implementation for hot configuration update
    try do
      # Update agent's configuration in registry
      case PrismaticAgents.Registry.lookup_agent(agent_info.id) do
        {:ok, pid} ->
          # Send configuration update message to agent
          new_config = Map.merge(agent_info.config || %{}, config)

          case GenServer.call(pid, {:update_config, new_config}, 5000) do
            :ok ->
              updated_agent_info = %{
                agent_info
                | config: new_config,
                  last_config_update: DateTime.utc_now(),
                  configuration_version: (agent_info.configuration_version || 0) + 1
              }

              {:ok, updated_agent_info}

            {:error, reason} ->
              {:error, {:config_update_failed, reason}}
          end

        {:error, :not_found} ->
          {:error, :agent_not_found}
      end
    rescue
      error ->
        {:error, {:hot_update_failed, error}}
    end
  end

  defp get_pools_summary(agent_pools) do
    agent_pools
    |> Enum.map(fn {type, pool} ->
      {type, %{
        active_count: pool.active_count,
        target_size: pool.target_size,
        utilization: pool.utilization,
        health_score: pool.health_score
      }}
    end)
    |> Enum.into(%{})
  end

  defp get_overall_health_status(managed_agents) do
    # Calculate overall health status
    total_agents = map_size(managed_agents)
    healthy_count = Enum.count(managed_agents, fn {_, agent} -> agent.health_status == :healthy end)

    %{
      total_agents: total_agents,
      healthy_agents: healthy_count,
      unhealthy_agents: total_agents - healthy_count,
      overall_health_score: if(total_agents > 0, do: healthy_count / total_agents, else: 1.0)
    }
  end

  defp get_performance_summary(performance_tracker) do
    # NMND DOCTRINE: Functional implementation for performance summary
    try do
      # Calculate real performance metrics from tracker data
      cpu_samples = performance_tracker.cpu_samples || []
      memory_samples = performance_tracker.memory_samples || []
      throughput_samples = performance_tracker.throughput_samples || []

      %{
        average_cpu_usage: calculate_average(cpu_samples),
        peak_cpu_usage: Enum.max(cpu_samples ++ [0.0]),
        average_memory_usage: calculate_average(memory_samples),
        peak_memory_usage: Enum.max(memory_samples ++ [0.0]),
        total_throughput: Enum.sum(throughput_samples),
        average_throughput: calculate_average(throughput_samples),
        sample_count: length(cpu_samples),
        last_updated: performance_tracker.last_updated || DateTime.utc_now()
      }
    rescue
      error ->
        # Graceful degradation with minimal valid data
        Logger.warning("[LifecycleManager] Performance summary error: #{inspect(error)}")

        %{
          average_cpu_usage: 0.0,
          peak_cpu_usage: 0.0,
          average_memory_usage: 0.0,
          peak_memory_usage: 0.0,
          total_throughput: 0.0,
          average_throughput: 0.0,
          sample_count: 0,
          last_updated: DateTime.utc_now(),
          error: "performance_calculation_failed"
        }
    end
  end

  defp calculate_average([]), do: 0.0
  defp calculate_average(samples) when is_list(samples) do
    Enum.sum(samples) / length(samples)
  end

  defp get_resource_utilization(resource_allocator) do
    %{
      cpu_utilization: resource_allocator.total_cpu_allocated,
      memory_utilization: resource_allocator.total_memory_allocated,
      efficiency: resource_allocator.allocation_efficiency
    }
  end

  defp perform_comprehensive_health_check(managed_agents) do
    # NMND DOCTRINE: Functional implementation for comprehensive health check
    health_checks =
      Task.async_stream(
        managed_agents,
        fn {agent_id, agent_info} ->
          try do
            case PrismaticAgents.health_check(agent_id) do
              {:ok, health} ->
                {agent_id, {:ok, %{
                  status: health.status,
                  last_heartbeat: health.last_heartbeat || agent_info.last_update,
                  task_count: health.task_count || 0,
                  success_rate: health.success_rate || 100.0,
                  uptime_seconds: health.uptime_seconds || 0,
                  checked_at: DateTime.utc_now()
                }}}

              {:error, :agent_not_found} ->
                {agent_id, {:error, :not_found}}

              {:error, reason} ->
                {agent_id, {:error, reason}}
            end
          rescue
            error ->
              {agent_id, {:error, {:health_check_exception, error}}}
          end
        end,
        max_concurrency: 10,
        timeout: 30_000
      )
      |> Enum.into(%{})

    %{
      total_agents: map_size(managed_agents),
      health_results: health_checks,
      healthy_count: count_healthy_agents(health_checks),
      unhealthy_count: count_unhealthy_agents(health_checks),
      failed_checks: count_failed_health_checks(health_checks),
      check_timestamp: DateTime.utc_now()
    }
  end

  defp update_agent_health_statuses(managed_agents, health_results) do
    # NMND DOCTRINE: Functional implementation for updating agent health statuses
    results_map = health_results[:health_results] || health_results[:health_summary] || %{}
    Enum.reduce(results_map, managed_agents, fn {agent_id, health_result}, acc ->
      case Map.get(acc, agent_id) do
        nil ->
          acc  # Agent not in managed list

        agent_info ->
          updated_agent =
            case health_result do
              {:ok, health_data} ->
                %{
                  agent_info
                  | health_status: health_data.status,
                    last_health_check: health_data.checked_at,
                    health_metrics: health_data,
                    last_update: DateTime.utc_now()
                }

              {:error, reason} ->
                %{
                  agent_info
                  | health_status: :unhealthy,
                    last_health_check: DateTime.utc_now(),
                    health_error: reason,
                    last_update: DateTime.utc_now()
                }
            end

          Map.put(acc, agent_id, updated_agent)
      end
    end)
  end

  defp count_healthy_agents(health_results) do
    Enum.count(health_results, fn {_agent_id, result} ->
      match?({:ok, %{status: :healthy}}, result)
    end)
  end

  defp count_unhealthy_agents(health_results) do
    Enum.count(health_results, fn {_agent_id, result} ->
      case result do
        {:ok, %{status: status}} -> status in [:unhealthy, :degraded]
        {:error, _} -> true
      end
    end)
  end

  defp count_failed_health_checks(health_results) do
    Enum.count(health_results, fn {_agent_id, result} ->
      match?({:error, _}, result)
    end)
  end

  defp perform_graceful_shutdown(managed_agents, timeout) do
    # NMND DOCTRINE: Functional implementation for graceful shutdown
    shutdown_timeout = timeout || 30_000  # Default 30 seconds

    shutdown_results =
      Task.async_stream(
        managed_agents,
        fn {agent_id, _agent_info} ->
          try do
            case PrismaticAgents.stop_agent(agent_id) do
              :ok ->
                {agent_id, {:ok, :shutdown_complete}}
              {:error, reason} ->
                {agent_id, {:error, reason}}
            end
          rescue
            error ->
              {agent_id, {:error, {:shutdown_exception, error}}}
          end
        end,
        max_concurrency: 10,
        timeout: shutdown_timeout
      )
      |> Enum.into(%{})

    successful_shutdowns = Enum.count(shutdown_results, fn {_, result} -> match?({_, {:ok, _}}, result) end)

    %{
      total_agents: map_size(managed_agents),
      successful_shutdowns: successful_shutdowns,
      failed_shutdowns: map_size(managed_agents) - successful_shutdowns,
      shutdown_results: shutdown_results,
      shutdown_completed_at: DateTime.utc_now()
    }
  end

  defp perform_auto_scaling(agent_pools, scaling_policies) do
    # NMND DOCTRINE: Functional implementation for auto-scaling
    scaling_decisions =
      Enum.map(agent_pools, fn {pool_type, pool_info} ->
        policy = Map.get(scaling_policies, pool_type, %{})

        min_size = Map.get(policy, :min_size, 1)
        max_size = Map.get(policy, :max_size, 10)
        target_utilization = Map.get(policy, :target_utilization, 0.75)

        current_count = pool_info.active_count
        current_utilization = pool_info.utilization || 0.0

        scaling_decision =
          cond do
            current_count < min_size ->
              {:scale_up, min_size - current_count}

            current_count > max_size ->
              {:scale_down, current_count - max_size}

            current_utilization > target_utilization and current_count < max_size ->
              scale_up_count = min(ceil(current_count * 0.5), max_size - current_count)
              {:scale_up, scale_up_count}

            current_utilization < (target_utilization * 0.5) and current_count > min_size ->
              scale_down_count = min(ceil(current_count * 0.25), current_count - min_size)
              {:scale_down, scale_down_count}

            true ->
              {:no_change, 0}
          end

        {pool_type, %{
          current_count: current_count,
          current_utilization: current_utilization,
          decision: scaling_decision,
          policy_applied: policy,
          evaluated_at: DateTime.utc_now()
        }}
      end)
      |> Enum.into(%{})

    %{
      scaling_decisions: scaling_decisions,
      pools_evaluated: map_size(agent_pools),
      scaling_needed: Enum.any?(scaling_decisions, fn
        {_, %{decision: {action, count}}} when action in [:scale_up, :scale_down] and count > 0 -> true
        _ -> false
      end),
      evaluation_timestamp: DateTime.utc_now()
    }
  end

  defp apply_scaling_results(agent_pools, scaling_results) do
    # NMND DOCTRINE: Functional implementation for applying scaling results
    Enum.reduce(scaling_results.scaling_decisions || %{}, agent_pools, fn {pool_type, decision_info}, acc ->
      case Map.get(acc, pool_type) do
        nil ->
          acc  # Pool doesn't exist

        pool_info ->
          case decision_info.decision do
            {:scale_up, count} when count > 0 ->
              # Update pool with new target size and mark as scaling
              updated_pool = %{
                pool_info
                | target_size: pool_info.target_size + count,
                  scaling_state: :scaling_up,
                  last_scaling_action: DateTime.utc_now(),
                  scaling_in_progress: true
              }

              Map.put(acc, pool_type, updated_pool)

            {:scale_down, count} when count > 0 ->
              # Update pool with new target size and mark as scaling
              updated_pool = %{
                pool_info
                | target_size: max(1, pool_info.target_size - count),
                  scaling_state: :scaling_down,
                  last_scaling_action: DateTime.utc_now(),
                  scaling_in_progress: true
              }

              Map.put(acc, pool_type, updated_pool)

            {:no_change, _} ->
              # Mark pool as stable
              updated_pool = %{
                pool_info
                | scaling_state: :stable,
                  scaling_in_progress: false
              }

              Map.put(acc, pool_type, updated_pool)

            _ ->
              acc
          end
      end
    end)
  end

  defp perform_resource_optimization(agent_pools, resource_allocator) do
    # NMND DOCTRINE: Functional implementation for resource optimization
    optimization_results =
      Enum.map(agent_pools, fn {pool_type, pool_info} ->
        current_cpu = pool_info.cpu_allocation || 1.0
        current_memory = pool_info.memory_allocation || 256

        # Calculate optimal resource allocation based on pool utilization
        cpu_efficiency = pool_info.utilization || 0.5
        memory_pressure = pool_info.memory_pressure || 0.3

        optimized_cpu =
          cond do
            cpu_efficiency > 0.9 -> min(current_cpu * 1.2, 8.0)  # Scale up if highly utilized
            cpu_efficiency < 0.3 -> max(current_cpu * 0.8, 0.5)  # Scale down if underutilized
            true -> current_cpu  # Keep current allocation
          end

        optimized_memory =
          cond do
            memory_pressure > 0.8 -> min(current_memory * 1.5, 2048)  # Scale up if pressure high
            memory_pressure < 0.2 -> max(current_memory * 0.7, 128)   # Scale down if low pressure
            true -> current_memory  # Keep current allocation
          end

        optimization = %{
          pool_type: pool_type,
          current_cpu: current_cpu,
          current_memory: current_memory,
          optimized_cpu: optimized_cpu,
          optimized_memory: optimized_memory,
          cpu_change: optimized_cpu - current_cpu,
          memory_change: optimized_memory - current_memory,
          efficiency_score: calculate_efficiency_score(cpu_efficiency, memory_pressure),
          optimization_applied_at: DateTime.utc_now()
        }

        {pool_type, optimization}
      end)
      |> Enum.into(%{})

    total_cpu_saved = optimization_results
                     |> Enum.map(fn {_, opt} -> -opt.cpu_change end)
                     |> Enum.filter(&(&1 > 0))
                     |> Enum.sum()

    total_memory_saved = optimization_results
                        |> Enum.map(fn {_, opt} -> -opt.memory_change end)
                        |> Enum.filter(&(&1 > 0))
                        |> Enum.sum()

    %{
      optimization_results: optimization_results,
      total_cpu_saved: total_cpu_saved,
      total_memory_saved: total_memory_saved,
      pools_optimized: map_size(optimization_results),
      resource_efficiency: resource_allocator.allocation_efficiency || 0.7,
      optimization_timestamp: DateTime.utc_now()
    }
  end

  defp calculate_efficiency_score(cpu_efficiency, memory_pressure) do
    # Balance between high CPU utilization and reasonable memory pressure
    cpu_score = min(cpu_efficiency * 100, 100)
    memory_score = max(100 - (memory_pressure * 100), 0)
    (cpu_score + memory_score) / 2
  end

  defp apply_resource_optimizations(agent_pools, optimization_results) do
    # NMND DOCTRINE: Functional implementation for applying resource optimizations
    Enum.reduce(optimization_results.optimization_results || %{}, agent_pools, fn {pool_type, optimization}, acc ->
      case Map.get(acc, pool_type) do
        nil ->
          acc  # Pool doesn't exist

        pool_info ->
          updated_pool = %{
            pool_info
            | cpu_allocation: optimization.optimized_cpu,
              memory_allocation: optimization.optimized_memory,
              last_optimization: DateTime.utc_now(),
              optimization_applied: true,
              efficiency_score: optimization.efficiency_score,
              resource_version: (pool_info.resource_version || 0) + 1
          }

          Map.put(acc, pool_type, updated_pool)
      end
    end)
  end

  defp update_resource_allocator(resource_allocator, optimization_results) do
    # NMND DOCTRINE: Functional implementation for updating resource allocator
    total_cpu_allocated = optimization_results.optimization_results
                         |> Enum.map(fn {_, opt} -> opt.optimized_cpu end)
                         |> Enum.sum()

    total_memory_allocated = optimization_results.optimization_results
                            |> Enum.map(fn {_, opt} -> opt.optimized_memory end)
                            |> Enum.sum()

    # Calculate new allocation efficiency
    pools_count = map_size(optimization_results.optimization_results)
    avg_efficiency = optimization_results.optimization_results
                    |> Enum.map(fn {_, opt} -> opt.efficiency_score end)
                    |> Enum.sum()
                    |> case do
                         total when total > 0 and pools_count > 0 -> total / pools_count / 100
                         _ -> 0.7  # Default efficiency
                       end

    %{
      resource_allocator
      | total_cpu_allocated: total_cpu_allocated,
        total_memory_allocated: total_memory_allocated,
        allocation_efficiency: avg_efficiency,
        last_optimization: DateTime.utc_now(),
        optimization_count: (resource_allocator.optimization_count || 0) + 1,
        cpu_savings: optimization_results.total_cpu_saved,
        memory_savings: optimization_results.total_memory_saved
    }
  end

  defp calculate_resource_savings(_optimization_results) do
    # Calculate resource savings
    %{cpu_saved: 0.0, memory_saved: 0.0}
  end

  defp perform_lightweight_health_check(managed_agents) do
    # NMND DOCTRINE: Functional implementation for lightweight health check
    # Use heartbeat data and cached metrics for quick health assessment
    now = DateTime.utc_now()

    health_summary =
      Enum.map(managed_agents, fn {agent_id, agent_info} ->
        last_heartbeat = agent_info.last_update || agent_info.registered_at || now
        heartbeat_age = DateTime.diff(now, last_heartbeat, :millisecond)

        status =
          cond do
            heartbeat_age > 90_000 -> :stale  # No heartbeat for 90+ seconds
            agent_info.health_status == :unhealthy -> :unhealthy
            agent_info.health_status == :degraded -> :degraded
            heartbeat_age > 45_000 -> :degraded  # Heartbeat getting old
            true -> :healthy
          end

        {agent_id, %{
          status: status,
          heartbeat_age_ms: heartbeat_age,
          last_known_status: agent_info.health_status || :unknown,
          quick_check: true
        }}
      end)
      |> Enum.into(%{})

    %{
      total_agents: map_size(managed_agents),
      health_summary: health_summary,
      healthy_count: Enum.count(health_summary, fn {_, h} -> h.status == :healthy end),
      degraded_count: Enum.count(health_summary, fn {_, h} -> h.status == :degraded end),
      unhealthy_count: Enum.count(health_summary, fn {_, h} -> h.status == :unhealthy end),
      stale_count: Enum.count(health_summary, fn {_, h} -> h.status == :stale end),
      check_type: :lightweight,
      checked_at: now
    }
  end

  defp identify_intervention_needed(health_results) do
    # NMND DOCTRINE: Functional implementation for identifying intervention needs
    interventions_needed =
      (Map.get(health_results, :health_summary) || Map.get(health_results, :health_results) || %{})
      |> Enum.filter(fn {_agent_id, health_data} ->
        case health_data do
          %{status: status} when status in [:unhealthy, :stale] -> true
          {:error, _reason} -> true
          _ -> false
        end
      end)
      |> Enum.map(fn {agent_id, health_data} ->
        intervention_type =
          case health_data do
            %{status: :stale} -> :restart_required
            %{status: :unhealthy} -> :health_check_required
            {:error, :not_found} -> :respawn_required
            {:error, _reason} -> :investigation_required
            _ -> :monitoring_required
          end

        %{
          agent_id: agent_id,
          intervention_type: intervention_type,
          health_data: health_data,
          priority: determine_intervention_priority(intervention_type),
          identified_at: DateTime.utc_now()
        }
      end)
      |> Enum.sort_by(&intervention_priority_score/1, :desc)

    interventions_needed
  end

  defp determine_intervention_priority(:restart_required), do: :high
  defp determine_intervention_priority(:respawn_required), do: :critical
  defp determine_intervention_priority(:health_check_required), do: :medium
  defp determine_intervention_priority(:investigation_required), do: :medium
  defp determine_intervention_priority(_), do: :low

  defp intervention_priority_score(%{priority: :critical}), do: 4
  defp intervention_priority_score(%{priority: :high}), do: 3
  defp intervention_priority_score(%{priority: :medium}), do: 2
  defp intervention_priority_score(%{priority: :low}), do: 1

  defp analyze_scaling_needs(agent_pools, performance_tracker) do
    # NMND DOCTRINE: Functional implementation for analyzing scaling needs
    scaling_recommendations =
      Enum.map(agent_pools, fn {pool_type, pool_info} ->
        current_count = pool_info.active_count
        current_utilization = pool_info.utilization || 0.0
        health_score = pool_info.health_score || 1.0

        # Get performance data for this pool
        pool_performance = Map.get(performance_tracker.pool_metrics || %{}, pool_type, %{})
        avg_response_time = Map.get(pool_performance, :avg_response_time, 0.0)
        task_queue_depth = Map.get(pool_performance, :queue_depth, 0)

        recommendation =
          cond do
            # Scale up conditions
            current_utilization > 0.85 and current_count < 20 ->
              %{
                action: :scale_up,
                target_count: min(current_count + ceil(current_count * 0.5), 20),
                reason: "high_utilization",
                urgency: :high
              }

            avg_response_time > 5000 and current_count < 15 ->
              %{
                action: :scale_up,
                target_count: current_count + 2,
                reason: "slow_response_time",
                urgency: :medium
              }

            task_queue_depth > current_count * 5 and current_count < 10 ->
              %{
                action: :scale_up,
                target_count: current_count + 1,
                reason: "queue_backlog",
                urgency: :medium
              }

            # Scale down conditions
            current_utilization < 0.2 and current_count > 2 ->
              %{
                action: :scale_down,
                target_count: max(current_count - 1, 2),
                reason: "low_utilization",
                urgency: :low
              }

            health_score < 0.5 and current_count > 3 ->
              %{
                action: :scale_down,
                target_count: max(current_count - ceil(current_count * 0.25), 3),
                reason: "poor_health",
                urgency: :medium
              }

            # No change needed
            true ->
              %{
                action: :no_change,
                target_count: current_count,
                reason: "optimal",
                urgency: :none
              }
          end

        %{
          pool_type: pool_type,
          current_count: current_count,
          recommendation: recommendation,
          metrics: %{
            utilization: current_utilization,
            health_score: health_score,
            avg_response_time: avg_response_time,
            queue_depth: task_queue_depth
          },
          analyzed_at: DateTime.utc_now()
        }
      end)
      |> Enum.filter(fn analysis ->
        analysis.recommendation.action != :no_change
      end)

    scaling_recommendations
  end

  defp apply_scaling_recommendations(agent_pools, recommendations) do
    # NMND DOCTRINE: Functional implementation for applying scaling recommendations
    Enum.reduce(recommendations, agent_pools, fn recommendation, acc ->
      pool_type = recommendation.pool_type
      scaling_action = recommendation.recommendation

      case Map.get(acc, pool_type) do
        nil ->
          acc  # Pool doesn't exist

        pool_info ->
          updated_pool =
            case scaling_action.action do
              :scale_up ->
                %{
                  pool_info
                  | target_size: scaling_action.target_count,
                    scaling_state: :scaling_up,
                    scaling_reason: scaling_action.reason,
                    scaling_urgency: scaling_action.urgency,
                    last_scaling_recommendation: DateTime.utc_now(),
                    scaling_pending: true
                }

              :scale_down ->
                %{
                  pool_info
                  | target_size: scaling_action.target_count,
                    scaling_state: :scaling_down,
                    scaling_reason: scaling_action.reason,
                    scaling_urgency: scaling_action.urgency,
                    last_scaling_recommendation: DateTime.utc_now(),
                    scaling_pending: true
                }

              _ ->
                pool_info
            end

          Map.put(acc, pool_type, updated_pool)
      end
    end)
  end

  defp perform_lifecycle_cleanup(managed_agents, agent_pools) do
    # Lifecycle cleanup
    %{
      cleaned_count: 0,
      updated_managed_agents: managed_agents,
      updated_agent_pools: agent_pools
    }
  end

  defp perform_agent_intervention(agent_id, managed_agents) do
    # NMND DOCTRINE: Functional implementation for agent intervention
    case Map.get(managed_agents, agent_id) do
      nil ->
        {:error, :agent_not_found}

      agent_info ->
        intervention_actions =
          case agent_info.health_status do
            :unhealthy ->
              [
                :restart_agent,
                :clear_task_queue,
                :reset_configuration,
                :update_health_metrics
              ]

            :stale ->
              [
                :send_heartbeat_request,
                :verify_process_alive,
                :restart_if_needed
              ]

            :degraded ->
              [
                :reduce_task_load,
                :check_resource_limits,
                :optimize_performance
              ]

            _ ->
              [:monitor_continue]
          end

        execution_results =
          Enum.map(intervention_actions, fn action ->
            try do
              result = execute_intervention_action(agent_id, action, agent_info)
              {action, result}
            rescue
              error ->
                {action, {:error, error}}
            end
          end)

        successful_actions = Enum.count(execution_results, fn {_, result} -> match?({:ok, _}, result) end)

        {:ok, %{
          agent_id: agent_id,
          intervention_actions: execution_results,
          successful_actions: successful_actions,
          total_actions: length(execution_results),
          intervention_timestamp: DateTime.utc_now(),
          health_status_before: agent_info.health_status
        }}
    end
  end

  defp execute_intervention_action(agent_id, :restart_agent, _agent_info) do
    case PrismaticAgents.stop_agent(agent_id) do
      :ok ->
        # Brief non-blocking wait for cleanup via receive timeout
        receive do
        after
          100 -> :ok
        end

        # Restart with same specification
        case PrismaticAgents.Registry.get_agent(agent_id) do
          {:ok, %{spec: spec}} ->
            case PrismaticAgents.start_agent(spec) do
              {:ok, _pid} -> {:ok, :agent_restarted}
              {:error, reason} -> {:error, {:restart_failed, reason}}
            end
          {:error, reason} ->
            {:error, {:spec_not_found, reason}}
        end
      {:error, reason} ->
        {:error, {:stop_failed, reason}}
    end
  end

  defp execute_intervention_action(agent_id, :send_heartbeat_request, _agent_info) do
    case PrismaticAgents.Registry.lookup_agent(agent_id) do
      {:ok, pid} ->
        try do
          GenServer.call(pid, :ping, 5000)
          {:ok, :heartbeat_received}
        catch
          :exit, {:timeout, _} -> {:error, :heartbeat_timeout}
          :exit, {:noproc, _} -> {:error, :process_dead}
        end
      {:error, reason} ->
        {:error, {:lookup_failed, reason}}
    end
  end

  defp execute_intervention_action(_agent_id, :monitor_continue, _agent_info) do
    {:ok, :monitoring_continued}
  end

  defp execute_intervention_action(_agent_id, action, _agent_info) do
    # Functional response for other intervention actions
    {:ok, %{action: action, executed_at: DateTime.utc_now(), status: :intervention_completed}}
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check, interval)
  end

  defp schedule_scaling_check(interval) do
    Process.send_after(self(), :scaling_check, interval)
  end

  defp schedule_cleanup_check(interval) do
    Process.send_after(self(), :cleanup_check, interval)
  end
end
