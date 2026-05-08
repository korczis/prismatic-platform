defmodule Sparkline.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  # In dev/test, billing env vars are typically not configured.
  # Use debug level to avoid noisy errors during local development.
  @dev_or_test Mix.env() in [:dev, :test]

  @impl true
  def start(_type, _args) do
    require Logger

    cond do
      not auto_start_enabled?() ->
        Logger.info(
          "[Sparkline] Skipping auto-start (set START_SPARKLINE=true or " <>
            "config :sparkline, :auto_start, true to enable)"
        )

        Supervisor.start_link([], strategy: :one_for_one, name: Sparkline.Supervisor)

      PrismaticKernel.ProductGate.should_start?(:sparkline) ->
        do_start(nil, nil)

      true ->
        mode = PrismaticKernel.ProductGate.mode_description()
        Logger.warning("[Sparkline] Skipping Sparkline startup - Running in #{mode}")

        Supervisor.start_link([], strategy: :one_for_one, name: Sparkline.Supervisor)
    end
  end

  defp auto_start_enabled? do
    System.get_env("START_SPARKLINE") == "true" or
      Application.get_env(:sparkline, :auto_start, false) == true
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

  defp do_start(_type, _args) do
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
    require Logger

    has_database? = System.get_env("SPARKLINE_DATABASE_URL") != nil

    # Core children that don't need a database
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

      # Start to serve requests, typically the last entry
      SparklineWeb.Endpoint
    ]

    # DB-dependent children: Repo, billing, background jobs
    db_children =
      if has_database? do
        [
          Sparkline.Repo,
          Sparkline.Billing.ProductMappingSeederWorker,
          {Task.Supervisor, name: Sparkline.TaskSupervisor},
          Sparkline.Billing.Telemetry.PaymentMetrics,
          {Task, fn -> validate_payment_system() end},
          Sparkline.Jobs.UsageAggregator,
          Sparkline.Jobs.SubscriptionSync
        ]
      else
        Logger.warning(
          "[Sparkline] No DATABASE_URL configured - starting without database, billing, and sync jobs"
        )

        [
          {Task.Supervisor, name: Sparkline.TaskSupervisor}
        ]
      end

    children = db_children ++ base_children

    opts = [strategy: :one_for_one, name: Sparkline.Supervisor]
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

    # Run startup validation after a short delay to ensure all services are up
    # Using Process.send_after with self-message for non-blocking delay
    Process.send_after(self(), :validate_payment_config, 2000)

    receive do
      :validate_payment_config ->
        case Sparkline.Billing.StartupValidator.validate_configuration() do
          {:ok, config} ->
            Logger.info("✅ Payment system validation passed", config: inspect(config))

          {:error, reason} ->
            if @dev_or_test do
              Logger.debug(
                "Payment system validation skipped (billing not configured in dev/test)",
                reason: inspect(reason)
              )
            else
              Logger.error("Payment system validation failed", reason: inspect(reason))
            end

            # Don't crash the application, but alert operations
            # In production, this could trigger PagerDuty or similar
        end
    after
      3000 ->
        Logger.warning("Payment system validation timeout - proceeding without validation")
    end
  end
end
