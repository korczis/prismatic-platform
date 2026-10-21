defmodule Prismatic.Supervisors.InfrastructureSupervisor do
  @moduledoc """
  Infrastructure Domain Supervisor - Core Foundation Layer

  Manages all foundational infrastructure processes that other domains depend on.
  This supervisor MUST start first and remain stable for the entire system.

  ## Supervised Children (in start order)

  1. **Prismatic.Repo** - PostgreSQL database connection pool
  2. **DNSCluster** - Service discovery for distributed Elixir
  3. **Req.Finch** and **Prismatic.Finch** - HTTP client connection pools
     (conditional, see `http_pool_specs/1`)
  4. **Phoenix.PubSub** - Event broadcasting system (conditional)
  5. **Prismatic.Audit.UnifiedCommandExecutionAuditTrail** - Centralized command execution audit trail
  6. **Prismatic.FeatureFlagsServer** - Feature flag lifecycle management
  7. **Prismatic.Cache.Redis** - Redis connection pool for distributed caching
  8. **Prismatic.NanoPubSub** - High-performance coordination infrastructure
  9. **Prismatic.ReferenceData.Cache** - Country metadata, IP geolocation cache
  10. **Prismatic.ReferenceData.Loader** - Reference data loading

  ## Supervision Strategy

  Uses `:rest_for_one` strategy because:
  - Repo must start before anything else
  - PubSub must start before processes that broadcast
  - FeatureFlags must start before processes that check flags
  - If Repo fails, everything depending on it should restart

  ## Fault Isolation

  This supervisor isolates infrastructure failures from business logic.
  If the database connection pool crashes, only infrastructure restarts,
  not the entire application.

  ## Usage

      # Started automatically by Prismatic.Application
      # Or manually for testing:
      {:ok, pid} = Prismatic.Supervisors.InfrastructureSupervisor.start_link([])

      # Health check
      {:ok, health} = Prismatic.Supervisors.InfrastructureSupervisor.health_check()

  """

  use Supervisor
  require Logger

  @doc """
  Starts the Infrastructure Supervisor.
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
      shutdown: 30_000
    }
  end

  @impl Supervisor
  def init(opts) do
    Logger.info("[InfrastructureSupervisor] Starting core infrastructure layer...")

    env = Keyword.get(opts, :env, Application.get_env(:prismatic, :env, :prod))

    children = build_children(env, opts)

    Logger.info(
      "[InfrastructureSupervisor] Initializing #{length(children)} infrastructure processes"
    )

    # :rest_for_one - If Repo fails, restart everything after it
    # This ensures proper initialization order for dependent services
    Supervisor.init(children,
      strategy: :rest_for_one,
      max_restarts: 5,
      max_seconds: 30
    )
  end

  @doc """
  Performs health check on all infrastructure components.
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
            running_count >= total_count * 0.8 -> :degraded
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
  Checks if all critical infrastructure is available.
  """
  @spec ready?() :: boolean()
  def ready? do
    case health_check() do
      {:ok, %{status: status}} when status in [:healthy, :degraded] -> true
      _ -> false
    end
  end

  # Private Functions

  defp build_children(env, opts) do
    # Core database - MUST start first
    children = [
      Prismatic.Repo,
      {DNSCluster, query: Application.get_env(:prismatic, :dns_cluster_query) || :ignore}
    ]

    # HTTP Client Pool (conditional - may already be started)
    children = children ++ build_finch_spec(opts)

    # PubSub (conditional - may already be started in umbrella)
    children = children ++ build_pubsub_spec(opts)

    # Unified Command Execution Audit Trail (depends on Repo and PubSub)
    children = children ++ [Prismatic.Audit.UnifiedCommandExecutionAuditTrail]

    # Feature Flags Server
    children = children ++ [Prismatic.FeatureFlagsServer]

    # Redis Cache (skip in test mode to avoid connection issues)
    children =
      if env != :test do
        children ++ [Prismatic.Cache.Redis]
      else
        children
      end

    # NanoPubSub - High-performance coordination
    children = children ++ [Prismatic.NanoPubSub]

    # Reference Data
    children =
      children ++
        [
          Prismatic.ReferenceData.Cache,
          Prismatic.ReferenceData.Loader
        ]

    # Dashboard Cache is started by Storage.Supervisor (not duplicated here)

    # AIAD Bootstrap Service (non-blocking, async loading)
    children = children ++ [Prismatic.AIAD.BootstrapService]

    children
  end

  defp build_finch_spec(opts) do
    if Keyword.get(opts, :skip_finch, false), do: [], else: http_pool_specs()
  end

  @doc false
  # The single definition of the platform's named Finch pools, shared with
  # `Prismatic.Application`. Exactly one of the two callers runs per boot:
  # `Prismatic.Application.start/2` picks dashboard, hawkeye or full mode in
  # one exclusive `cond`, the first two call this directly and only full mode
  # starts this supervisor. The `whereis` check is therefore not an arbiter
  # between two owners; it only skips a pool an umbrella sibling already runs
  # (the :req application always starts `Req.Finch` itself).
  #
  # `Prismatic.Finch` is a SECOND, separately named pool that a large set of
  # modules dial directly: the canonical OpenAI and OpenRouter clients, health
  # checks, the OSINT orchestrator, the autocrawler fetch worker, GitLab
  # writeback. Only `Req.Finch` was ever started, so every one of those call
  # sites raised `ArgumentError: unknown registry: Prismatic.Finch` the moment
  # it ran inside the real application. Unit tests start their own Finch and so
  # never saw it; it only appears in a request made from the running server.
  #
  # `whereis` is injectable so a test can build the specs for an empty registry.
  @spec http_pool_specs((atom() -> pid() | port() | nil)) :: [{module(), keyword()}]
  def http_pool_specs(whereis \\ &Process.whereis/1) when is_function(whereis, 1) do
    for name <- [Req.Finch, Prismatic.Finch], is_nil(whereis.(name)) do
      Logger.info("[HTTP pools] Adding #{inspect(name)} to the supervision tree")
      {Finch, name: name, pools: http_pools()}
    end
  end

  defp build_pubsub_spec(opts) do
    skip_pubsub = Keyword.get(opts, :skip_pubsub, false)

    if skip_pubsub do
      []
    else
      case Process.whereis(Prismatic.PubSub) do
        nil ->
          [{Phoenix.PubSub, name: Prismatic.PubSub}]

        _pid ->
          []
      end
    end
  end

  @doc false
  # Pool options for both named pools. Public so a test can start a throwaway
  # Finch with them: that is the only way to prove Finch accepts the options.
  @spec http_pools() :: %{(atom() | String.t()) => keyword()}
  def http_pools do
    %{
      :default => [
        # 50 connections per pool for production throughput
        size: 50,
        # 8 pools for parallel workloads
        count: 8,
        # HTTP/2 or HTTP/1, negotiated per connection via ALPN. This deliberately
        # gives up HTTP/2 multiplexing (Finch only multiplexes an http2-only
        # pool): `:default` serves arbitrary hosts, many of them HTTP/1-only,
        # and an http2-only pool would fail against those.
        # NOTE: the option is `:protocols` (a list). It was written as the
        # singular `:protocol`, which Finch rejects outright. These options had
        # never been applied: `Req.Finch` is always started first by the :req
        # application, so this branch was dead until `Prismatic.Finch` used it.
        protocols: [:http2, :http1],
        conn_opts: [
          timeout: 30_000,
          receive_timeout: 30_000
        ]
      ],
      # Dedicated pool for Ollama (local, high-timeout)
      "http://localhost:11434" => [
        size: 10,
        count: 4,
        protocols: [:http1],
        conn_opts: [
          timeout: 120_000,
          receive_timeout: 120_000
        ]
      ],
      # Dedicated pool for Meilisearch (local, fast)
      "http://localhost:7700" => [
        size: 20,
        count: 4,
        protocols: [:http1],
        conn_opts: [
          timeout: 10_000,
          receive_timeout: 10_000
        ]
      ]
    }
  end
end
