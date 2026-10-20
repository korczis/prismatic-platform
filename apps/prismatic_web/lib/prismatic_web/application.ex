defmodule PrismaticWeb.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  alias PrismaticPatterns.ETSPreInit
  alias PrismaticPatterns.MultiModeStartup
  alias PrismaticPatterns.SafeCall
  alias PrismaticPatterns.SecretValidation
  alias PrismaticWeb.Plugs.RateLimitStore

  require Logger

  # Import fool-proof operation patterns
  @spec start(term(), term()) :: term()
  @impl true
  def start(_type, _args) do
    # PATTERN 3: Fail-Fast Secret Validation - Validate BEFORE any startup logic
    if prod_env?() do
      SecretValidation.validate_production!([
        "SECRET_KEY_BASE",
        {"JWT_SECRET", [min_length: 32]},
        {"MCP_TOKEN", [min_length: 24]},
        {"DATABASE_URL", [format: :url]}
      ])
    end

    # Use new ProductGate for application gating
    if PrismaticKernel.ProductGate.should_start?(:prismatic_web) do
      # PATTERN 2: Multi-Mode Startup - Determine runtime mode
      startup_mode = determine_startup_mode()
      Logger.info("🚀 PrismaticWeb starting in #{startup_mode} mode")

      # PATTERN 5: ETS Pre-Initialization - Create tables BEFORE supervision tree
      initialize_ets_tables(startup_mode)

      # Store startup time for uptime calculation
      Application.put_env(:prismatic_web, :start_time, System.system_time(:second))

      # PATTERN 2: Multi-Mode Startup - Get children for determined mode
      children =
        MultiModeStartup.children_for_mode(startup_mode,
          base_children: base_children(),
          additional_children: mode_specific_children(startup_mode)
        )

      # End of runtime mode conditional (hawkeye_only_dashboard, hawkeye_mode, full)

      # See https://hexdocs.pm/elixir/Supervisor.html
      # for other strategies and supported options
      opts = [strategy: :one_for_one, name: PrismaticWeb.Supervisor]
      result = Supervisor.start_link(children, opts)

      # PATTERN 1: Defensive Service Call - Safe background task initialization
      if startup_mode in [:full, :development] do
        spawn_safe_background_tasks()
      end

      # Handle idempotent start result
      case result do
        {:ok, pid} ->
          {:ok, pid}

        {:already_started, pid} ->
          Logger.info("PrismaticWeb supervisor already started: #{inspect(pid)}")
          {:ok, pid}

        {:error, reason} ->
          {:error, reason}
      end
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

  # PATTERN 2: Multi-Mode Startup - Runtime mode determination
  defp determine_startup_mode do
    cond do
      System.get_env("HAWKEYE_ONLY_DASHBOARD") == "true" -> :hawkeye_dashboard
      System.get_env("PRISMATIC_MODE") == "hawkeye" -> :hawkeye_mode
      System.get_env("UI_PREVIEW") == "true" -> :ui_preview
      prod_env?() -> :full
      true -> :development
    end
  end

  # PATTERN 5: ETS Pre-Initialization - Mode-aware table creation
  defp initialize_ets_tables(startup_mode) do
    # Always create essential tables
    essential_tables = [
      {:performance_metrics, [:set, :public, :named_table, {:write_concurrency, true}]},
      {:route_statistics, [:set, :public, :named_table, {:read_concurrency, true}]},
      {:system_health, [:set, :public, :named_table]}
    ]

    ETSPreInit.ensure_tables(essential_tables)

    # Mode-specific tables
    case startup_mode do
      mode when mode in [:full, :development] ->
        full_tables = [
          {:apps_cache, [:set, :public, :named_table]},
          {:mcp_instances, [:set, :public, :named_table]},
          {:mcp_subscriptions, [:set, :public, :named_table]},
          {:websocket_connections, [:set, :public, :named_table]},
          {:circuit_breakers, [:set, :public, :named_table]},
          {:request_history, [:ordered_set, :public, :named_table]},
          {:oauth_states, [:set, :public, :named_table]}
        ]

        ETSPreInit.ensure_tables(full_tables)

      :hawkeye_mode ->
        hawkeye_tables = [
          {:visitor_sessions, [:set, :public, :named_table]},
          {:beacon_cache, [:set, :public, :named_table]}
        ]

        ETSPreInit.ensure_tables(hawkeye_tables)

      _ ->
        # Minimal or UI preview - no additional tables
        :ok
    end

    # Always initialize FeatureFlags table.
    # NOTE: `Prismatic.FeatureFlags` is a plain module with `init_table/0`,
    # not a registered GenServer — `SafeCall.call_if_alive/4` only checks
    # `Process.whereis/1`, so it always reported `:not_running`. We need a
    # module-loaded check, not a process-alive check.
    if Code.ensure_loaded?(Prismatic.FeatureFlags) and
         function_exported?(Prismatic.FeatureFlags, :init_table, 0) do
      try do
        Prismatic.FeatureFlags.init_table()
        Logger.info("[PATTERNS] FeatureFlags ETS table initialized")
      rescue
        e ->
          Logger.error("[PATTERNS] FeatureFlags init failed: #{Exception.message(e)}")
      end
    else
      Logger.debug("[PATTERNS] FeatureFlags module not loaded (skipped)")
    end
  end

  # PATTERN 2: Multi-Mode Startup - Base children for all modes
  defp base_children do
    [
      PrismaticWeb.Telemetry,
      # Health monitoring system (available in all modes)
      PrismaticWeb.HealthMonitor,
      # Dynamic CSP configuration manager for runtime domain management
      PrismaticWeb.Security.ContentSecurityPolicy,
      # High-performance content cache for SEO operations
      PrismaticWeb.SEO.ContentCache
    ]
  end

  # PATTERN 2: Multi-Mode Startup - Mode-specific children
  defp mode_specific_children(:hawkeye_dashboard) do
    Logger.info("🎯 HAWKEYE DASHBOARD MODE: Starting minimal web infrastructure with database")
    [PrismaticWeb.Endpoint]
  end

  defp mode_specific_children(:hawkeye_mode) do
    Logger.info("🦅 HAWKEYE MODE: Starting lightweight Visitor Intelligence runtime")

    [
      RateLimitStore
      # Note: PrismaticHawkeyeWeb.Endpoint runs on port 4001
    ]
  end

  defp mode_specific_children(:ui_preview) do
    Logger.info("🎨 UI PREVIEW MODE: Starting minimal server for landing page only")

    # PubSub is provided by prismatic core app - don't start here
    [PrismaticWeb.Endpoint]
  end

  defp mode_specific_children(mode) when mode in [:full, :development] do
    Logger.info("🚀 FULL MODE: Starting complete web application")

    [
      # PubSub is provided by prismatic core app
      # Core web services
      PrismaticWeb.SessionCollaborationPresence,
      PrismaticWeb.Redis,
      PrismaticWeb.Accounts.UserCache,
      PrismaticWeb.Accounts.TokenCleanup,
      PrismaticWeb.Auth.TokenBlacklist,
      PrismaticWeb.Security.AuthRateLimiter,
      RateLimitStore,

      # LLM services with circuit breakers
      {Finch,
       name: PrismaticWeb.Finch,
       pools: %{
         :default => [size: 50, count: 2],
         "https://api.openai.com" => [size: 20, count: 2, conn_opts: [timeout: 60_000]],
         "https://openrouter.ai" => [size: 30, count: 2, conn_opts: [timeout: 120_000]]
       }},
      PrismaticWeb.LLM.ProviderDetector,
      PrismaticWeb.LLM.TokenPool,
      {Task.Supervisor, name: PrismaticWeb.LLM.TaskSupervisor},
      PrismaticWeb.LLM.Gateway,
      PrismaticWeb.LLM.RateLimiter,
      PrismaticWeb.LLM.Client.CircuitBreaker,
      PrismaticWeb.LandingAI.RateLimiter,

      # Application services
      PrismaticWeb.SyncManager,
      PrismaticWeb.Apps.Registry,
      PrismaticWeb.DevTools.Registry,
      PrismaticWeb.DevTools.PerformanceCache,
      PrismaticWeb.DevTools.EnhancedRegistry,
      PrismaticWeb.DevTools.PerformanceMonitor,
      PrismaticWeb.DevTools.Coverage.DataLoader,
      PrismaticWeb.DevTools.DocBrowser,
      # Must start before TestRunner: TestRunner runs each app's suite as a task under it
      # and terminates those tasks itself on stop and shutdown (#2087).
      Supervisor.child_spec(
        {Task.Supervisor, name: PrismaticWeb.DevTools.TestRunnerTaskSupervisor},
        id: PrismaticWeb.DevTools.TestRunnerTaskSupervisor
      ),
      PrismaticWeb.DevTools.TestRunner,
      PrismaticWeb.DevTools.BenchmarkRunner,

      # Cross-domain integration
      PrismaticWeb.CrossDomainPubSub,
      PrismaticWeb.CrossDomainCoordinator,
      Prismatic.LinkAnalysis.CaseStore.DevImpl,

      # Analytics and telemetry
      PrismaticWeb.Metrics.HistoryManager,
      PrismaticWeb.Metrics.Collector,
      PrismaticWeb.Alerts.Engine,
      PrismaticWeb.Telemetry.DashboardMetrics,
      PrismaticWeb.Docs.HealthChecker,
      PrismaticWeb.Intelligence.Exporter,

      # Business services
      PrismaticWeb.Billing.Supervisor,
      PrismaticWeb.RevenueEngine,
      PrismaticWeb.Leads.LeadStore,
      PrismaticWeb.Analytics.GoldenPathAnalytics,

      # Agent services - Enhanced with search indexing
      PrismaticWeb.Contexts.AgentRegistryCache,
      PrismaticWeb.Contexts.AgentSearchIndex,
      PrismaticWeb.Contexts.AgentExecutionHistory,
      PrismaticWeb.Contexts.AgentWorkflowExecutor,

      # Landing-page PlatformTruth snapshot cache. Computes
      # PlatformTruth.compute_all/0 once at startup (asynchronously, off
      # the boot critical path), refreshes every 5 min on a timer.
      # LiveData reads from ETS in O(1), avoiding 1-2s of fs walk per mount.
      PrismaticWeb.Landing.PlatformTruthCache,

      # SDK Playground
      PrismaticWeb.SdkPlaygroundLive.WebSocketManager,
      PrismaticWeb.SdkPlaygroundLive.CircuitBreakerMonitor,
      PrismaticWeb.SdkPlaygroundLive.PerformanceTracker,

      # Task supervisors
      {Task.Supervisor, name: PrismaticWeb.GlossaryTaskSupervisor},
      {Task.Supervisor, name: PrismaticWeb.PromptLibraryTaskSupervisor},

      # HTTP endpoint (always last)
      PrismaticWeb.Endpoint
    ]
  end

  # PATTERN 1: Defensive Service Call - Safe background task spawning
  defp spawn_safe_background_tasks do
    Logger.info("[PATTERNS] Starting safe background tasks...")

    # PATTERN 1: Safe glossary indexing
    SafeCall.call_if_alive(
      Task.Supervisor,
      :start_child,
      [PrismaticWeb.GlossaryTaskSupervisor, fn -> safe_glossary_indexing() end],
      5000
    )

    # PATTERN 1: Safe prompt library indexing
    SafeCall.call_if_alive(
      Task.Supervisor,
      :start_child,
      [PrismaticWeb.PromptLibraryTaskSupervisor, fn -> safe_prompt_library_indexing() end],
      5000
    )

    # PATTERN 1: Safe LLM knowledge initialization
    SafeCall.call_if_alive(PrismaticWeb.LLM.FlowbiteKnowledge, :start_link, [], 10_000)
  end

  # PATTERN 1: Defensive Service Call - Safe glossary indexing
  defp safe_glossary_indexing do
    Logger.info("[Glossary] Starting background indexing from promo site...")

    case SafeCall.call_if_alive(Prismatic.Glossary.GlossaryIndexer, :load_all_terms, [], 30_000) do
      {:ok, stats} ->
        Logger.info("[Glossary] Background indexing complete: #{inspect(stats)}")

      {:error, :not_running} ->
        Logger.warning("[Glossary] GlossaryIndexer not available")

      {:error, :timeout} ->
        Logger.warning("[Glossary] Background indexing timed out after 30s")

      {:error, reason} ->
        Logger.warning("[Glossary] Background indexing failed: #{inspect(reason)}")
    end
  end

  # PATTERN 1: Defensive Service Call - Safe prompt library indexing
  defp safe_prompt_library_indexing do
    Logger.info("[PromptLibrary] Starting background indexing from priv/prompts...")

    case SafeCall.call_if_alive(Prismatic.PromptLibrary.PromptIndexer, :load_all_prompts, [], 30_000) do
      {:ok, stats} ->
        Logger.info("[PromptLibrary] Background indexing complete: #{inspect(stats)}")

      {:error, :not_running} ->
        Logger.warning("[PromptLibrary] PromptIndexer not available")

      {:error, :timeout} ->
        Logger.warning("[PromptLibrary] Background indexing timed out after 30s")

      {:error, reason} ->
        Logger.warning("[PromptLibrary] Background indexing failed: #{inspect(reason)}")
    end
  end

  # DEPRECATED: Use PrismaticPatterns.ETSPreInit.ensure_table/2 instead - currently unused
  # defp create_ets_table(table_name) do
  #   Logger.warning("create_ets_table/1 is deprecated. Use PrismaticPatterns.ETSPreInit instead.")
  #   ETSPreInit.ensure_table(table_name, [:public, :named_table, :set, {:write_concurrency, true}, {:read_concurrency, true}])
  # end

  # Safe environment check for production (works in releases)
  defp prod_env? do
    case System.get_env("MIX_ENV") do
      "prod" -> true
      _ -> false
    end
  end

  # DEPRECATED: Replaced by PrismaticPatterns.SecretValidation
  # Kept for backward compatibility - currently unused
  # defp validate_secrets! do
  #   Logger.warning("validate_secrets!/0 is deprecated. Use PrismaticPatterns.SecretValidation instead.")
  #
  #   SecretValidation.validate_production!([
  #     "SECRET_KEY_BASE",
  #     {"JWT_SECRET", [min_length: 32]},
  #     {"MCP_TOKEN", [min_length: 24]}
  #   ])
  # end

  # PATTERN 1: Defensive Service Call - HAWKEYE mode validation - currently unused
  # defp validate_hawkeye_requirements do
  #   Logger.info("HAWKEYE SAFETY: Validating required components...")
  #
  #   required_modules = [
  #     Prismatic.FeatureFlags,
  #     Prismatic.VisitorIntelligence,
  #     Phoenix.PubSub
  #   ]
  #
  #   # PATTERN 1: Safe module existence checking
  #   missing_modules = Enum.filter(required_modules, fn module ->
  #     case SafeCall.call_if_alive(:code, :ensure_loaded, [module], 1000) do
  #       {:ok, true} -> false
  #       {:ok, false} -> true
  #       {:error, _} -> true
  #     end
  #   end)
  #
  #   if missing_modules != [] do
  #     raise "HAWKEYE_MODE ABORT: Missing required modules: #{inspect(missing_modules)}"
  #   end
  #
  #   # PATTERN 1: Safe configuration checking
  #   case SafeCall.call_if_alive(Application, :get_env, [:prismatic_web, PrismaticWeb.Repo], 1000) do
  #     {:ok, nil} -> raise "HAWKEYE_MODE ABORT: Database not configured"
  #     {:ok, _config} -> :ok
  #     {:error, _} -> Logger.warning("Could not verify database configuration")
  #   end
  #
  #   Logger.info("HAWKEYE SAFETY: ✅ All requirements validated - safe to start")
  #   :ok
  # end

  # NOTE: _validate_hawkeye_database!/0 removed - currently disabled for static mode
  # Re-enable database validation when HAWKEYE mode requires it

  @doc """
  PATTERN 1: Defensive Service Call - HAWKEYE runtime health check.

  Uses SafeCall pattern for robust health checking without crashes.
  Returns {:ok, :healthy} or {:error, reason}.
  """
  def hawkeye_self_check do
    checks = [
      {"FeatureFlags Server", fn -> SafeCall.call_if_alive(Prismatic.FeatureFlagsServer, :ping, [], 1000) end},
      {"FeatureFlags ETS", fn -> ETSPreInit.validate_tables([Prismatic.FeatureFlags]) end},
      {"Database Connection", fn -> SafeCall.call_if_alive(PrismaticWeb.Repo, :query, ["SELECT 1", []], 5000) end},
      {"PubSub System", fn -> SafeCall.call_if_alive(Prismatic.PubSub, :node_name, [], 1000) end},
      {"Endpoint Running", fn -> SafeCall.call_if_alive(PrismaticWeb.Endpoint, :config, [:url], 1000) end},
      {"Rate Limit Store", fn -> SafeCall.call_if_alive(RateLimitStore, :info, [], 1000) end}
    ]

    results =
      Enum.map(checks, fn {name, check} ->
        case check.() do
          {:ok, _} -> {name, :ok}
          {:error, :not_running} -> {name, {:error, :service_down}}
          {:error, :timeout} -> {name, {:error, :timeout}}
          {:error, reason} -> {name, {:error, reason}}
          :ok -> {name, :ok}
          _ -> {name, {:error, :unexpected_result}}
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
