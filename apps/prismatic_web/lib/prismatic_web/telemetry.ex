defmodule PrismaticWeb.Telemetry do
  @moduledoc """
  Telemetry setup and configuration for PrismaticWeb application.

  Handles metrics collection, monitoring, and observability features
  including Phoenix telemetry events and custom application metrics.
  """

  use Supervisor

  import Telemetry.Metrics

  def start_link(arg) do
    Supervisor.start_link(__MODULE__, arg, name: __MODULE__)
  end

  @impl true
  def init(_arg) do
    children = [
      # Telemetry poller will execute the given period measurements
      # every 10_000ms. Learn more here: https://hexdocs.pm/telemetry_metrics
      {:telemetry_poller, measurements: periodic_measurements(), period: 10_000}
      # Add reporters as children of your supervision tree.
      # {Telemetry.Metrics.ConsoleReporter, metrics: metrics()}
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
        unit: {:native, :millisecond}
      ),
      summary("phoenix.router_dispatch.exception.duration",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.router_dispatch.stop.duration",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.socket_connected.duration",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.channel_join.duration",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.channel_handled_in.duration",
        unit: {:native, :millisecond}
      ),

      # Database Metrics
      summary("prismatic.repo.query.total_time",
        unit: {:native, :millisecond}
      ),
      summary("prismatic.repo.query.decode_time",
        unit: {:native, :millisecond}
      ),
      summary("prismatic.repo.query.query_time",
        unit: {:native, :millisecond}
      ),
      summary("prismatic.repo.query.queue_time",
        unit: {:native, :millisecond}
      ),
      summary("prismatic.repo.query.idle_time",
        unit: {:native, :millisecond}
      ),

      # VM Metrics
      summary("vm.memory.total", unit: {:byte, :kilobyte}),
      summary("vm.total_run_queue_lengths.total"),
      summary("vm.total_run_queue_lengths.cpu"),
      summary("vm.total_run_queue_lengths.io"),

      # Ops Suite Metrics
      counter("ops.operations.created.total"),
      counter("ops.operations.updated.total"),
      counter("ops.operations.deleted.total"),
      counter("ops.playbooks.created.total"),
      counter("ops.playbooks.executed.total"),
      counter("ops.playbooks.failed.total"),
      counter("ops.executions.started.total"),
      counter("ops.executions.completed.total"),
      counter("ops.executions.failed.total"),
      counter("ops.metrics.recorded.total"),
      summary("ops.execution.duration", unit: :millisecond),
      summary("ops.playbook.execution_time", unit: :millisecond),
      distribution("ops.operations.by_taxonomy", buckets: [1, 5, 10, 25, 50, 100]),
      distribution("ops.operations.by_classification", buckets: [1, 5, 10, 25, 50, 100]),

      # Apps Registry Metrics
      counter("apps.registry.app_registered.total"),
      counter("apps.registry.app_updated.total"),
      counter("apps.registry.app_deleted.total"),
      counter("apps.registry.health_check_performed.total"),
      counter("apps.registry.metrics_updated.total"),
      counter("apps.registry.usage_recorded.total"),
      counter("apps.registry.apps_listed.total"),
      counter("apps.registry.cache_miss.total"),
      summary("apps.registry.response_time", unit: :millisecond),
      summary("apps.registry.cache_hit_rate", unit: :percent),
      distribution("apps.registry.by_capability", buckets: [1, 5, 10, 25, 50, 100]),
      distribution("apps.registry.by_classification", buckets: [1, 5, 10, 25, 50, 100]),
      distribution("apps.registry.usage_distribution", buckets: [1, 10, 50, 100, 500, 1000])
    ]
  end

  defp periodic_measurements do
    [
      # A module, function and arguments to be invoked periodically.
      # This function must call :telemetry.execute/3 and a metric must be added above.
      # {PrismaticWeb, :count_users, []}
    ]
  end
end
