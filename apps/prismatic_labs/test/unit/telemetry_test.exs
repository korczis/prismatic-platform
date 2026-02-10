defmodule PrismaticLabs.TelemetryTest do
  use ExUnit.Case, async: false

  alias PrismaticLabs.Telemetry
  alias PrismaticLabs.TestHelpers

  setup do
    case Process.whereis(Telemetry) do
      nil -> start_supervised!(Telemetry)
      _pid -> :already_running
    end

    :ok
  end

  describe "emit/3" do
    test "emits telemetry event with prefix" do
      {_result, events} =
        TestHelpers.capture_telemetry_events([:prismatic_labs], fn ->
          Telemetry.emit(:session_created, %{count: 1}, %{session_id: "test-123"})
        end)

      session_events =
        Enum.filter(events, fn e -> e.name == [:prismatic_labs, :session_created] end)

      assert length(session_events) == 1
      event = hd(session_events)
      assert event.measurements == %{count: 1}
      assert event.metadata.session_id == "test-123"
    end

    test "emits with default empty metadata" do
      {_result, events} =
        TestHelpers.capture_telemetry_events([:prismatic_labs], fn ->
          Telemetry.emit(:sandbox_created, %{test: true})
        end)

      sandbox_events =
        Enum.filter(events, fn e -> e.name == [:prismatic_labs, :sandbox_created] end)

      assert length(sandbox_events) == 1
    end

    test "emits different event types" do
      event_names = [
        :session_created,
        :session_terminated,
        :execution_completed,
        :resource_warning,
        :sandbox_created,
        :sandbox_terminated,
        :system_metrics
      ]

      for event_name <- event_names do
        {_result, events} =
          TestHelpers.capture_telemetry_events([:prismatic_labs], fn ->
            Telemetry.emit(event_name, %{test: true}, %{source: "test"})
          end)

        matching =
          Enum.filter(events, fn e -> e.name == [:prismatic_labs, event_name] end)

        assert length(matching) >= 1,
               "Expected at least 1 event for #{event_name}, got #{length(matching)}"
      end
    end
  end

  describe "get_metrics/0" do
    test "returns metrics map with expected keys" do
      metrics = Telemetry.get_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :session_count)
      assert Map.has_key?(metrics, :total_executions)
      assert Map.has_key?(metrics, :active_sessions)
      assert Map.has_key?(metrics, :resource_warnings)
      assert Map.has_key?(metrics, :limit_violations)
      assert Map.has_key?(metrics, :uptime_ms)
      assert Map.has_key?(metrics, :last_updated)
    end

    test "returns non-negative numeric values" do
      metrics = Telemetry.get_metrics()

      assert metrics.session_count >= 0
      assert metrics.total_executions >= 0
      assert metrics.active_sessions >= 0
      assert metrics.resource_warnings >= 0
      assert metrics.limit_violations >= 0
      assert metrics.uptime_ms >= 0
    end

    test "returns DateTime for last_updated" do
      metrics = Telemetry.get_metrics()
      assert %DateTime{} = metrics.last_updated
    end
  end

  describe "telemetry event handling" do
    test "handles telemetry_event messages for session_created" do
      # Send internal telemetry event message directly
      send(Telemetry, {:telemetry_event, :session_created, %{count: 1}, %{session_id: "test"}})
      Process.sleep(50)

      metrics = Telemetry.get_metrics()
      assert metrics.session_count >= 1
    end

    test "handles telemetry_event messages for execution_completed" do
      send(
        Telemetry,
        {:telemetry_event, :execution_completed, %{duration_ms: 100}, %{execution_id: "test"}}
      )

      Process.sleep(50)

      metrics = Telemetry.get_metrics()
      assert metrics.total_executions >= 1
    end

    test "handles telemetry_event messages for resource_warning" do
      send(
        Telemetry,
        {:telemetry_event, :resource_warning, %{usage_percentage: 0.85}, %{pid: self()}}
      )

      Process.sleep(50)

      metrics = Telemetry.get_metrics()
      assert metrics.resource_warnings >= 1
    end

    test "handles telemetry_event messages for resource_limit_exceeded" do
      send(
        Telemetry,
        {:telemetry_event, :resource_limit_exceeded, %{usage: 100}, %{pid: self()}}
      )

      Process.sleep(50)

      metrics = Telemetry.get_metrics()
      assert metrics.limit_violations >= 1
    end

    test "handles unknown event name gracefully" do
      send(
        Telemetry,
        {:telemetry_event, :unknown_event, %{}, %{}}
      )

      Process.sleep(50)

      # Should not crash
      metrics = Telemetry.get_metrics()
      assert is_map(metrics)
    end
  end
end
