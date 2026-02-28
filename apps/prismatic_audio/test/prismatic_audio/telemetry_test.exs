defmodule PrismaticAudio.TelemetryTest do
  use ExUnit.Case, async: true

  test "telemetry supervisor is running" do
    # The telemetry supervisor is started by the application
    pid = Process.whereis(PrismaticAudio.Telemetry)
    assert is_pid(pid)
    assert Process.alive?(pid)
  end

  test "dispatches system metrics" do
    # Attach test handlers for VM metrics
    :ok =
      :telemetry.attach(
        "test-vm-memory",
        [:prismatic_audio, :vm, :memory],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

    :ok =
      :telemetry.attach(
        "test-vm-system",
        [:prismatic_audio, :vm, :system],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

    # Call the actual function that exists
    PrismaticAudio.Telemetry.dispatch_system_metrics()

    # Should receive memory metrics
    assert_receive {:telemetry_event, [:prismatic_audio, :vm, :memory], measurements, _metadata}
    assert is_integer(measurements.total)
    assert measurements.total > 0
    assert is_integer(measurements.processes)

    # Should receive system metrics
    assert_receive {:telemetry_event, [:prismatic_audio, :vm, :system], measurements, _metadata}
    assert is_integer(measurements.process_count)
    assert measurements.process_count > 0

    :telemetry.detach("test-vm-memory")
    :telemetry.detach("test-vm-system")
  end
end
