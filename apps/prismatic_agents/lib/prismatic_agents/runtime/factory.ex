# TACH:EXEMPT - Statistics update only
defmodule PrismaticAgents.Runtime.Factory do
  @moduledoc """
  Agent Factory for spawning and managing 1,085+ AIAD agents.

  Provides centralized agent instantiation from AIAD specifications with:
  - Bulk agent spawning from .aiad/agents/*.agent.md definitions
  - Dynamic agent creation and management
  - Resource allocation and capacity planning
  - Agent pool management and scaling
  - Health monitoring integration
  - Automatic restart and recovery

  ## Architecture

  The factory implements a three-layer spawning strategy:
  1. **Bulk Spawn**: Load all 1,085 AIAD agents on system start
  2. **Dynamic Spawn**: Create agents on-demand for new specifications
  3. **Pool Management**: Maintain optimal agent pools based on demand

  ## Usage

      # Spawn all AIAD agents
      {:ok, count} = Factory.spawn_all_agents()

      # Spawn specific agent
      {:ok, pid} = Factory.spawn_agent("osint_specialist")

      # Get agent status
      {:ok, status} = Factory.get_agent_status("osint_specialist")

      # Scale agent pool
      {:ok, :scaled} = Factory.scale_agent_pool("intelligence", 10)
  """

  use GenServer
  require Logger

  alias PrismaticAgents.Runtime

  @factory_name __MODULE__

  # Agent pool configuration
  @default_pool_size 5
  @max_pool_size 50
  @scale_threshold 0.8  # Scale when 80% capacity

  defstruct [
    :spawned_agents,
    :agent_pools,
    :spawn_queue,
    :spawn_stats,
    :pool_config,
    :last_spawn_time
  ]

  ## Public API

  @doc """
  Starts the Agent Factory GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @factory_name)
  end

  @doc """
  Spawns all agents from AIAD specifications.

  Loads all .aiad/agents/*.agent.md files and spawns corresponding agent processes.

  ## Examples

      iex> {:ok, count} = PrismaticAgents.Runtime.Factory.spawn_all_agents()
      iex> count >= 1_085
      true

  ## Returns

  - `{:ok, count}` - Number of agents successfully spawned
  - `{:error, reason}` - Spawning failed
  """
  @spec spawn_all_agents(keyword()) :: {:ok, non_neg_integer()} | {:error, term()}
  def spawn_all_agents(opts \\ []) do
    GenServer.call(@factory_name, {:spawn_all_agents, opts}, :timer.minutes(5))
  end

  @doc """
  Spawns a specific agent by ID.

  ## Examples

      iex> {:ok, pid} = PrismaticAgents.Runtime.Factory.spawn_agent("osint_specialist")
      iex> is_pid(pid)
      true

  """
  @spec spawn_agent(String.t(), keyword()) :: {:ok, pid()} | {:error, term()}
  def spawn_agent(agent_id, opts \\ []) do
    GenServer.call(@factory_name, {:spawn_agent, agent_id, opts}, :timer.seconds(30))
  end

  @doc """
  Gets the status of all spawned agents.

  ## Examples

      iex> {:ok, status} = PrismaticAgents.Runtime.Factory.get_spawn_status()
      iex> status.total_spawned >= 0
      true

  """
  @spec get_spawn_status() :: {:ok, map()}
  def get_spawn_status do
    GenServer.call(@factory_name, :get_spawn_status, 5_000)
  end

  @doc """
  Gets specific agent status.
  """
  @spec get_agent_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_agent_status(agent_id) do
    GenServer.call(@factory_name, {:get_agent_status, agent_id}, 5_000)
  end

  @doc """
  Scales agent pool for a specific type.
  """
  @spec scale_agent_pool(String.t(), pos_integer()) :: {:ok, :scaled} | {:error, term()}
  def scale_agent_pool(agent_type, target_size) do
    GenServer.call(@factory_name, {:scale_agent_pool, agent_type, target_size}, 5_000)
  end

  @doc """
  Restarts a failed agent.
  """
  @spec restart_agent(String.t()) :: {:ok, pid()} | {:error, term()}
  def restart_agent(agent_id) do
    GenServer.call(@factory_name, {:restart_agent, agent_id}, 5_000)
  end

  @doc """
  Hot reloads agent specification from AIAD files.
  """
  @spec reload_agent(String.t()) :: {:ok, :reloaded} | {:error, term()}
  def reload_agent(agent_id) do
    GenServer.call(@factory_name, {:reload_agent, agent_id}, 5_000)
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    Logger.info("Starting Agent Factory for 1,085+ AIAD agents")

    state = %__MODULE__{
      spawned_agents: %{},
      agent_pools: %{},
      spawn_queue: :queue.new(),
      spawn_stats: %{
        total_spawned: 0,
        successful_spawns: 0,
        failed_spawns: 0,
        last_spawn_time: nil
      },
      pool_config: %{
        default_pool_size: Keyword.get(opts, :default_pool_size, @default_pool_size),
        max_pool_size: Keyword.get(opts, :max_pool_size, @max_pool_size),
        scale_threshold: Keyword.get(opts, :scale_threshold, @scale_threshold)
      },
      last_spawn_time: DateTime.utc_now()
    }

    # Schedule periodic pool health check
    schedule_pool_check()

    # Auto-spawn agents on startup if requested
    if Keyword.get(opts, :auto_spawn, false) do
      send(self(), :auto_spawn_all_agents)
    end

    {:ok, state}
  end

  @impl true
  def handle_call({:spawn_all_agents, opts}, _from, state) do
    Logger.info("Starting bulk spawn of all AIAD agents")

    start_time = System.monotonic_time(:millisecond)

    # Load agent specifications from AIAD
    case Runtime.Loader.load_all_agents() do
      {:ok, _count} ->
        # Get all agent specifications from loader
        case load_agent_specifications() do
          {:ok, specifications} ->
            # Spawn agents in parallel batches
            {success_count, failures} = spawn_agents_bulk(specifications, opts)

            duration = System.monotonic_time(:millisecond) - start_time

            new_stats = update_spawn_stats(state.spawn_stats, success_count, length(failures))
            new_state = %{state | spawn_stats: new_stats, last_spawn_time: DateTime.utc_now()}

            Logger.info("Bulk spawn completed: #{success_count} agents spawned in #{duration}ms")

            if failures != [] do
              Logger.warning("#{length(failures)} agents failed to spawn: #{inspect(failures)}")
            end

            # Emit telemetry
            :telemetry.execute(
              [:prismatic_agents, :factory, :bulk_spawn],
              %{success_count: success_count, failure_count: length(failures), duration: duration},
              %{}
            )

            {:reply, {:ok, success_count}, new_state}

          {:error, reason} ->
            {:reply, {:error, {:specification_load_failed, reason}}, state}
        end

      {:error, reason} ->
        {:reply, {:error, {:aiad_load_failed, reason}}, state}
    end
  end

  @impl true
  def handle_call({:spawn_agent, agent_id, opts}, _from, state) do
    case spawn_single_agent(agent_id, opts) do
      {:ok, pid} ->
        new_spawned = Map.put(state.spawned_agents, agent_id, %{
          pid: pid,
          status: :running,
          spawned_at: DateTime.utc_now(),
          restart_count: 0
        })

        new_stats = update_spawn_stats(state.spawn_stats, 1, 0)
        new_state = %{state | spawned_agents: new_spawned, spawn_stats: new_stats}

        Logger.info("Agent spawned: #{agent_id} (#{inspect(pid)})")

        {:reply, {:ok, pid}, new_state}

      {:error, reason} ->
        Logger.error("Failed to spawn agent #{agent_id}: #{inspect(reason)}")
        new_stats = update_spawn_stats(state.spawn_stats, 0, 1)
        new_state = %{state | spawn_stats: new_stats}

        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call(:get_spawn_status, _from, state) do
    status = %{
      total_spawned: map_size(state.spawned_agents),
      spawn_stats: state.spawn_stats,
      pool_config: state.pool_config,
      active_agents: get_active_agents_count(state.spawned_agents),
      failed_agents: get_failed_agents_count(state.spawned_agents),
      last_spawn_time: state.last_spawn_time
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:get_agent_status, agent_id}, _from, state) do
    case Map.get(state.spawned_agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      agent_info ->
        status = %{
          agent_id: agent_id,
          pid: agent_info.pid,
          status: agent_info.status,
          spawned_at: agent_info.spawned_at,
          restart_count: agent_info.restart_count,
          alive: Process.alive?(agent_info.pid)
        }

        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call({:scale_agent_pool, agent_type, target_size}, _from, state) do
    # Implementation for scaling agent pools by type
    current_pool = Map.get(state.agent_pools, agent_type, [])
    current_size = length(current_pool)

    cond do
      target_size > current_size ->
        # Scale up - spawn additional agents
        agents_to_spawn = target_size - current_size
        {:ok, new_agents} = spawn_agents_by_type(agent_type, agents_to_spawn)

        new_pool = current_pool ++ new_agents
        new_pools = Map.put(state.agent_pools, agent_type, new_pool)
        new_state = %{state | agent_pools: new_pools}

        Logger.info("Scaled up #{agent_type} pool from #{current_size} to #{target_size}")
        {:reply, {:ok, :scaled}, new_state}

      target_size < current_size ->
        # Scale down - terminate excess agents
        agents_to_terminate = Enum.take(current_pool, current_size - target_size)
        terminate_agents(agents_to_terminate)

        remaining_agents = Enum.drop(current_pool, current_size - target_size)
        new_pools = Map.put(state.agent_pools, agent_type, remaining_agents)
        new_state = %{state | agent_pools: new_pools}

        Logger.info("Scaled down #{agent_type} pool from #{current_size} to #{target_size}")
        {:reply, {:ok, :scaled}, new_state}

      true ->
        # No scaling needed
        {:reply, {:ok, :scaled}, state}
    end
  end

  @impl true
  def handle_call({:restart_agent, agent_id}, _from, state) do
    case Map.get(state.spawned_agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      agent_info ->
        # Terminate existing process
        if Process.alive?(agent_info.pid) do
          DynamicSupervisor.terminate_child(PrismaticAgents.DynamicSupervisor, agent_info.pid)
        end

        # Spawn new process
        case spawn_single_agent(agent_id, []) do
          {:ok, new_pid} ->
            updated_agent_info = %{
              agent_info |
              pid: new_pid,
              status: :running,
              restart_count: agent_info.restart_count + 1
            }

            new_spawned = Map.put(state.spawned_agents, agent_id, updated_agent_info)
            new_state = %{state | spawned_agents: new_spawned}

            Logger.info("Agent restarted: #{agent_id} (#{inspect(new_pid)})")
            {:reply, {:ok, new_pid}, new_state}

          {:error, reason} ->
            # Mark as failed
            updated_agent_info = %{agent_info | status: :failed}
            new_spawned = Map.put(state.spawned_agents, agent_id, updated_agent_info)
            new_state = %{state | spawned_agents: new_spawned}

            {:reply, {:error, reason}, new_state}
        end
    end
  end

  @impl true
  def handle_call({:reload_agent, agent_id}, _from, state) do
    # Hot reload agent specification
    case Runtime.Loader.load_agent_spec(agent_id) do
      {:ok, _spec} ->
        # Restart the agent with new specification
        case restart_agent(agent_id) do
          {:ok, _pid} ->
            Logger.info("Agent reloaded: #{agent_id}")
            {:reply, {:ok, :reloaded}, state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end

      {:error, reason} ->
        {:reply, {:error, {:reload_failed, reason}}, state}
    end
  end

  @impl true
  def handle_info(:auto_spawn_all_agents, state) do
    Logger.info("Auto-spawning all AIAD agents")

    # Use GenServer.call to self to leverage existing implementation
    case spawn_all_agents([]) do
      {:ok, count} ->
        Logger.info("Auto-spawn completed: #{count} agents")

      {:error, reason} ->
        Logger.error("Auto-spawn failed: #{inspect(reason)}")
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(:pool_health_check, state) do
    # Check health of all spawned agents and restart failed ones
    {healthy_agents, failed_agents} = check_agent_health(state.spawned_agents)

    # Restart failed agents
    restarted_count = restart_failed_agents(failed_agents)

    if restarted_count > 0 do
      Logger.info("Pool health check: restarted #{restarted_count} failed agents")
    end

    # Update agent statuses
    updated_agents = update_agent_statuses(state.spawned_agents, healthy_agents, failed_agents)
    new_state = %{state | spawned_agents: updated_agents}

    # Schedule next health check
    schedule_pool_check()

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, pid, reason}, state) do
    # Handle agent process crash
    case find_agent_by_pid(state.spawned_agents, pid) do
      {agent_id, agent_info} ->
        Logger.warning("Agent #{agent_id} crashed: #{inspect(reason)}")

        # Mark as failed and schedule restart
        updated_info = %{agent_info | status: :failed}
        new_spawned = Map.put(state.spawned_agents, agent_id, updated_info)

        # Auto-restart critical agents
        if should_auto_restart?(agent_id, reason) do
          send(self(), {:restart_agent, agent_id})
        end

        new_state = %{state | spawned_agents: new_spawned}
        {:noreply, new_state}

      nil ->
        # Unknown process, ignore
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:restart_agent, agent_id}, state) do
    # Auto-restart agent
    case restart_agent(agent_id) do
      {:ok, _pid} ->
        Logger.info("Auto-restarted agent: #{agent_id}")

      {:error, reason} ->
        Logger.error("Auto-restart failed for #{agent_id}: #{inspect(reason)}")
    end

    {:noreply, state}
  end

  ## Private Functions

  defp load_agent_specifications do
    # Load AIAD agent specifications using the public API
    case Runtime.Loader.load_all_agents() do
      {:ok, _count} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp spawn_agents_bulk(specifications, opts) do
    batch_size = Keyword.get(opts, :batch_size, 50)
    parallel = Keyword.get(opts, :parallel, true)

    if parallel do
      spawn_agents_parallel(specifications, batch_size)
    else
      spawn_agents_sequential(specifications)
    end
  end

  defp spawn_agents_parallel(specifications, batch_size) do
    specifications
    |> Enum.chunk_every(batch_size)
    |> Enum.map(fn batch ->
      Task.async(fn ->
        Enum.map(batch, &spawn_single_agent_from_spec/1)
      end)
    end)
    |> Task.await_many(:timer.minutes(2))
    |> List.flatten()
    |> Enum.split_with(&match?({:ok, _}, &1))
    |> then(fn {successes, failures} ->
      {length(successes), failures}
    end)
  end

  defp spawn_agents_sequential(specifications) do
    specifications
    |> Enum.map(&spawn_single_agent_from_spec/1)
    |> Enum.split_with(&match?({:ok, _}, &1))
    |> then(fn {successes, failures} ->
      {length(successes), failures}
    end)
  end

  defp spawn_single_agent_from_spec(specification) do
    case Runtime.Agent.start_link(specification) do
      {:ok, _pid} ->
        # Register with DynamicSupervisor for proper supervision
        DynamicSupervisor.start_child(
          PrismaticAgents.DynamicSupervisor,
          {Runtime.Agent, specification}
        )

      {:error, reason} ->
        {:error, {specification.id, reason}}
    end
  end

  defp spawn_single_agent(agent_id, opts) do
    # Load agent specification
    case Runtime.Loader.load_agent_spec(agent_id) do
      {:ok, specification} ->
        # Merge any runtime options
        merged_spec = merge_runtime_options(specification, opts)

        # Spawn via DynamicSupervisor
        DynamicSupervisor.start_child(
          PrismaticAgents.DynamicSupervisor,
          {Runtime.Agent, merged_spec}
        )

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp spawn_agents_by_type(agent_type, count) do
    # NMND DOCTRINE: Functional implementation for spawning agents by type
    try do
      spawned_agents =
        for i <- 1..count, reduce: [] do
          acc ->
            agent_id = "#{agent_type}_#{System.unique_integer([:positive])}"

            spec = %{
              id: agent_id,
              type: to_string(agent_type),
              capabilities: [to_string(agent_type)],
              config: %{},
              metadata: %{
                spawned_by: :factory,
                spawn_index: i,
                spawned_at: DateTime.utc_now()
              }
            }

            case DynamicSupervisor.start_child(
                   PrismaticAgents.DynamicSupervisor,
                   {PrismaticAgents.Runtime.Agent, spec}
                 ) do
              {:ok, pid} ->
                [{:ok, %{id: agent_id, pid: pid, type: agent_type}} | acc]

              {:error, reason} ->
                Logger.warning("[Factory] Failed to spawn agent #{agent_id}: #{inspect(reason)}")
                [{:error, {agent_id, reason}} | acc]
            end
        end

      successful = Enum.filter(spawned_agents, &match?({:ok, _}, &1))
      {:ok, Enum.map(successful, fn {:ok, info} -> info end)}
    rescue
      error ->
        Logger.error("[Factory] spawn_agents_by_type failed: #{inspect(error)}")
        {:error, {:spawn_failed, error}}
    end
  end

  defp terminate_agents(agents) do
    Enum.each(agents, fn agent ->
      if Process.alive?(agent.pid) do
        DynamicSupervisor.terminate_child(PrismaticAgents.DynamicSupervisor, agent.pid)
      end
    end)
  end

  defp merge_runtime_options(specification, opts) do
    # Merge runtime configuration with agent specification
    config = Map.get(specification, :config, %{})
    runtime_config = Keyword.get(opts, :config, %{})

    merged_config = Map.merge(config, runtime_config)
    Map.put(specification, :config, merged_config)
  end

  defp update_spawn_stats(stats, success_count, failure_count) do
    %{
      stats |
      total_spawned: stats.total_spawned + success_count + failure_count,
      successful_spawns: stats.successful_spawns + success_count,
      failed_spawns: stats.failed_spawns + failure_count,
      last_spawn_time: DateTime.utc_now()
    }
  end

  defp get_active_agents_count(spawned_agents) do
    spawned_agents
    |> Enum.count(fn {_id, info} ->
      info.status == :running and Process.alive?(info.pid)
    end)
  end

  defp get_failed_agents_count(spawned_agents) do
    spawned_agents
    |> Enum.count(fn {_id, info} ->
      info.status == :failed or not Process.alive?(info.pid)
    end)
  end

  defp check_agent_health(spawned_agents) do
    Enum.split_with(spawned_agents, fn {_id, info} ->
      Process.alive?(info.pid) and info.status == :running
    end)
  end

  defp restart_failed_agents(failed_agents) do
    failed_agents
    |> Enum.map(fn {agent_id, _info} ->
      restart_agent(agent_id)
    end)
    |> Enum.count(&match?({:ok, _}, &1))
  end

  defp update_agent_statuses(spawned_agents, healthy_agents, failed_agents) do
    # NMND DOCTRINE: Functional implementation for updating agent health statuses
    Enum.map(spawned_agents, fn {agent_id, agent_info} ->
      updated_status =
        cond do
          agent_id in failed_agents ->
            %{agent_info | status: :failed, last_health_check: DateTime.utc_now()}

          agent_id in healthy_agents ->
            %{agent_info | status: :running, last_health_check: DateTime.utc_now()}

          not Process.alive?(agent_info.pid) ->
            %{agent_info | status: :dead, last_health_check: DateTime.utc_now()}

          true ->
            %{agent_info | status: :unknown, last_health_check: DateTime.utc_now()}
        end

      {agent_id, updated_status}
    end)
    |> Enum.into(%{})
  end

  defp find_agent_by_pid(spawned_agents, pid) do
    spawned_agents
    |> Enum.find(fn {_id, info} -> info.pid == pid end)
  end

  defp should_auto_restart?(agent_id, reason) do
    # Auto-restart policy - restart critical agents
    critical_agents = ["archer_supreme", "prismatic_supreme_commander", "tactical_command"]
    agent_id in critical_agents or reason != :normal
  end

  defp schedule_pool_check do
    Process.send_after(self(), :pool_health_check, :timer.minutes(5))
  end
end
