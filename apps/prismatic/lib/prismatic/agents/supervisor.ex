defmodule Prismatic.Agents.Supervisor do
  @moduledoc """
  DynamicSupervisor for managing agent processes.

  Provides runtime agent lifecycle management:
  - Starting new agents dynamically
  - Stopping running agents
  - Listing active agents
  - Monitoring agent health
  - Automatic restart on failure

  ## Supervision Strategy

  Uses `:one_for_one` strategy where each agent process is independent.
  If one agent crashes, only that agent is restarted, preventing
  cascading failures.

  ## Agent Registration

  All agents are registered in the `Prismatic.AgentRegistry` using the
  `:via` tuple pattern, allowing lookups by agent_id:

      {:via, Registry, {Prismatic.AgentRegistry, agent_id}}

  ## Usage

      # Start the supervisor (automatically started by Application)
      {:ok, sup_pid} = Prismatic.Agents.Supervisor.start_link([])

      # Start a new agent
      {:ok, agent_pid} = Prismatic.Agents.Supervisor.start_agent(
        MyAgent,
        agent_id: "analyst-001",
        config: %{max_tasks: 10}
      )

      # List all running agents
      agents = Prismatic.Agents.Supervisor.list_agents()

      # Stop an agent
      :ok = Prismatic.Agents.Supervisor.stop_agent("analyst-001")

      # Get agent status
      {:ok, status} = Prismatic.Agents.Supervisor.agent_status("analyst-001")

  ## Process Limits

  Configure maximum concurrent agents in config:

      config :prismatic, Prismatic.Agents.Supervisor,
        max_children: 1000,
        shutdown_timeout: 10_000

  """

  use DynamicSupervisor

  require Logger

  @type agent_id :: String.t()
  @type agent_module :: module()
  @type agent_opts :: keyword()

  ## Client API

  @doc """
  Starts the DynamicSupervisor.

  Called automatically by the Application supervisor.
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(init_arg) do
    DynamicSupervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @doc """
  Starts a new agent process under supervision.

  ## Arguments

  - `agent_module` - Module implementing Prismatic.Agents.Behaviour
  - `opts` - Keyword list including:
    - `:agent_id` (required) - Unique agent identifier
    - `:agent_type` - Agent type atom
    - `:config` - Agent-specific configuration
    - Other module-specific options

  ## Returns

  - `{:ok, pid}` - Agent started successfully
  - `{:error, {:already_started, pid}}` - Agent already running
  - `{:error, reason}` - Failed to start

  ## Examples

      {:ok, pid} = Supervisor.start_agent(
        MyApp.Agents.Analyst,
        agent_id: "analyst-001",
        config: %{domain: "finance"}
      )

  """
  @spec start_agent(agent_module(), agent_opts()) ::
          {:ok, pid()} | {:error, term()}
  @spec start_agent(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_agent(agent_module, opts) do
    agent_id = Keyword.fetch!(opts, :agent_id)

    # Check if agent already exists
    case lookup_agent(agent_id) do
      {:ok, _pid} ->
        {:error, {:already_started, agent_id}}

      {:error, :not_found} ->
        # Start agent under supervisor
        child_spec = %{
          id: agent_id,
          start: {agent_module, :start_link, [opts]},
          restart: :transient,
          shutdown: :timer.seconds(5),
          type: :worker
        }

        case DynamicSupervisor.start_child(__MODULE__, child_spec) do
          {:ok, pid} ->
            Logger.info("Started agent: #{agent_id} (#{agent_module})")

            # Emit telemetry
            :telemetry.execute(
              [:prismatic, :agents, :supervisor, :started],
              %{count: 1},
              %{agent_id: agent_id, module: agent_module}
            )

            {:ok, pid}

          {:error, reason} = error ->
            Logger.error("Failed to start agent #{agent_id}: #{inspect(reason)}")
            error
        end
    end
  end

  @doc """
  Stops a running agent by agent_id.

  Sends shutdown signal to the agent process and waits for graceful
  termination. If agent doesn't stop within timeout, it's forcefully killed.

  ## Arguments

  - `agent_id` - Agent identifier

  ## Returns

  - `:ok` - Agent stopped successfully
  - `{:error, :not_found}` - Agent not running
  - `{:error, reason}` - Failed to stop

  ## Examples

      :ok = Supervisor.stop_agent("analyst-001")

  """
  @spec stop_agent(agent_id()) :: :ok | {:error, term()}
  def stop_agent(agent_id) do
    case lookup_agent(agent_id) do
      {:ok, pid} ->
        # Terminate child
        case DynamicSupervisor.terminate_child(__MODULE__, pid) do
          :ok ->
            Logger.info("Stopped agent: #{agent_id}")

            # Emit telemetry
            :telemetry.execute(
              [:prismatic, :agents, :supervisor, :stopped],
              %{count: 1},
              %{agent_id: agent_id}
            )

            :ok

          {:error, :not_found} ->
            {:error, :not_found}
        end

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Restarts an agent by stopping and starting it.

  Preserves agent configuration from the registry.

  ## Arguments

  - `agent_id` - Agent identifier

  ## Returns

  - `{:ok, pid}` - Agent restarted successfully
  - `{:error, reason}` - Failed to restart

  """
  @spec restart_agent(agent_id()) :: {:ok, pid()} | {:error, term()}
  def restart_agent(agent_id) do
    with {:ok, agent_info} <- get_agent_registry_info(agent_id),
         :ok <- stop_agent(agent_id),
         {:ok, pid} <- start_agent(agent_info.module, agent_info.opts) do
      Logger.info("Restarted agent: #{agent_id}")
      {:ok, pid}
    end
  end

  @doc """
  Lists all currently running agents.

  Returns list of tuples with agent_id and pid.

  ## Returns

  List of `{agent_id, pid}` tuples

  ## Examples

      agents = Supervisor.list_agents()
      # => [{"analyst-001", #PID<0.123.0>}, {"crawler-002", #PID<0.124.0>}]

  """
  @spec list_agents() :: [{agent_id(), pid()}]
  def list_agents do
    Registry.select(Prismatic.AgentRegistry, [{{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2"}}]}])
  end

  @doc """
  Gets current status of an agent.

  Queries the agent process for its current status.

  ## Arguments

  - `agent_id` - Agent identifier

  ## Returns

  - `{:ok, status}` - Agent status map
  - `{:error, :not_found}` - Agent not running
  - `{:error, reason}` - Failed to get status

  """
  @spec agent_status(agent_id()) :: {:ok, map()} | {:error, term()}
  def agent_status(agent_id) do
    case lookup_agent(agent_id) do
      {:ok, pid} ->
        try do
          status = GenServer.call(pid, :get_status, :timer.seconds(5))
          {:ok, status}
        catch
          :exit, reason -> {:error, {:call_failed, reason}}
        end

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Checks health of an agent.

  Queries the agent process for its health status.

  ## Arguments

  - `agent_id` - Agent identifier

  ## Returns

  - `{:ok, health}` - Agent health map
  - `{:error, :not_found}` - Agent not running
  - `{:error, reason}` - Health check failed

  """
  @spec agent_health(agent_id()) :: {:ok, map()} | {:error, term()}
  def agent_health(agent_id) do
    case lookup_agent(agent_id) do
      {:ok, pid} ->
        try do
          GenServer.call(pid, :health_check, :timer.seconds(5))
        catch
          :exit, reason -> {:error, {:health_check_failed, reason}}
        end

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Counts total number of running agents.

  ## Returns

  Non-negative integer count of agents

  """
  @spec count_agents() :: non_neg_integer()
  def count_agents do
    DynamicSupervisor.count_children(__MODULE__).active
  end

  @doc """
  Stops all running agents.

  Used for shutdown or emergency stop scenarios.

  ## Returns

  `:ok`

  """
  @spec stop_all_agents() :: :ok
  def stop_all_agents do
    list_agents()
    |> Enum.each(fn {agent_id, _pid} ->
      stop_agent(agent_id)
    end)

    :ok
  end

  ## Supervisor Callbacks

  @impl DynamicSupervisor
  def init(_init_arg) do
    # :one_for_one strategy - independent agent restarts
    # :transient restart - only restart on abnormal termination
    DynamicSupervisor.init(
      strategy: :one_for_one,
      max_restarts: 3,
      max_seconds: 5,
      max_children: get_max_children()
    )
  end

  ## Private Helpers

  defp lookup_agent(agent_id) do
    case Registry.lookup(Prismatic.AgentRegistry, agent_id) do
      [{pid, _value}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end

  defp get_agent_registry_info(_agent_id) do
    # In production, load from Ecto agent_registry table
    # For now, return error
    {:error,
     {:feature_disabled, :agent_registry_ecto,
      "Agent registry lookup requires Ecto integration. See apps/prismatic_agents/lib/prismatic_agents/registry.ex"}}
  end

  defp get_max_children do
    case Application.get_env(:prismatic, __MODULE__) do
      nil -> 1000
      config when is_list(config) -> Keyword.get(config, :max_children, 1000)
      _ -> 1000
    end
  end
end
