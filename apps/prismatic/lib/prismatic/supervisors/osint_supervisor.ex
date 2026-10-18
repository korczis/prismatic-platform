defmodule Prismatic.Supervisors.OSINTSupervisor do
  @moduledoc """
  OSINT Domain Supervisor - Open Source Intelligence Layer

  Manages all OSINT (Open Source Intelligence) related processes including
  source loading, investigation orchestration, rate limiting, crawlers,
  and data source management.

  ## Supervised Children (in start order)

  1. **Prismatic.OSINT.SourcesInitializer** - Loads 27K+ sources into Meilisearch
  2. **Prismatic.OSINT.InvestigationOrchestrator** - AI-powered investigation coordination
  3. **PrismaticOsintCore.Infrastructure.RateLimiter** - Token bucket rate limiting for
     external APIs; sole owner of `:osint_rate_limits` (`Prismatic.OSINT.RateLimiter`
     delegates to it)
  4. **Prismatic.OSINT.CzechLegal.Clients.RateLimiter** - Per-client limits for the
     Czech legal clients (court cases, executors)
  5. **Prismatic.OSINT.CircuitBreaker** - Failure detection and graceful degradation
  6. **Prismatic.CzechCrawler.RateLimiter** - Czech-specific crawler rate limiting
  7. **AutoCrawler Infrastructure** - Planner, EvidenceLedger, FetchSupervisor
  8. **Prismatic.DataSources.Registry** - Connector registry for investigations
  9. **Prismatic.Crawler.Worker** - Periodic web crawler

  ## Supervision Strategy

  Uses `:one_for_one` strategy because:
  - OSINT sources are independent of crawlers
  - Investigation orchestrator is independent of rate limiters
  - Crawler failures shouldn't affect source loading

  ## Fault Isolation

  Isolates OSINT failures from core infrastructure and MCP.
  If a crawler crashes, the rest of the system continues.

  ## AutoCrawler Sub-tree

  The AutoCrawler components have internal dependencies:
  - Planner must start before FetchSupervisor
  - EvidenceLedger tracks all operations

  ## Usage

      # Started automatically by Prismatic.Application
      {:ok, pid} = Prismatic.Supervisors.OSINTSupervisor.start_link([])

      # Health check
      {:ok, health} = Prismatic.Supervisors.OSINTSupervisor.health_check()

  """

  use Supervisor
  require Logger

  @doc """
  Starts the OSINT Supervisor.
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
      shutdown: 20_000
    }
  end

  @impl Supervisor
  def init(opts) do
    Logger.info("[OSINTSupervisor] Starting OSINT domain layer...")

    env = Keyword.get(opts, :env, Application.get_env(:prismatic, :env, :prod))

    children = build_children(env, opts)

    Logger.info("[OSINTSupervisor] Initializing #{length(children)} OSINT processes")

    # :one_for_one - Independent OSINT components
    Supervisor.init(children,
      strategy: :one_for_one,
      max_restarts: 10,
      max_seconds: 60
    )
  end

  @doc """
  Performs health check on all OSINT components.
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
  Returns OSINT sources status.
  """
  @spec sources_status() :: {:ok, map()} | {:error, term()}
  def sources_status do
    # Check if sources are loaded via deduplication report
    report = Prismatic.OSINT.SourcesInitializer.get_deduplication_report()
    count = Map.get(report, :total_sources, 0)
    {:ok, %{loaded_sources: count, status: if(count > 0, do: :loaded, else: :pending)}}
  rescue
    # A report that is not a map is the initializer's defect, reported rather than raised.
    e in [BadMapError] -> {:error, {:malformed_deduplication_report, e}}
  catch
    # A GenServer.call that cannot be answered (not started, timeout) is an exit, which a
    # rescue never sees; the bare rescue that stood here let both crash the caller.
    :exit, reason -> {:error, {:sources_initializer_unavailable, reason}}
  end

  # Private Functions

  defp build_children(env, _opts) do
    [
      # OSINT Sources (loads 27K+ sources at startup).
      # In :test, disable the auto-load timer — tests don't need the
      # corpus, and the loader's relative `.claude/knowledge/...` path
      # plus a missing/empty Meilisearch produce a noisy
      # `[bootstrap] osint_sources_load: loaded 0 — expected ~N` ERROR
      # on every test boot. The GenServer still starts so direct API
      # calls (expected_sources/0, handle_info/2) keep working.
      {Prismatic.OSINT.SourcesInitializer, sources_initializer_opts(env)},

      # Investigation Orchestration
      Prismatic.OSINT.InvestigationOrchestrator,

      # Rate limiting and circuit breaking.
      # The one owner of :osint_rate_limits. It is supervised here, not in
      # PrismaticOsintCore.Application, because that app skips its children in
      # dev and test (:auto_start false); Prismatic.OSINT.RateLimiter delegates
      # to it (GitLab #2102).
      PrismaticOsintCore.Infrastructure.RateLimiter,
      # Owns the token table the Czech legal clients (Executors, CourtCases)
      # read on every request; without this process their check_rate/2
      # refuses with {:error, :rate_limiter_not_started}.
      Prismatic.OSINT.CzechLegal.Clients.RateLimiter,
      Prismatic.OSINT.CircuitBreaker,

      # Czech-specific crawler infrastructure
      Prismatic.CzechCrawler.RateLimiter,

      # AutoCrawler Infrastructure
      {Prismatic.AutoCrawler.Planner, [name: Prismatic.AutoCrawler.Planner]},
      {Prismatic.AutoCrawler.EvidenceLedger, [name: Prismatic.AutoCrawler.EvidenceLedger]},
      {Prismatic.AutoCrawler.FetchSupervisor,
       [
         name: Prismatic.AutoCrawler.FetchSupervisor,
         planner: Prismatic.AutoCrawler.Planner,
         config: %{
           initial_workers: 5,
           max_workers: 20,
           min_workers: 1,
           scale_threshold: 0.8,
           scale_interval: 30_000
         }
       ]},

      # Data Sources Registry
      Prismatic.DataSources.Registry,

      # Periodic crawler
      Prismatic.Crawler.Worker
    ]
  end

  defp sources_initializer_opts(:test), do: [auto_load: false]
  defp sources_initializer_opts(_env), do: []
end
