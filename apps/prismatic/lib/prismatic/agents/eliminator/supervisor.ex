defmodule Prismatic.Agents.Eliminator.Supervisor do
  @moduledoc """
  Supervisor for Eliminator agent instances with enterprise-grade management.

  Provides fault-tolerant supervision for eliminator agents with:
  - Automatic restart on failure
  - Health monitoring and recovery
  - Dynamic agent spawning and termination
  - Resource management and throttling
  - Integration with agent registry
  """

  use DynamicSupervisor

  require Logger

  alias Prismatic.Agents.{Eliminator, Schema.AgentRegistry}
  alias PrismaticCore.Utils.{Telemetry, Logging}

  @supervisor_name __MODULE__
  @registry_name Prismatic.Agents.Eliminator.Registry

  # Client API

  @doc """
  Starts the eliminator supervisor.

  ## Options

  - `:name` - Supervisor name (default: #{@supervisor_name})
  - `:strategy` - Supervision strategy (default: :one_for_one)
  - `:max_restarts` - Maximum restarts (default: 10)
  - `:max_seconds` - Restart window (default: 60)

  ## Examples

      {:ok, pid} = Eliminator.Supervisor.start_link()
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, @supervisor_name)

    DynamicSupervisor.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Starts a new eliminator agent instance.

  ## Parameters

  - `agent_id` - Unique identifier for the agent
  - `opts` - Additional options passed to the agent

  ## Returns

  - `{:ok, pid}` - Agent started successfully
  - `{:error, reason}` - Failed to start agent

  ## Examples

      {:ok, pid} = Eliminator.Supervisor.start_agent("eliminator-001")
      {:ok, pid} = Eliminator.Supervisor.start_agent("eliminator-002", [max_executions: 100])
  """
  @spec start_agent(String.t(), keyword()) :: DynamicSupervisor.on_start_child()
  def start_agent(agent_id, opts \\ []) do
    agent_opts = Keyword.merge([agent_id: agent_id], opts)

    child_spec = %{
      id: agent_id,
      start: {Eliminator, :start_link, [agent_opts]},
      restart: :permanent,
      shutdown: :timer.seconds(30),
      type: :worker,
      modules: [Eliminator]
    }

    case DynamicSupervisor.start_child(@supervisor_name, child_spec) do
      {:ok, pid} ->
        # Register in local registry
        Registry.register(@registry_name, agent_id, %{
          started_at: DateTime.utc_now() |> DateTime.truncate(:second),
          restarts: 0
        })

        # Update database registry
        update_agent_status(agent_id, :active)

        # Emit telemetry
        Telemetry.emit(
          [:prismatic, :agents, :eliminator, :started],
          %{count: 1},
          %{agent_id: agent_id, supervisor: @supervisor_name}
        )

        Logging.info("Eliminator agent started", %{agent_id: agent_id, pid: inspect(pid)})

        {:ok, pid}

      {:error, {:already_started, pid}} ->
        Logger.warning("Eliminator agent already running: #{agent_id}, pid: #{inspect(pid)}")
        {:ok, pid}

      {:error, reason} = error ->
        Logging.error("Failed to start eliminator agent", %{
          agent_id: agent_id,
          reason: inspect(reason)
        })

        update_agent_status(agent_id, :failed)
        error
    end
  end

  @doc """
  Stops an eliminator agent instance.

  ## Parameters

  - `agent_id` - Agent identifier to stop

  ## Returns

  - `:ok` - Agent stopped successfully
  - `{:error, :not_found}` - Agent not found

  ## Examples

      :ok = Eliminator.Supervisor.stop_agent("eliminator-001")
  """
  @spec stop_agent(String.t()) :: :ok | {:error, :not_found}
  def stop_agent(agent_id) do
    case find_agent_pid(agent_id) do
      {:ok, pid} ->
        # Graceful shutdown
        DynamicSupervisor.terminate_child(@supervisor_name, pid)

        # Unregister from local registry
        Registry.unregister(@registry_name, agent_id)

        # Update database registry
        update_agent_status(agent_id, :idle)

        # Emit telemetry
        Telemetry.emit(
          [:prismatic, :agents, :eliminator, :stopped],
          %{count: 1},
          %{agent_id: agent_id, supervisor: @supervisor_name}
        )

        Logging.info("Eliminator agent stopped", %{agent_id: agent_id})

        :ok

      {:error, :not_found} = error ->
        Logger.warning("Attempted to stop unknown eliminator agent: #{agent_id}")
        error
    end
  end

  @doc """
  Restarts an eliminator agent instance.

  ## Parameters

  - `agent_id` - Agent identifier to restart

  ## Returns

  - `{:ok, pid}` - Agent restarted successfully
  - `{:error, reason}` - Failed to restart agent

  ## Examples

      {:ok, pid} = Eliminator.Supervisor.restart_agent("eliminator-001")
  """
  @spec restart_agent(String.t()) :: {:ok, pid()} | {:error, term()}
  def restart_agent(agent_id) do
    # ARCHER SUPREME FIX: Look up PID before stopping for process monitoring
    case Registry.lookup(AgentRegistry, agent_id) do
      [{pid, _metadata}] when is_pid(pid) ->
        # Agent is running, monitor termination
        ref = Process.monitor(pid)

        case stop_agent(agent_id) do
          :ok ->
            # Wait for process termination instead of blocking sleep
            receive do
              {:DOWN, ^ref, :process, ^pid, _reason} ->
                # Process has terminated, safe to start new instance
                start_agent(agent_id)
            after
              5_000 ->
                # Timeout waiting for termination
                Process.demonitor(ref, [:flush])

                Logger.warning(
                  "[Eliminator.Supervisor] Timeout waiting for agent #{agent_id} termination"
                )

                {:error, :termination_timeout}
            end

          {:error, _reason} = error ->
            Process.demonitor(ref, [:flush])
            error
        end

      [] ->
        # Agent not running, start immediately
        start_agent(agent_id)
    end
  end

  @doc """
  Lists all running eliminator agent instances.

  ## Returns

  - `[{agent_id, pid, metadata}, ...]` - List of running agents

  ## Examples

      agents = Eliminator.Supervisor.list_agents()
      # => [{"eliminator-001", #PID<0.123.0>, %{started_at: ~U[...]}}, ...]
  """
  @spec list_agents() :: [{String.t(), pid(), map()}]
  def list_agents do
    Registry.select(@registry_name, [
      {
        {:"$1", :"$2", :"$3"},
        [],
        [{{:"$1", :"$2", :"$3"}}]
      }
    ])
  end

  @doc """
  Gets the status of all eliminator agents.

  ## Returns

  - `%{running: integer(), total: integer(), agents: [...]}` - Status summary

  ## Examples

      status = Eliminator.Supervisor.get_status()
      # => %{running: 3, total: 5, agents: [...]}
  """
  @spec get_status() :: map()
  def get_status do
    running_agents = list_agents()
    running_count = length(running_agents)

    # Get total registered eliminators from database
    total_count = get_total_eliminator_count()

    %{
      running: running_count,
      total: total_count,
      supervisor: @supervisor_name,
      agents:
        Enum.map(running_agents, fn {agent_id, pid, metadata} ->
          %{
            agent_id: agent_id,
            pid: inspect(pid),
            started_at: metadata.started_at,
            status: get_agent_status(pid)
          }
        end)
    }
  end

  @doc """
  Performs health check on all running eliminator agents.

  ## Returns

  - `%{healthy: integer(), unhealthy: integer(), details: [...]}` - Health summary

  ## Examples

      health = Eliminator.Supervisor.health_check()
      # => %{healthy: 2, unhealthy: 1, details: [...]}
  """
  @spec health_check() :: map()
  def health_check do
    agents = list_agents()

    health_results =
      Enum.map(agents, fn {agent_id, pid, _metadata} ->
        case Eliminator.health_check(pid) do
          {:ok, health} ->
            %{agent_id: agent_id, status: :healthy, health: health}

          {:error, reason} ->
            %{agent_id: agent_id, status: :unhealthy, reason: reason}
        end
      end)

    healthy_count = Enum.count(health_results, &(&1.status == :healthy))
    unhealthy_count = Enum.count(health_results, &(&1.status == :unhealthy))

    %{
      healthy: healthy_count,
      unhealthy: unhealthy_count,
      total: length(health_results),
      details: health_results
    }
  end

  # Supervisor Callbacks

  @impl DynamicSupervisor
  def init(opts) do
    # Start local registry for agent tracking
    Registry.start_link(keys: :unique, name: @registry_name)

    # Configure supervision strategy
    strategy = Keyword.get(opts, :strategy, :one_for_one)
    max_restarts = Keyword.get(opts, :max_restarts, 10)
    max_seconds = Keyword.get(opts, :max_seconds, 60)

    DynamicSupervisor.init(
      strategy: strategy,
      max_restarts: max_restarts,
      max_seconds: max_seconds
    )
  end

  # Private Functions

  defp find_agent_pid(agent_id) do
    case Registry.lookup(@registry_name, agent_id) do
      [{pid, _metadata}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end

  defp get_agent_status(pid) when is_pid(pid) do
    try do
      case Eliminator.get_status(pid) do
        {:ok, status} -> status
        {:error, _} -> :error
      end
    catch
      :exit, _ -> :dead
    end
  end

  defp update_agent_status(agent_id, status) do
    # Update database registry asynchronously to avoid blocking
    Task.start(fn ->
      try do
        import Ecto.Query

        now = DateTime.utc_now() |> DateTime.truncate(:second)

        query =
          from(a in AgentRegistry,
            where:
              a.agent_key == "eliminator" and fragment("metadata->>'instance_id' = ?", ^agent_id),
            update: [set: [status: ^status, updated_at: ^now]]
          )

        Prismatic.Repo.update_all(query, [])
      rescue
        error ->
          Logging.error("Failed to update agent status in database", %{
            agent_id: agent_id,
            status: status,
            error: inspect(error)
          })
      end
    end)
  end

  defp get_total_eliminator_count do
    try do
      import Ecto.Query

      query =
        from(a in AgentRegistry,
          where: a.agent_key == "eliminator",
          select: count(a.id)
        )

      Prismatic.Repo.one(query) || 0
    rescue
      _ -> 0
    end
  end
end
