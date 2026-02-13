defmodule AppAiDrift.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    require Logger

    # Use new ProductGate for application gating
    if not PrismaticKernel.ProductGate.should_start?(:app_ai_drift) do
      mode = PrismaticKernel.ProductGate.mode_description()
      Logger.warning("[AppAiDrift] Skipping AI Drift startup - Running in #{mode}")
      Logger.info("[AppAiDrift] Starting noop supervisor to satisfy OTP Application contract")

      {:ok, pid} =
        Supervisor.start_link([], strategy: :one_for_one, name: AppAiDrift.NoopSupervisor)

      {:ok, pid}
    else
      children = [
        # Database
        AppAiDrift.Repo,

        # PubSub for real-time updates
        {Phoenix.PubSub, name: AppAiDrift.PubSub},

        # Task Supervisor for async processing (event ingestion)
        {Task.Supervisor, name: AppAiDrift.TaskSupervisor},

        # Background job processing
        {Oban, oban_config()},

        # Resilience layer
        AppAiDrift.Resilience.Supervisor,

        # Security services
        {AppAiDrift.Audit.Logger, restart: :permanent, shutdown: 5_000},

        # Analytics subsystem (includes Epistemic Engine)
        AppAiDrift.Analytics.Supervisor,

        # Core services with restart strategies
        {AppAiDrift.Security.MultiTenant, restart: :permanent, shutdown: 5_000},
        {AppAiDrift.Detection.BaselineManager, restart: :permanent, shutdown: 5_000},
        {AppAiDrift.Detection.DriftDetector, restart: :permanent, shutdown: 5_000},
        {AppAiDrift.Ingestion.EventProcessor, restart: :permanent, shutdown: 10_000},
        {AppAiDrift.Risk.RiskScorer, restart: :permanent, shutdown: 5_000},
        {AppAiDrift.Integrations.WebhookNotifier, restart: :permanent, shutdown: 5_000},

        # Governance Framework (GitLab #1396-#1402)
        {AppAiDrift.Governance.DecisionRegistry, restart: :permanent, shutdown: 5_000},
        {AppAiDrift.Governance.IntentClassifier, restart: :permanent, shutdown: 5_000},
        {AppAiDrift.Governance.TimingContext, restart: :permanent, shutdown: 5_000},
        {AppAiDrift.Governance.NarrativeGenerator, restart: :permanent, shutdown: 10_000},
        {AppAiDrift.Governance.NonConclusionRegistry, restart: :permanent, shutdown: 5_000},
        {AppAiDrift.Governance.RiskAccumulation, restart: :permanent, shutdown: 5_000},
        {AppAiDrift.Governance.AlertRouter, restart: :permanent, shutdown: 5_000}
      ]

      opts = [
        strategy: :one_for_one,
        name: AppAiDrift.Supervisor,
        max_restarts: 10,
        max_seconds: 60
      ]

      Supervisor.start_link(children, opts)
    end
  end

  defp oban_config do
    Application.get_env(:app_ai_drift, Oban) ||
      [
        repo: AppAiDrift.Repo,
        plugins: [
          # Prune old jobs
          {Oban.Plugins.Pruner, max_age: 60 * 60 * 24 * 7},
          # Periodic jobs with cron schedule
          {Oban.Plugins.Cron,
           crontab: [
             # TTL cleanup job - runs daily at 2 AM
             {"0 2 * * *", AppAiDrift.Jobs.TTLCleanup},
             # Baseline recomputation - runs every hour
             {"0 * * * *", AppAiDrift.Jobs.BaselineComputer},
             # Partition management - runs monthly on the 1st at 3 AM
             {"0 3 1 * *", AppAiDrift.Jobs.PartitionManager}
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
