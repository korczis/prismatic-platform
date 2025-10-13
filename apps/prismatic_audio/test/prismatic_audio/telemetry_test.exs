defmodule PrismaticAudio.TelemetryTest do
  use ExUnit.Case, async: true

  test "telemetry supervisor is running" do
    # The telemetry supervisor is started by the application
    pid = Process.whereis(PrismaticAudio.Telemetry)
    assert is_pid(pid)
    assert Process.alive?(pid)
  end

  test "dispatches health metrics" do
    # Attach test handler
    :ok =
      :telemetry.attach(
        "test-health",
        [:prismatic_audio, :health],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

    PrismaticAudio.Telemetry.dispatch_health_metrics()

    assert_receive {:telemetry_event, [:prismatic_audio, :health], measurements, metadata}
    assert is_integer(measurements.uptime_ms)
    assert measurements.uptime_ms >= 0
    assert metadata.status == :ok

    :telemetry.detach("test-health")
  end
end
