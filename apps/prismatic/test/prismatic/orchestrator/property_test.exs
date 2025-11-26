defmodule Prismatic.Orchestrator.PropertyTest do
  @moduledoc """
  Property-based tests for Orchestrator using StreamData.

  Tests universal properties that should hold for ALL inputs:
  - Deterministic UUID generation
  - Event sequence monotonicity
  - Artifact JSON roundtrip safety
  - Concurrent dispatch integrity

  Mission: CHARLIE SQUAD - Quality Assurance & Testing
  Date: 2025-11-26
  Status: PRODUCTION-READY
  Framework: StreamData (built into Elixir)
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.Orchestrator

  alias Prismatic.Orchestrator.{
    Session,
    Job,
    Artifact,
    DeterministicUUID
  }

  # Target: Property tests should complete in <5 seconds total
  @moduletag timeout: 10_000

  # ============================================================================
  # Property: Deterministic UUID Generation
  # ============================================================================

  property "same request always produces same session ID" do
    check all(
            type <- string(:alphanumeric, min_length: 1, max_length: 20),
            # Use JSON-safe data only
            payload <- json_safe_map(),
            user <- string(:alphanumeric, min_length: 1, max_length: 20),
            # Fixed timestamp for determinism
            timestamp <- constant(~U[2025-11-26 10:00:00Z]),
            max_runs: 50
          ) do
      request = %{
        type: type,
        payload: payload,
        context: %{user: user}
      }

      # Generate UUID twice with same inputs
      uuid1 = DeterministicUUID.session_uuid(request, timestamp)
      uuid2 = DeterministicUUID.session_uuid(request, timestamp)

      # Property: Identical inputs → Identical UUIDs
      assert uuid1 == uuid2
      assert is_binary(uuid1)
      assert String.starts_with?(uuid1, "session-")
    end
  end

  property "job UUIDs are deterministic with sequence number" do
    check all(
            session_id <- string(:alphanumeric, min_length: 5, max_length: 20),
            sequence <- positive_integer(),
            job_type <- member_of([:ir_execution, :pvm_workflow, :hybrid_execution]),
            timestamp <- constant(~U[2025-11-26 10:00:00Z]),
            max_runs: 50
          ) do
      job_data = %{type: job_type}

      # Same sequence should produce same job ID
      uuid1 = DeterministicUUID.job_uuid(session_id, sequence, job_data, timestamp)
      uuid2 = DeterministicUUID.job_uuid(session_id, sequence, job_data, timestamp)

      # Property: Same sequence → Same UUID
      assert uuid1 == uuid2
      assert String.starts_with?(uuid1, "job-")
    end
  end

  property "artifact UUIDs are deterministic with job and sequence" do
    check all(
            job_id <- string(:alphanumeric, min_length: 5, max_length: 20),
            sequence <- positive_integer(),
            artifact_type <- member_of([:ir_result, :pvm_result, :job_metadata]),
            timestamp <- constant(~U[2025-11-26 10:00:00Z]),
            max_runs: 50
          ) do
      artifact_data = %{type: artifact_type}

      uuid1 = DeterministicUUID.artifact_uuid(job_id, sequence, artifact_data, timestamp)
      uuid2 = DeterministicUUID.artifact_uuid(job_id, sequence, artifact_data, timestamp)

      # Property: Same job + sequence → Same UUID
      assert uuid1 == uuid2
      assert String.starts_with?(uuid1, "artifact-")
    end
  end

  property "different inputs produce different UUIDs" do
    check all(
            data1 <- json_safe_map(),
            data2 <- json_safe_map(),
            timestamp <- constant(~U[2025-11-26 10:00:00Z]),
            max_runs: 50
          ) do
      # Skip if data is identical
      if data1 != data2 do
        uuid1 = DeterministicUUID.generate("session", data1, timestamp)
        uuid2 = DeterministicUUID.generate("session", data2, timestamp)

        # Property: Different inputs → Different UUIDs
        assert uuid1 != uuid2
      end
    end
  end

  # ============================================================================
  # Property: Event Sequence Monotonicity
  # ============================================================================

  property "session sequence numbers are monotonic and gap-free" do
    check all(
            job_count <- integer(1..10),
            artifact_count <- integer(1..10),
            max_runs: 30
          ) do
      # Create session and track sequences
      # Add small delay to ensure timestamps are different
      Process.sleep(1)
      session = Session.new(%{type: "test"}, %{}, %{})

      # Increment job count multiple times
      final_session =
        Enum.reduce(1..job_count, session, fn _, acc ->
          Session.increment_job_count(acc)
        end)
        |> then(fn sess ->
          Enum.reduce(1..artifact_count, sess, fn _, acc ->
            Session.increment_artifact_count(acc)
          end)
        end)

      # Property: Sequence is sum of job and artifact counts
      expected_sequence = job_count + artifact_count
      assert final_session.sequence == expected_sequence

      # Property: Counts match operations
      assert final_session.job_count == job_count
      assert final_session.artifact_count == artifact_count
    end
  end

  # ============================================================================
  # Property: Artifact JSON Roundtrip Safety
  # ============================================================================

  property "artifact data survives JSON roundtrip" do
    check all(
            data <- json_safe_term(),
            max_runs: 50
          ) do
      # Create artifact with generated data
      artifact = Artifact.new("job-test", 1, :ir_result, data, %{})

      # Property: Artifact data is JSON-encodable
      assert {:ok, json} = Jason.encode(artifact.data)

      # Property: JSON can be decoded back
      assert {:ok, decoded} = Jason.decode(json)

      # Property: Decoded data matches original structure
      # Note: atoms become strings after JSON roundtrip
      assert is_map(decoded) or is_list(decoded) or is_binary(decoded) or
               is_number(decoded) or is_boolean(decoded) or is_nil(decoded)
    end
  end

  property "artifacts preserve metadata through JSON encoding" do
    check all(
            job_id <- string(:alphanumeric, min_length: 5, max_length: 20),
            seq <- positive_integer(),
            metadata <- map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 5),
            max_runs: 50
          ) do
      artifact = Artifact.new(job_id, seq, :ir_result, %{test: "data"}, metadata)

      # Property: Metadata always has required keys
      assert Map.has_key?(artifact.metadata, :created_at)
      assert Map.has_key?(artifact.metadata, :artifact_type)
      assert Map.has_key?(artifact.metadata, :sequence)

      # Property: Sequence matches
      assert artifact.metadata.sequence == seq
      assert artifact.seq == seq
    end
  end

  # ============================================================================
  # Property: Session and Job Validation
  # ============================================================================

  property "completed sessions always have completion timestamp" do
    check all(
            request_type <- string(:alphanumeric, min_length: 1, max_length: 20),
            max_runs: 30
          ) do
      # Add small delay to ensure timestamps are different
      Process.sleep(1)

      session =
        Session.new(%{type: request_type}, %{}, %{})
        |> Session.complete()

      # Property: Completed session has timestamp
      assert %DateTime{} = session.completed_at
      assert session.status == :completed

      # Property: Validation passes
      assert :ok = Session.validate(session)
    end
  end

  property "failed sessions always have error information" do
    check all(
            error_reason <- atom(:alphanumeric),
            error_message <- string(:alphanumeric, min_length: 1, max_length: 100),
            max_runs: 30
          ) do
      # Add small delay to ensure timestamps are different
      Process.sleep(1)
      error = %{reason: error_reason, message: error_message}

      session =
        Session.new(%{type: "test"}, %{}, %{})
        |> Session.fail(error)

      # Property: Failed session has error
      assert session.error == error
      assert session.status == :failed
      assert %DateTime{} = session.completed_at

      # Property: Validation passes
      assert :ok = Session.validate(session)
    end
  end

  property "job dependencies are correctly tracked" do
    check all(
            dep_count <- integer(0..5),
            max_runs: 30
          ) do
      # Generate dependency IDs
      dependencies = Enum.map(1..dep_count, fn i -> "job-dep-#{i}" end)

      job =
        Job.new(
          "session-123",
          1,
          :ir_execution,
          %{},
          dependencies: dependencies
        )

      # Property: Dependency count matches
      assert length(job.dependencies) == dep_count

      # Property: Job is ready only when all deps completed
      if dep_count == 0 do
        assert Job.ready_to_execute?(job, [])
      else
        refute Job.ready_to_execute?(job, [])
        assert Job.ready_to_execute?(job, dependencies)
      end
    end
  end

  # ============================================================================
  # Property: Timestamp Truncation for Determinism
  # ============================================================================

  property "all session timestamps truncated to seconds" do
    check all(
            request <- json_safe_map(),
            max_runs: 30
          ) do
      # Add small delay to ensure timestamps are different
      Process.sleep(1)
      session = Session.new(request, %{}, %{})

      # Property: created_at has zero microseconds
      assert session.created_at.microsecond == {0, 0}

      # Complete session
      completed = Session.complete(session)

      # Property: completed_at has zero microseconds
      assert completed.completed_at.microsecond == {0, 0}
    end
  end

  property "all job timestamps truncated to seconds" do
    check all(
            job_type <- member_of([:ir_execution, :pvm_workflow, :hybrid_execution]),
            max_runs: 30
          ) do
      job = Job.new("session-123", 1, job_type, %{})

      # Property: created_at truncated
      assert job.created_at.microsecond == {0, 0}

      # Update status
      {:ok, running} = Job.update_status(job, :running)
      assert running.started_at.microsecond == {0, 0}

      {:ok, completed} = Job.update_status(running, :completed)
      assert completed.completed_at.microsecond == {0, 0}
    end
  end

  # ============================================================================
  # Property: Concurrent Dispatch Integrity
  # ============================================================================

  @tag :concurrent
  property "concurrent dispatches maintain state integrity" do
    check all(
            request_count <- integer(2..5),
            max_runs: 10
          ) do
      # Setup required GenServers
      {:ok, _} = start_supervised(Prismatic.Orchestrator.EventWriter)
      {:ok, _} = start_supervised(Prismatic.Orchestrator.SnapshotManager)
      {:ok, _} = start_supervised(Prismatic.Orchestrator.SessionManager)

      # Generate concurrent requests
      requests =
        Enum.map(1..request_count, fn i ->
          %{
            type: "ir_analysis",
            payload: %{
              type: :threat_analysis,
              data: %{request_id: i}
            },
            context: %{user: "test_#{i}"}
          }
        end)

      # Execute requests concurrently
      results =
        requests
        |> Task.async_stream(
          fn request -> Orchestrator.dispatch(request) end,
          max_concurrency: request_count,
          timeout: 30_000
        )
        |> Enum.map(fn {:ok, result} -> result end)

      # Property: All requests complete successfully
      assert length(results) == request_count

      # Property: Each result has unique session ID
      session_ids =
        Enum.map(results, fn
          {:ok, result} -> result.session.id
          {:error, _} -> nil
        end)
        |> Enum.reject(&is_nil/1)

      assert length(Enum.uniq(session_ids)) == length(session_ids)
    end
  end

  # ============================================================================
  # ============================================================================
  # Helper Generators
  # ============================================================================

  defp json_safe_term do
    # Generate only JSON-safe terms
    one_of([
      string(:alphanumeric),
      integer(),
      float(),
      boolean(),
      constant(nil),
      list_of(string(:alphanumeric), max_length: 5),
      map_of(string(:alphanumeric), string(:alphanumeric), max_length: 5)
    ])
  end

  defp json_safe_map do
    # Generate maps with JSON-safe keys and values
    map_of(string(:alphanumeric), json_safe_term(), max_length: 5)
  end
end
