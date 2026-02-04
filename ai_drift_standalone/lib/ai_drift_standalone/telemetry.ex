defmodule AiDriftStandalone.Telemetry do
  @moduledoc """
  Telemetry supervisor for AI Drift Standalone application.

  Collects and reports metrics for monitoring application health and performance.
  """

  use Supervisor
  import Telemetry.Metrics

  def start_link(arg) do
    Supervisor.start_link(__MODULE__, arg, name: __MODULE__)
  end

  @impl true
  def init(_arg) do
    children = [
      # Telemetry poller for periodic measurements
      {:telemetry_poller,
       measurements: periodic_measurements(),
       period: 10_000,
       name: AiDriftStandalone.TelemetryPoller}
      # Add reporters as needed (e.g., Prometheus, StatsD)
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  def metrics do
    [
      # Phoenix Metrics
      summary("phoenix.endpoint.start.system_time",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.endpoint.stop.duration",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.router_dispatch.start.system_time",
        tags: [:route],
        unit: {:native, :millisecond}
      ),
      summary("phoenix.router_dispatch.stop.duration",
        tags: [:route],
        unit: {:native, :millisecond}
      ),

      # Database Metrics
      summary("ai_drift_standalone.repo.query.total_time",
        unit: {:native, :millisecond},
        description: "The sum of the total time spent executing queries"
      ),
      summary("ai_drift_standalone.repo.query.decode_time",
        unit: {:native, :millisecond},
        description: "The time spent decoding query results"
      ),
      summary("ai_drift_standalone.repo.query.query_time",
        unit: {:native, :millisecond},
        description: "The time spent executing the query"
      ),
      summary("ai_drift_standalone.repo.query.queue_time",
        unit: {:native, :millisecond},
        description: "The time spent waiting for a database connection"
      ),
      summary("ai_drift_standalone.repo.query.idle_time",
        unit: {:native, :millisecond},
        description: "The time the connection was idle before executing the query"
      ),

      # AI Drift Specific Metrics
      counter("ai_drift.events.processed",
        description: "Number of events processed",
        tags: [:event_type]
      ),
      counter("ai_drift.drift.detected",
        description: "Number of drifts detected",
        tags: [:severity, :drift_type]
      ),
      counter("ai_drift.alerts.generated",
        description: "Number of alerts generated",
        tags: [:severity, :alert_type]
      ),
      summary("ai_drift.detection.duration",
        unit: {:native, :millisecond},
        description: "Time taken to detect drift"
      ),
      summary("ai_drift.baseline.computation_time",
        unit: {:native, :millisecond},
        description: "Time taken to compute baselines"
      ),
      last_value("ai_drift.risk_score.current",
        description: "Current risk score",
        tags: [:organization_id]
      ),

      # Governance Metrics
      counter("ai_drift.governance.decisions",
        description: "Number of decisions recorded",
        tags: [:decision_type, :intent]
      ),
      counter("ai_drift.governance.non_conclusions",
        description: "Number of non-conclusions recorded",
        tags: [:reason]
      ),
      summary("ai_drift.governance.narrative.generation_time",
        unit: {:native, :millisecond},
        description: "Time taken to generate narratives"
      ),

      # VM Metrics
      summary("vm.memory.total",
        unit: {:byte, :megabyte}
      ),
      summary("vm.memory.processes",
        unit: {:byte, :megabyte}
      ),
      summary("vm.memory.processes_used",
        unit: {:byte, :megabyte}
      ),
      summary("vm.memory.system",
        unit: {:byte, :megabyte}
      ),
      last_value("vm.total_run_queue_lengths.total"),
      last_value("vm.total_run_queue_lengths.cpu")
    ]
  end

  defp periodic_measurements do
    [
      # Add custom periodic measurements here
      {AiDriftStandalone.Telemetry.Measurements, :dispatch_metrics, []}
    ]
  end
end

defmodule AiDriftStandalone.Telemetry.Measurements do
  @moduledoc """
  Custom telemetry measurements for AI Drift Standalone.
  """

  def dispatch_metrics do
    # Dispatch VM metrics
    :telemetry.execute(
      [:vm, :memory],
      %{
        total: :erlang.memory(:total),
        processes: :erlang.memory(:processes),
        processes_used: :erlang.memory(:processes_used),
        system: :erlang.memory(:system),
        binary: :erlang.memory(:binary),
        ets: :erlang.memory(:ets)
      },
      %{}
    )

    :telemetry.execute(
      [:vm, :total_run_queue_lengths],
      %{
        total: :erlang.statistics(:total_run_queue_lengths),
        cpu: :erlang.system_info(:schedulers_online)
      },
      %{}
    )
  end
end