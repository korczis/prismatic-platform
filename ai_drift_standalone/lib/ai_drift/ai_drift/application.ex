defmodule AiDrift.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    require Logger

    # Use new ProductGate for application gating
    if not PrismaticKernel.ProductGate.should_start?(:ai_drift) do
      mode = PrismaticKernel.ProductGate.mode_description()
      Logger.warning("[AiDrift] Skipping AI Drift startup - Running in #{mode}")
      Logger.info("[AiDrift] Starting noop supervisor to satisfy OTP Application contract")
      {:ok, pid} = Supervisor.start_link([], strategy: :one_for_one, name: AiDrift.NoopSupervisor)
      {:ok, pid}
    else
      # Initialize rate limiter ETS table
      AiDrift.Ingestion.RateLimiter.init()

      children = [
        # Core processing
        AiDrift.Ingestion.EventProcessor,
        AiDrift.Ingestion.API,
        AiDrift.Detection.DriftDetector,
        AiDrift.Detection.BaselineManager,
        AiDrift.Risk.RiskScorer,
        # Governance framework
        AiDrift.Governance.DecisionRegistry,
        AiDrift.Governance.IntentClassifier,
        AiDrift.Governance.RiskAccumulation,
        AiDrift.Governance.TimingContext,
        AiDrift.Governance.NarrativeGenerator,
        AiDrift.Governance.NonConclusionRegistry,
        AiDrift.Governance.AlertRouter,
        # Integrations
        AiDrift.Integrations.WebhookNotifier,
        AiDrift.Security.MultiTenant
      ]

      opts = [
        strategy: :one_for_one,
        name: AiDrift.Supervisor,
        max_restarts: 10,
        max_seconds: 60
      ]

      Supervisor.start_link(children, opts)
    end
  end
end
