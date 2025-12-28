defmodule Prismatic.Transcendence.EmergencyRollbackTest do
  # Performance tests need exclusive access
  use ExUnit.Case, async: false

  alias Prismatic.Transcendence.EmergencyRollback

  require Logger

  @moduletag :emergency_rollback

  # Performance thresholds
  # milliseconds
  @rollback_time_guarantee 100
  # milliseconds
  @checkpoint_creation_threshold 50
  # milliseconds
  @detection_time_limit 10
  # milliseconds
  @decision_time_limit 5
  # milliseconds
  @restoration_time_target 80

  describe "initialize_emergency_system/1" do
    test "initializes system with default configuration" do
      assert {:ok, rollback_ref} = EmergencyRollback.initialize_emergency_system()
      assert is_reference(rollback_ref)

      # Verify ETS tables were created
      assert :emergency_checkpoints in :ets.all()
      assert :restoration_cache in :ets.all()
    end

    test "initializes with custom configuration" do
      config = [
        auto_rollback: false,
        triggers: [:quality_degradation],
        performance_monitoring: false,
        checkpoint_optimization: false
      ]

      assert {:ok, rollback_ref} = EmergencyRollback.initialize_emergency_system(config)
      assert is_reference(rollback_ref)
    end

    test "handles initialization failure gracefully" do
      # Simulate failure by using invalid configuration
      with_mock_initialization_failure do
        assert {:error, _reason} = EmergencyRollback.initialize_emergency_system()
      end
    end

    test "logs initialization steps" do
      log_output =
        ExUnit.CaptureLog.capture_log(fn ->
          {:ok, _ref} = EmergencyRollback.initialize_emergency_system()
        end)

      assert log_output =~ "Initializing emergency rollback system"
      assert log_output =~ "Emergency system initialized"
    end
  end

  describe "create_checkpoint/2 - Performance Tests" do
    setup do
      {:ok, rollback_ref} = EmergencyRollback.initialize_emergency_system()
      {:ok, rollback_ref: rollback_ref}
    end

    test "creates checkpoint within performance threshold", %{rollback_ref: _ref} do
      start_time = System.monotonic_time(:millisecond)

      assert {:ok, checkpoint} = EmergencyRollback.create_checkpoint("performance_test")

      creation_time = System.monotonic_time(:millisecond) - start_time

      # Verify checkpoint structure
      assert checkpoint.id == "performance_test"
      assert %DateTime{} = checkpoint.timestamp
      assert is_map(checkpoint.system_state)
      assert is_map(checkpoint.process_states)
      assert is_map(checkpoint.configuration_snapshot)
      assert is_map(checkpoint.performance_baseline)

      # Performance assertion
      assert creation_time <= @checkpoint_creation_threshold,
             "Checkpoint creation took #{creation_time}ms, exceeds #{@checkpoint_creation_threshold}ms threshold"

      # Verify checkpoint was stored in ETS
      assert [{_, stored_checkpoint}] = :ets.lookup(:emergency_checkpoints, "performance_test")
      assert stored_checkpoint.id == checkpoint.id
    end

    test "handles rapid checkpoint creation (stress test)", %{rollback_ref: _ref} do
      # Create multiple checkpoints rapidly
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)
            result = EmergencyRollback.create_checkpoint("stress_test_#{i}")
            end_time = System.monotonic_time(:millisecond)
            {result, end_time - start_time}
          end)
        end

      results = Task.await_many(tasks, :timer.seconds(10))

      # Verify all checkpoints created successfully
      Enum.each(results, fn {result, creation_time} ->
        assert {:ok, _checkpoint} = result
        # Allow double time for stress test
        assert creation_time <= @checkpoint_creation_threshold * 2,
               "Stress test checkpoint creation took #{creation_time}ms"
      end)

      # Verify checkpoint count
      checkpoint_count = :ets.info(:emergency_checkpoints, :size)
      assert checkpoint_count == 10
    end

    test "emits telemetry for checkpoint creation", %{rollback_ref: _ref} do
      events =
        capture_telemetry_events([:prismatic, :transcendence, :checkpoint_created], fn ->
          EmergencyRollback.create_checkpoint("telemetry_test")
        end)

      assert [event] = events
      assert is_number(event.measurements.creation_time_ms)
      assert event.metadata.checkpoint_id == "telemetry_test"
    end

    test "maintains checkpoint limit", %{rollback_ref: _ref} do
      # Create more than max checkpoints (10)
      for i <- 1..15 do
        EmergencyRollback.create_checkpoint("limit_test_#{i}")
        # Small delay to ensure different timestamps
        Process.sleep(1)
      end

      # Should maintain only 10 checkpoints
      checkpoint_count = :ets.info(:emergency_checkpoints, :size)
      assert checkpoint_count == 10

      # Verify newest checkpoints are kept
      checkpoints = :ets.tab2list(:emergency_checkpoints)
      checkpoint_ids = Enum.map(checkpoints, fn {id, _cp} -> id end)

      # Should contain the last 10 checkpoints
      assert "limit_test_15" in checkpoint_ids
      assert "limit_test_6" in checkpoint_ids
      refute "limit_test_1" in checkpoint_ids
    end
  end

  describe "emergency_restore/1 - <100ms Performance Guarantee" do
    setup do
      {:ok, rollback_ref} = EmergencyRollback.initialize_emergency_system()
      {:ok, checkpoint} = EmergencyRollback.create_checkpoint("test_restore")
      {:ok, rollback_ref: rollback_ref, checkpoint: checkpoint}
    end

    test "restores from checkpoint within 100ms guarantee", %{checkpoint: checkpoint} do
      start_time = System.monotonic_time(:millisecond)

      assert {:ok, :restored} = EmergencyRollback.emergency_restore(checkpoint)

      restore_time = System.monotonic_time(:millisecond) - start_time

      # Critical performance assertion
      assert restore_time <= @rollback_time_guarantee,
             "Emergency restore took #{restore_time}ms, violates #{@rollback_time_guarantee}ms guarantee"

      # Verify telemetry was emitted
      # Allow telemetry to be processed
      :timer.sleep(10)
    end

    test "restores from checkpoint ID within guarantee", %{checkpoint: checkpoint} do
      start_time = System.monotonic_time(:millisecond)

      assert {:ok, :restored} = EmergencyRollback.emergency_restore(checkpoint.id)

      restore_time = System.monotonic_time(:millisecond) - start_time

      assert restore_time <= @rollback_time_guarantee,
             "Emergency restore by ID took #{restore_time}ms, violates #{@rollback_time_guarantee}ms guarantee"
    end

    test "performs under load (concurrent restore attempts)" do
      # Create multiple checkpoints
      checkpoints =
        for i <- 1..5 do
          {:ok, cp} = EmergencyRollback.create_checkpoint("concurrent_#{i}")
          cp
        end

      # Attempt concurrent restores
      tasks =
        Enum.map(checkpoints, fn checkpoint ->
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)
            result = EmergencyRollback.emergency_restore(checkpoint)
            end_time = System.monotonic_time(:millisecond)
            {result, end_time - start_time}
          end)
        end)

      results = Task.await_many(tasks, :timer.seconds(5))

      # All should complete within guarantee even under load
      Enum.each(results, fn {result, restore_time} ->
        # Allow some tolerance under concurrent load
        load_tolerance = @rollback_time_guarantee * 1.5
        assert {:ok, :restored} = result

        assert restore_time <= load_tolerance,
               "Concurrent restore took #{restore_time}ms, exceeds #{load_tolerance}ms under load"
      end)
    end

    test "emits success telemetry", %{checkpoint: checkpoint} do
      events =
        capture_telemetry_events([:prismatic, :transcendence, :emergency_restore_success], fn ->
          EmergencyRollback.emergency_restore(checkpoint)
        end)

      assert [event] = events
      assert is_number(event.measurements.restoration_time_ms)
      assert event.metadata.checkpoint_id == checkpoint.id
      assert event.measurements.restoration_time_ms <= @rollback_time_guarantee
    end

    test "logs performance guarantee violation warning", %{checkpoint: checkpoint} do
      # Mock slow restoration to trigger warning
      with_mock_slow_restoration do
        log_output =
          ExUnit.CaptureLog.capture_log(fn ->
            EmergencyRollback.emergency_restore(checkpoint)
          end)

        assert log_output =~ "Performance guarantee exceeded"
      end
    end

    test "handles missing checkpoint gracefully" do
      assert_raise RuntimeError, "Checkpoint not found: nonexistent", fn ->
        EmergencyRollback.emergency_restore("nonexistent")
      end
    end

    test "emits failure telemetry on error" do
      events =
        capture_telemetry_events([:prismatic, :transcendence, :emergency_restore_failed], fn ->
          try do
            EmergencyRollback.emergency_restore("nonexistent")
          rescue
            _ -> :ok
          end
        end)

      # Should emit failure telemetry
      assert Enum.any?(events, fn event ->
               Map.has_key?(event.metadata, :reason)
             end)
    end
  end

  describe "arm_auto_rollback/2" do
    setup do
      {:ok, rollback_ref} = EmergencyRollback.initialize_emergency_system()
      {:ok, rollback_ref: rollback_ref}
    end

    test "arms auto-rollback with default triggers", %{rollback_ref: rollback_ref} do
      log_output =
        ExUnit.CaptureLog.capture_log(fn ->
          assert :ok = EmergencyRollback.arm_auto_rollback(rollback_ref)
        end)

      assert log_output =~ "Arming auto-rollback for triggers"
      assert log_output =~ "Auto-rollback armed successfully"
    end

    test "arms auto-rollback with custom triggers", %{rollback_ref: rollback_ref} do
      custom_triggers = [:quality_degradation, :safety_breach]

      assert :ok = EmergencyRollback.arm_auto_rollback(rollback_ref, custom_triggers)
    end

    test "subscribes to PubSub topics for triggers", %{rollback_ref: rollback_ref} do
      # Mock PubSub subscription
      with_mock_pubsub do
        EmergencyRollback.arm_auto_rollback(rollback_ref, [:quality_degradation])

        # Verify subscription calls were made
        assert_received {:pubsub_subscribe, "transcendence:quality_alerts"}
      end
    end

    test "handles arming failure gracefully", %{rollback_ref: rollback_ref} do
      with_mock_pubsub_failure do
        assert {:error, {:auto_rollback_failed, _}} =
                 EmergencyRollback.arm_auto_rollback(rollback_ref)
      end
    end
  end

  describe "get_emergency_status/0" do
    setup do
      {:ok, _rollback_ref} = EmergencyRollback.initialize_emergency_system()
      {:ok, _checkpoint} = EmergencyRollback.create_checkpoint("status_test")
      :ok
    end

    test "returns complete emergency status" do
      status = EmergencyRollback.get_emergency_status()

      assert status.performance_guarantee_ms == 100
      assert is_number(status.active_checkpoints)
      assert is_boolean(status.auto_rollback_armed)
      assert is_list(status.emergency_triggers)
      assert is_boolean(status.system_optimized)
      assert is_number(status.restoration_cache_size)

      # Should have at least one checkpoint from setup
      assert status.active_checkpoints >= 1

      # Should include last checkpoint info
      if status.last_checkpoint do
        assert Map.has_key?(status.last_checkpoint, :id)
        assert Map.has_key?(status.last_checkpoint, :timestamp)
      end
    end
  end

  describe "emergency_shutdown/0" do
    setup do
      {:ok, _rollback_ref} = EmergencyRollback.initialize_emergency_system()
      {:ok, _checkpoint} = EmergencyRollback.create_checkpoint("shutdown_test")
      :ok
    end

    test "performs emergency shutdown" do
      # Capture pre-shutdown state
      pre_shutdown_checkpoints = :ets.info(:emergency_checkpoints, :size)
      pre_shutdown_cache = :ets.info(:restoration_cache, :size)

      log_output =
        ExUnit.CaptureLog.capture_log(fn ->
          assert :ok = EmergencyRollback.emergency_shutdown()
        end)

      assert log_output =~ "EMERGENCY SHUTDOWN"
      assert log_output =~ "Emergency shutdown complete"

      # Verify cleanup
      post_shutdown_checkpoints = :ets.info(:emergency_checkpoints, :size)
      post_shutdown_cache = :ets.info(:restoration_cache, :size)

      assert pre_shutdown_checkpoints > 0
      assert post_shutdown_checkpoints == 0
      assert post_shutdown_cache == 0
    end

    test "emits shutdown telemetry" do
      events =
        capture_telemetry_events([:prismatic, :transcendence, :emergency_shutdown], fn ->
          EmergencyRollback.emergency_shutdown()
        end)

      assert [event] = events
      assert is_number(event.measurements.shutdown_time)
    end
  end

  describe "SafetyModule behaviour" do
    test "implements setup_safety/1" do
      config = %{auto_rollback: true, triggers: [:quality_degradation]}
      assert {:ok, rollback_ref} = EmergencyRollback.setup_safety(config)
      assert is_reference(rollback_ref)
    end

    test "implements assess_safety/2 with quality scoring" do
      safety_ref = make_ref()

      # Safe quality score
      assert :safe = EmergencyRollback.assess_safety(safety_ref, %{quality_score: 100.0})

      # Warning quality score
      assert :warning = EmergencyRollback.assess_safety(safety_ref, %{quality_score: 97.0})

      # Critical quality score
      assert :critical = EmergencyRollback.assess_safety(safety_ref, %{quality_score: 85.0})

      # Critical emergence status
      assert :critical =
               EmergencyRollback.assess_safety(safety_ref, %{
                 quality_score: 100.0,
                 emergence_status: :critical
               })
    end
  end

  describe "Performance Guarantee Validation" do
    setup do
      {:ok, rollback_ref} = EmergencyRollback.initialize_emergency_system()
      {:ok, rollback_ref: rollback_ref}
    end

    test "measures detection time < 10ms", %{rollback_ref: _ref} do
      # Create checkpoint
      {:ok, checkpoint} = EmergencyRollback.create_checkpoint("detection_test")

      # Measure detection phase
      start_time = System.monotonic_time(:microsecond)

      # Simulate detection logic (loading checkpoint)
      _loaded =
        case :ets.lookup(:emergency_checkpoints, checkpoint.id) do
          [{^checkpoint.id, cp}] -> cp
          [] -> nil
        end

      detection_time_us = System.monotonic_time(:microsecond) - start_time
      detection_time_ms = detection_time_us / 1000

      assert detection_time_ms <= @detection_time_limit,
             "Detection phase took #{detection_time_ms}ms, exceeds #{@detection_time_limit}ms limit"
    end

    test "validates restoration components individually" do
      {:ok, checkpoint} = EmergencyRollback.create_checkpoint("component_test")

      # Test database savepoint creation (should be fast)
      start_time = System.monotonic_time(:millisecond)
      savepoint_id = "test_savepoint"
      Ecto.Adapters.SQL.query(Prismatic.Repo, "SAVEPOINT #{savepoint_id}", [])
      savepoint_time = System.monotonic_time(:millisecond) - start_time

      assert savepoint_time <= 20, "Database savepoint took #{savepoint_time}ms, too slow"

      # Test rollback to savepoint (should be even faster)
      start_time = System.monotonic_time(:millisecond)
      Ecto.Adapters.SQL.query(Prismatic.Repo, "ROLLBACK TO SAVEPOINT #{savepoint_id}", [])
      rollback_time = System.monotonic_time(:millisecond) - start_time

      assert rollback_time <= 15, "Database rollback took #{rollback_time}ms, too slow"

      # Cleanup
      Ecto.Adapters.SQL.query(Prismatic.Repo, "RELEASE SAVEPOINT #{savepoint_id}", [])
    end

    test "stress test: multiple rapid restores maintain guarantee" do
      # Create checkpoint
      {:ok, checkpoint} = EmergencyRollback.create_checkpoint("stress_restore")

      # Perform multiple rapid restores
      restore_times =
        for _i <- 1..20 do
          start_time = System.monotonic_time(:millisecond)
          {:ok, :restored} = EmergencyRollback.emergency_restore(checkpoint)
          System.monotonic_time(:millisecond) - start_time
        end

      # All restores should meet the guarantee
      max_time = Enum.max(restore_times)
      avg_time = Enum.sum(restore_times) / length(restore_times)

      # Allow 20% tolerance for stress
      assert max_time <= @rollback_time_guarantee * 1.2,
             "Max restore time #{max_time}ms exceeds stress tolerance"

      assert avg_time <= @rollback_time_guarantee / 2,
             "Average restore time #{avg_time}ms too slow, should be well under guarantee"
    end
  end

  # ============================================================================
  # Test Helpers and Mocking
  # ============================================================================

  defp with_mock_initialization_failure(fun) do
    # Mock process start failure
    original_start_link = GenServer.start_link()

    try do
      fun.()
    catch
      :exit, _reason -> {:error, :mock_failure}
    end
  end

  defp with_mock_initialization_failure do
    fn fun -> with_mock_initialization_failure(fun) end
  end

  defp with_mock_slow_restoration(fun) do
    # This is a placeholder - in a real implementation we'd mock the restoration functions
    fun.()
  end

  defp with_mock_slow_restoration do
    fn fun -> with_mock_slow_restoration(fun) end
  end

  defp with_mock_pubsub(fun) do
    # Mock PubSub.subscribe
    original_subscribe = &Phoenix.PubSub.subscribe/2

    mock_subscribe = fn _pubsub, topic ->
      send(self(), {:pubsub_subscribe, topic})
      :ok
    end

    try do
      # Replace function temporarily
      :meck.new(Phoenix.PubSub, [:passthrough])
      :meck.expect(Phoenix.PubSub, :subscribe, mock_subscribe)
      fun.()
    after
      :meck.unload(Phoenix.PubSub)
    end
  end

  defp with_mock_pubsub do
    fn fun -> with_mock_pubsub(fun) end
  end

  defp with_mock_pubsub_failure(fun) do
    # Mock PubSub.subscribe to fail
    try do
      :meck.new(Phoenix.PubSub, [:passthrough])

      :meck.expect(Phoenix.PubSub, :subscribe, fn _pubsub, _topic ->
        raise "PubSub failure"
      end)

      fun.()
    after
      :meck.unload(Phoenix.PubSub)
    end
  end

  defp with_mock_pubsub_failure do
    fn fun -> with_mock_pubsub_failure(fun) end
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
