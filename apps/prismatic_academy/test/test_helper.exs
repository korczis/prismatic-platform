# Start ExUnit with configuration for comprehensive testing
ExUnit.start(
  capture_log: true,
  max_failures: :infinity,
  exclude: [
    :skip,
    :pending,
    :stress  # Exclude stress tests by default
  ],
  include: [
    :integration,
    :property,
    :performance
  ]
)

# Start the Academy app to ensure all processes are running
case Application.ensure_all_started(:prismatic_academy) do
  {:ok, _apps} -> :ok
  {:error, {:already_started, :prismatic_academy}} -> :ok
  {:error, reason} ->
    IO.puts("Warning: Failed to start Academy app: #{inspect(reason)}")
end

# Set up Ecto sandbox for test isolation
Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, :manual)

# Load test support files
Code.require_file("support/test_helpers.ex", __DIR__)
Code.require_file("support/factory.ex", __DIR__)
Code.require_file("support/case_test.ex", __DIR__)

# Verify NO MERCY compliance at test suite startup
PrismaticAcademy.TestHelpers.assert_no_mercy_compliance()

# Set up telemetry for test metrics
:telemetry.attach_many(
  "academy-test-telemetry",
  [
    [:prismatic_academy, :session, :created],
    [:prismatic_academy, :session, :completed],
    [:prismatic_academy, :evidence, :recorded],
    [:prismatic_academy, :progress, :updated]
  ],
  &PrismaticAcademy.TestTelemetryHandler.handle_event/4,
  %{test_run_id: System.system_time(:millisecond)}
)

# Define test telemetry handler
defmodule PrismaticAcademy.TestTelemetryHandler do
  @moduledoc """
  Telemetry handler for Academy test metrics collection.
  """

  def handle_event([:prismatic_academy | _] = event, measurements, metadata, config) do
    # Store test metrics for analysis
    test_run_id = config.test_run_id

    :ets.insert_new(:academy_test_metrics, {
      {test_run_id, event, System.system_time(:millisecond)},
      %{measurements: measurements, metadata: metadata}
    })
  rescue
    # If ETS table doesn't exist, create it
    _error ->
      :ets.new(:academy_test_metrics, [:named_table, :public, :duplicate_bag])
      # Retry the insert
      :ets.insert(:academy_test_metrics, {
        {config.test_run_id, event, System.system_time(:millisecond)},
        %{measurements: measurements, metadata: metadata}
      })
  end
end

# Graceful cleanup on exit
ExUnit.after_suite(fn _results ->
  # Clean up test telemetry
  :telemetry.detach("academy-test-telemetry")

  # Clean up test metrics ETS table
  if :ets.whereis(:academy_test_metrics) != :undefined do
    :ets.delete(:academy_test_metrics)
  end

  :ok
end)
