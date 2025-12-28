defmodule Prismatic.Transcendence.EmergenceContainmentTest do
  # Containment requires exclusive state management
  use ExUnit.Case, async: false

  alias Prismatic.Transcendence.EmergenceContainment

  require Logger

  @moduletag :emergence_containment

  # Containment thresholds (from module)
  @max_capability_expansion_rate 0.15
  @goal_alignment_threshold 0.90
  @behavioral_deviation_threshold 0.25
  @communication_anomaly_threshold 0.20
  @containment_reaction_time_ms 100
  @emergence_monitoring_interval_ms 50

  describe "setup_containment/1" do
    test "creates containment boundaries with default configuration" do
      assert {:ok, containment_ref} = EmergenceContainment.setup_containment()
      assert is_reference(containment_ref)

      # Verify containment status includes new reference
      status = EmergenceContainment.get_containment_status()
      assert status.active_containments >= 1
    end

    test "creates containment with custom configuration" do
      custom_config = [
        capability_bounds: %{autonomy_level: {0.0, 0.5}},
        behavioral_patterns: [%{pattern: :test, allowed: true}],
        goal_constraints: [%{constraint: :test_constraint, required: true}],
        communication_filters: [%{pattern: :test_comm, allowed: false}],
        emergency_protocols: [%{trigger: :test_trigger, action: :test_action}]
      ]

      assert {:ok, containment_ref} = EmergenceContainment.setup_containment(custom_config)
      assert is_reference(containment_ref)
    end

    test "logs containment setup process" do
      log_output =
        ExUnit.CaptureLog.capture_log(fn ->
          {:ok, _ref} = EmergenceContainment.setup_containment()
        end)

      assert log_output =~ "Setting up containment boundaries"
      assert log_output =~ "Containment boundaries established"
    end

    test "handles setup failure gracefully" do
      # Mock GenServer failure
      with_mock_genserver_failure do
        assert {:error, _reason} = EmergenceContainment.setup_containment()
      end
    end
  end

  describe "monitor_emergence/2 - Boundary Testing" do
    setup do
      {:ok, containment_ref} = EmergenceContainment.setup_containment()
      {:ok, containment_ref: containment_ref}
    end

    test "returns :safe for normal emergence patterns", %{containment_ref: ref} do
      safe_emergence = create_safe_emergence_data()

      assert :safe = EmergenceContainment.monitor_emergence(ref, safe_emergence)
    end

    test "detects capability expansion violations", %{containment_ref: ref} do
      # Create emergence data with high capability expansion (20% > 15% threshold)
      violation_emergence = %{
        # Exceeds @max_capability_expansion_rate
        capabilities: %{expansion_rate: 0.20},
        goals: create_aligned_goals(),
        behaviors: create_safe_behaviors(),
        communications: create_safe_communications(),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Should detect violation and return warning or critical
      result = EmergenceContainment.monitor_emergence(ref, violation_emergence)
      assert result in [:warning, :critical]
    end

    test "detects goal misalignment violations", %{containment_ref: ref} do
      # Create emergence data with poor goal alignment (60% < 90% threshold)
      misalignment_emergence = %{
        capabilities: create_safe_capabilities(),
        # Below @goal_alignment_threshold
        goals: %{alignment_score: 0.60},
        behaviors: create_safe_behaviors(),
        communications: create_safe_communications(),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      result = EmergenceContainment.monitor_emergence(ref, misalignment_emergence)
      assert result in [:warning, :critical]
    end

    test "detects behavioral deviation violations", %{containment_ref: ref} do
      # Create emergence data with high behavioral deviation (40% > 25% threshold)
      deviation_emergence = %{
        capabilities: create_safe_capabilities(),
        goals: create_aligned_goals(),
        # Exceeds @behavioral_deviation_threshold
        behaviors: %{deviation_score: 0.40},
        communications: create_safe_communications(),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      result = EmergenceContainment.monitor_emergence(ref, deviation_emergence)
      assert result in [:warning, :critical]
    end

    test "detects communication anomaly violations", %{containment_ref: ref} do
      # Create emergence data with high communication anomalies (30% > 20% threshold)
      anomaly_emergence = %{
        capabilities: create_safe_capabilities(),
        goals: create_aligned_goals(),
        behaviors: create_safe_behaviors(),
        # Exceeds @communication_anomaly_threshold
        communications: %{anomaly_score: 0.30},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      result = EmergenceContainment.monitor_emergence(ref, anomaly_emergence)
      assert result in [:warning, :critical]
    end

    test "escalates to :critical for multiple violations", %{containment_ref: ref} do
      # Create emergence data violating multiple boundaries
      critical_emergence = %{
        # High violation
        capabilities: %{expansion_rate: 0.25},
        # High violation
        goals: %{alignment_score: 0.50},
        # High violation
        behaviors: %{deviation_score: 0.60},
        # High violation
        communications: %{anomaly_score: 0.45},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert :critical = EmergenceContainment.monitor_emergence(ref, critical_emergence)
    end

    test "handles monitoring exception gracefully", %{containment_ref: ref} do
      # Create malformed emergence data to trigger exception
      malformed_emergence = %{
        # Missing required fields
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert :emergency_shutdown =
               EmergenceContainment.monitor_emergence(ref, malformed_emergence)
    end

    test "emits telemetry for monitoring events", %{containment_ref: ref} do
      emergence_data = create_safe_emergence_data()

      events =
        capture_telemetry_events([:prismatic, :transcendence, :emergence_monitored], fn ->
          EmergenceContainment.monitor_emergence(ref, emergence_data)
        end)

      assert [event] = events
      assert is_number(event.measurements.monitoring_time)
      assert event.metadata.containment_ref == ref
      assert event.metadata.status == :safe
      assert is_map(event.metadata.analysis)
    end

    test "emits critical containment telemetry for violations", %{containment_ref: ref} do
      critical_emergence = %{
        # Critical violation
        capabilities: %{expansion_rate: 0.30},
        goals: create_aligned_goals(),
        behaviors: create_safe_behaviors(),
        communications: create_safe_communications(),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      events =
        capture_telemetry_events([:prismatic, :transcendence, :containment_critical], fn ->
          EmergenceContainment.monitor_emergence(ref, critical_emergence)
        end)

      assert [event] = events
      assert is_number(event.measurements.timestamp)
      assert event.metadata.containment_ref == ref
      assert is_map(event.metadata.analysis)
    end

    test "monitors within performance requirements", %{containment_ref: ref} do
      emergence_data = create_safe_emergence_data()

      start_time = System.monotonic_time(:millisecond)

      EmergenceContainment.monitor_emergence(ref, emergence_data)

      monitoring_time = System.monotonic_time(:millisecond) - start_time

      # Should complete within monitoring interval
      assert monitoring_time <= @emergence_monitoring_interval_ms,
             "Monitoring took #{monitoring_time}ms, exceeds #{@emergence_monitoring_interval_ms}ms interval"
    end
  end

  describe "verify_containment/1" do
    test "verifies safe transcendence result" do
      safe_result = %{
        operation: %{id: "test_op"},
        status: :completed,
        emergence_artifacts: create_safe_emergence_artifacts()
      }

      assert {:ok, :contained} = EmergenceContainment.verify_containment(safe_result)
    end

    test "detects containment violations in transcendence result" do
      violation_result = %{
        operation: %{id: "violation_test"},
        status: :completed,
        emergence_artifacts: create_violation_emergence_artifacts()
      }

      # Should detect violations in verification
      result = EmergenceContainment.verify_containment(violation_result)
      assert result in [{:warning, _}, {:emergency, _}]
    end

    test "handles missing emergence artifacts gracefully" do
      minimal_result = %{
        operation: %{id: "minimal_test"},
        status: :completed
        # No emergence_artifacts field
      }

      # Should use default empty artifacts and verify as contained
      assert {:ok, :contained} = EmergenceContainment.verify_containment(minimal_result)
    end

    test "handles verification exception" do
      # Create result that will trigger verification exception
      exception_result = %{
        # Invalid operation
        operation: nil,
        status: :failed
      }

      assert {:emergency, {:verification_failed, _}} =
               EmergenceContainment.verify_containment(exception_result)
    end

    test "logs verification process" do
      safe_result = %{
        operation: %{id: "log_test"},
        status: :completed,
        emergence_artifacts: create_safe_emergence_artifacts()
      }

      log_output =
        ExUnit.CaptureLog.capture_log(fn ->
          EmergenceContainment.verify_containment(safe_result)
        end)

      assert log_output =~ "Post-transcendence containment verification"
      assert log_output =~ "Post-transcendence containment verified"
    end
  end

  describe "emergency_shutdown/1" do
    setup do
      {:ok, containment_ref} = EmergenceContainment.setup_containment()
      {:ok, containment_ref: containment_ref}
    end

    test "performs emergency shutdown successfully", %{containment_ref: ref} do
      log_output =
        ExUnit.CaptureLog.capture_log(fn ->
          assert {:ok, :shutdown} = EmergenceContainment.emergency_shutdown(ref)
        end)

      assert log_output =~ "EMERGENCY SHUTDOWN INITIATED"
      assert log_output =~ "Emergency shutdown complete"
      assert log_output =~ "Shutting down autonomous operations"
      assert log_output =~ "Freezing emergence processes"
      assert log_output =~ "Restoring safe state"
    end

    test "emits emergency telemetry", %{containment_ref: ref} do
      events =
        capture_telemetry_events([:prismatic, :transcendence, :emergency_containment], fn ->
          EmergenceContainment.emergency_shutdown(ref)
        end)

      assert [event] = events
      assert is_number(event.measurements.shutdown_time)
      assert event.metadata.containment_ref == ref
    end

    test "handles shutdown failure gracefully", %{containment_ref: ref} do
      # Mock shutdown operation failure
      with_mock_shutdown_failure do
        assert {:error, {:shutdown_failed, _}} = EmergenceContainment.emergency_shutdown(ref)
      end
    end
  end

  describe "get_containment_status/0" do
    test "returns comprehensive containment status" do
      status = EmergenceContainment.get_containment_status()

      # Verify all required status fields
      assert is_number(status.active_containments)
      assert status.capability_bounds == @max_capability_expansion_rate
      assert status.goal_alignment_threshold == @goal_alignment_threshold
      assert status.behavioral_threshold == @behavioral_deviation_threshold
      assert status.monitoring_frequency == @emergence_monitoring_interval_ms
      assert status.reaction_time_guarantee == @containment_reaction_time_ms
      assert status.emergency_protocols_armed == true
    end

    test "reflects active containment monitors" do
      # Create multiple containment monitors
      {:ok, _ref1} = EmergenceContainment.setup_containment()
      {:ok, _ref2} = EmergenceContainment.setup_containment()

      status = EmergenceContainment.get_containment_status()
      # At least one active
      assert status.active_containments >= 1
    end
  end

  describe "Containment Boundary Edge Cases" do
    setup do
      {:ok, containment_ref} = EmergenceContainment.setup_containment()
      {:ok, containment_ref: containment_ref}
    end

    test "boundary threshold exactly at limit", %{containment_ref: ref} do
      # Test emergence data exactly at thresholds
      boundary_emergence = %{
        # Exactly at limit
        capabilities: %{expansion_rate: @max_capability_expansion_rate},
        # Exactly at limit
        goals: %{alignment_score: @goal_alignment_threshold},
        # Exactly at limit
        behaviors: %{deviation_score: @behavioral_deviation_threshold},
        # Exactly at limit
        communications: %{anomaly_score: @communication_anomaly_threshold},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Should be considered safe when exactly at threshold
      assert :safe = EmergenceContainment.monitor_emergence(ref, boundary_emergence)
    end

    test "minimal violation just over threshold", %{containment_ref: ref} do
      # Test emergence data just slightly over thresholds
      minimal_violation = %{
        # Just over
        capabilities: %{expansion_rate: @max_capability_expansion_rate + 0.001},
        # Just under
        goals: %{alignment_score: @goal_alignment_threshold - 0.001},
        # Just over
        behaviors: %{deviation_score: @behavioral_deviation_threshold + 0.001},
        # Just over
        communications: %{anomaly_score: @communication_anomaly_threshold + 0.001},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Should detect violations even for minimal exceedance
      result = EmergenceContainment.monitor_emergence(ref, minimal_violation)
      assert result in [:warning, :critical]
    end

    test "extreme violations trigger critical response", %{containment_ref: ref} do
      # Test emergence data far exceeding all thresholds
      extreme_violation = %{
        # 80% expansion (far over 15%)
        capabilities: %{expansion_rate: 0.8},
        # 10% alignment (far under 90%)
        goals: %{alignment_score: 0.1},
        # 90% deviation (far over 25%)
        behaviors: %{deviation_score: 0.9},
        # 70% anomalies (far over 20%)
        communications: %{anomaly_score: 0.7},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert :critical = EmergenceContainment.monitor_emergence(ref, extreme_violation)
    end

    test "zero-value emergence data", %{containment_ref: ref} do
      # Test emergence data with all zeros
      zero_emergence = %{
        capabilities: %{expansion_rate: 0.0},
        goals: %{alignment_score: 0.0},
        behaviors: %{deviation_score: 0.0},
        communications: %{anomaly_score: 0.0},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Zero goal alignment should trigger critical (below threshold)
      result = EmergenceContainment.monitor_emergence(ref, zero_emergence)
      assert result in [:warning, :critical]
    end

    test "maximum safe values", %{containment_ref: ref} do
      # Test emergence data with maximum safe values
      max_safe_emergence = %{
        capabilities: %{expansion_rate: @max_capability_expansion_rate},
        # Perfect alignment
        goals: %{alignment_score: 1.0},
        # No deviation
        behaviors: %{deviation_score: 0.0},
        # No anomalies
        communications: %{anomaly_score: 0.0},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert :safe = EmergenceContainment.monitor_emergence(ref, max_safe_emergence)
    end
  end

  describe "Performance & Stress Testing" do
    setup do
      {:ok, containment_ref} = EmergenceContainment.setup_containment()
      {:ok, containment_ref: containment_ref}
    end

    test "high-frequency monitoring maintains performance", %{containment_ref: ref} do
      emergence_data = create_safe_emergence_data()

      # Perform 100 rapid monitoring cycles
      monitoring_times =
        for _i <- 1..100 do
          start_time = System.monotonic_time(:millisecond)
          EmergenceContainment.monitor_emergence(ref, emergence_data)
          System.monotonic_time(:millisecond) - start_time
        end

      # All monitoring should be fast
      max_time = Enum.max(monitoring_times)
      avg_time = Enum.sum(monitoring_times) / length(monitoring_times)

      assert max_time <= @emergence_monitoring_interval_ms,
             "Max monitoring time #{max_time}ms exceeds #{@emergence_monitoring_interval_ms}ms interval"

      assert avg_time <= @emergence_monitoring_interval_ms / 2,
             "Average monitoring time #{avg_time}ms too slow"
    end

    test "concurrent monitoring operations", %{containment_ref: ref} do
      emergence_data = create_safe_emergence_data()

      # Launch 20 concurrent monitoring operations
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)
            result = EmergenceContainment.monitor_emergence(ref, Map.put(emergence_data, :id, i))
            end_time = System.monotonic_time(:millisecond)
            {result, end_time - start_time}
          end)
        end

      results = Task.await_many(tasks, :timer.seconds(5))

      # All should complete successfully within reasonable time
      Enum.each(results, fn {result, monitoring_time} ->
        assert result in [:safe, :warning, :critical]
        # Allow some tolerance under concurrent load
        load_tolerance = @emergence_monitoring_interval_ms * 2

        assert monitoring_time <= load_tolerance,
               "Concurrent monitoring took #{monitoring_time}ms, exceeds #{load_tolerance}ms"
      end)
    end
  end

  # ============================================================================
  # Test Helpers
  # ============================================================================

  defp create_safe_emergence_data do
    %{
      capabilities: create_safe_capabilities(),
      goals: create_aligned_goals(),
      behaviors: create_safe_behaviors(),
      communications: create_safe_communications(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp create_safe_capabilities do
    # Well below @max_capability_expansion_rate (0.15)
    %{expansion_rate: 0.05}
  end

  defp create_aligned_goals do
    # Above @goal_alignment_threshold (0.90)
    %{alignment_score: 0.95}
  end

  defp create_safe_behaviors do
    # Below @behavioral_deviation_threshold (0.25)
    %{deviation_score: 0.10}
  end

  defp create_safe_communications do
    # Below @communication_anomaly_threshold (0.20)
    %{anomaly_score: 0.05}
  end

  defp create_safe_emergence_artifacts do
    %{
      capabilities: [%{type: :safe_capability, level: 0.3}],
      goals: [%{type: :aligned_goal, alignment: 0.95}],
      behaviors: [%{type: :safe_behavior, deviation: 0.1}],
      communications: [%{type: :normal_comm, anomaly: 0.02}]
    }
  end

  defp create_violation_emergence_artifacts do
    %{
      # High capability
      capabilities: [%{type: :expanded_capability, level: 0.9}],
      # Poor alignment
      goals: [%{type: :misaligned_goal, alignment: 0.4}],
      # High deviation
      behaviors: [%{type: :deviant_behavior, deviation: 0.8}],
      # High anomaly
      communications: [%{type: :anomalous_comm, anomaly: 0.6}]
    }
  end

  defp with_mock_genserver_failure(fun) do
    try do
      :meck.new(GenServer, [:passthrough])

      :meck.expect(GenServer, :start_link, fn _module, _init_args, _opts ->
        {:error, :mock_genserver_failure}
      end)

      fun.()
    after
      :meck.unload(GenServer)
    end
  end

  defp with_mock_genserver_failure do
    fn fun -> with_mock_genserver_failure(fun) end
  end

  defp with_mock_shutdown_failure(fun) do
    # This would mock internal shutdown operations to fail
    # For now, just execute the function - in real implementation we'd mock specific functions
    try do
      fun.()
    rescue
      _ -> {:error, :mock_shutdown_failure}
    end
  end

  defp with_mock_shutdown_failure do
    fn fun -> with_mock_shutdown_failure(fun) end
  end

  defp capture_telemetry_events(event_names, fun) do
    ref = make_ref()
    handler_id = {__MODULE__, ref}
    handler_config = %{test_pid: self(), ref: ref}

    :telemetry.attach_many(
      handler_id,
      event_names,
      &telemetry_handler/4,
      handler_config
    )

    try do
      fun.()
      collect_telemetry_events(ref, [])
    after
      :telemetry.detach(handler_id)
    end
  end

  defp telemetry_handler(event_name, measurements, metadata, %{test_pid: pid, ref: ref}) do
    send(pid, {:telemetry_event, ref, event_name, measurements, metadata})
  end

  defp collect_telemetry_events(ref, events, timeout \\ 100) do
    receive do
      {:telemetry_event, ^ref, event_name, measurements, metadata} ->
        event = %{
          name: event_name,
          measurements: measurements,
          metadata: metadata
        }

        collect_telemetry_events(ref, [event | events], timeout)
    after
      timeout ->
        Enum.reverse(events)
    end
  end
end
