defmodule PrismaticWeb.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  alias PrismaticWeb.Plugs.RateLimitStore

  require Logger

  @spec start(term(), term()) :: term()
  @impl true
  def start(_type, _args) do
    # Use new ProductGate for application gating
    if PrismaticKernel.ProductGate.should_start?(:prismatic_web) do
      # HAWKEYE MODES: Check runtime mode
      prismatic_mode = System.get_env("PRISMATIC_MODE", "full")
      hawkeye_only_dashboard? = System.get_env("HAWKEYE_ONLY_DASHBOARD") == "true"
      ui_preview? = System.get_env("UI_PREVIEW") == "true"

      # ARCHER SUPREME HAWKEYE_MODE: Lightweight runtime for Visitor Intelligence
      hawkeye_mode? = prismatic_mode == "hawkeye"

      # Validate critical secrets are configured in production (skip for lightweight modes)
      if prod_env?() and not hawkeye_only_dashboard? and not hawkeye_mode? and not ui_preview? do
        validate_secrets!()
      end

      # Store startup time for uptime calculation
      Application.put_env(:prismatic_web, :start_time, System.system_time(:second))

      # ARCHER SUPREME FIX: Initialize FeatureFlags ETS table immediately at startup
      # Ensures table exists before any supervision tree starts
      # This guarantees FeatureFlags.enabled?/2 never crashes even if supervisor fails
      Prismatic.FeatureFlags.init_table()
      Logger.info("[ARCHER SUPREME] FeatureFlags ETS table pre-initialized for production safety")

      # Initialize ETS tables only if not in lightweight modes
      if !hawkeye_only_dashboard? and !hawkeye_mode? and !ui_preview? do
        create_ets_table(:performance_metrics)
        create_ets_table(:route_statistics)
        create_ets_table(:apps_cache)
        create_ets_table(:system_health)

        # Initialize Flowbite knowledge cache for LLM-powered UI generation
        PrismaticWeb.LLM.FlowbiteKnowledge.start_link()

        # Initialize ETS tables for MCP inter-instance communication
        create_ets_table(:mcp_instances)
        create_ets_table(:mcp_subscriptions)

        # Initialize Ops subsystem ETS tables
        PrismaticWeb.Ops.CommandBroker.init()
        PrismaticWeb.Ops.AuditStore.init()

        # Initialize SDK Playground ETS tables
        create_ets_table(:websocket_connections)
        create_ets_table(:circuit_breakers)
        create_ets_table(:request_history)
        create_ets_table(:oauth_states)
      end

      children =
        cond do
          hawkeye_only_dashboard? ->
            Logger.info("🎯 HAWKEYE DASHBOARD MODE: Starting minimal web infrastructure with database")

            [
              PrismaticWeb.Telemetry,
              # NOTE: PrismaticWeb.Repo is a delegation module to Prismatic.Repo (started by :prismatic app)
              # NOTE: FeatureFlagsServer starts in :prismatic app, not here
              # Start to serve requests (dashboard endpoint at /dashboard/visitors)
              PrismaticWeb.Endpoint
            ]

          hawkeye_mode? ->
            Logger.info("🦅 ARCHER SUPREME HAWKEYE MODE: Starting lightweight Visitor Intelligence runtime")
            Logger.info("HAWKEYE MODE: Only Visitor Intelligence features enabled - OSINT/LLM/Auth disabled")

            Logger.info(
              "STATIC HTML MODE: PrismaticWeb.Endpoint disabled - using PrismaticHawkeyeWeb.Endpoint on port 4001"
            )

            children = [
              PrismaticWeb.Telemetry,
              # NOTE: PrismaticWeb.Repo is a delegation module to Prismatic.Repo (started by :prismatic app)
              # NOTE: FeatureFlagsServer starts in :prismatic app, not here
              # Rate limiting ETS table for beacon endpoints
              RateLimitStore
              # HTTP server DISABLED for static HTML mode - PrismaticHawkeyeWeb.Endpoint serves on port 4001
              # PrismaticWeb.Endpoint
            ]

            # Boot-time validation: Ensure required components will start
            validate_hawkeye_requirements()
            children

          ui_preview? ->
            Logger.info("🎨 UI PREVIEW MODE: Starting minimal server for landing page only")
            Logger.info("UI PREVIEW: No database, no auth - just static landing page visual")

            [
              # Minimal infrastructure for landing page
              PrismaticWeb.Telemetry,
              {Phoenix.PubSub, name: Prismatic.PubSub},

              # HTTP server for landing page
              PrismaticWeb.Endpoint
            ]

          true ->
            # FULL APPLICATION MODE: Start all services
            # NOTE: Always include PubSub in the supervision tree for stability.
            # Phoenix.PubSub handles the case when a name is already registered.
            [
              PrismaticWeb.Telemetry,
              # PubSub MUST be started before SessionCollaborationPresence
              # Use start: function to gracefully handle already-started PubSub
              %{
                id: Prismatic.PubSub,
                start: {__MODULE__, :start_pubsub, []},
                type: :supervisor
              },
              # NOTE: PrismaticWeb.Repo is a delegation module to Prismatic.Repo (started by :prismatic app)
              # NOTE: FeatureFlagsServer starts in :prismatic app, not here
              # Session Collaboration Presence tracking
              PrismaticWeb.SessionCollaborationPresence,
              # Redis connection pool for caching and session storage (PLAT-2040)
              PrismaticWeb.Redis,
              # User authentication ETS cache (10x performance improvement)
              PrismaticWeb.Accounts.UserCache,
              # Token cleanup background job (prevents DB bloat)
              PrismaticWeb.Accounts.TokenCleanup,
              # JWT token blacklist for logout/revocation (PLAT-2001)
              PrismaticWeb.Auth.TokenBlacklist,
              # Rate Limiting ETS table manager
              # Authentication rate limiter (brute-force prevention)
              PrismaticWeb.Security.AuthRateLimiter,
              RateLimitStore,
              # Finch HTTP client for LLM providers
              {Finch,
               name: PrismaticWeb.Finch,
               pools: %{
                 :default => [size: 50, count: 2],
                 "https://api.openai.com" => [size: 20, count: 2, conn_opts: [timeout: 60_000]],
                 "https://openrouter.ai" => [size: 30, count: 2, conn_opts: [timeout: 120_000]]
               }},
              # LLM Provider Detector (mycelized auto-detection of Ollama/LMStudio)
              PrismaticWeb.LLM.ProviderDetector,
              # LLM Token Pool Manager (multi-account support with intelligent routing)
              PrismaticWeb.LLM.TokenPool,
              # Task.Supervisor for async LLM operations (non-blocking chat requests)
              {Task.Supervisor, name: PrismaticWeb.LLM.TaskSupervisor},
              # LLM Gateway for unified runtime management (Ollama/LlamaCPP/LMStudio)
              PrismaticWeb.LLM.Gateway,
              # LLM Rate Limiter (production-grade per-user/per-IP limits)
              PrismaticWeb.LLM.RateLimiter,
              # LLM Client Circuit Breaker for fail-fast behavior
              PrismaticWeb.LLM.Client.CircuitBreaker,
              # Landing AI Rate Limiter (prevent AI assistant abuse)
              PrismaticWeb.LandingAI.RateLimiter,
              # Sync Manager for synchronization operations
              PrismaticWeb.SyncManager,
              # Apps Registry with ETS caching
              PrismaticWeb.Apps.Registry,
              # Developer Tools
              PrismaticWeb.DevTools.Registry,
              PrismaticWeb.DevTools.EnhancedRegistry,
              PrismaticWeb.DevTools.PerformanceMonitor,
              PrismaticWeb.DevTools.Coverage.DataLoader,
              PrismaticWeb.DevTools.DocBrowser,
              PrismaticWeb.DevTools.TestRunner,
              PrismaticWeb.DevTools.BenchmarkRunner,
              # Cross-Domain Integration Components
              # PrismaticWeb.CrossDomainTelemetry,
              PrismaticWeb.CrossDomainPubSub,
              PrismaticWeb.CrossDomainCoordinator,
              # Link Analysis Case Store
              Prismatic.LinkAnalysis.CaseStore.DevImpl,
              # Block B - Observability/Telemetry/Alerts
              # HistoryManager for persistent metrics with 3NL + AIAD integration
              PrismaticWeb.Metrics.HistoryManager,
              PrismaticWeb.Metrics.Collector,
              PrismaticWeb.Alerts.Engine,
              # Dashboard metrics tracker (peak ops, best latency)
              PrismaticWeb.Telemetry.DashboardMetrics,
              # Block D - Documentation Health Validator
              PrismaticWeb.Docs.HealthChecker,
              # Intelligence Export System - Archer Supreme Intelligence Operations
              PrismaticWeb.Intelligence.Exporter,
              # Billing Subsystem - Stripe integration with fault tolerance
              PrismaticWeb.Billing.Supervisor,
              # Revenue Engine - Revenue optimization and lifecycle management
              PrismaticWeb.RevenueEngine,
              # Lead Storage for product landing pages (customer acquisition)
              PrismaticWeb.Leads.LeadStore,
              # Golden Path Analytics - Business intelligence for core product demo flow
              PrismaticWeb.Analytics.GoldenPathAnalytics,
              # Agent Registry Cache - ETS-backed cache for /agents page performance (<50ms vs 535ms)
              PrismaticWeb.Contexts.AgentRegistryCache,
              # Agent Execution History - ETS-backed store for DD agent run history
              PrismaticWeb.Contexts.AgentExecutionHistory,
              # Agent Workflow Executor - Orchestrates multi-agent DD workflows
              PrismaticWeb.Contexts.AgentWorkflowExecutor,
              # SDK Playground Components - Interactive API testing environment
              PrismaticWeb.SdkPlaygroundLive.WebSocketManager,
              PrismaticWeb.SdkPlaygroundLive.CircuitBreakerMonitor,
              PrismaticWeb.SdkPlaygroundLive.PerformanceTracker,
              # Task.Supervisor for glossary indexing and other async tasks
              {Task.Supervisor, name: PrismaticWeb.GlossaryTaskSupervisor},
              # Task.Supervisor for prompt library indexing
              {Task.Supervisor, name: PrismaticWeb.PromptLibraryTaskSupervisor},
              # Start to serve requests, typically the last entry
              PrismaticWeb.Endpoint
            ]
        end

      # End of runtime mode conditional (hawkeye_only_dashboard, hawkeye_mode, full)

      # See https://hexdocs.pm/elixir/Supervisor.html
      # for other strategies and supported options
      opts = [strategy: :one_for_one, name: PrismaticWeb.Supervisor]
      result = Supervisor.start_link(children, opts)

      # Non-blocking glossary indexing at startup (full mode only)
      if not hawkeye_only_dashboard? and not hawkeye_mode? and not ui_preview? do
        spawn_glossary_indexing()
        spawn_prompt_library_indexing()
      end

      result
    else
      mode = PrismaticKernel.ProductGate.mode_description()
      Logger.warning("[PrismaticWeb] Skipping PrismaticWeb startup - Running in #{mode}")
      Logger.info("[PrismaticWeb] Starting noop supervisor to satisfy OTP Application contract")
      {:ok, pid} = Supervisor.start_link([], strategy: :one_for_one, name: PrismaticWeb.NoopSupervisor)
      {:ok, pid}
    end
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  @spec config_change(term(), term(), term()) :: term()
  def config_change(changed, _new, removed) do
    PrismaticWeb.Endpoint.config_change(changed, removed)
    :ok
  end

  # Non-blocking glossary term indexing from promo site markdown files
  defp spawn_glossary_indexing do
    Task.Supervisor.start_child(PrismaticWeb.GlossaryTaskSupervisor, fn ->
      Logger.info("[Glossary] Starting background indexing from promo site...")

      case Prismatic.Glossary.GlossaryIndexer.load_all_terms() do
        {:ok, stats} ->
          Logger.info("[Glossary] Background indexing complete: #{inspect(stats)}")

        {:error, reason} ->
          Logger.warning("[Glossary] Background indexing failed: #{inspect(reason)}")
      end
    end)
  rescue
    _ -> Logger.warning("[Glossary] Could not start background indexing (supervisor not ready)")
  end

  # Non-blocking prompt library indexing from priv/prompts markdown files
  defp spawn_prompt_library_indexing do
    Task.Supervisor.start_child(PrismaticWeb.PromptLibraryTaskSupervisor, fn ->
      Logger.info("[PromptLibrary] Starting background indexing from priv/prompts...")

      case Prismatic.PromptLibrary.PromptIndexer.load_all_prompts() do
        {:ok, stats} ->
          Logger.info("[PromptLibrary] Background indexing complete: #{inspect(stats)}")

        {:error, reason} ->
          Logger.warning("[PromptLibrary] Background indexing failed: #{inspect(reason)}")
      end
    end)
  rescue
    _ -> Logger.warning("[PromptLibrary] Could not start background indexing (supervisor not ready)")
  end

  # Private helper to create ETS table only if it doesn't exist
  defp create_ets_table(table_name) do
    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:public, :named_table, :set, {:write_concurrency, true}, {:read_concurrency, true}])

      _ref ->
        # Table already exists, reuse it
        table_name
    end
  end

  @doc false
  # Start PubSub, handling the case when it's already started by another app
  def start_pubsub do
    case Process.whereis(Prismatic.PubSub) do
      nil ->
        # PubSub not started yet, start it
        Phoenix.PubSub.Supervisor.start_link(name: Prismatic.PubSub)

      pid when is_pid(pid) ->
        # PubSub already started, just return :ignore to skip this child
        # But we need to link to it so the supervision tree knows about it
        :ignore
    end
  end

  # Safe environment check for production (works in releases)
  defp prod_env? do
    case System.get_env("MIX_ENV") do
      "prod" -> true
      _ -> false
    end
  end

  # Validate that critical secrets are configured in production
  defp validate_secrets! do
    # Check JWT secret
    jwt_config = Application.get_env(:prismatic_core, :jwt) || []

    if !Keyword.get(jwt_config, :secret_key) do
      raise """
      JWT_SECRET environment variable must be set in production.

      Generate a secure secret with:
        mix phx.gen.secret 64

      Then set the environment variable:
        export JWT_SECRET="your-generated-secret"
      """
    end

    # Check session secret
    endpoint_config = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint) || []

    if !Keyword.get(endpoint_config, :secret_key_base) do
      raise """
      SECRET_KEY_BASE environment variable must be set in production.

      Generate a secure secret with:
        mix phx.gen.secret 64

      Then set the environment variable:
        export SECRET_KEY_BASE="your-generated-secret"
      """
    end

    # Check MCP token
    mcp_config = Application.get_env(:prismatic, :mcp) || []

    if !Keyword.get(mcp_config, :token) do
      raise """
      MCP_TOKEN environment variable must be set in production.

      Generate a secure token with:
        mix phx.gen.secret 48

      Then set the environment variable:
        export MCP_TOKEN="your-generated-token"
      """
    end

    :ok
  end

  # ARCHER SUPREME SAFETY NETS: Validate HAWKEYE_MODE requirements before boot
  defp validate_hawkeye_requirements do
    Logger.info("HAWKEYE SAFETY: Validating required components...")

    # Check FeatureFlags module exists
    if !Code.ensure_loaded?(Prismatic.FeatureFlags) do
      raise "HAWKEYE_MODE ABORT: Prismatic.FeatureFlags module not found - FeatureFlags required for VI kill-switches"
    end

    # Check VisitorIntelligence context exists
    if !Code.ensure_loaded?(Prismatic.VisitorIntelligence) do
      raise "HAWKEYE_MODE ABORT: Prismatic.VisitorIntelligence module not found - VI context required for beacon processing"
    end

    # Check database configured
    if !Application.get_env(:prismatic_web, PrismaticWeb.Repo) do
      raise "HAWKEYE_MODE ABORT: Database not configured - Repo required for visitor_sessions storage"
    end

    # Check Phoenix.PubSub configured (needed by VI dashboard)
    if !Code.ensure_loaded?(Phoenix.PubSub) do
      raise "HAWKEYE_MODE ABORT: Phoenix.PubSub not available - PubSub required for dashboard real-time updates"
    end

    # HARD INVARIANT: Database guardrail for HAWKEYE mode in development
    # TEMPORARILY DISABLED for static HTML landing page viewing
    # validate_hawkeye_database!()

    Logger.info("HAWKEYE SAFETY: ✅ All requirements validated (DB check skipped for static mode) - safe to start")
    :ok
  end

  # NOTE: _validate_hawkeye_database!/0 removed - currently disabled for static mode
  # Re-enable database validation when HAWKEYE mode requires it

  @doc """
  ARCHER SUPREME RUNTIME SELF-CHECK: Verify HAWKEYE_MODE is working correctly.

  Call this function after boot to verify all required components started correctly.
  Returns {:ok, :healthy} or {:error, reason}.
  """
  def hawkeye_self_check do
    checks = [
      {"FeatureFlags Server", fn -> Process.whereis(Prismatic.FeatureFlagsServer) != nil end},
      {"FeatureFlags ETS", fn -> :ets.whereis(Prismatic.FeatureFlags) != :undefined end},
      {"Database Connection", fn -> Ecto.Adapters.SQL.query(PrismaticWeb.Repo, "SELECT 1", []) end},
      {"PubSub System", fn -> Process.whereis(Prismatic.PubSub) != nil end},
      {"Endpoint Running", fn -> Process.whereis(PrismaticWeb.Endpoint) != nil end},
      {"Rate Limit Store", fn -> Process.whereis(RateLimitStore) != nil end}
    ]

    results =
      Enum.map(checks, fn {name, check} ->
        try do
          case check.() do
            true -> {name, :ok}
            {:ok, _} -> {name, :ok}
            false -> {name, {:error, :check_failed}}
            {:error, reason} -> {name, {:error, reason}}
            _ -> {name, {:error, :unexpected_result}}
          end
        rescue
          e -> {name, {:error, Exception.message(e)}}
        end
      end)

    failed = Enum.filter(results, fn {_name, status} -> status != :ok end)

    if failed == [] do
      Logger.info("HAWKEYE SELF-CHECK: ✅ All systems healthy")
      {:ok, :healthy}
    else
      Logger.error("HAWKEYE SELF-CHECK: ❌ Failed checks: #{inspect(failed)}")
      {:error, {:unhealthy, failed}}
    end
  end

  @doc """
  Check if the application should run in standalone mode.
  Returns true if STANDALONE environment variable is set to "true", "1", "yes" or "YES".

  @deprecated Use PrismaticKernel.ProductGate.should_start?/1 instead
  """
  def standalone_mode? do
    # Delegate to ProductGate for backward compatibility
    PrismaticKernel.ProductGate.standalone_mode?()
  end
end
