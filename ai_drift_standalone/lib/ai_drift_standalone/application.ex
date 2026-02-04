defmodule AiDriftStandalone.Application do
  @moduledoc """
  The AiDrift Standalone Application.

  This application starts all AI Drift services in standalone mode with real database
  connections, without dependency on the umbrella structure. It includes:

  - Ecto Repo for database connectivity
  - Phoenix PubSub for real-time updates
  - Core drift detection services
  - Governance framework components
  - Web endpoint for API and LiveView
  """

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("[AiDriftStandalone] Starting standalone application...")

    children = [
      # Database connection - using AiDrift.Repo for compatibility
      AiDrift.Repo,

      # Phoenix PubSub for real-time updates
      {Phoenix.PubSub, name: AiDrift.PubSub},

      # Telemetry for monitoring
      AiDriftStandalone.Telemetry,

      # Start AiDrift application with all services
      # This will start all the GenServers defined in AiDrift.Application
      %{
        id: AiDrift.Application,
        start: {AiDrift.Application, :start, [:normal, []]}
      },

      # Web Endpoint (starts last)
      AiDriftStandalone.Endpoint
    ]

    # Note: AiDrift.Application will start all core services
    # These would be started if their GenServer modules existed:
    #
    # - AiDrift.Ingestion.EventProcessor
    # - AiDrift.Core.Baseline
    # - AiDrift.Core.DriftDetection
    # - AiDrift.Core.RiskScore
    # - AiDrift.Alerting.AlertManager
    # - AiDrift.Integrations.WebhookNotifier
    # - AiDrift.Security.MultiTenant
    # - AiDrift.Governance.* modules

    opts = [
      strategy: :one_for_one,
      name: AiDriftStandalone.Supervisor,
      max_restarts: 10,
      max_seconds: 60
    ]

    Logger.info("[AiDriftStandalone] Starting supervision tree with #{length(children)} children")
    result = Supervisor.start_link(children, opts)

    case result do
      {:ok, _pid} ->
        Logger.info("[AiDriftStandalone] Application started successfully on port 4005")
      {:error, reason} ->
        Logger.error("[AiDriftStandalone] Failed to start: #{inspect(reason)}")
    end

    result
  end

  @impl true
  def stop(_state) do
    Logger.info("[AiDriftStandalone] Application shutting down...")
    :ok
  end
end