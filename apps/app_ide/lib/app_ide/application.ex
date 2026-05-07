defmodule AppIde.Application do
  @moduledoc false

  use Application

  require Logger

  @impl true
  @spec start(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start(_type, _args) do
    if not PrismaticKernel.ProductGate.should_start?(:app_ide) do
      mode = PrismaticKernel.ProductGate.mode_description()
      Logger.warning("[AppIde] Skipping IDE startup - Running in #{mode}")
      Logger.info("[AppIde] Starting noop supervisor to satisfy OTP Application contract")

      Supervisor.start_link([], strategy: :one_for_one, name: AppIde.NoopSupervisor)
    else
      children = [
        # PubSub for real-time updates between IDE sessions
        {Phoenix.PubSub, name: AppIde.PubSub},

        # Session registry - tracks active IDE sessions
        # MUST start before Telemetry.Supervisor — the periodic poller calls
        # measure_running_jobs/0 which iterates the session ETS table.
        {AppIde.Session.Registry, []},

        # Job supervisor - manages execution of IDE commands
        {AppIde.Jobs.Supervisor, []},

        # Telemetry supervisor (depends on Session.Registry + Jobs.Registry)
        AppIde.Telemetry.Supervisor,

        # Claude Code relay infrastructure
        {AppIde.Claude.ProcessManager, []},
        {AppIde.Claude.Relay, []},

        # AIAD Command Center - dynamic discovery and hot-reload
        # AIAD Command Center - dynamic discovery and hot-reload
        AppIde.AIAD.Registry,
        AppIde.AIAD.QualityDNA,
        AppIde.AIAD.Watcher,

        # Git Integration
        AppIde.Git.Server,

        # Audit logger - records all operations
        {AppIde.Telemetry.AuditLogger, []},

        # Web endpoint - must be last
        AppIdeWeb.Endpoint
      ]

      opts = [
        strategy: :one_for_one,
        name: AppIde.Supervisor,
        max_restarts: 10,
        max_seconds: 60
      ]

      Supervisor.start_link(children, opts)
    end
  end

  @impl true
  @spec config_change(term(), term(), term()) :: :ok
  def config_change(changed, _new, removed) do
    AppIdeWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
