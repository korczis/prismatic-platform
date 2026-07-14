# TACH:EXEMPT - Supervisor module tested via integration tests (application startup)
defmodule Prismatic.Supervisors.ApplicationSupervisor do
  @moduledoc """
  Application-Level Domain Supervisor - Top-Level Business Logic Layer

  Manages application-specific processes that don't fit neatly into
  infrastructure, MCP, OSINT, consciousness, or runtime domains.

  ## Supervised Children (in start order)

  ### Application Registry
  1. **Prismatic.ApplicationRegistry** - Centralized application registration
  2. **Prismatic.HealthMonitor** - Periodic health monitoring

  ### Search and Analytics
  3. **Prismatic.Search.EventHandler** - Vector memory event indexing
  4. **Prismatic.Analytics.TelemetryAggregator** - Real-time metrics collection

  ### Prompt System (non-test)
  5. **Prismatic.PromptEngine.Registry** - Prompt execution registry
  6. **Prismatic.PromptEngine.ResultStore** - Prompt result storage
  7. **Prismatic.Prompts.ExecutorRegistry** - Executor process registry
  8. **Prismatic.Prompts.PromptQueue** - Volatile prompt queue
  9. **Prompt Executors** - Legacy prompt execution workers

  ### Social and Intelligence
  10. **Prismatic.Social.Loaders.LoadersSupervisor** - Traits and modalities loading
  11. **Prismatic.IntelligenceSupervisor** - Real-time intelligence subsystem

  ### Issues and Tracking
  12. **Prismatic.Issues.Tracker** - Issue lifecycle management
  13. **Prismatic.Issues.CommitLinker** - Commit-issue bidirectional linking
  14. **Prismatic.Issues.AutoSync** - GitLab auto-sync

  ### Evolution and Healing (non-test)
  15. **Prismatic.Healing.WarningSupervisor** - Warning aggregation and self-healing
  16. **Prismatic.ADR.Orchestrator** - ADR execution pipeline

  ### Additional Subsystems
  17. **Prismatic.Audio.Supervisor** - STT/TTS adapters
  18. **PrismaticWeb.LLM.ChatRegistry** - Per-conversation registry
  19. **Prismatic.Production.Supervisor** - APM and health checks
  20. **Prismatic.Storage.Supervisor** - Storage domain
  21. **Prismatic.EvoStats.Supervisor** - Monte Carlo evolutionary optimization

  ### Database Infrastructure
  22. **Prismatic.Database.ConnectionPoolOptimizer** - CPU-aware pooling
  23. **Prismatic.Database.QueryCache** - L1 ETS cache
  24. **Prismatic.Cache.Intelligence** - Adaptive optimization
  25. **Prismatic.Database.PerformanceMonitor** - Real-time monitoring

  ### Stream Processing (non-test)
  26. **Prismatic.StreamProcessing.Supervisor** - GenStage/Broadway pipelines

  ### Societies (non-test)
  27. **Prismatic.Agents.Societies.DueDiligenceSociety** - M&A Quick Scan
  28. **Prismatic.Societies.IntegrationTestSociety** - Multi-provider demo
  29. **Prismatic.Devcode.MyceliumWorker** - DevCode worker

  ### Testing Adapters
  30. **Prismatic.Core.SelfTestAdapter** - System health introspection

  ### Enforcement and Trinity (conditional)
  31. **Prismatic.Enforcement.Supervisor** - Absolute enforcement system
  32. **Prismatic.Integration.TrinitySupervisor** - GitLab + AIAD + Self-* integration

  ## Supervision Strategy

  Uses `:one_for_one` strategy because:
  - Application-level services are largely independent
  - Registry failures shouldn't affect prompt execution
  - Analytics failures shouldn't affect issue tracking

  ## Usage

      # Started automatically by Prismatic.Application
      {:ok, pid} = Prismatic.Supervisors.ApplicationSupervisor.start_link([])

      # Health check
      {:ok, health} = Prismatic.Supervisors.ApplicationSupervisor.health_check()

  """

  use Supervisor
  require Logger

  @doc """
  Starts the Application Supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns child specification for this supervisor.
  """
  @spec child_spec(keyword()) :: Supervisor.child_spec()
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
    Logger.info("[ApplicationSupervisor] Starting application domain layer...")

    env = Keyword.get(opts, :env, Application.get_env(:prismatic, :env, :prod))

    children = build_children(env, opts)

    Logger.info("[ApplicationSupervisor] Initializing #{length(children)} application processes")

    # :one_for_one - Independent application services
    Supervisor.init(children,
      strategy: :one_for_one,
      max_restarts: 20,
      max_seconds: 60
    )
  end

  @doc """
  Performs health check on all application components.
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

  # Private Functions

  defp build_children(env, opts) do
    # Core application services
    children =
      [
        # Application Registry and Health
        Prismatic.ApplicationRegistry,
        Prismatic.HealthMonitor,
        Prismatic.ErrorLedger.PatternTracker,
        Prismatic.Singularity.SupervisionIntrospector,
        Prismatic.Singularity.RemediationRegistry,
        Prismatic.Singularity.LessonsLearned,

        # Search and Analytics
        Prismatic.Search.EventHandler,
        Prismatic.Analytics.TelemetryAggregator,

        # NMND Monitoring (Layer 4 - Real-time Monitoring)
        {Prismatic.Telemetry.NmndMonitor, [enabled: env != :test]},

        # Prompt Engine
        Prismatic.PromptEngine.Registry,
        Prismatic.PromptEngine.ResultStore,

        # Social Loaders
        Prismatic.Social.Loaders.LoadersSupervisor,

        # Real-time Intelligence
        Prismatic.IntelligenceSupervisor,

        # Issues and Tracking
        Prismatic.Issues.Tracker,
        Prismatic.Issues.CommitLinker,
        Prismatic.Issues.AutoSync,

        # ADR Orchestrator
        Prismatic.ADR.Orchestrator,

        # Self-Test Adapter
        Prismatic.Core.SelfTestAdapter,

        # Audio Processing
        Prismatic.Audio.Supervisor,

        # Chat Registry
        {Registry, keys: :unique, name: PrismaticWeb.LLM.ChatRegistry},

        # Production Pipeline (APM, Health Checks)
        Prismatic.Production.Supervisor,

        # Storage Domain
        Prismatic.Storage.Supervisor,

        # EvoStats
        Prismatic.EvoStats.Supervisor,

        # Database Infrastructure
        {Prismatic.Database.ConnectionPoolOptimizer, []},
        {Prismatic.Database.QueryCache, []},
        {Prismatic.Cache.Intelligence, []},
        {Prismatic.Database.PerformanceMonitor, []},

        # Glossary Indexer (Meilisearch-backed full-text search for 600+ glossary terms)
        # Only start if MEILISEARCH_HOST is explicitly configured
        if(System.get_env("MEILISEARCH_HOST"),
          do: Prismatic.Glossary.GlossaryIndexer,
          else: nil
        )
      ]
      |> Enum.reject(&is_nil/1)

    # Non-test components
    children =
      if env != :test do
        children ++
          [
            # Prompt System (non-test)
            {Registry, keys: :unique, name: Prismatic.Prompts.ExecutorRegistry},
            Prismatic.Prompts.PromptQueue,

            # Canonical Prompt Library cache layer (ETS/Registry-backed, no DB
            # dependency). Started only outside :test so each test controls its
            # own cache-process lifecycle via start_supervised!/1 - matches the
            # convention already used for the other Prompt System children above.
            Prismatic.PromptLibrary.Cache.LookupCache,
            Prismatic.PromptLibrary.Cache.RenderCache,
            Prismatic.PromptLibrary.Cache.SingleFlight,
            Supervisor.child_spec(
              {Prismatic.Prompts.PromptExecutor, [worker_id: "executor-1"]},
              id: :prompt_executor_1
            ),
            Supervisor.child_spec(
              {Prismatic.Prompts.PromptExecutor, [worker_id: "executor-2"]},
              id: :prompt_executor_2
            ),

            # Warning Supervisor
            {Prismatic.Healing.WarningSupervisor,
             [
               self_healing_enabled: true,
               logger_backend_enabled: true
             ]},

            # Stream Processing
            Prismatic.StreamProcessing.Supervisor,

            # Societies
            Prismatic.Agents.Societies.DueDiligenceSociety,
            Prismatic.Societies.IntegrationTestSociety,
            Prismatic.Devcode.MyceliumWorker
          ]
      else
        children
      end

    # Enforcement Supervisor (always)
    children = children ++ [Prismatic.Enforcement.Supervisor]

    # Trinity Integration (conditional)
    trinity_enabled =
      Keyword.get(
        opts,
        :trinity_enabled,
        Application.get_env(:prismatic, :trinity_enabled, env != :test)
      )

    children =
      if trinity_enabled do
        children ++ [Prismatic.Integration.TrinitySupervisor]
      else
        children
      end

    # SEADF (conditional)
    seadf_enabled = Application.get_env(:prismatic, :seadf_enabled, false)

    children =
      if env != :test and seadf_enabled do
        children ++ [Prismatic.SEADF.Application]
      else
        children
      end

    # Auto GitLab development loop (always started, idle by default)
    children = children ++ [Prismatic.Auto.Supervisor]

    children
  end
end
