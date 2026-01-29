defmodule Sparkline.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    require Logger

    # Skip Sparkline entirely in HAWKEYE mode
    if System.get_env("PRISMATIC_MODE") == "hawkeye" do
      Logger.info("[Sparkline] Skipping in HAWKEYE mode - not needed")
      {:ok, self()}
      # UI Preview mode - only endpoint, no database
    else
      if System.get_env("UI_PREVIEW") == "true" do
        Logger.info("[Sparkline] UI PREVIEW MODE - Starting minimal server for landing page")
        start_ui_preview()
      else
        start_sparkline()
      end
    end
  end

  defp start_ui_preview do
    children = [
      # Minimal infrastructure for static HTML
      SparklineWeb.Telemetry,
      {Phoenix.PubSub, name: Sparkline.PubSub},

      # HTTP server for landing page
      SparklineWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: Sparkline.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp start_sparkline do
    # Build children list conditionally
    base_children = [
      # Core Infrastructure
      SparklineWeb.Telemetry,
      {DNSCluster, query: Application.get_env(:sparkline, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Sparkline.PubSub},

      # Process Registry
      {Registry, keys: :unique, name: Sparkline.Registry},
      {Registry, keys: :duplicate, name: Sparkline.PubSubRegistry},

      # Dynamic Supervisors
      {DynamicSupervisor, strategy: :one_for_one, name: Sparkline.AnalysisSupervisor},
      {DynamicSupervisor, strategy: :one_for_one, name: Sparkline.WorkerSupervisor},

      # Feature Flags & Monitoring (Production Deployment)
      Sparkline.FeatureFlags,
      Sparkline.Telemetry.VisionReporter,

      # Risk Assessment System (Production-ready Performance Infrastructure)
      Sparkline.Perimeter.Risk.EvidenceCache,
      Sparkline.Perimeter.Risk.Performance,
      Sparkline.Perimeter.Risk.WorkerPool,

      # Continuous Monitoring System
      Sparkline.Perimeter.Monitoring.Supervisor,

      # Core Services
      Sparkline.Services.HealthCheck,
      Sparkline.Services.Telemetry,

      # Rate Limiters
      Sparkline.Auth.RateLimiter,
      Sparkline.Auth.TechnicalRejectRateLimiter,

      # HTTP Client for Image Ingestion
      {Finch, name: SparklineFinch},

      # Background Jobs
      Sparkline.Jobs.UsageAggregator,
      Sparkline.Jobs.SubscriptionSync,

      # Start to serve requests, typically the last entry
      SparklineWeb.Endpoint
    ]

    # Build the complete children list:
    # 1. Repo first (database connection)
    # 2. ProductMappingSeederWorker AFTER Repo (needs database)
    # 3. Payment system components
    # 4. All other children
    children =
      [
        Sparkline.Repo,
        # Product mapping seeder - MUST come after Repo to ensure database is ready
        Sparkline.Billing.ProductMappingSeederWorker,
        # Payment system monitoring and validation
        {Task.Supervisor, name: Sparkline.TaskSupervisor},
        Sparkline.Billing.Telemetry.PaymentMetrics,
        # Startup validator runs after all critical components are ready
        {Task, fn -> validate_payment_system() end}
      ] ++ base_children

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Sparkline.Supervisor]

    # Start the supervisor - no more Task.start needed!
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    SparklineWeb.Endpoint.config_change(changed, removed)
    :ok
  end

  # Oban configuration

  # Payment system validation
  defp validate_payment_system do
    require Logger

    # Run startup validation asynchronously to avoid blocking application start
    :ok = schedule_startup_validation()

    # Return early to not block application startup
    :ok
  end

  defp schedule_startup_validation do
    # Schedule validation to run after services are up, without blocking
    Task.start(fn ->
      # Wait for services to be ready
      :timer.sleep(2000)
      validate_startup()
    end)
    :ok
  end

  defp validate_startup do
    require Logger

    case Sparkline.Billing.StartupValidator.validate_configuration() do
      {:ok, config} ->
        Logger.info("✅ Payment system validation passed", config: inspect(config))

      {:error, reason} ->
        Logger.error("❌ Payment system validation failed", reason: inspect(reason))
        # Don't crash the application, but alert operations
        # In production, this could trigger PagerDuty or similar
    end
  end
end
