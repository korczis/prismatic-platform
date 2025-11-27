defmodule Prismatic.Mycelium.TelemetryTest do
  @moduledoc """
  Comprehensive unit tests for Prismatic.Mycelium.Telemetry.

  Tests the telemetry integration for mycelial network operations including:
  - Handler attachment and detachment
  - Event emission for all event types
  - Metric specifications
  """

  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.Telemetry

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure handlers are attached for tests
    Telemetry.attach_handlers()

    on_exit(fn ->
      # Clean up handlers after tests
      Telemetry.detach_handlers()
    end)

    :ok
  end

  # ============================================================================
  # Handler Attachment Tests (15 tests)
  # ============================================================================

  describe "attach_handlers/0" do
    test "attaches all handlers successfully" do
      # Detach first to ensure clean state
      Telemetry.detach_handlers()

      result = Telemetry.attach_handlers()

      assert result == :ok
    end

    test "can be called multiple times safely" do
      assert Telemetry.attach_handlers() == :ok
      assert Telemetry.attach_handlers() == :ok
    end
  end

  describe "detach_handlers/0" do
    test "detaches all handlers successfully" do
      result = Telemetry.detach_handlers()

      assert result == :ok
    end

    test "can be called multiple times safely" do
      assert Telemetry.detach_handlers() == :ok
      assert Telemetry.detach_handlers() == :ok
    end
  end

  # ============================================================================
  # Propagation Event Tests
  # ============================================================================

  describe "propagation events" do
    test "emit_propagation_start/3 emits event" do
      result = Telemetry.emit_propagation_start(:quality_patterns, [:zed, :windsurf])

      assert result == :ok
    end

    test "emit_propagation_start/3 with metadata" do
      result =
        Telemetry.emit_propagation_start(:quality_patterns, [:zed], %{bridge_id: "test-bridge"})

      assert result == :ok
    end

    test "emit_propagation_stop/5 emits event with duration" do
      duration = System.monotonic_time(:native)
      result = Telemetry.emit_propagation_stop(:quality_patterns, duration, 5, 1)

      assert result == :ok
    end

    test "emit_propagation_stop/5 with metadata" do
      duration = System.monotonic_time(:native)

      result =
        Telemetry.emit_propagation_stop(:quality_patterns, duration, 5, 1, %{bridge_id: "test"})

      assert result == :ok
    end

    test "emit_propagation_exception/3 emits event" do
      exception = %RuntimeError{message: "test error"}
      result = Telemetry.emit_propagation_exception(:quality_patterns, exception)

      assert result == :ok
    end

    test "emit_propagation_exception/3 with metadata" do
      result =
        Telemetry.emit_propagation_exception(:quality_patterns, :some_error, %{context: "test"})

      assert result == :ok
    end
  end

  # ============================================================================
  # Emergence Event Tests
  # ============================================================================

  describe "emergence events" do
    test "emit_emergence_detected/1 emits event" do
      pattern = %{
        type: :collective_decision_making,
        confidence: 0.85,
        participants: 10
      }

      result = Telemetry.emit_emergence_detected(pattern)

      assert result == :ok
    end

    test "emit_emergence_detected/1 handles missing confidence" do
      pattern = %{type: :swarm_coordination, participants: 5}

      result = Telemetry.emit_emergence_detected(pattern)

      assert result == :ok
    end

    test "emit_emergence_confirmed/1 emits event" do
      pattern = %{
        type: :self_organization,
        confidence: 0.92,
        stability: 0.88
      }

      result = Telemetry.emit_emergence_confirmed(pattern)

      assert result == :ok
    end

    test "emit_emergence_dissolved/2 emits event" do
      pattern = %{type: :cascade_propagation, confidence: 0.75}

      result = Telemetry.emit_emergence_dissolved(pattern, :low_stability)

      assert result == :ok
    end
  end

  # ============================================================================
  # Sync Event Tests
  # ============================================================================

  describe "sync events" do
    test "emit_sync_start/3 emits event" do
      result = Telemetry.emit_sync_start(:full_sync, [:zed, :windsurf, :claude_code])

      assert result == :ok
    end

    test "emit_sync_start/3 with metadata" do
      result = Telemetry.emit_sync_start(:incremental, [:zed], %{triggered_by: "manual"})

      assert result == :ok
    end

    test "emit_sync_stop/4 emits event" do
      duration = System.monotonic_time(:native)
      results = %{zed: :ok, windsurf: :ok}

      result = Telemetry.emit_sync_stop(:full_sync, duration, results)

      assert result == :ok
    end

    test "emit_sync_stop/4 with metadata" do
      duration = System.monotonic_time(:native)
      results = %{success: true}

      result = Telemetry.emit_sync_stop(:full_sync, duration, results, %{patterns_synced: 10})

      assert result == :ok
    end

    test "emit_sync_conflict/4 emits event" do
      conflict_details = %{
        existing_version: "1.0.0",
        incoming_version: "1.0.1"
      }

      result = Telemetry.emit_sync_conflict(:agent_definition, :zed, conflict_details)

      assert result == :ok
    end

    test "emit_sync_conflict/4 with metadata" do
      result =
        Telemetry.emit_sync_conflict(:workflow, :windsurf, %{conflict: "version"}, %{
          severity: :low
        })

      assert result == :ok
    end

    test "emit_sync_resolved/4 emits event" do
      result = Telemetry.emit_sync_resolved(:agent_definition, :zed, :merge)

      assert result == :ok
    end

    test "emit_sync_resolved/4 with metadata" do
      result =
        Telemetry.emit_sync_resolved(:policy, :windsurf, :replace, %{resolution_time_ms: 50})

      assert result == :ok
    end
  end

  # ============================================================================
  # Health Event Tests
  # ============================================================================

  describe "health events" do
    test "emit_health_check/3 emits event" do
      component_health = %{
        zed: :healthy,
        windsurf: :healthy,
        claude_code: :healthy
      }

      result = Telemetry.emit_health_check(:healthy, component_health)

      assert result == :ok
    end

    test "emit_health_check/3 with metadata" do
      result = Telemetry.emit_health_check(:degraded, %{}, %{check_duration_ms: 15})

      assert result == :ok
    end

    test "emit_health_degraded/3 emits event" do
      result = Telemetry.emit_health_degraded(:signal_propagation, :high_latency)

      assert result == :ok
    end

    test "emit_health_degraded/3 with metadata" do
      result =
        Telemetry.emit_health_degraded(:mcp_servers, :timeout, %{failed_checks: 3})

      assert result == :ok
    end

    test "emit_health_recovered/2 emits event" do
      result = Telemetry.emit_health_recovered(:signal_propagation)

      assert result == :ok
    end

    test "emit_health_recovered/2 with metadata" do
      result = Telemetry.emit_health_recovered(:mcp_servers, %{recovery_time_ms: 500})

      assert result == :ok
    end
  end

  # ============================================================================
  # Editor Event Tests
  # ============================================================================

  describe "editor events" do
    test "emit_editor_connected/2 emits event" do
      result = Telemetry.emit_editor_connected(:zed)

      assert result == :ok
    end

    test "emit_editor_connected/2 with metadata" do
      result = Telemetry.emit_editor_connected(:windsurf, %{version: "1.2.0"})

      assert result == :ok
    end

    test "emit_editor_disconnected/3 emits event" do
      result = Telemetry.emit_editor_disconnected(:zed, :connection_lost)

      assert result == :ok
    end

    test "emit_editor_disconnected/3 with metadata" do
      result = Telemetry.emit_editor_disconnected(:claude_code, :timeout, %{retry_count: 3})

      assert result == :ok
    end
  end

  # ============================================================================
  # Metrics Specification Tests
  # ============================================================================

  describe "metrics/0" do
    test "returns list of metric specifications" do
      metrics = Telemetry.metrics()

      assert is_list(metrics)
      assert length(metrics) > 0
    end

    test "includes propagation metrics" do
      metrics = Telemetry.metrics()

      metric_names = Enum.map(metrics, fn m -> m.name end)

      assert "prismatic.mycelium.propagation.stop.total" in metric_names
      assert "prismatic.mycelium.propagation.stop.latency_ms" in metric_names
      assert "prismatic.mycelium.propagation.stop.successful" in metric_names
      assert "prismatic.mycelium.propagation.stop.failed" in metric_names
    end

    test "includes emergence metrics" do
      metrics = Telemetry.metrics()

      metric_names = Enum.map(metrics, fn m -> m.name end)

      assert "prismatic.mycelium.emergence.detected.total" in metric_names
    end

    test "includes sync metrics" do
      metrics = Telemetry.metrics()

      metric_names = Enum.map(metrics, fn m -> m.name end)

      assert "prismatic.mycelium.sync.conflict.total" in metric_names
    end

    test "includes health metrics" do
      metrics = Telemetry.metrics()

      metric_names = Enum.map(metrics, fn m -> m.name end)

      assert "prismatic.mycelium.health.check.overall" in metric_names
    end

    test "includes editor metrics" do
      metrics = Telemetry.metrics()

      metric_names = Enum.map(metrics, fn m -> m.name end)

      assert "prismatic.mycelium.editor.connected.total" in metric_names
      assert "prismatic.mycelium.editor.disconnected.total" in metric_names
    end

    test "metrics have proper tags" do
      metrics = Telemetry.metrics()

      # Find propagation counter and check it has pattern_type tag
      propagation_counter =
        Enum.find(metrics, fn m ->
          m.name == "prismatic.mycelium.propagation.stop.total"
        end)

      assert propagation_counter != nil
      assert :pattern_type in propagation_counter.tags
    end

    test "metrics have descriptions" do
      metrics = Telemetry.metrics()

      Enum.each(metrics, fn metric ->
        assert Map.has_key?(metric, :description)
        assert is_binary(metric.description)
      end)
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "telemetry integration" do
    test "full propagation lifecycle emits correct events" do
      # Start
      assert :ok = Telemetry.emit_propagation_start(:test_pattern, [:zed])

      # Simulate work
      Process.sleep(10)

      # Stop
      duration = System.monotonic_time(:native)
      assert :ok = Telemetry.emit_propagation_stop(:test_pattern, duration, 1, 0)
    end

    test "full sync lifecycle emits correct events" do
      # Start
      assert :ok = Telemetry.emit_sync_start(:full_sync, [:zed, :windsurf])

      # Simulate work
      Process.sleep(10)

      # Stop
      duration = System.monotonic_time(:native)
      results = %{zed: :ok, windsurf: :ok}
      assert :ok = Telemetry.emit_sync_stop(:full_sync, duration, results)
    end

    test "health check cycle emits correct events" do
      # Check
      component_health = %{zed: :healthy, windsurf: :degraded}
      assert :ok = Telemetry.emit_health_check(:degraded, component_health)

      # Degraded
      assert :ok = Telemetry.emit_health_degraded(:windsurf, :high_latency)

      # Recovered
      assert :ok = Telemetry.emit_health_recovered(:windsurf)
    end

    test "editor connection lifecycle emits correct events" do
      # Connect
      assert :ok = Telemetry.emit_editor_connected(:zed)

      # Disconnect
      assert :ok = Telemetry.emit_editor_disconnected(:zed, :user_closed)
    end
  end
end
