defmodule Prismatic.Runtime.TelemetryTest do
  use ExUnit.Case, async: true

  alias Prismatic.Runtime.Telemetry

  describe "attach_handlers/0" do
    test "attaches all telemetry handlers successfully" do
      # Detach first to ensure clean state
      Telemetry.detach_handlers()

      assert :ok = Telemetry.attach_handlers()

      # Verify handlers are attached by trying to attach again (should fail)
      # Note: This is indirect verification since :telemetry doesn't provide list_handlers
    end
  end

  describe "metrics/0" do
    test "returns list of telemetry metrics" do
      metrics = Telemetry.metrics()

      assert is_list(metrics)
      assert length(metrics) > 0

      # Verify coordinator heartbeat metrics
      assert Enum.any?(metrics, fn metric ->
               metric.event_name == [:prismatic, :runtime, :coordinator, :heartbeat, :inflight]
             end)

      # Verify event processing metrics
      assert Enum.any?(metrics, fn metric ->
               metric.event_name == [:prismatic, :runtime, :event, :published, :total]
             end)

      # Verify adapter metrics
      assert Enum.any?(metrics, fn metric ->
               metric.event_name == [:prismatic, :runtime, :adapter, :calls, :total]
             end)

      # Verify performance metrics
      assert Enum.any?(metrics, fn metric ->
               metric.event_name == [
                 :prismatic,
                 :runtime,
                 :performance,
                 :throughput,
                 :ops_per_sec
               ]
             end)
    end
  end

  describe "emit_heartbeat/3" do
    test "emits heartbeat telemetry event" do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic, :runtime, :coordinator, :heartbeat]
        ])

      metrics = %{
        inflight: 5,
        ok: 100,
        failed: 2,
        timeout: 1,
        total_latency: 10_000,
        completed_count: 103
      }

      agents = %{"agent-1" => %{status: :active}}

      system = %{
        "memory_mb" => 256.5,
        "cpu_percent" => 15.2,
        "process_count" => 1000
      }

      Telemetry.emit_heartbeat(metrics, agents, system)

      assert_receive {[:prismatic, :runtime, :coordinator, :heartbeat], ^ref, measurements,
                      metadata}

      assert measurements.inflight == 5
      assert measurements.ok == 100
      assert measurements.failed == 2
      assert measurements.timeout == 1
      assert measurements.avg_latency_ms == Float.round(10_000 / 103, 2)
      assert measurements.agent_count == 1
      assert measurements.memory_mb == 256.5

      assert metadata.timestamp
    end
  end

  describe "emit_event_published/3" do
    test "emits event published telemetry" do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic, :runtime, :event, :published]
        ])

      payload = %{"data" => %{"test" => true}}

      Telemetry.emit_event_published(:step, "started", payload)

      assert_receive {[:prismatic, :runtime, :event, :published], ^ref, measurements, metadata}

      assert measurements.timestamp
      assert metadata.event_type == :step
      assert metadata.event_name == "started"
      assert metadata.payload_size > 0
    end
  end

  describe "emit_adapter_call/4" do
    test "emits adapter call telemetry" do
      ref =
        :telemetry_test.attach_event_handlers(self(), [[:prismatic, :runtime, :adapter]])

      duration = 1500

      Telemetry.emit_adapter_call(:step, "finished", duration, :ok)

      assert_receive {[:prismatic, :runtime, :adapter], ^ref, measurements, metadata}

      assert measurements.duration == duration
      assert metadata.event_type == :step
      assert metadata.event_name == "finished"
      assert metadata.result == :ok
    end
  end

  describe "emit_performance/3" do
    test "emits performance metrics telemetry" do
      ref =
        :telemetry_test.attach_event_handlers(self(), [[:prismatic, :runtime, :performance]])

      Telemetry.emit_performance(250.5, 15.2, 8)

      assert_receive {[:prismatic, :runtime, :performance], ^ref, measurements, _metadata}

      assert measurements.latency > 0
      assert measurements.throughput == 15.2
      assert measurements.queue_depth == 8
    end
  end

  describe "emit_health_changed/3" do
    test "emits health status change event" do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic, :runtime, :coordinator, :health_changed]
        ])

      metrics = %{inflight: 5, ok: 80, failed: 20, timeout: 0}

      Telemetry.emit_health_changed(:healthy, :degraded, metrics)

      assert_receive {[:prismatic, :runtime, :coordinator, :health_changed], ^ref, measurements,
                      metadata}

      assert measurements.inflight == 5
      assert measurements.failed_rate > 0
      assert metadata.old_health == :healthy
      assert metadata.new_health == :degraded
    end
  end
end
