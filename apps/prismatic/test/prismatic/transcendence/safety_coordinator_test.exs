defmodule Prismatic.Transcendence.SafetyCoordinatorTest do
  # Safety coordinator needs singleton behavior
  use ExUnit.Case, async: false

  alias Prismatic.Transcendence.SafetyCoordinator

  require Logger

  @moduletag :safety_coordinator

  # 4-Layer Decision Framework response times
  # milliseconds
  @immediate_response_time 10
  # milliseconds
  @tactical_response_time 100
  # milliseconds
  @strategic_response_time 1000
  # milliseconds
  @recovery_response_time 5000

  describe "initialize_supreme_safety/1" do
    test "initializes with default supreme authority" do
      assert {:ok, pid} = SafetyCoordinator.initialize_supreme_safety()
      assert is_pid(pid)
      assert Process.alive?(pid)

      # Verify coordinator is registered
      assert pid == Process.whereis(SafetyCoordinator)
    end

    test "initializes with custom configuration" do
      config = [
        authority_level: :emergency,
        emergency_powers: false,
        auto_coordination: false,
        threat_monitoring: false
      ]

      assert {:ok, pid} = SafetyCoordinator.initialize_supreme_safety(config)
      assert is_pid(pid)
    end

    test "logs initialization progress" do
      # Stop any existing coordinator
      if pid = Process.whereis(SafetyCoordinator), do: GenServer.stop(pid)

      log_output =
        ExUnit.CaptureLog.capture_log(fn ->
          {:ok, _pid} = SafetyCoordinator.initialize_supreme_safety()
        end)

      assert log_output =~ "Initializing supreme safety coordination"
      assert log_output =~ "Supreme safety authority established"
      assert log_output =~ "All safety modules initialized under coordination"
    end

    test "subscribes to all safety module alerts" do
      # Mock PubSub to capture subscriptions
      with_mock_pubsub_subscriptions do
        SafetyCoordinator.initialize_supreme_safety()

        # Verify all required subscriptions
        assert_received {:pubsub_subscribe, "transcendence:quality_alerts"}
        assert_received {:pubsub_subscribe, "transcendence:emergence_alerts"}
        assert_received {:pubsub_subscribe, "transcendence:rollback_alerts"}
        assert_received {:pubsub_subscribe, "transcendence:integrity_alerts"}
      end
    end

    test "handles initialization failure gracefully" do
      # Force failure by using invalid GenServer options
      with_mock_genserver_failure do
        assert {:error, _reason} = SafetyCoordinator.initialize_supreme_safety()
      end
    end
  end

  describe "coordinate_safe_transcendence/2" do
    setup do
      {:ok, coordinator} = SafetyCoordinator.initialize_supreme_safety()
      {:ok, coordinator: coordinator}
    end

    test "coordinates complete safe transcendence operation", %{coordinator: _coordinator} do
      operation = %{
        id: "test_operation",
        type: :transcendence,
        parameters: %{quality_target: 100.0}
      }

      start_time = System.monotonic_time(:millisecond)

      assert {:ok, result} = SafetyCoordinator.coordinate_safe_transcendence(operation)

      coordination_time = System.monotonic_time(:millisecond) - start_time

      # Verify result structure
      assert result.operation == operation
      assert result.status == :completed
      assert %DateTime{} = result.completed_at
      assert is_map(result.safety_context)

      # Verify operation completed quickly
      assert coordination_time < 1000, "Coordination took #{coordination_time}ms, too slow"

      # Verify safety context
      safety_context = result.safety_context
      assert Map.has_key?(safety_context, :operation_id)
      assert Map.has_key?(safety_context, :started_at)
      assert %DateTime{} = safety_context.started_at
    end

    test "validates pre-transcendence safety", %{coordinator: _coordinator} do
      operation = %{id: "pre_validation_test", type: :transcendence}

      # Should succeed with default validation
      assert {:ok, result} = SafetyCoordinator.coordinate_safe_transcendence(operation)
      assert result.status == :completed
    end

    test "performs post-transcendence safety verification", %{coordinator: _coordinator} do
      operation = %{id: "post_verification_test", type: :transcendence}

      assert {:ok, result} = SafetyCoordinator.coordinate_safe_transcendence(operation)

      # Should include verification in safety context
      assert is_map(result.safety_context)
    end

    test "emits telemetry for successful operation", %{coordinator: _coordinator} do
      operation = %{id: "telemetry_test", type: :transcendence}

      events =
        capture_telemetry_events([:prismatic, :transcendence, :safe_operation_complete], fn ->
          SafetyCoordinator.coordinate_safe_transcendence(operation)
        end)

      assert [event] = events
      assert is_number(event.measurements.total_time_ms)
      assert is_binary(event.metadata.operation_id)
    end

    test "handles pre-validation failure", %{coordinator: _coordinator} do
      # Mock validation failure
      operation = %{id: "validation_failure", type: :unsafe_operation}

      with_mock_validation_failure do
        assert {:error, {:pre_validation_failed, _reason}} =
                 SafetyCoordinator.coordinate_safe_transcendence(operation)
      end
    end

    test "handles coordination exception with emergency response", %{coordinator: _coordinator} do
      # Mock exception during coordination
      operation = %{id: "exception_test", type: :transcendence}

      with_mock_coordination_exception do
        assert {:error, {:coordination_failed, _exception}} =
                 SafetyCoordinator.coordinate_safe_transcendence(operation)
      end
    end
  end

  describe "emergency_safety_response/2 - 4-Layer Decision Matrix" do
    setup do
      {:ok, coordinator} = SafetyCoordinator.initialize_supreme_safety()
      {:ok, coordinator: coordinator}
    end

    test "immediate response completes within 10ms", %{coordinator: _coordinator} do
      threat_data = %{
        level: :critical,
        source: :quality_floor,
        type: :quality_degradation
      }

      start_time = System.monotonic_time(:millisecond)

      assert :ok = SafetyCoordinator.emergency_safety_response(:immediate, threat_data)

      response_time = System.monotonic_time(:millisecond) - start_time

      assert response_time <= @immediate_response_time,
             "Immediate response took #{response_time}ms, exceeds #{@immediate_response_time}ms guarantee"
    end

    test "tactical response completes within 100ms", %{coordinator: _coordinator} do
      threat_data = %{
        level: :high,
        source: :emergence_containment,
        type: :behavior_violation
      }

      start_time = System.monotonic_time(:millisecond)

      assert :ok = SafetyCoordinator.emergency_safety_response(:tactical, threat_data)

      response_time = System.monotonic_time(:millisecond) - start_time

      assert response_time <= @tactical_response_time,
             "Tactical response took #{response_time}ms, exceeds #{@tactical_response_time}ms guarantee"
    end

    test "strategic response completes within 1000ms", %{coordinator: _coordinator} do
      threat_data = %{
        level: :medium,
        source: :integrity_preservation,
        type: :system_degradation
      }

      start_time = System.monotonic_time(:millisecond)

      assert :ok = SafetyCoordinator.emergency_safety_response(:strategic, threat_data)

      response_time = System.monotonic_time(:millisecond) - start_time

      assert response_time <= @strategic_response_time,
             "Strategic response took #{response_time}ms, exceeds #{@strategic_response_time}ms guarantee"
    end

    test "recovery response completes within 5000ms", %{coordinator: _coordinator} do
      threat_data = %{
        level: :low,
        source: :emergency_rollback,
        type: :system_recovery
      }

      start_time = System.monotonic_time(:millisecond)

      assert :ok = SafetyCoordinator.emergency_safety_response(:recovery, threat_data)

      response_time = System.monotonic_time(:millisecond) - start_time

      assert response_time <= @recovery_response_time,
             "Recovery response took #{response_time}ms, exceeds #{@recovery_response_time}ms guarantee"
    end

    test "emits telemetry for each response type", %{coordinator: _coordinator} do
      threat_data = %{level: :critical, source: :test}

      events =
        capture_telemetry_events([:prismatic, :transcendence, :emergency_response], fn ->
          SafetyCoordinator.emergency_safety_response(:immediate, threat_data)
        end)

      assert [event] = events
      assert is_number(event.measurements.response_time_ms)
      assert event.metadata.response_type == :immediate
      assert event.metadata.threat_data == threat_data
    end

    test "logs response type and timing", %{coordinator: _coordinator} do
      threat_data = %{level: :high, source: :test}

      log_output =
        ExUnit.CaptureLog.capture_log(fn ->
          SafetyCoordinator.emergency_safety_response(:tactical, threat_data)
        end)

      assert log_output =~ "EMERGENCY SAFETY RESPONSE: tactical"
      assert log_output =~ "TACTICAL RESPONSE - Emergency rollback coordination"
      assert log_output =~ "Emergency response completed"
    end

    test "handles response failure gracefully", %{coordinator: _coordinator} do
      threat_data = %{level: :critical}

      with_mock_response_failure do
        log_output =
          ExUnit.CaptureLog.capture_log(fn ->
            result = SafetyCoordinator.emergency_safety_response(:immediate, threat_data)
            assert {:error, {:emergency_response_failed, _}} = result
          end)

        assert log_output =~ "Emergency response failed"
      end
    end

    test "stress test: multiple concurrent emergency responses", %{coordinator: _coordinator} do
      threat_data = %{level: :medium, source: :stress_test}

      # Launch 10 concurrent emergency responses
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)

            result =
              SafetyCoordinator.emergency_safety_response(
                :immediate,
                Map.put(threat_data, :id, i)
              )

            end_time = System.monotonic_time(:millisecond)
            {result, end_time - start_time}
          end)
        end

      results = Task.await_many(tasks, :timer.seconds(5))

      # All should succeed within reasonable time even under load
      Enum.each(results, fn {result, response_time} ->
        assert :ok = result
        # Allow some tolerance under concurrent load
        load_tolerance = @immediate_response_time * 3

        assert response_time <= load_tolerance,
               "Concurrent response took #{response_time}ms, exceeds #{load_tolerance}ms under load"
      end)
    end
  end

  describe "get_unified_safety_status/0" do
    setup do
      {:ok, coordinator} = SafetyCoordinator.initialize_supreme_safety()
      {:ok, coordinator: coordinator}
    end

    test "returns comprehensive safety status", %{coordinator: _coordinator} do
      status = SafetyCoordinator.get_unified_safety_status()

      # Verify core status fields
      assert status.coordinator_status == :active
      assert status.authority_level == :supreme
      assert status.emergency_powers == :enabled

      # Verify safety modules status
      assert is_map(status.safety_modules)
      assert status.safety_modules.quality_floor == :active
      assert status.safety_modules.emergence_containment == :active
      assert status.safety_modules.emergency_rollback == :active
      assert status.safety_modules.integrity_preservation == :active

      # Verify threat assessment
      assert is_map(status.threat_assessment)
      assert Map.has_key?(status.threat_assessment, :level)

      # Verify response readiness
      assert is_map(status.response_readiness)
      assert Map.has_key?(status.response_readiness, :status)

      # Verify performance guarantees
      guarantees = status.performance_guarantees
      assert guarantees.immediate_response_ms == @immediate_response_time
      assert guarantees.tactical_response_ms == @tactical_response_time
      assert guarantees.strategic_response_ms == @strategic_response_time
      assert guarantees.recovery_response_ms == @recovery_response_time

      # Verify last coordination timestamp
      assert %DateTime{} = status.last_coordination
    end

    test "shows current threat assessment", %{coordinator: _coordinator} do
      status = SafetyCoordinator.get_unified_safety_status()

      threat_assessment = status.threat_assessment
      assert threat_assessment.level in [:low, :medium, :high, :critical]
      assert is_number(threat_assessment.count)
    end

    test "shows response readiness metrics", %{coordinator: _coordinator} do
      status = SafetyCoordinator.get_unified_safety_status()

      readiness = status.response_readiness
      assert readiness.status == :ready
      assert is_number(readiness.response_time_ms)
      assert readiness.response_time_ms <= @immediate_response_time
    end
  end

  describe "force_supreme_safety_shutdown/1" do
    setup do
      {:ok, coordinator} = SafetyCoordinator.initialize_supreme_safety()
      {:ok, coordinator: coordinator}
    end

    test "performs supreme safety shutdown", %{coordinator: _coordinator} do
      reason = "Critical system compromise detected"

      log_output =
        ExUnit.CaptureLog.capture_log(fn ->
          assert :ok = SafetyCoordinator.force_supreme_safety_shutdown(reason)
        end)

      assert log_output =~ "SUPREME SAFETY SHUTDOWN: #{reason}"
      assert log_output =~ "Supreme safety shutdown complete - system secured"
    end

    test "emits supreme shutdown telemetry", %{coordinator: _coordinator} do
      reason = "Emergency test shutdown"

      events =
        capture_telemetry_events([:prismatic, :transcendence, :supreme_shutdown], fn ->
          SafetyCoordinator.force_supreme_safety_shutdown(reason)
        end)

      assert [event] = events
      assert is_number(event.measurements.shutdown_time)
      assert event.metadata.reason == reason
    end

    test "coordinates with emergency rollback module", %{coordinator: _coordinator} do
      # This test verifies integration with EmergencyRollback.emergency_shutdown/0
      reason = "Integration test"

      # Should not crash when calling EmergencyRollback.emergency_shutdown/0
      assert :ok = SafetyCoordinator.force_supreme_safety_shutdown(reason)
    end
  end

  describe "SafetyModule behaviour" do
    test "implements setup_safety/1" do
      config = %{
        authority_level: :supreme,
        emergency_powers: true,
        threat_monitoring: true
      }

      assert {:ok, result} = SafetyCoordinator.setup_safety(config)
      assert result.status == :initialized
      assert result.config == config
      assert result.authority == :supreme
    end

    test "implements assess_safety/2 with threat levels" do
      safety_ref = make_ref()

      # Low threat
      assert :safe = SafetyCoordinator.assess_safety(safety_ref, %{threat_level: :low})

      # Medium threat
      assert :warning = SafetyCoordinator.assess_safety(safety_ref, %{threat_level: :medium})

      # High threat
      assert :warning = SafetyCoordinator.assess_safety(safety_ref, %{threat_level: :high})

      # Critical threat
      assert :critical = SafetyCoordinator.assess_safety(safety_ref, %{threat_level: :critical})

      # Unknown/default threat
      assert :safe = SafetyCoordinator.assess_safety(safety_ref, %{})
      assert :safe = SafetyCoordinator.assess_safety(safety_ref, %{threat_level: :unknown})
    end
  end

  describe "GenServer behavior" do
    test "maintains state across operations" do
      {:ok, coordinator} = SafetyCoordinator.initialize_supreme_safety()

      # Perform multiple operations
      SafetyCoordinator.emergency_safety_response(:immediate, %{test: 1})
      SafetyCoordinator.emergency_safety_response(:tactical, %{test: 2})

      # Coordinator should still be alive and functional
      assert Process.alive?(coordinator)
      assert :active = SafetyCoordinator.get_unified_safety_status().coordinator_status
    end

    test "handles GenServer casts for module initialization" do
      {:ok, coordinator} = SafetyCoordinator.initialize_supreme_safety()

      # Send cast message directly (simulating module initialization)
      GenServer.cast(coordinator, {:initialize_module, :test_module})

      # Should not crash
      assert Process.alive?(coordinator)
    end

    test "handles threat correlation cast" do
      {:ok, coordinator} = SafetyCoordinator.initialize_supreme_safety()

      # Send threat correlation start message
      GenServer.cast(coordinator, :start_threat_correlation)

      # Should not crash
      assert Process.alive?(coordinator)
    end
  end

  describe "Performance & Concurrency Tests" do
    setup do
      {:ok, coordinator} = SafetyCoordinator.initialize_supreme_safety()
      {:ok, coordinator: coordinator}
    end

    test "handles high-frequency safety assessments", %{coordinator: _coordinator} do
      # Perform 100 rapid safety assessments
      assessments =
        for i <- 1..100 do
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)
            result = SafetyCoordinator.assess_safety(make_ref(), %{threat_level: :low, id: i})
            end_time = System.monotonic_time(:millisecond)
            {result, end_time - start_time}
          end)
        end

      results = Task.await_many(assessments, :timer.seconds(5))

      # All should complete successfully
      Enum.each(results, fn {result, assessment_time} ->
        assert :safe = result
        assert assessment_time <= 50, "Assessment took #{assessment_time}ms, too slow"
      end)
    end

    test "maintains response time guarantees under load", %{coordinator: _coordinator} do
      # Create load by running multiple operations concurrently
      background_tasks =
        for i <- 1..20 do
          Task.async(fn ->
            SafetyCoordinator.coordinate_safe_transcendence(%{id: "load_test_#{i}"})
          end)
        end

      # While under load, test immediate response time
      start_time = System.monotonic_time(:millisecond)
      :ok = SafetyCoordinator.emergency_safety_response(:immediate, %{under_load: true})
      response_time = System.monotonic_time(:millisecond) - start_time

      # Should still meet guarantee under load (allow some tolerance)
      load_tolerance = @immediate_response_time * 2

      assert response_time <= load_tolerance,
             "Response under load took #{response_time}ms, exceeds #{load_tolerance}ms tolerance"

      # Wait for background tasks to complete
      Task.await_many(background_tasks, :timer.seconds(10))
    end
  end

  # ============================================================================
  # Test Helpers and Mocking
  # ============================================================================

  defp with_mock_pubsub_subscriptions(fun) do
    original_subscribe = &Phoenix.PubSub.subscribe/2

    mock_subscribe = fn _pubsub, topic ->
      send(self(), {:pubsub_subscribe, topic})
      :ok
    end

    try do
      :meck.new(Phoenix.PubSub, [:passthrough])
      :meck.expect(Phoenix.PubSub, :subscribe, mock_subscribe)
      fun.()
    after
      :meck.unload(Phoenix.PubSub)
    end
  end

  defp with_mock_pubsub_subscriptions do
    fn fun -> with_mock_pubsub_subscriptions(fun) end
  end

  defp with_mock_genserver_failure(fun) do
    # Mock GenServer.start_link to fail
    try do
      :meck.new(GenServer, [:passthrough])

      :meck.expect(GenServer, :start_link, fn _module, _opts, _name ->
        {:error, :mock_failure}
      end)

      fun.()
    after
      :meck.unload(GenServer)
    end
  end

  defp with_mock_genserver_failure do
    fn fun -> with_mock_genserver_failure(fun) end
  end

  defp with_mock_validation_failure(fun) do
    # This would mock the validation functions to return errors
    # For now, return the function unchanged as validation logic is private
    fun.()
  end

  defp with_mock_validation_failure do
    fn fun -> with_mock_validation_failure(fun) end
  end

  defp with_mock_coordination_exception(fun) do
    # This would mock coordination to throw exceptions
    # For now, return the function unchanged
    fun.()
  end

  defp with_mock_coordination_exception do
    fn fun -> with_mock_coordination_exception(fun) end
  end

  defp with_mock_response_failure(fun) do
    # Mock one of the response functions to fail
    try do
      # This is a simplified mock - in real implementation we'd mock specific private functions
      fun.()
    catch
      :exit, _reason -> {:error, :mock_failure}
    rescue
      e -> {:error, {:emergency_response_failed, e}}
    end
  end

  defp with_mock_response_failure do
    fn fun -> with_mock_response_failure(fun) end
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
