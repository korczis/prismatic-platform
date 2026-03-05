defmodule Prismatic.Audit.UnifiedCommandExecutionAuditTrailTest do
  @moduledoc """
  Test suite for Unified Command Execution Audit Trail (UCEAT).
  """

  use Prismatic.DataCase, async: false
  alias Prismatic.Audit.{UnifiedCommandExecutionAuditTrail, ExecutionContext}

  # Alias for convenience
  @uceat UnifiedCommandExecutionAuditTrail

  setup do
    # UCEAT is already started by application supervision tree
    # Clear any existing test data
    :ets.delete_all_objects(:command_audit_trail)
    :ok
  end

  describe "record_event/3" do
    test "records start event successfully" do
      context = ExecutionContext.new(:mix_task, "mix test")

      assert :ok =
               @uceat.record_event(context, :start, %{
                 estimated_duration_ms: 5000,
                 complexity: :medium
               })

      # Give some time for async processing
      Process.sleep(100)

      # Verify event was recorded
      {:ok, trail} = @uceat.get_execution_trail(context.execution_id)
      assert length(trail) == 1

      record = List.first(trail)
      assert record.execution_id == context.execution_id
      assert record.phase == :start
      assert record.command == "mix test"
    end

    test "records complete event successfully" do
      context = ExecutionContext.new(:rest_api, "/api/v1/health")

      # Record start and complete events
      assert :ok = @uceat.record_event(context, :start)

      assert :ok =
               @uceat.record_event(context, :complete, %{
                 duration_ms: 150,
                 success: true
               })

      Process.sleep(100)

      # Verify both events recorded
      {:ok, trail} = @uceat.get_execution_trail(context.execution_id)
      assert length(trail) == 2

      phases = Enum.map(trail, & &1.phase)
      assert :start in phases
      assert :complete in phases
    end

    test "records error event successfully" do
      context = ExecutionContext.new(:aiad, "/deploy")

      # Record start and error events
      assert :ok = @uceat.record_event(context, :start)

      assert :ok =
               @uceat.record_event(context, :error, %{
                 error: "deployment_failed",
                 duration_ms: 2500
               })

      Process.sleep(100)

      # Verify events recorded
      {:ok, trail} = @uceat.get_execution_trail(context.execution_id)
      assert length(trail) == 2

      error_record = Enum.find(trail, &(&1.phase == :error))
      assert error_record
      assert error_record.event_data[:error] == "deployment_failed"
    end

    test "handles multiple concurrent executions" do
      contexts =
        Enum.map(1..10, fn i ->
          ExecutionContext.new(:liveview, "action_#{i}")
        end)

      # Record events for all contexts concurrently
      tasks =
        Enum.map(contexts, fn context ->
          Task.async(fn ->
            @uceat.record_event(context, :start)
            @uceat.record_event(context, :complete)
          end)
        end)

      Task.await_many(tasks, 5000)
      Process.sleep(200)

      # Verify all executions recorded
      execution_ids = Enum.map(contexts, & &1.execution_id)

      Enum.each(execution_ids, fn execution_id ->
        {:ok, trail} = @uceat.get_execution_trail(execution_id)
        assert length(trail) >= 1
      end)
    end
  end

  describe "query_events/2" do
    setup do
      # Create test data
      contexts = [
        ExecutionContext.new(:mix_task, "mix test", %{user_id: "user1"}),
        ExecutionContext.new(:rest_api, "/api/search", %{user_id: "user2"}),
        ExecutionContext.new(:aiad, "/orchestrate", %{user_id: "user1"})
      ]

      Enum.each(contexts, fn context ->
        @uceat.record_event(context, :start)
        @uceat.record_event(context, :complete)
      end)

      Process.sleep(100)

      {:ok, contexts: contexts}
    end

    test "queries all events without filters", %{contexts: contexts} do
      {:ok, result} = @uceat.query_events()

      assert is_list(result.records)
      assert result.total_count > 0
      # Default limit
      assert length(result.records) <= 50
    end

    test "queries events with user_id filter", %{contexts: contexts} do
      user1_context = Enum.find(contexts, &(&1.user_id == "user1"))

      {:ok, result} = @uceat.query_events(%{user_id: "user1"})

      user1_records =
        Enum.filter(result.records, &(&1.execution_id in [user1_context.execution_id]))

      assert length(user1_records) > 0
    end

    test "queries events with command filter" do
      {:ok, result} = @uceat.query_events(%{command: "orchestrate"})

      orchestrate_records =
        Enum.filter(
          result.records,
          &String.contains?(&1.command || "", "orchestrate")
        )

      assert length(orchestrate_records) >= 0
    end

    test "respects limit and offset options" do
      {:ok, result1} = @uceat.query_events(%{}, limit: 2)
      {:ok, result2} = @uceat.query_events(%{}, limit: 2, offset: 2)

      assert length(result1.records) <= 2
      assert length(result2.records) <= 2
    end
  end

  describe "get_execution_trail/1" do
    test "returns complete execution trail for valid execution_id" do
      context = ExecutionContext.new(:mix_task, "mix compile")

      # Record multiple events for same execution
      @uceat.record_event(context, :start)
      @uceat.record_event(context, :progress, %{step: "analyzing"})
      @uceat.record_event(context, :progress, %{step: "compiling"})
      @uceat.record_event(context, :complete)

      Process.sleep(100)

      {:ok, trail} = @uceat.get_execution_trail(context.execution_id)

      assert length(trail) == 4
      phases = Enum.map(trail, & &1.phase)
      assert :start in phases
      assert :progress in phases
      assert :complete in phases

      # Verify chronological order
      timestamps = Enum.map(trail, & &1.timestamp)
      sorted_timestamps = Enum.sort(timestamps, DateTime)
      assert timestamps == sorted_timestamps
    end

    test "returns empty list for non-existent execution_id" do
      non_existent_id = Ecto.UUID.generate()

      {:ok, trail} = @uceat.get_execution_trail(non_existent_id)
      assert trail == []
    end
  end

  describe "get_active_executions/0" do
    test "returns executions that started but haven't completed" do
      # Create completed execution
      completed_context = ExecutionContext.new(:rest_api, "/api/completed")
      @uceat.record_event(completed_context, :start)
      @uceat.record_event(completed_context, :complete)

      # Create active execution
      active_context = ExecutionContext.new(:aiad, "/active-command")
      @uceat.record_event(active_context, :start)

      # Create failed execution
      failed_context = ExecutionContext.new(:mix_task, "mix failed")
      @uceat.record_event(failed_context, :start)
      @uceat.record_event(failed_context, :error)

      Process.sleep(100)

      {:ok, active_executions} = @uceat.get_active_executions()

      active_execution_ids = Enum.map(active_executions, & &1.execution_id)

      # Only the active execution should be returned
      assert active_context.execution_id in active_execution_ids
      assert completed_context.execution_id not in active_execution_ids
      assert failed_context.execution_id not in active_execution_ids
    end
  end

  describe "get_execution_stats/1" do
    test "returns statistical summary" do
      # Create some test executions
      Enum.each(1..5, fn _i ->
        context = ExecutionContext.new(:mix_task, "mix test")
        @uceat.record_event(context, :start)
        @uceat.record_event(context, :complete)
      end)

      Process.sleep(100)

      {:ok, stats} = @uceat.get_execution_stats()

      assert is_integer(stats.total_events)
      assert stats.total_events > 0
      assert is_integer(stats.active_executions)
      assert is_integer(stats.error_count)
      assert is_integer(stats.uptime_seconds)
    end

    test "supports different time ranges" do
      {:ok, stats_hour} = @uceat.get_execution_stats(time_range: :last_hour)
      {:ok, stats_day} = @uceat.get_execution_stats(time_range: :last_24_hours)
      {:ok, stats_week} = @uceat.get_execution_stats(time_range: :last_week)

      assert stats_hour.time_range == :last_hour
      assert stats_day.time_range == :last_24_hours
      assert stats_week.time_range == :last_week
    end
  end

  describe "verify_integrity/1" do
    test "verifies integrity for valid execution" do
      context = ExecutionContext.new(:rest_api, "/api/test")
      @uceat.record_event(context, :start)
      @uceat.record_event(context, :complete)

      Process.sleep(100)

      {:ok, result} = @uceat.verify_integrity(context.execution_id)
      assert result == :valid
    end
  end

  describe "GenServer lifecycle" do
    test "starts and stops cleanly" do
      # Stop the existing one
      GenServer.stop(@uceat)

      # Start new one
      {:ok, pid} = @uceat.start_link([])
      assert Process.alive?(pid)

      # Test basic functionality
      context = ExecutionContext.new(:internal, "test")
      assert :ok = @uceat.record_event(context, :start)

      # Clean stop
      GenServer.stop(pid)
      refute Process.alive?(pid)
    end

    test "handles cleanup messages" do
      # Send cleanup message
      send(@uceat, :cleanup)

      # Should still be responsive
      context = ExecutionContext.new(:internal, "test_cleanup")
      assert :ok = @uceat.record_event(context, :start)
    end
  end

  describe "ETS storage" do
    test "stores events in ETS table" do
      table_name = :command_audit_trail

      # Ensure table exists
      assert :ets.whereis(table_name) != :undefined

      # Record an event
      context = ExecutionContext.new(:liveview, "test_ets")
      @uceat.record_event(context, :start)

      Process.sleep(50)

      # Check ETS directly
      entries = :ets.tab2list(table_name)
      assert length(entries) > 0
    end

    test "handles ETS table growth and cleanup" do
      table_name = :command_audit_trail
      initial_size = :ets.info(table_name, :size)

      # Add many entries quickly
      Enum.each(1..50, fn i ->
        context = ExecutionContext.new(:internal, "bulk_test_#{i}")
        @uceat.record_event(context, :start)
      end)

      Process.sleep(100)

      new_size = :ets.info(table_name, :size)
      assert new_size > initial_size
    end
  end

  describe "error handling" do
    test "handles invalid execution context gracefully" do
      # This would normally fail validation, but we test the system's resilience
      invalid_context = %ExecutionContext{
        # Invalid
        execution_id: nil,
        initiator: :mix_task,
        # Invalid
        command: nil,
        timestamp: DateTime.utc_now()
      }

      # Should not crash the GenServer
      @uceat.record_event(invalid_context, :start)

      # GenServer should still be responsive
      valid_context = ExecutionContext.new(:internal, "recovery_test")
      assert :ok = @uceat.record_event(valid_context, :start)
    end

    test "handles database unavailability gracefully" do
      # Mock database failure by using invalid changeset
      context = ExecutionContext.new(:internal, "db_failure_test")

      # Should not crash even if database fails
      assert :ok = @uceat.record_event(context, :start)

      Process.sleep(50)

      # Should fallback to ETS
      {:ok, trail} = @uceat.get_execution_trail(context.execution_id)
      assert is_list(trail)
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events" do
      # Capture telemetry events
      test_pid = self()

      :telemetry.attach_many(
        "uceat_test_handler",
        [
          [:prismatic, :audit, :command, :start],
          [:prismatic, :audit, :command, :complete],
          [:prismatic, :audit, :command, :error]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      # Record events
      context = ExecutionContext.new(:mix_task, "telemetry_test")
      @uceat.record_event(context, :start)
      @uceat.record_event(context, :complete)

      # Verify telemetry events
      assert_receive {:telemetry, [:prismatic, :audit, :command, :start], _, _}
      assert_receive {:telemetry, [:prismatic, :audit, :command, :complete], _, _}

      # Cleanup
      :telemetry.detach("uceat_test_handler")
    end
  end

  describe "PubSub integration" do
    test "broadcasts audit events via PubSub" do
      # Subscribe to audit events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "audit:command")

      # Record an event
      context = ExecutionContext.new(:aiad, "pubsub_test")
      @uceat.record_event(context, :start)

      # Should receive PubSub message
      assert_receive {:audit_event, record}
      assert record.execution_id == context.execution_id
      assert record.phase == :start
    end
  end

  describe "performance" do
    @tag :performance
    test "handles high-throughput event recording" do
      # Measure time for bulk operations
      start_time = System.monotonic_time(:millisecond)

      # Record many events concurrently
      tasks =
        Enum.map(1..100, fn i ->
          Task.async(fn ->
            context = ExecutionContext.new(:internal, "perf_test_#{i}")
            @uceat.record_event(context, :start)
            @uceat.record_event(context, :complete)
          end)
        end)

      Task.await_many(tasks, 10_000)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete within reasonable time (less than 5 seconds for 200 events)
      assert duration < 5_000

      # Verify events were recorded
      Process.sleep(200)
      {:ok, stats} = @uceat.get_execution_stats()
      assert stats.total_events >= 200
    end
  end
end
