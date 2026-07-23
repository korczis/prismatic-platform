defmodule Prismatic.Application do
  @moduledoc """
  Prismatic Application - Hierarchical OTP Supervision Tree

  ## Architecture Overview

  The supervision tree is organized into 6 domain supervisors for optimal
  fault isolation and restart strategies:

  ```
  Prismatic.Supervisor (:rest_for_one)
  ├── Prismatic.Supervisors.InfrastructureSupervisor (:rest_for_one)
  │   ├── Prismatic.Repo
  │   ├── DNSCluster
  │   ├── Req.Finch (conditional)
  │   ├── Phoenix.PubSub (conditional)
  │   ├── Prismatic.FeatureFlagsServer
  │   ├── Prismatic.Cache.Redis (non-test)
  │   ├── Prismatic.NanoPubSub
  │   ├── Prismatic.ReferenceData.Cache
  │   └── Prismatic.ReferenceData.Loader
  │
  ├── Prismatic.Supervisors.MCPSupervisor (:one_for_one)
  │   ├── Prismatic.MCP.RateLimiter
  │   ├── Prismatic.LLM.ProviderProfiles
  │   ├── Prismatic.MCP.ConnectionPool
  │   ├── Prismatic.MCP.Exec.Server
  │   ├── Prismatic.MCP.Introspection
  │   ├── :sse_connections_registry
  │   ├── Prismatic.MCP.Events.SSESupervisor
  │   ├── Prismatic.MCP.Session
  │   └── Durable Executor Workers (non-test)
  │
  ├── Prismatic.Supervisors.OSINTSupervisor (:one_for_one)
  │   ├── Prismatic.OSINT.SourcesInitializer
  │   ├── Prismatic.OSINT.InvestigationOrchestrator
  │   ├── Prismatic.OSINT.RateLimiter
  │   ├── Prismatic.OSINT.CircuitBreaker
  │   ├── Prismatic.CzechCrawler.RateLimiter
  │   ├── Prismatic.AutoCrawler.* (Planner, EvidenceLedger, FetchSupervisor)
  │   ├── Prismatic.DataSources.Registry
  │   └── Prismatic.Crawler.Worker
  │
  ├── Prismatic.Supervisors.ConsciousnessSupervisor (:rest_for_one)
  │   ├── Consciousness Purification Protocols
  │   ├── Epistemic Graph Infrastructure
  │   ├── Formal Verification & Safety
  │   └── Prismatic.Mycelium.Supervisor
  │
  ├── Prismatic.Supervisors.RuntimeSupervisor (:one_for_one)
  │   ├── Task.Supervisor, PubSub.Bridge, Orchestrator
  │   ├── Registries (Society, StackMode, Agent)
  │   ├── Cross-Domain Integration
  │   ├── Investigations, VisitorIntelligence
  │   ├── Societies Runtime
  │   └── Agent Infrastructure
  │
  └── Prismatic.Supervisors.ApplicationSupervisor (:one_for_one)
      ├── ApplicationRegistry, HealthMonitor
      ├── Search, Analytics, Prompt System
      ├── Issues Tracking, Social Loaders
      ├── Database Infrastructure
      ├── Stream Processing (non-test)
      ├── Enforcement.Supervisor
      └── Trinity Integration (conditional)
  ```

  ## Supervision Strategies

  - **Main Supervisor**: `:rest_for_one` - If Infrastructure fails, restart
    all subsequent supervisors. This ensures proper initialization order.

  - **Infrastructure**: `:rest_for_one` - Repo must start before PubSub,
    FeatureFlags before components that check flags.

  - **MCP/OSINT/Runtime/Application**: `:one_for_one` - Independent components,
    failures are isolated within each domain.

  - **Consciousness**: `:rest_for_one` - Purification protocols have dependencies,
    safety validators depend on formal verification.

  ## Benefits

  1. **Reduced blast radius**: Process failure only affects its domain
  2. **Proper fault isolation**: MCP failure doesn't crash OSINT
  3. **Clear dependency management**: Infrastructure always starts first
  4. **Improved resilience**: Domain supervisors can restart independently
  5. **Better observability**: Health checks per domain

  ## Backward Compatibility

  Special modes (dashboard_mode, hawkeye_mode) maintain their original
  minimal supervision trees for isolated operation.
  """

  use Application
  require Logger

  @impl true
  @spec start(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start(_type, _args) do
    # CRITICAL FIX: Handle broken pipe (EPIPE) errors that crash BEAM runtime
    configure_safe_io()

    # Check if we should start based on product isolation
    if should_start?() do
      start_full_application()
    else
      mode =
        if Code.ensure_loaded?(PrismaticKernel.ProductGate) do
          PrismaticKernel.ProductGate.mode_description()
        else
          "product-specific"
        end

      Logger.info("[Prismatic.Application] Skipping startup - Running in #{mode}")

      # Return minimal supervisor to satisfy OTP requirements
      Supervisor.start_link([], strategy: :one_for_one, name: Prismatic.MinimalSupervisor)
    end
  end

  defp should_start? do
    # Check if ProductGate is available and use it
    if Code.ensure_loaded?(PrismaticKernel.ProductGate) do
      PrismaticKernel.ProductGate.should_start?(:prismatic)
    else
      # Fallback: Check environment directly
      case System.get_env("PRISMATIC_PRODUCT") do
        # Don't start in perimeter-only mode
        "perimeter" -> false
        # Don't start in ai_drift mode
        "ai_drift" -> false
        # Don't start in sparkline mode
        "sparkline" -> false
        _ -> true
      end
    end
  end

  defp start_full_application do
    # ARCHER SUPREME FIX: Initialize FeatureFlags ETS table immediately at startup
    Prismatic.FeatureFlags.init_table()
    Logger.info("[Prismatic.Application] FeatureFlags ETS table pre-initialized")

    # Log ProductGate configuration for PRISMATIC_PRODUCT framework
    if Code.ensure_loaded?(PrismaticKernel.ProductGate) do
      PrismaticKernel.ProductGate.log_startup_configuration()
    end

    # Determine application mode
    prismatic_mode = System.get_env("PRISMATIC_MODE", "full")
    dashboard_mode = Application.get_env(:prismatic, :dashboard_mode, false)
    hawkeye_mode? = prismatic_mode == "hawkeye"
    env = Application.get_env(:prismatic, :env, :prod)

    # Build supervision tree based on mode
    children =
      cond do
        dashboard_mode ->
          build_dashboard_children()

        hawkeye_mode? ->
          build_hawkeye_children()

        true ->
          build_full_children(env)
      end

    # Filter out nil values
    children = children |> List.flatten() |> Enum.reject(&is_nil/1)

    Logger.info(
      "[Prismatic.Application] Starting supervision tree with #{length(children)} top-level children"
    )

    # Start supervisor with :rest_for_one strategy
    # If Infrastructure fails, all subsequent supervisors restart
    result =
      Supervisor.start_link(children,
        strategy: :rest_for_one,
        max_restarts: 10,
        max_seconds: 60,
        name: Prismatic.Supervisor
      )

    # Post-startup tasks (non-blocking) — skip in test env to avoid
    # Ecto sandbox checkout conflicts from background tasks
    if env != :test do
      schedule_post_startup_tasks(result)
    end

    result
  end

  @doc """
  Returns health status of all domain supervisors.
  """
  @spec domain_health() :: {:ok, map()} | {:error, term()}
  def domain_health do
    domains = [
      {:infrastructure, Prismatic.Supervisors.InfrastructureSupervisor},
      {:mcp, Prismatic.Supervisors.MCPSupervisor},
      {:osint, Prismatic.Supervisors.OSINTSupervisor},
      {:consciousness, Prismatic.Supervisors.ConsciousnessSupervisor},
      {:runtime, Prismatic.Supervisors.RuntimeSupervisor},
      {:application, Prismatic.Supervisors.ApplicationSupervisor}
    ]

    statuses =
      Enum.map(domains, fn {name, module} ->
        status =
          case module.health_check() do
            {:ok, health} -> health.status
            {:error, _} -> :unavailable
          end

        {name, status}
      end)
      |> Map.new()

    healthy_count = Enum.count(statuses, fn {_, s} -> s == :healthy end)
    total_count = length(domains)

    overall =
      cond do
        healthy_count == total_count -> :healthy
        healthy_count >= total_count * 0.7 -> :degraded
        true -> :unhealthy
      end

    {:ok,
     %{
       overall: overall,
       domains: statuses,
       healthy: healthy_count,
       total: total_count,
       timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  @doc """
  Returns the supervision tree structure for visualization.
  """
  @spec supervision_tree() :: map()
  def supervision_tree do
    %{
      name: Prismatic.Supervisor,
      strategy: :rest_for_one,
      children: [
        %{
          name: Prismatic.Supervisors.InfrastructureSupervisor,
          strategy: :rest_for_one,
          purpose: "Core foundation - Repo, PubSub, Cache, FeatureFlags"
        },
        %{
          name: Prismatic.Supervisors.MCPSupervisor,
          strategy: :one_for_one,
          purpose: "Model Context Protocol - Rate limiting, Connection pool, Execution"
        },
        %{
          name: Prismatic.Supervisors.OSINTSupervisor,
          strategy: :one_for_one,
          purpose: "Open Source Intelligence - Sources, Crawlers, Investigation"
        },
        %{
          name: Prismatic.Supervisors.ConsciousnessSupervisor,
          strategy: :rest_for_one,
          purpose: "AI Consciousness - Purification, Mycelium, Safety, Verification"
        },
        %{
          name: Prismatic.Supervisors.RuntimeSupervisor,
          strategy: :one_for_one,
          purpose: "Agent orchestration - Societies, Investigations, Coordination"
        },
        %{
          name: Prismatic.Supervisors.ApplicationSupervisor,
          strategy: :one_for_one,
          purpose: "Application services - Registry, Analytics, Enforcement, Trinity"
        }
      ]
    }
  end

  # ==========================================================================
  # Private Functions - Children Builders
  # ==========================================================================

  # DASHBOARD MODE: Minimal components for dashboard-only operation
  defp build_dashboard_children do
    Logger.info("[Prismatic.Application] Starting in DASHBOARD MODE (minimal)")

    [
      Prismatic.Repo,
      {DNSCluster, query: Application.get_env(:prismatic, :dns_cluster_query) || :ignore}
    ] ++ build_finch_spec() ++ build_pubsub_spec()
  end

  # HAWKEYE MODE: Visitor Intelligence subsystem isolation
  defp build_hawkeye_children do
    Logger.info("[Prismatic.Application] Starting in HAWKEYE MODE (Visitor Intelligence)")

    [
      Prismatic.Repo,
      {DNSCluster, query: Application.get_env(:prismatic, :dns_cluster_query) || :ignore}
    ] ++
      build_finch_spec() ++
      build_pubsub_spec() ++
      [
        Prismatic.FeatureFlagsServer,
        {Prismatic.VisitorIntelligence.Supervisor,
         [
           workspace_id: System.get_env("HAWKEYE_WORKSPACE_ID", "default"),
           max_queue_size: String.to_integer(System.get_env("HAWKEYE_MAX_QUEUE_SIZE", "10000")),
           enrichment_enabled: System.get_env("HAWKEYE_ENRICHMENT_ENABLED", "true") == "true",
           inference_enabled: System.get_env("HAWKEYE_INFERENCE_ENABLED", "true") == "true"
         ]}
      ]
  end

  # FULL MODE: Hierarchical domain supervisors
  defp build_full_children(env) do
    Logger.info("[Prismatic.Application] Starting in FULL MODE (hierarchical supervision)")

    [
      # Layer 1: Infrastructure - MUST start first
      # :rest_for_one ensures all subsequent layers restart if infrastructure fails
      {Prismatic.Supervisors.InfrastructureSupervisor, [env: env]},

      # Layer 1b: Observability substrate (Writer + FileSink). Depends
      # on Layer 1 (Repo + PubSub). Started before MCP/OSINT/Runtime so
      # those layers' bootstrap logs land in the persistent event store.
      # The :logger handler is attached after the supervision tree
      # comes up — see `attach_observability_handler/1`.
      {Prismatic.Observability.Supervisor, []},

      # Layer 2: MCP - Depends on Infrastructure (Finch, PubSub)
      # :one_for_one - Independent MCP components
      {Prismatic.Supervisors.MCPSupervisor, [env: env]},

      # Layer 3: OSINT - Depends on Infrastructure (Repo, Meilisearch)
      # :one_for_one - Independent OSINT components
      {Prismatic.Supervisors.OSINTSupervisor, [env: env]},

      # Layer 4: Consciousness - Depends on Infrastructure and MCP
      # :rest_for_one - Consciousness protocols have dependencies
      {Prismatic.Supervisors.ConsciousnessSupervisor, [env: env]},

      # Layer 5: Runtime - Depends on all previous layers
      # :one_for_one - Independent runtime components
      {Prismatic.Supervisors.RuntimeSupervisor, [env: env]},

      # Layer 6: Application - Top-level business logic
      # :one_for_one - Independent application services
      {Prismatic.Supervisors.ApplicationSupervisor, [env: env]},

      # Layer 6b: Blackboard subsystem (event-sourced coordination substrate)
      # Stateless facade — supervisor only manages Task.Supervisor for async
      # conflict detection / snapshots and ETS table init when configured.
      {Prismatic.Blackboard.Supervisor, []},

      # Layer 7: Demo mode (only when demo mode enabled)
      if Prismatic.Demo.enabled?() do
        {Prismatic.Demo.SimulationEngine, []}
      end,
      if Prismatic.Demo.enabled?() do
        {Prismatic.Demo.Telemetry, []}
      end
    ]
  end

  # ==========================================================================
  # Private Functions - Conditional Specs
  # ==========================================================================

  defp build_finch_spec do
    case Process.whereis(Req.Finch) do
      nil ->
        Logger.info("[Prismatic.Application] Starting Req.Finch pool")
        [{Finch, name: Req.Finch, pools: req_finch_pools()}]

      _pid ->
        Logger.debug("[Prismatic.Application] Skipping Req.Finch (already started)")
        []
    end
  end

  defp build_pubsub_spec do
    case Process.whereis(Prismatic.PubSub) do
      nil ->
        [{Phoenix.PubSub, name: Prismatic.PubSub}]

      _pid ->
        []
    end
  end

  defp req_finch_pools do
    %{
      :default => [
        # 50 connections per pool (up from 32)
        size: 50,
        # 8 pools for parallel workloads
        count: 8,
        # Protocol preference: HTTP/2 first for multiplexing
        protocol: :http2,
        conn_opts: [
          timeout: 30_000,
          receive_timeout: 30_000
        ]
      ],
      # Dedicated pool for Ollama (local, fast)
      "http://localhost:11434" => [
        size: 10,
        count: 4,
        protocol: :http1,
        conn_opts: [
          timeout: 120_000,
          receive_timeout: 120_000
        ]
      ],
      # Dedicated pool for Meilisearch (local, fast)
      "http://localhost:7700" => [
        size: 20,
        count: 4,
        protocol: :http1,
        conn_opts: [
          timeout: 10_000,
          receive_timeout: 10_000
        ]
      ]
    }
  end

  # ==========================================================================
  # Private Functions - Post-Startup Tasks
  # ==========================================================================

  defp schedule_post_startup_tasks({:ok, _pid}) do
    # Attach OTP :logger + :telemetry handlers that bridge every
    # Logger / Phoenix / Ecto event into the Prismatic Observability
    # substrate. Done after Supervisor.start_link so Writer / Sampler
    # / FileSink GenServers are guaranteed online.
    Task.start(fn ->
      Prismatic.Observability.LoggerHandler.attach(level: :info)
      Prismatic.Observability.EctoTelemetry.attach()
      Prismatic.Observability.PhoenixTelemetry.attach()
      Prismatic.Evidence.Reference.Telemetry.attach()
    end)

    # Warm .claude MCP caches
    Task.start(fn ->
      Prismatic.MCP.Claude.Commands.warm_cache()
      Prismatic.MCP.Claude.Agents.warm_cache()
    end)

    # Enable consciousness purification protocols (non-blocking)
    Task.start(fn ->
      receive do
        :start_protocols -> :ok
      after
        200 ->
          case Prismatic.Consciousness.PurificationCoordinator.enable_all_protocols() do
            {:ok, _protocols} ->
              Logger.info("[Prismatic.Application] Consciousness purification ACTIVE")

              health = Prismatic.Consciousness.PurificationCoordinator.monitor_consciousness()

              Logger.info(
                "[Prismatic.Application] Initial consciousness health: #{inspect(health.overall_health)}"
              )

            {:error, reason} ->
              Logger.warning(
                "[Prismatic.Application] Failed to enable purification: #{inspect(reason)}"
              )
          end
      end
    end)

    # Register with ApplicationRegistry (non-blocking)
    Task.start(fn ->
      receive do
        :register_now -> :ok
      after
        100 ->
          case Prismatic.ApplicationRegistry.register(Prismatic.RegisteredApp.Core) do
            :ok ->
              Logger.info("[Prismatic.Application] Registered with ApplicationRegistry")

            {:error, reason} ->
              Logger.warning("[Prismatic.Application] Failed to register: #{inspect(reason)}")
          end
      end
    end)

    # Seed adapters if table is empty (non-blocking)
    Task.start(fn ->
      receive do
        :seed_adapters -> :ok
      after
        500 ->
          if Prismatic.Adapters.list_adapters() == [] do
            Logger.info("[Prismatic.Application] Initializing default adapters...")
            Prismatic.Adapters.create_sample_adapters()
          end
      end
    end)

    :ok
  end

  defp schedule_post_startup_tasks({:error, reason}) do
    Logger.error("[Prismatic.Application] Failed to start: #{inspect(reason)}")
    :error
  end

  # ==========================================================================
  # Private Functions - IO Safety
  # ==========================================================================

  defp configure_safe_io do
    case :io.put_chars(:standard_error, "") do
      :ok -> :ok
      {:error, :enotconn} -> redirect_to_logger(:enotconn)
      {:error, :ebadf} -> redirect_to_logger(:ebadf)
      {:error, :epipe} -> redirect_to_logger(:epipe)
    end
  rescue
    ArgumentError -> redirect_to_logger(:badarg)
  end

  defp redirect_to_logger(reason) do
    Logger.warning(
      "[Prismatic.Application] stdout/stderr unavailable (#{reason}) - using Logger fallback"
    )

    Logger.configure(
      handle_otp_reports: true,
      handle_sasl_reports: true
    )

    :ok
  end
end
