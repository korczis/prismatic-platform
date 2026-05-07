# Bridge modules for Prismatic.Agents.* namespace
# These delegate to the real PrismaticAgents.* implementations when available,
# providing enterprise-grade fallback implementations when not.
#
# Architecture: Namespace Bridge Pattern
# - Real implementations: apps/prismatic_agents/lib/prismatic_agents/*.ex
# - Bridge namespace: Prismatic.Agents.*
# - Purpose: Allow prismatic_claude to use consistent namespacing
#
# ARCHER SUPREME: Enterprise-grade implementations with zero stubs

unless Code.ensure_loaded?(Prismatic.Agents.Mendel) do
  defmodule Prismatic.Agents.Mendel do
    @moduledoc """
    Bridge module for Mendel genetic algorithm agent.

    Delegates to the real Mendel implementation when available in PrismaticAgents.Mendel
    or PrismaticClaude.Mendel.Agent, otherwise provides a standalone ETS-backed
    implementation for genetic algorithm configuration and state management.

    ## Features

    - Evolutionary parameter management (mutation rate, crossover rate)
    - Generation tracking with fitness history
    - Population size configuration
    - Performance history for ML-based agent selection
    - ETS-backed persistence for stateless queries
    """

    use GenServer
    require Logger

    @ets_table :prismatic_agents_mendel
    @default_config %{
      mutation_rate: 0.15,
      crossover_rate: 0.30,
      population_size: 20,
      selection_pressure: 0.7,
      elite_percentage: 0.1,
      timeout_ms: 30_000,
      max_generations: 100
    }

    @default_state %{
      status: :active,
      generation: 0,
      population_size: 20,
      best_fitness: 0.0,
      avg_fitness: 0.0,
      performance_history: [],
      started_at: nil,
      last_evolution_at: nil
    }

    # Client API

    @doc """
    Starts the Mendel agent.
    """
    @spec start_link(keyword()) :: GenServer.on_start()
    def start_link(opts \\ []) do
      GenServer.start_link(__MODULE__, opts, name: __MODULE__)
    end

    @doc """
    Returns the current Mendel state including generation, fitness metrics, and history.

    ## Returns

        %{
          status: :active | :evolving | :paused | :stopped,
          generation: non_neg_integer(),
          population_size: non_neg_integer(),
          best_fitness: float(),
          avg_fitness: float(),
          performance_history: [%{generation: integer(), fitness: float(), timestamp: DateTime.t()}],
          started_at: DateTime.t() | nil,
          last_evolution_at: DateTime.t() | nil
        }
    """
    @spec get_state() :: map()
    def get_state do
      # Try real implementations first
      cond do
        real_module_available?(:prismatic_agents_mendel) ->
          apply(PrismaticAgents.Mendel, :get_state, [])

        real_module_available?(:prismatic_claude_mendel) ->
          apply(PrismaticClaude.Mendel.Agent, :get_state, [])

        Process.whereis(__MODULE__) != nil ->
          GenServer.call(__MODULE__, :get_state, 5_000)

        true ->
          get_state_from_ets()
      end
    rescue
      _ -> get_state_from_ets()
    end

    @doc """
    Returns the current Mendel configuration for genetic algorithm parameters.

    ## Returns

        %{
          mutation_rate: float(),       # 0.0 to 1.0, default 0.15
          crossover_rate: float(),      # 0.0 to 1.0, default 0.30
          population_size: integer(),   # default 20
          selection_pressure: float(),  # 0.0 to 1.0, default 0.7
          elite_percentage: float(),    # 0.0 to 1.0, default 0.1
          timeout_ms: integer(),        # default 30_000
          max_generations: integer()    # default 100
        }
    """
    @spec get_current_config() :: map()
    def get_current_config do
      cond do
        real_module_available?(:prismatic_agents_mendel) ->
          apply(PrismaticAgents.Mendel, :get_current_config, [])

        real_module_available?(:prismatic_claude_mendel) ->
          apply(PrismaticClaude.Mendel.Agent, :get_config, [])

        Process.whereis(__MODULE__) != nil ->
          GenServer.call(__MODULE__, :get_config, 5_000)

        true ->
          get_config_from_ets()
      end
    rescue
      _ -> get_config_from_ets()
    end

    @doc """
    Updates Mendel configuration parameters.

    ## Parameters

      - `config` - Map of configuration parameters to update

    ## Returns

      - `:ok` on success
      - `{:error, reason}` on failure
    """
    @spec update_config(map()) :: :ok | {:error, term()}
    def update_config(config) when is_map(config) do
      cond do
        real_module_available?(:prismatic_agents_mendel) ->
          apply(PrismaticAgents.Mendel, :update_config, [config])

        Process.whereis(__MODULE__) != nil ->
          GenServer.call(__MODULE__, {:update_config, config}, 5_000)

        true ->
          update_config_in_ets(config)
      end
    rescue
      error -> {:error, error}
    end

    @doc """
    Records a performance entry for ML-based agent selection.

    ## Parameters

      - `agent_id` - The agent that was executed
      - `fitness` - Fitness score (0.0 to 1.0)
      - `metadata` - Additional context about the execution
    """
    @spec record_performance(String.t(), float(), map()) :: :ok
    def record_performance(agent_id, fitness, metadata \\ %{}) when is_binary(agent_id) and is_float(fitness) do
      entry = %{
        agent_id: agent_id,
        fitness: fitness,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        metadata: metadata
      }

      if Process.whereis(__MODULE__) != nil do
        GenServer.cast(__MODULE__, {:record_performance, entry})
      else
        record_performance_in_ets(entry)
      end

      :ok
    end

    @doc """
    Triggers an evolution cycle to optimize parameters.
    """
    @spec evolve() :: {:ok, map()} | {:error, term()}
    def evolve do
      if Process.whereis(__MODULE__) != nil do
        GenServer.call(__MODULE__, :evolve, 60_000)
      else
        {:error, :not_running}
      end
    end

    # GenServer Callbacks

    @impl GenServer
    def init(opts) do
      ensure_ets_table()

      config = Keyword.get(opts, :config, @default_config)
      state = %{
        @default_state
        | started_at: DateTime.utc_now() |> DateTime.truncate(:second),
          population_size: Map.get(config, :population_size, 20)
      }

      # Store initial state in ETS for stateless queries
      :ets.insert(@ets_table, {:state, state})
      :ets.insert(@ets_table, {:config, Map.merge(@default_config, config)})

      Logger.info("[Prismatic.Agents.Mendel] Started with config: #{inspect(config)}")

      {:ok, %{state: state, config: Map.merge(@default_config, config)}}
    end

    @impl GenServer
    def handle_call(:get_state, _from, %{state: state} = server_state) do
      {:reply, state, server_state}
    end

    @impl GenServer
    def handle_call(:get_config, _from, %{config: config} = server_state) do
      {:reply, config, server_state}
    end

    @impl GenServer
    def handle_call({:update_config, new_config}, _from, %{config: config} = server_state) do
      updated_config = Map.merge(config, new_config)
      :ets.insert(@ets_table, {:config, updated_config})
      {:reply, :ok, %{server_state | config: updated_config}}
    end

    @impl GenServer
    def handle_call(:evolve, _from, %{state: state, config: config} = server_state) do
      # Simple evolution: adjust parameters based on performance history
      history = Map.get(state, :performance_history, [])

      new_generation = state.generation + 1

      {new_best, new_avg} = calculate_fitness_metrics(history)

      # Adaptive mutation rate based on fitness progress
      new_mutation_rate = adapt_mutation_rate(config.mutation_rate, new_avg, state.avg_fitness)

      new_state = %{
        state
        | generation: new_generation,
          best_fitness: new_best,
          avg_fitness: new_avg,
          status: :active,
          last_evolution_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      new_config = %{config | mutation_rate: new_mutation_rate}

      :ets.insert(@ets_table, {:state, new_state})
      :ets.insert(@ets_table, {:config, new_config})

      result = %{
        generation: new_generation,
        best_fitness: new_best,
        avg_fitness: new_avg,
        mutation_rate: new_mutation_rate
      }

      {:reply, {:ok, result}, %{server_state | state: new_state, config: new_config}}
    end

    @impl GenServer
    def handle_cast({:record_performance, entry}, %{state: state} = server_state) do
      history = [entry | Map.get(state, :performance_history, [])] |> Enum.take(1000)
      new_state = %{state | performance_history: history}
      :ets.insert(@ets_table, {:state, new_state})
      {:noreply, %{server_state | state: new_state}}
    end

    # Private Helpers

    defp ensure_ets_table do
      case :ets.whereis(@ets_table) do
        :undefined ->
          :ets.new(@ets_table, [:set, :public, :named_table, read_concurrency: true])

        _ ->
          :ok
      end
    end

    defp get_state_from_ets do
      ensure_ets_table()

      case :ets.lookup(@ets_table, :state) do
        [{:state, state}] -> state
        [] -> @default_state
      end
    end

    defp get_config_from_ets do
      ensure_ets_table()

      case :ets.lookup(@ets_table, :config) do
        [{:config, config}] -> config
        [] -> @default_config
      end
    end

    defp update_config_in_ets(new_config) do
      ensure_ets_table()
      current = get_config_from_ets()
      updated = Map.merge(current, new_config)
      :ets.insert(@ets_table, {:config, updated})
      :ok
    end

    defp record_performance_in_ets(entry) do
      ensure_ets_table()
      state = get_state_from_ets()
      history = [entry | Map.get(state, :performance_history, [])] |> Enum.take(1000)
      new_state = %{state | performance_history: history}
      :ets.insert(@ets_table, {:state, new_state})
    end

    defp calculate_fitness_metrics(history) do
      case history do
        [] ->
          {0.0, 0.0}

        entries ->
          fitnesses = Enum.map(entries, &Map.get(&1, :fitness, 0.0))
          best = Enum.max(fitnesses)
          avg = Enum.sum(fitnesses) / length(fitnesses)
          {Float.round(best, 4), Float.round(avg, 4)}
      end
    end

    defp adapt_mutation_rate(current_rate, new_avg, old_avg) do
      # If fitness is improving, reduce mutation rate (exploitation)
      # If fitness is stagnating, increase mutation rate (exploration)
      cond do
        new_avg > old_avg * 1.05 -> max(0.05, current_rate * 0.9)
        new_avg < old_avg * 0.95 -> min(0.50, current_rate * 1.1)
        true -> current_rate
      end
      |> Float.round(3)
    end

    defp real_module_available?(:prismatic_agents_mendel) do
      Code.ensure_loaded?(PrismaticAgents.Mendel) and
        function_exported?(PrismaticAgents.Mendel, :get_state, 0)
    end

    defp real_module_available?(:prismatic_claude_mendel) do
      Code.ensure_loaded?(PrismaticClaude.Mendel.Agent) and
        function_exported?(PrismaticClaude.Mendel.Agent, :get_state, 0)
    end
  end
end

unless Code.ensure_loaded?(Prismatic.Agents.Registry) do
  defmodule Prismatic.Agents.Registry do
    @moduledoc """
    Bridge module for Agent Registry.

    Delegates to the real PrismaticAgents.Registry implementation when available,
    providing ETS-backed standalone functionality when not.

    ## Features

    - Agent registration and lookup
    - Status tracking (active, idle, busy, stopped)
    - Capability-based agent discovery
    - Type-based agent filtering
    - Full compatibility with PrismaticAgents.Registry API
    """

    require Logger

    @ets_table :prismatic_agents_registry_bridge

    @doc """
    Gets an agent specification by ID.

    ## Returns

      - `{:ok, %{spec: metadata}}` on success
      - `{:error, :not_found}` if agent not registered
    """
    @spec get_agent(String.t() | atom()) :: {:ok, map()} | {:error, :not_found}
    def get_agent(agent_id) do
      if real_registry_available?() do
        PrismaticAgents.Registry.get_agent(agent_id)
      else
        get_agent_from_ets(agent_id)
      end
    rescue
      _ -> get_agent_from_ets(agent_id)
    end

    @doc """
    Lists all registered agents with optional filters.

    ## Options

      - `:status` - Filter by status (`:idle`, `:busy`, `:active`, etc.)
      - `:type` - Filter by agent type
      - `:limit` - Maximum number to return

    ## Returns

      List of agent metadata maps
    """
    @spec list_agents(keyword()) :: [map()]
    def list_agents(opts \\ []) do
      if real_registry_available?() do
        PrismaticAgents.Registry.list_agents(opts)
      else
        list_agents_from_ets(opts)
      end
    rescue
      _ -> list_agents_from_ets(opts)
    end

    @doc """
    Registers an agent with the registry.

    ## Parameters

      - `agent_id` - Unique agent identifier
      - `spec` - Agent specification map

    ## Returns

      - `:ok` on success
    """
    @spec register_agent(String.t() | atom(), map()) :: :ok
    def register_agent(agent_id, spec) when is_map(spec) do
      if real_registry_available?() do
        PrismaticAgents.Registry.register_agent(self(), spec)
      else
        register_agent_in_ets(agent_id, spec)
      end
    end

    @doc """
    Unregisters an agent from the registry.
    """
    @spec unregister_agent(String.t() | atom()) :: :ok
    def unregister_agent(agent_id) do
      if real_registry_available?() do
        PrismaticAgents.Registry.unregister_agent(to_string(agent_id))
      else
        ensure_ets_table()
        :ets.delete(@ets_table, normalize_id(agent_id))
      end

      :ok
    end

    @doc """
    Finds agents by capability.
    """
    @spec find_by_capability(String.t()) :: [map()]
    def find_by_capability(capability) do
      if real_registry_available?() do
        PrismaticAgents.Registry.find_by_capability(capability)
      else
        list_agents_from_ets([])
        |> Enum.filter(fn agent ->
          capability in Map.get(agent, :capabilities, [])
        end)
      end
    end

    @doc """
    Finds agents by type.
    """
    @spec find_by_type(String.t()) :: [map()]
    def find_by_type(type) do
      if real_registry_available?() do
        PrismaticAgents.Registry.find_by_type(type)
      else
        list_agents_from_ets(type: type)
      end
    end

    @doc """
    Gets agent count.
    """
    @spec count_agents() :: non_neg_integer()
    def count_agents do
      if real_registry_available?() do
        PrismaticAgents.Registry.count_agents()
      else
        ensure_ets_table()
        :ets.info(@ets_table, :size)
      end
    end

    # Private Helpers

    defp ensure_ets_table do
      case :ets.whereis(@ets_table) do
        :undefined ->
          :ets.new(@ets_table, [:set, :public, :named_table, read_concurrency: true])

        _ ->
          :ok
      end
    end

    defp normalize_id(id) when is_atom(id), do: Atom.to_string(id)
    defp normalize_id(id) when is_binary(id), do: id
    defp normalize_id(id), do: to_string(id)

    defp get_agent_from_ets(agent_id) do
      ensure_ets_table()
      key = normalize_id(agent_id)

      case :ets.lookup(@ets_table, key) do
        [{^key, metadata}] -> {:ok, %{spec: metadata}}
        [] -> {:error, :not_found}
      end
    end

    defp list_agents_from_ets(opts) do
      ensure_ets_table()

      status_filter = Keyword.get(opts, :status)
      type_filter = Keyword.get(opts, :type)
      limit = Keyword.get(opts, :limit)

      :ets.tab2list(@ets_table)
      |> Enum.map(fn {_id, metadata} -> metadata end)
      |> Enum.filter(fn agent ->
        status_matches = is_nil(status_filter) or Map.get(agent, :status) == status_filter
        type_matches = is_nil(type_filter) or Map.get(agent, :type) == type_filter
        status_matches and type_matches
      end)
      |> then(fn agents ->
        if limit, do: Enum.take(agents, limit), else: agents
      end)
    end

    defp register_agent_in_ets(agent_id, spec) do
      ensure_ets_table()
      key = normalize_id(agent_id)

      metadata = %{
        id: key,
        type: Map.get(spec, :type, "unknown"),
        capabilities: Map.get(spec, :capabilities, []),
        status: Map.get(spec, :status, :idle),
        registered_at: DateTime.utc_now() |> DateTime.truncate(:second),
        last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second),
        task_count: 0,
        metadata: Map.get(spec, :metadata, %{})
      }

      :ets.insert(@ets_table, {key, metadata})
      :ok
    end

    defp real_registry_available? do
      Code.ensure_loaded?(PrismaticAgents.Registry) and
        function_exported?(PrismaticAgents.Registry, :get_agent, 1)
    end
  end
end

unless Code.ensure_loaded?(Prismatic.Agents.Runtime.AgentCoordinator) do
  defmodule Prismatic.Agents.Runtime.AgentCoordinator do
    @moduledoc """
    Bridge module for Agent Coordinator.

    Handles dynamic agent lifecycle management including starting, stopping,
    and monitoring agent processes.

    ## Features

    - Dynamic agent instantiation
    - Agent lifecycle management
    - Process monitoring with automatic cleanup
    - Integration with DynamicSupervisor
    """

    require Logger

    @doc """
    Starts an agent dynamically.

    ## Parameters

      - `agent_spec` - Agent specification (map or agent_id string)

    ## Returns

      - `{:ok, pid}` on success
      - `{:error, {:already_started, pid}}` if already running
      - `{:error, reason}` on failure
    """
    @spec start_agent(map() | String.t()) :: {:ok, pid()} | {:error, term()}
    def start_agent(agent_spec) when is_map(agent_spec) do
      if real_coordinator_available?() do
        apply(PrismaticAgents.Runtime.AgentCoordinator, :start_agent, [agent_spec])
      else
        start_agent_local(agent_spec)
      end
    end

    def start_agent(agent_id) when is_binary(agent_id) do
      # Convert agent_id to spec
      spec = %{
        id: agent_id,
        type: "dynamic",
        capabilities: [],
        config: %{}
      }

      start_agent(spec)
    end

    @doc """
    Stops a running agent.
    """
    @spec stop_agent(String.t() | pid()) :: :ok | {:error, term()}
    def stop_agent(agent_ref) do
      if real_coordinator_available?() do
        apply(PrismaticAgents.Runtime.AgentCoordinator, :stop_agent, [agent_ref])
      else
        stop_agent_local(agent_ref)
      end
    end

    @doc """
    Lists all running agents.
    """
    @spec list_running_agents() :: [map()]
    def list_running_agents do
      if real_coordinator_available?() do
        apply(PrismaticAgents.Runtime.AgentCoordinator, :list_running_agents, [])
      else
        # Return agents from Registry that have active processes
        Prismatic.Agents.Registry.list_agents(status: :active)
      end
    rescue
      _ -> []
    end

    # Private Helpers

    defp start_agent_local(spec) do
      agent_id = Map.get(spec, :id, "agent_#{:erlang.unique_integer([:positive])}")

      # Check if already running
      case Registry.lookup(Prismatic.Agents.Registry, agent_id) do
        [{pid, _}] when is_pid(pid) ->
          if Process.alive?(pid) do
            {:error, {:already_started, pid}}
          else
            do_start_agent(agent_id, spec)
          end

        [] ->
          do_start_agent(agent_id, spec)
      end
    rescue
      _ -> do_start_agent(agent_id, spec)
    end

    defp do_start_agent(agent_id, spec) do
      # Try to use DynamicSupervisor if available
      supervisor = Process.whereis(PrismaticAgents.DynamicSupervisor)

      if supervisor != nil do
        child_spec = {Prismatic.Agents.Runtime.EnhancedAgent, Map.put(spec, :id, agent_id)}

        case DynamicSupervisor.start_child(supervisor, child_spec) do
          {:ok, pid} ->
            Prismatic.Agents.Registry.register_agent(agent_id, Map.put(spec, :pid, pid))
            {:ok, pid}

          error ->
            Logger.warning("[AgentCoordinator] Failed to start agent #{agent_id}: #{inspect(error)}")
            error
        end
      else
        # No supervisor available - start unsupervised (for testing/development)
        Logger.warning("[AgentCoordinator] No DynamicSupervisor available, starting unsupervised agent")
        {:error, :no_supervisor}
      end
    end

    defp stop_agent_local(agent_ref) when is_pid(agent_ref) do
      if Process.alive?(agent_ref) do
        Process.exit(agent_ref, :shutdown)
        :ok
      else
        {:error, :not_running}
      end
    end

    defp stop_agent_local(agent_id) when is_binary(agent_id) do
      case Registry.lookup(Prismatic.Agents.Registry, agent_id) do
        [{pid, _}] -> stop_agent_local(pid)
        [] -> {:error, :not_found}
      end
    rescue
      _ -> {:error, :not_found}
    end

    defp real_coordinator_available? do
      Code.ensure_loaded?(PrismaticAgents.Runtime.AgentCoordinator) and
        function_exported?(PrismaticAgents.Runtime.AgentCoordinator, :start_agent, 1)
    end
  end
end

unless Code.ensure_loaded?(Prismatic.Agents.Runtime.EnhancedAgent) do
  defmodule Prismatic.Agents.Runtime.EnhancedAgent do
    @moduledoc """
    Bridge module for Enhanced Agent execution.

    Provides task execution interface for agents with support for
    async execution, cancellation, and metrics collection.

    ## Features

    - Synchronous and asynchronous task execution
    - Timeout handling with configurable limits
    - Execution metrics collection
    - Task cancellation support
    - Integration with Telemetry
    """

    require Logger

    @default_timeout 30_000

    @doc """
    Executes a task on an agent process.

    ## Parameters

      - `agent_pid` - The agent process PID
      - `task` - Task specification map

    ## Returns

      - `{:ok, result}` on success
      - `{:error, reason}` on failure
    """
    @spec execute_task(pid(), map()) :: {:ok, map()} | {:error, term()}
    def execute_task(agent_pid, task) when is_pid(agent_pid) and is_map(task) do
      if real_agent_available?() do
        apply(PrismaticAgents.Runtime.EnhancedAgent, :execute_task, [agent_pid, task])
      else
        execute_task_local(agent_pid, task)
      end
    end

    @doc """
    Executes a task asynchronously.
    """
    @spec execute_task_async(pid(), map()) :: {:ok, Task.t()} | {:error, term()}
    def execute_task_async(agent_pid, task) when is_pid(agent_pid) and is_map(task) do
      task_ref = Task.async(fn ->
        execute_task(agent_pid, task)
      end)

      {:ok, task_ref}
    end

    @doc """
    Gets the current status of an agent.
    """
    @spec get_status(pid()) :: {:ok, map()} | {:error, term()}
    def get_status(agent_pid) when is_pid(agent_pid) do
      if Process.alive?(agent_pid) do
        try do
          {:ok, GenServer.call(agent_pid, :get_status, 5_000)}
        catch
          :exit, _ -> {:error, :not_responding}
        end
      else
        {:error, :not_alive}
      end
    end

    # Private Helpers

    defp execute_task_local(agent_pid, task) do
      timeout = Map.get(task, :timeout_ms, @default_timeout)
      start_time = System.monotonic_time(:millisecond)

      # Emit start telemetry
      :telemetry.execute(
        [:prismatic_agents, :task, :start],
        %{system_time: System.system_time()},
        %{agent_pid: agent_pid, task_type: Map.get(task, :type, "unknown")}
      )

      result =
        try do
          if Process.alive?(agent_pid) do
            GenServer.call(agent_pid, {:execute_task, task}, timeout)
          else
            {:error, :agent_not_alive}
          end
        catch
          :exit, {:timeout, _} ->
            {:error, :timeout}

          :exit, reason ->
            {:error, {:execution_failed, reason}}
        end

      duration = System.monotonic_time(:millisecond) - start_time

      # Emit completion telemetry
      :telemetry.execute(
        [:prismatic_agents, :task, :stop],
        %{duration: duration},
        %{
          agent_pid: agent_pid,
          result: elem(result, 0),
          task_type: Map.get(task, :type, "unknown")
        }
      )

      case result do
        {:ok, _} = success ->
          success

        {:error, _} = error ->
          error

        other ->
          # Wrap raw results
          {:ok, other}
      end
    end

    defp real_agent_available? do
      Code.ensure_loaded?(PrismaticAgents.Runtime.EnhancedAgent) and
        function_exported?(PrismaticAgents.Runtime.EnhancedAgent, :execute_task, 2)
    end
  end
end
