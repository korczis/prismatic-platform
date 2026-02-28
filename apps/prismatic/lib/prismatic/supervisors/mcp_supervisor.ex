defmodule Prismatic.Supervisors.MCPSupervisor do
  @moduledoc """
  MCP Domain Supervisor - Model Context Protocol Layer

  Manages all MCP (Model Context Protocol) related processes including
  rate limiting, connection pooling, session management, and execution.

  ## Supervised Children (in start order)

  1. **Prismatic.MCP.RateLimiter** - ETS-based sliding window rate limiting
  2. **Prismatic.LLM.ProviderProfiles** - Local-first LLM provider abstraction
  3. **Prismatic.MCP.ConnectionPool** - High-performance connection pooling
  4. **Prismatic.MCP.Exec.Server** - Tool execution with queue management
  5. **Prismatic.MCP.Introspection** - Runtime code introspection
  6. **:sse_connections_registry** - Registry for SSE client connections
  7. **Prismatic.MCP.Events.SSESupervisor** - DynamicSupervisor for SSE connections
  8. **Prismatic.MCP.Session** - Per-client session management
  9. **Durable Executor Workers** - Postgres-persisted execution queue (non-test)

  ## Supervision Strategy

  Uses `:one_for_one` strategy because:
  - MCP components are largely independent
  - Rate limiter failure shouldn't affect connection pool
  - Session failure shouldn't affect execution server

  ## Fault Isolation

  Isolates MCP failures from other domains. If the MCP connection pool
  crashes, OSINT and consciousness systems continue operating.

  ## Usage

      # Started automatically by Prismatic.Application
      {:ok, pid} = Prismatic.Supervisors.MCPSupervisor.start_link([])

      # Health check
      {:ok, health} = Prismatic.Supervisors.MCPSupervisor.health_check()

  """

  use Supervisor
  require Logger

  @doc """
  Starts the MCP Supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns child specification for this supervisor.
  """
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :supervisor,
      restart: :permanent,
      shutdown: 15_000
    }
  end

  @impl Supervisor
  def init(opts) do
    Logger.info("[MCPSupervisor] Starting MCP domain layer...")

    env = Keyword.get(opts, :env, Application.get_env(:prismatic, :env, :prod))

    children = build_children(env, opts)

    Logger.info("[MCPSupervisor] Initializing #{length(children)} MCP processes")

    # :one_for_one - Independent MCP components
    Supervisor.init(children,
      strategy: :one_for_one,
      max_restarts: 10,
      max_seconds: 60
    )
  end

  @doc """
  Performs health check on all MCP components.
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    case Process.whereis(__MODULE__) do
      nil ->
        {:error, :supervisor_not_running}

      pid ->
        children = Supervisor.which_children(pid)

        component_statuses =
          Enum.map(children, fn {id, child_pid, type, _modules} ->
            status =
              case child_pid do
                :undefined -> :stopped
                :restarting -> :restarting
                p when is_pid(p) -> if(Process.alive?(p), do: :running, else: :stopped)
              end

            %{id: id, pid: child_pid, type: type, status: status}
          end)

        running_count = Enum.count(component_statuses, &(&1.status == :running))
        total_count = length(component_statuses)

        overall_status =
          cond do
            running_count == total_count -> :healthy
            running_count >= total_count * 0.7 -> :degraded
            true -> :unhealthy
          end

        {:ok,
         %{
           status: overall_status,
           components: component_statuses,
           running: running_count,
           total: total_count,
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
         }}
    end
  end

  @doc """
  Returns MCP connection pool statistics.
  """
  @spec pool_status() :: {:ok, map()} | {:error, term()}
  def pool_status do
    try do
      stats = Prismatic.MCP.ConnectionPool.get_pool_stats()
      {:ok, stats}
    rescue
      e -> {:error, e}
    end
  end

  # Private Functions

  defp build_children(env, _opts) do
    children = [
      # Rate limiting
      Prismatic.MCP.RateLimiter,

      # LLM Provider abstraction
      Prismatic.LLM.ProviderProfiles,

      # Connection pool (50x throughput improvement)
      Prismatic.MCP.ConnectionPool,

      # Execution server
      Prismatic.MCP.Exec.Server,

      # Runtime introspection
      Prismatic.MCP.Introspection,

      # SSE connections registry
      {Registry, keys: :unique, name: :sse_connections_registry},

      # SSE supervisor
      Prismatic.MCP.Events.SSESupervisor,

      # Session management
      Prismatic.MCP.Session
    ]

    # Durable executor workers (production only)
    children =
      if env != :test do
        children ++
          [
            # Executor worker registry
            {Registry, keys: :unique, name: Prismatic.MCP.Exec.WorkerRegistry},

            # Durable executor workers with Postgres persistence
            Supervisor.child_spec(
              {Prismatic.MCP.Exec.ExecutorWorker,
               [worker_id: "durable-executor-1", poll_interval: 1000]},
              id: :durable_executor_1
            ),
            Supervisor.child_spec(
              {Prismatic.MCP.Exec.ExecutorWorker,
               [worker_id: "durable-executor-2", poll_interval: 1000]},
              id: :durable_executor_2
            ),
            Supervisor.child_spec(
              {Prismatic.MCP.Exec.ExecutorWorker,
               [worker_id: "durable-executor-3", poll_interval: 1000]},
              id: :durable_executor_3
            )
          ]
      else
        children
      end

    children
  end
end
