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

        # Background job processing
        {Oban, oban_config()},

        # Resilience layer
        AiDrift.Resilience.Supervisor,

        # Security services
        {AiDrift.Audit.Logger, restart: :permanent, shutdown: 5_000},

        # Analytics subsystem (includes Epistemic Engine)
        AiDrift.Analytics.Supervisor,

        # Core services with restart strategies
        {AiDrift.Security.MultiTenant, restart: :permanent, shutdown: 5_000},
        {AiDrift.Detection.BaselineManager, restart: :permanent, shutdown: 5_000},
        {AiDrift.Detection.DriftDetector, restart: :permanent, shutdown: 5_000},
        {AiDrift.Ingestion.EventProcessor, restart: :permanent, shutdown: 10_000},
        {AiDrift.Risk.RiskScorer, restart: :permanent, shutdown: 5_000},
        {AiDrift.Integrations.WebhookNotifier, restart: :permanent, shutdown: 5_000},

        # Governance Framework (GitLab #1396-#1402)
        {AiDrift.Governance.DecisionRegistry, restart: :permanent, shutdown: 5_000},
        {AiDrift.Governance.IntentClassifier, restart: :permanent, shutdown: 5_000},
        {AiDrift.Governance.TimingContext, restart: :permanent, shutdown: 5_000},
        {AiDrift.Governance.NarrativeGenerator, restart: :permanent, shutdown: 10_000},
        {AiDrift.Governance.NonConclusionRegistry, restart: :permanent, shutdown: 5_000},
        {AiDrift.Governance.RiskAccumulation, restart: :permanent, shutdown: 5_000},
        {AiDrift.Governance.AlertRouter, restart: :permanent, shutdown: 5_000}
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

  defp oban_config do
    Application.get_env(:ai_drift, Oban) ||
      [
        repo: AiDrift.Repo,
        plugins: [
          # Prune old jobs
          {Oban.Plugins.Pruner, max_age: 60 * 60 * 24 * 7},
          # Periodic jobs with cron schedule
          {Oban.Plugins.Cron,
           crontab: [
             # TTL cleanup job - runs daily at 2 AM
             {"0 2 * * *", AiDrift.Jobs.TTLCleanup},
             # Baseline recomputation - runs every hour
             {"0 * * * *", AiDrift.Jobs.BaselineComputer},
             # Partition management - runs monthly on the 1st at 3 AM
             {"0 3 1 * *", AiDrift.Jobs.PartitionManager}
           ]}
        ],
        queues: [
          default: 10,
          maintenance: 5,
          critical: 20
        ]
      ]
  end
end
