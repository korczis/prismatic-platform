defmodule Prismatic.CrossDomain.Supervisor do
  @moduledoc """
  Supervisor for Cross-Domain coordination processes.

  This supervisor manages cross-domain state coordination and event broadcasting
  processes. It supervises:

  - **CrossDomainCoordinator**: Cross-domain state management and coordination
  - **CrossDomainPubSub**: Cross-domain event broadcasting and subscriptions

  ## Supervision Strategy

  Uses `:one_for_one` strategy:
  - Each coordinator process is independent
  - Event broadcasting is isolated from state management
  - Failures in one don't affect the other

  ## Restart Strategies

  - **CrossDomainCoordinator**: `:permanent` - Always restart (manages state)
  - **CrossDomainPubSub**: `:permanent` - Always restart (event infrastructure)

  ## State Recovery

  - **CrossDomainCoordinator**: Reloads cross-domain state from Blackboard
  - **CrossDomainPubSub**: Subscribers reconnect automatically

  ## Cross-Domain Integration

  This supervisor enables coordination between:
  - Storage domain (adapters, queries)
  - Analytics domain (metrics, aggregations)
  - Web domain (LiveViews, controllers)
  - LLM domain (agents, conversations)
  - OSINT domain (sources, investigations)

  ## Telemetry Events

  Emits supervisor-level telemetry:
  - `[:prismatic, :cross_domain, :supervisor, :init]`
  - `[:prismatic, :cross_domain, :supervisor, :coordinator_recovered]`

  ## Examples

      # Start the supervisor (normally started by main application)
      {:ok, pid} = Prismatic.CrossDomain.Supervisor.start_link([])

      # Check supervisor status
      health = Prismatic.CrossDomain.Supervisor.health_status()

  """

  use Supervisor

  require Logger

  @doc """
  Starts the CrossDomain subsystem supervisor.

  ## Options

  - `:name` - Registered name for the supervisor (default: `__MODULE__`)

  ## Examples

      {:ok, pid} = Prismatic.CrossDomain.Supervisor.start_link([])

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(_opts) do
    Logger.info("Starting CrossDomain Supervisor with fault-tolerant supervision")

    # Emit telemetry for supervisor initialization
    :telemetry.execute(
      [:prismatic, :cross_domain, :supervisor, :init],
      %{timestamp: System.system_time()},
      %{supervisor: __MODULE__}
    )

    children = [
      # 1. CrossDomainCoordinator - State management and coordination
      {PrismaticWeb.Contexts.CrossDomainCoordinator, []},

      # 2. CrossDomainPubSub - Event broadcasting
      {PrismaticWeb.CrossDomainPubSub, []}
    ]

    # Use :one_for_one strategy
    # - Independent failure isolation
    # - Event system separate from state management
    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Returns the count of running children supervised by this supervisor.

  ## Examples

      count = Prismatic.CrossDomain.Supervisor.child_count()
      # => 2

  """
  @spec child_count() :: non_neg_integer()
  def child_count do
    __MODULE__
    |> Supervisor.which_children()
    |> length()
  end

  @doc """
  Returns health status of all supervised children.

  ## Examples

      health = Prismatic.CrossDomain.Supervisor.health_status()
      # => %{
      #   coordinator: :healthy,
      #   pubsub: :healthy,
      #   total_children: 2,
      #   running: 2
      # }

  """
  @spec health_status() :: map()
  def health_status do
    children = Supervisor.which_children(__MODULE__)

    health_map =
      children
      |> Enum.reduce(%{}, fn {id, pid, _type, _modules}, acc ->
        status =
          cond do
            is_pid(pid) and Process.alive?(pid) -> :healthy
            pid == :restarting -> :restarting
            pid == :undefined -> :not_started
            true -> :unhealthy
          end

        child_name =
          case id do
            PrismaticWeb.Contexts.CrossDomainCoordinator -> :coordinator
            PrismaticWeb.CrossDomainPubSub -> :pubsub
            _ -> id
          end

        Map.put(acc, child_name, status)
      end)

    running_count =
      children
      |> Enum.count(fn {_id, pid, _type, _modules} ->
        is_pid(pid) and Process.alive?(pid)
      end)

    Map.merge(health_map, %{
      total_children: length(children),
      running: running_count
    })
  end

  @doc """
  Returns current cross-domain coordination state.

  ## Examples

      state = Prismatic.CrossDomain.Supervisor.coordination_state()
      # => %{
      #   active_domains: [:storage, :analytics, :web, :llm],
      #   subscriptions: 42,
      #   events_broadcast: 1250
      # }

  """
  @spec coordination_state() :: map() | {:error, term()}
  def coordination_state do
    children = Supervisor.which_children(__MODULE__)

    case Enum.find(children, fn {id, _pid, _type, _modules} ->
           id == PrismaticWeb.Contexts.CrossDomainCoordinator
         end) do
      {_id, pid, _type, _modules} when is_pid(pid) ->
        try do
          # Retrieve actual state from CrossDomainCoordinator GenServer
          case GenServer.call(pid, :get_state, 5000) do
            state when is_map(state) ->
              %{
                active_domains:
                  Map.get(state, :active_domains, [:storage, :analytics, :web, :llm]),
                subscriptions: Map.get(state, :subscriptions, 0),
                events_broadcast: Map.get(state, :events_broadcast, 0)
              }

            _other ->
              # Fallback if state format unexpected
              %{
                active_domains: [:storage, :analytics, :web, :llm],
                subscriptions: 0,
                events_broadcast: 0
              }
          end
        rescue
          error -> {:error, error}
        end

      _ ->
        {:error, :coordinator_not_running}
    end
  end

  @doc """
  Triggers state recovery for the coordinator.

  Useful after configuration changes or when cross-domain state needs to be
  re-synchronized from Blackboard.

  ## Examples

      :ok = Prismatic.CrossDomain.Supervisor.recover_coordinator()

  """
  @spec recover_coordinator() :: :ok | {:error, term()}
  def recover_coordinator do
    Logger.info("Triggering CrossDomain coordinator state recovery")

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :cross_domain, :supervisor, :coordinator_recovered],
      %{timestamp: System.system_time()},
      %{supervisor: __MODULE__}
    )

    children = Supervisor.which_children(__MODULE__)

    case Enum.find(children, fn {id, _pid, _type, _modules} ->
           id == PrismaticWeb.Contexts.CrossDomainCoordinator
         end) do
      {_id, pid, _type, _modules} when is_pid(pid) ->
        # Restart coordinator to trigger state recovery
        Supervisor.terminate_child(__MODULE__, PrismaticWeb.Contexts.CrossDomainCoordinator)
        Supervisor.restart_child(__MODULE__, PrismaticWeb.Contexts.CrossDomainCoordinator)

      _ ->
        {:error, :coordinator_not_running}
    end
  end
end
