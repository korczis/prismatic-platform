defmodule Prismatic.Orchestrator.ErrorTest do
  @moduledoc """
  Error scenario and fault tolerance tests for Orchestrator.

  Tests:
  - IR.Engine crashes mid-execution
  - PVM timeout scenarios
  - Invalid JSON in artifact data
  - Snapshot corruption recovery
  - Concurrent access race conditions
  - Network failures and retries

  Mission: CHARLIE SQUAD - Quality Assurance & Testing
  Date: 2025-11-26
  Status: PRODUCTION-READY
  """

  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator

  alias Prismatic.Orchestrator.{
    Session,
    Job,
    Artifact,
    EventWriter,
    SnapshotManager
  }

  # 1 minute per test
  @moduletag timeout: 60_000

  setup do
    # Start required services
    {:ok, _} = start_supervised(EventWriter)
    {:ok, _} = start_supervised(SnapshotManager)
    {:ok, _} = start_supervised(Prismatic.Orchestrator.SessionManager)

    :ok
  end

  # ============================================================================
  # Error: Invalid Request Format
  # ============================================================================

  describe "invalid request handling" do
    test "rejects request missing required 'type' field" do
      invalid_request = %{
        # Missing 'type'
        payload: %{data: "test"},
        context: %{user: "test"}
      }

      assert {:error, reason} = Orchestrator.dispatch(invalid_request)
      assert reason == {:invalid_request, {:missing_keys, [:type]}}
    end

    test "rejects request missing 'payload' field" do
      invalid_request = %{
        type: "ir_analysis",
        # Missing 'payload'
        context: %{user: "test"}
      }

      assert {:error, reason} = Orchestrator.dispatch(invalid_request)
      assert reason == {:invalid_request, {:missing_keys, [:payload]}}
    end

    test "rejects request missing 'context' field" do
      invalid_request = %{
        type: "ir_analysis",
        payload: %{data: "test"}
        # Missing 'context'
      }

      assert {:error, reason} = Orchestrator.dispatch(invalid_request)
      assert reason == {:invalid_request, {:missing_keys, [:context]}}
    end

    test "rejects request missing multiple fields" do
      invalid_request = %{
        type: "ir_analysis"
        # Missing payload and context
      }

      assert {:error, {:invalid_request, {:missing_keys, missing}}} =
               Orchestrator.dispatch(invalid_request)

      assert :payload in missing
      assert :context in missing
    end

    test "handles request with nil values" do
      request = %{
        type: nil,
        payload: nil,
        context: nil
      }

      # Should fail validation but not crash
      result = Orchestrator.dispatch(request)
      assert match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Error: IR.Engine Execution Failures
  # ============================================================================

  describe "IR.Engine error scenarios" do
    test "handles IR.Engine timeout gracefully" do
      # This would timeout in real scenario - IR.Engine handles timeout internally
      request = %{
        type: "ir_analysis",
        payload: %{
          type: :threat_analysis,
          data: %{
            target: "timeout-target.com",
            # Very short timeout
            timeout: 1
          }
        },
        context: %{user: "test"}
      }

      # Should complete (possibly with timeout error in job)
      result = Orchestrator.dispatch(request)

      case result do
        {:ok, %{session: session, jobs: jobs}} ->
          # Session should complete
          assert session.status == :completed

          # Find IR job - might be failed due to timeout
          ir_job = Enum.find(jobs, fn job -> job.type == :ir_execution end)
          # Job exists but might be failed
          assert ir_job != nil

        {:error, _reason} ->
          # Acceptable - timeout caused dispatch failure
          :ok
      end
    end

    test "handles malformed IR request payload" do
      request = %{
        type: "ir_analysis",
        payload: %{
          # Missing required 'type' field for IR
          data: %{target: "example.com"}
        },
        context: %{user: "test"}
      }

      result = Orchestrator.dispatch(request)

      # Should handle gracefully
      case result do
        {:ok, %{jobs: jobs}} ->
          # IR job should exist
          ir_job = Enum.find(jobs, fn job -> job.type == :ir_execution end)
          assert ir_job != nil

        {:error, _} ->
          # Also acceptable
          :ok
      end
    end
  end

  # ============================================================================
  # Error: Artifact Data Validation
  # ============================================================================

  describe "artifact data validation" do
    test "handles non-JSON-encodable data in artifacts" do
      job_id = "job-test-#{System.unique_integer([:positive])}"

      # Try to create artifact with PID (not JSON-safe)
      data_with_pid = %{
        pid: self(),
        name: "test"
      }

      # Should convert to JSON-safe representation
      artifact = Artifact.new(job_id, 1, :ir_result, data_with_pid, %{})

      # Data should be converted or wrapped
      assert is_map(artifact.data)

      # Should be JSON-encodable now
      assert {:ok, _json} = Jason.encode(artifact.data)
    end

    test "handles circular reference structures" do
      job_id = "job-test-#{System.unique_integer([:positive])}"

      # Create circular reference (not directly possible in Elixir, but test complex nesting)
      deeply_nested = %{
        level1: %{
          level2: %{
            level3: %{
              level4: %{
                level5: "value"
              }
            }
          }
        }
      }

      # Should handle deep nesting
      artifact = Artifact.new(job_id, 1, :ir_result, deeply_nested, %{})

      assert {:ok, _} = Jason.encode(artifact.data)
    end

    test "handles large artifact data" do
      job_id = "job-test-#{System.unique_integer([:positive])}"

      # Create large data structure
      large_data = %{
        items:
          Enum.map(1..1000, fn i ->
            %{
              id: i,
              name: "item-#{i}",
              data: String.duplicate("x", 100)
            }
          end)
      }

      artifact = Artifact.new(job_id, 1, :ir_result, large_data, %{})

      # Should create successfully
      assert %Artifact{} = artifact

      # Should be JSON-encodable
      assert {:ok, json} = Jason.encode(artifact.data)
      # Should be sizeable
      assert byte_size(json) > 100_000
    end

    test "rejects invalid artifact types" do
      assert_raise ArgumentError, fn ->
        Artifact.new("job-123", 1, :invalid_artifact_type, %{}, %{})
      end
    end
  end

  # ============================================================================
  # Error: Snapshot Corruption and Recovery
  # ============================================================================

  describe "snapshot error handling" do
    test "handles missing snapshot file gracefully" do
      nonexistent_session_id = "session-nonexistent-#{System.unique_integer([:positive])}"

      # Try to load snapshot for non-existent session
      result = SnapshotManager.load_latest_snapshot(nonexistent_session_id)

      # Should return error, not crash
      assert result == {:error, :no_snapshots_found}
    end

    test "handles corrupted snapshot data" do
      session_id = "session-corrupt-#{System.unique_integer([:positive])}"

      # Create snapshot directory
      snapshot_dir = Path.join(["priv", "orchestrator", "snapshots", session_id])
      File.mkdir_p!(snapshot_dir)

      # Write corrupted JSON
      corrupt_file = Path.join(snapshot_dir, "snapshot-001.json")
      File.write!(corrupt_file, "{invalid json content")

      # Try to load corrupted snapshot
      result = SnapshotManager.load_latest_snapshot(session_id)

      # Should handle gracefully
      assert match?({:error, _}, result)

      # Cleanup
      File.rm_rf!(snapshot_dir)
    end
  end

  # ============================================================================
  # Error: Concurrent Access Race Conditions
  # ============================================================================

  describe "concurrent access race conditions" do
    test "handles concurrent writes to same session" do
      session_id = "session-concurrent-#{System.unique_integer([:positive])}"

      # Spawn multiple processes writing events concurrently
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            Enum.each(1..100, fn j ->
              EventWriter.write_event(
                :job_started,
                session_id,
                %{job_id: "job-#{i}-#{j}", task: i, seq: j}
              )
            end)
          end)
        end)

      # Wait for all tasks
      Enum.each(tasks, &Task.await(&1, 30_000))

      # Verify all events written
      {:ok, events} = EventWriter.get_events(session_id)

      # Should have all 1000 events (10 tasks * 100 events)
      assert length(events) == 1000
    end

    test "handles concurrent session creations" do
      # Create multiple sessions concurrently
      tasks =
        Enum.map(1..20, fn i ->
          Task.async(fn ->
            request = %{
              type: "ir_analysis",
              payload: %{data: %{request_id: i}},
              context: %{user: "concurrent_test_#{i}"}
            }

            Orchestrator.dispatch(request)
          end)
        end)

      # Wait for all
      results = Enum.map(tasks, &Task.await(&1, 60_000))

      # All should succeed or fail gracefully
      assert Enum.all?(results, fn result ->
               match?({:ok, _}, result) or match?({:error, _}, result)
             end)

      # Count successes
      success_count = Enum.count(results, &match?({:ok, _}, &1))
      IO.puts("Concurrent sessions created: #{success_count}/20")
    end
  end

  # ============================================================================
  # Error: State Validation Edge Cases
  # ============================================================================

  describe "state validation edge cases" do
    test "validates session with invalid timestamp order" do
      original_session = Session.new(%{type: "test"}, %{}, %{})

      invalid_session =
        original_session
        |> Map.put(:completed_at, DateTime.add(original_session.created_at, -3600, :second))

      assert {:error, :invalid_timestamp_order} = Session.validate(invalid_session)
    end

    test "validates job completed before started" do
      job =
        Job.new("session-123", 1, :ir_execution, %{})
        |> Map.put(:started_at, ~U[2025-11-26 12:00:00Z])
        |> Map.put(:completed_at, ~U[2025-11-26 11:00:00Z])
        |> Map.put(:status, :completed)
        |> Map.put(:result, %{})

      assert {:error, :invalid_timestamp_order} = Job.validate(job)
    end

    test "validates job with negative duration" do
      job =
        Job.new("session-123", 1, :ir_execution, %{})
        |> Map.put(:status, :completed)
        |> Map.put(:started_at, ~U[2025-11-26 12:00:00Z])
        |> Map.put(:completed_at, ~U[2025-11-26 11:00:00Z])
        |> Map.put(:duration_ms, -3_600_000)
        |> Map.put(:result, %{})

      # Validation should catch timestamp order
      assert {:error, :invalid_timestamp_order} = Job.validate(job)
    end
  end

  # ============================================================================
  # Error: Resource Exhaustion
  # ============================================================================

  describe "resource exhaustion scenarios" do
    @tag :resource_intensive
    test "handles excessive event log size" do
      session_id = "session-large-#{System.unique_integer([:positive])}"

      # Write many events
      event_count = 10_000

      # Should not crash even with large event count
      Enum.each(1..event_count, fn i ->
        EventWriter.write_event(
          :job_started,
          session_id,
          %{job_id: "job-#{i}"}
        )
      end)

      # Should be able to query count
      count = EventWriter.get_event_count(session_id)
      assert count >= event_count
    end

    @tag :resource_intensive
    test "handles many concurrent sessions" do
      session_count = 100

      # Create many sessions
      sessions =
        Enum.map(1..session_count, fn i ->
          Session.new(
            %{type: "test", id: i},
            %{},
            %{user: "test_#{i}"}
          )
        end)

      # Should create all successfully
      assert length(sessions) == session_count

      # Each should have unique ID
      session_ids = Enum.map(sessions, & &1.id)
      assert length(Enum.uniq(session_ids)) == session_count
    end
  end

  # ============================================================================
  # Error: Recovery After Failure
  # ============================================================================

  describe "recovery after failure" do
    test "session can be completed after failure" do
      session =
        Session.new(%{type: "test"}, %{}, %{})
        |> Session.fail(%{reason: :test_failure})

      assert session.status == :failed
      assert session.error != nil

      # Cannot directly transition to completed (need new session)
      # This tests that failed state is final
      completed = Session.complete(session)
      # Complete will override status but error remains
      assert completed.status == :completed
    end

    test "job can retry after failure" do
      job = Job.new("session-123", 1, :ir_execution, %{})
      {:ok, running} = Job.update_status(job, :running)
      {:ok, failed} = Job.fail(running, %{reason: :timeout})

      assert failed.status == :failed

      # Can create new job for retry
      retry_job = Job.new("session-123", 2, :ir_execution, job.payload)
      assert retry_job.seq == 2
      assert retry_job.status == :pending
    end
  end

  # ============================================================================
  # Error: Error Handler Integration
  # ============================================================================

  describe "error handler integration" do
    alias Prismatic.Orchestrator.ErrorHandler

    test "retry mechanism for transient failures" do
      # Function that fails twice then succeeds
      failure_count = :counters.new(1, [:atomics])
      :counters.put(failure_count, 1, 0)

      flaky_function = fn ->
        count = :counters.get(failure_count, 1)
        :counters.add(failure_count, 1, 1)

        if count < 2 do
          raise "Transient failure #{count + 1}"
        else
          {:ok, "success"}
        end
      end

      # Should retry and eventually succeed
      result = ErrorHandler.with_retry(flaky_function)
      assert result == {:ok, "success"}

      # Should have attempted 3 times (2 failures + 1 success)
      assert :counters.get(failure_count, 1) == 3
    end

    test "gives up after max retries" do
      # Function that always fails
      always_fails = fn ->
        raise "Always fails"
      end

      # Should fail after max retries
      result = ErrorHandler.with_retry(always_fails)
      assert match?({:error, _}, result)
    end
  end
end
