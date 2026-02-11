defmodule AppIde.Telemetry.Supervisor do
  @moduledoc """
  Telemetry supervision tree for AppIde.

  Manages telemetry polling and metric collection for the IDE application.
  """

  use Supervisor

  import Telemetry.Metrics

  @spec start_link(term()) :: Supervisor.on_start()
  def start_link(arg) do
    Supervisor.start_link(__MODULE__, arg, name: __MODULE__)
  end

  @impl true
  @spec init(term()) :: {:ok, {Supervisor.sup_flags(), [Supervisor.child_spec()]}}
  def init(_arg) do
    children = [
      {:telemetry_poller, measurements: periodic_measurements(), period: 10_000}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Returns the list of telemetry metrics tracked by AppIde.
  """
  @spec metrics() :: [Telemetry.Metrics.t()]
  def metrics do
    [
      # Session metrics
      summary("app_ide.session.created.count"),
      summary("app_ide.session.destroyed.count"),
      summary("app_ide.session.expired.count"),

      # Job metrics
      summary("app_ide.job.registered.count"),
      summary("app_ide.job.status_changed.count"),
      counter("app_ide.job.registered.count",
        tags: [:type]
      ),

      # Audit metrics
      counter("app_ide.audit.event.count",
        tags: [:action]
      ),

      # LiveView metrics
      summary("phoenix.live_view.mount.stop.duration",
        unit: {:native, :millisecond},
        tags: [:view]
      ),
      summary("phoenix.live_view.handle_event.stop.duration",
        unit: {:native, :millisecond},
        tags: [:event]
      )
    ]
  end

  defp periodic_measurements do
    [
      {__MODULE__, :measure_active_sessions, []},
      {__MODULE__, :measure_running_jobs, []}
    ]
  end

  @doc false
  @spec measure_active_sessions() :: :ok
  def measure_active_sessions do
    count = AppIde.Session.Registry.active_count()

    :telemetry.execute(
      [:app_ide, :sessions, :active],
      %{count: count},
      %{}
    )
  end

  @doc false
  @spec measure_running_jobs() :: :ok
  def measure_running_jobs do
    # Count all running jobs across all sessions
    sessions = AppIde.Session.Registry.list_sessions()

    total_running =
      Enum.reduce(sessions, 0, fn session, acc ->
        acc + AppIde.Jobs.Registry.running_count(session.id)
      end)

    :telemetry.execute(
      [:app_ide, :jobs, :running],
      %{count: total_running},
      %{}
    )
  end
end
