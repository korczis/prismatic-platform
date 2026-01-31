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
      children = [
        # Database
        AiDrift.Repo,

        # PubSub for real-time updates
        {Phoenix.PubSub, name: AiDrift.PubSub},

        # Resilience layer
        AiDrift.Resilience.Supervisor,

        # Core services with restart strategies
        {AiDrift.Security.MultiTenant,
         restart: :permanent,
         shutdown: 5_000},

        {AiDrift.Detection.BaselineManager,
         restart: :permanent,
         shutdown: 5_000},

        {AiDrift.Detection.DriftDetector,
         restart: :permanent,
         shutdown: 5_000},

        {AiDrift.Ingestion.EventProcessor,
         restart: :permanent,
         shutdown: 10_000},

        {AiDrift.Risk.RiskScorer,
         restart: :permanent,
         shutdown: 5_000},

        {AiDrift.Integrations.WebhookNotifier,
         restart: :permanent,
         shutdown: 5_000},

        # Governance Framework (GitLab #1396-#1402)
        {AiDrift.Governance.DecisionRegistry,
         restart: :permanent,
         shutdown: 5_000},

        {AiDrift.Governance.IntentClassifier,
         restart: :permanent,
         shutdown: 5_000},

        {AiDrift.Governance.TimingContext,
         restart: :permanent,
         shutdown: 5_000},

        {AiDrift.Governance.NarrativeGenerator,
         restart: :permanent,
         shutdown: 10_000},

        {AiDrift.Governance.NonConclusionRegistry,
         restart: :permanent,
         shutdown: 5_000},

        {AiDrift.Governance.RiskAccumulation,
         restart: :permanent,
         shutdown: 5_000},

        {AiDrift.Governance.AlertRouter,
         restart: :permanent,
         shutdown: 5_000}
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
