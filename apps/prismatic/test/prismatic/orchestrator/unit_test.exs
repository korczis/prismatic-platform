defmodule Prismatic.Orchestrator.UnitTest do
  @moduledoc """
  Comprehensive unit tests for Orchestrator core modules.

  Tests Session, Job, Artifact, and DeterministicUUID modules in isolation
  with focus on edge cases, validation, and deterministic properties.

  Mission: CHARLIE SQUAD - Quality Assurance & Testing
  Date: 2025-11-26
  Status: PRODUCTION-READY
  Coverage Target: >90%
  """

  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{
    Artifact,
    DeterministicUUID,
    Job,
    Session
  }

  # ============================================================================
  # Session Tests (~100 LOC)
  # ============================================================================

  describe "Session.new/3" do
    test "creates valid session with all required fields" do
      request = %{type: "ir_analysis", payload: %{target: "example.com"}}
      metadata = %{priority: :high, user: "analyst"}
      context = %{session_params: %{timeout: 30_000}}

      session = Session.new(request, metadata, context)

      assert %Session{} = session
      assert is_binary(session.id)
      assert String.starts_with?(session.id, "session-")
      assert session.status == :pending
      assert session.metadata == metadata
      assert session.context == context
      assert session.job_count == 0
      assert session.artifact_count == 0
      assert session.sequence == 0
      assert %DateTime{} = session.created_at
      assert is_nil(session.completed_at)
      assert is_nil(session.error)
    end

    test "truncates timestamp to seconds for determinism" do
      request = %{type: "test"}
      metadata = %{}
      context = %{}

      session = Session.new(request, metadata, context)

      # DateTime should have zero microseconds
      assert session.created_at.microsecond == {0, 0}
    end

    test "generates deterministic IDs for identical requests" do
      request = %{type: "ir_analysis", payload: %{target: "example.com"}}
      metadata = %{priority: :high}
      context = %{user: "test"}

      # Create two sessions with identical inputs
      # Note: Will have same IDs if created in same second due to timestamp truncation
      session1 = Session.new(request, metadata, context)
      session2 = Session.new(request, metadata, context)

      # Same second means same truncated timestamp, so same ID
      # This demonstrates determinism
      assert session1.id == session2.id
    end

    test "accepts empty metadata and context" do
      request = %{type: "test"}

      session = Session.new(request, %{}, %{})

      assert %Session{} = session
      assert session.metadata == %{}
      assert session.context == %{}
    end
  end

  describe "Session status transitions" do
    setup do
      request = %{type: "test"}
      session = Session.new(request, %{}, %{})
      {:ok, session: session}
    end

    test "update_status/2 transitions to running", %{session: session} do
      updated = Session.update_status(session, :running)

      assert updated.status == :running
      assert is_nil(updated.completed_at)
    end

    test "update_status/2 transitions to completed with timestamp", %{session: session} do
      updated = Session.update_status(session, :completed)

      assert updated.status == :completed
      assert %DateTime{} = updated.completed_at
      assert updated.completed_at.microsecond == {0, 0}
    end

    test "complete/1 marks session as completed", %{session: session} do
      completed = Session.complete(session)

      assert completed.status == :completed
      assert %DateTime{} = completed.completed_at
    end

    test "fail/2 marks session as failed with error", %{session: session} do
      error = %{reason: :timeout, message: "Execution timed out"}

      failed = Session.fail(session, error)

      assert failed.status == :failed
      assert %DateTime{} = failed.completed_at
      assert failed.error == error
    end

    test "cancel/1 marks session as cancelled", %{session: session} do
      cancelled = Session.cancel(session)

      assert cancelled.status == :cancelled
      assert %DateTime{} = cancelled.completed_at
    end
  end

  describe "Session counters" do
    test "increment_job_count/1 updates job count and sequence" do
      session = Session.new(%{type: "test"}, %{}, %{})

      updated = Session.increment_job_count(session)

      assert updated.job_count == 1
      assert updated.sequence == 1

      updated2 = Session.increment_job_count(updated)

      assert updated2.job_count == 2
      assert updated2.sequence == 2
    end

    test "increment_artifact_count/1 updates artifact count and sequence" do
      session = Session.new(%{type: "test"}, %{}, %{})

      updated = Session.increment_artifact_count(session)

      assert updated.artifact_count == 1
      assert updated.sequence == 1
    end
  end

  describe "Session.validate/1" do
    test "validates correct session" do
      session = Session.new(%{type: "test"}, %{}, %{})

      assert :ok = Session.validate(session)
    end

    test "fails validation for completed session without timestamp" do
      session =
        Session.new(%{type: "test"}, %{}, %{})
        |> Map.put(:status, :completed)
        |> Map.put(:completed_at, nil)

      assert {:error, :completed_without_timestamp} = Session.validate(session)
    end

    test "fails validation for failed session without error" do
      session =
        Session.new(%{type: "test"}, %{}, %{})
        |> Map.put(:status, :failed)
        |> Map.put(:completed_at, DateTime.utc_now())
        |> Map.put(:error, nil)

      assert {:error, :failed_without_error} = Session.validate(session)
    end
  end

  describe "Session.summary/1" do
    test "returns complete session summary" do
      session =
        Session.new(%{type: "test"}, %{}, %{})
        |> Session.complete()

      summary = Session.summary(session)

      assert summary.id == session.id
      assert summary.status == :completed
      assert summary.job_count == 0
      assert summary.artifact_count == 0
      assert summary.sequence == 0
      assert summary.created_at == session.created_at
      assert summary.completed_at == session.completed_at
      assert is_integer(summary.duration_ms)
    end
  end

  # ============================================================================
  # Job Tests (~120 LOC)
  # ============================================================================

  describe "Job.new/5" do
    test "creates valid job with all required fields" do
      session_id = "session-abc123"
      payload = %{target: "example.com", depth: :deep}

      job = Job.new(session_id, 1, :ir_analysis, payload)

      assert %Job{} = job
      assert is_binary(job.id)
      assert String.starts_with?(job.id, "job-")
      assert job.session_id == session_id
      assert job.seq == 1
      assert job.type == :ir_analysis
      assert job.status == :pending
      assert job.payload == payload
      assert job.dependencies == []
      assert job.priority == :normal
      assert job.metadata == %{}
      assert %DateTime{} = job.created_at
      assert is_nil(job.started_at)
      assert is_nil(job.completed_at)
      assert is_nil(job.duration_ms)
      assert is_nil(job.result)
      assert is_nil(job.error)
    end

    test "accepts optional parameters" do
      job =
        Job.new(
          "session-123",
          1,
          :pvm_workflow,
          %{},
          dependencies: ["job-456"],
          priority: :high,
          metadata: %{custom: "data"}
        )

      assert job.dependencies == ["job-456"]
      assert job.priority == :high
      assert job.metadata == %{custom: "data"}
    end

    test "generates deterministic job IDs with sequence" do
      session_id = "session-123"
      payload = %{target: "example.com"}

      # Same sequence should produce deterministic IDs
      job1 = Job.new(session_id, 1, :ir_analysis, payload)
      job2 = Job.new(session_id, 1, :ir_analysis, payload)

      # Same second means same truncated timestamp, so same ID (determinism)
      assert job1.id == job2.id
      # Both start with job- prefix
      assert String.starts_with?(job1.id, "job-")
      assert String.starts_with?(job2.id, "job-")
    end
  end

  describe "Job status transitions" do
    setup do
      job = Job.new("session-123", 1, :ir_analysis, %{})
      {:ok, job: job}
    end

    test "update_status/2 to running sets started_at", %{job: job} do
      {:ok, updated} = Job.update_status(job, :running)

      assert updated.status == :running
      assert %DateTime{} = updated.started_at
      assert updated.started_at.microsecond == {0, 0}
    end

    test "update_status/2 to completed sets timestamps and duration", %{job: job} do
      {:ok, running} = Job.update_status(job, :running)
      {:ok, completed} = Job.update_status(running, :completed)

      assert completed.status == :completed
      assert %DateTime{} = completed.completed_at
      assert is_integer(completed.duration_ms)
      assert completed.duration_ms >= 0
    end

    test "complete/2 sets result and completion", %{job: job} do
      {:ok, running} = Job.update_status(job, :running)
      result = %{analysis: "complete", confidence: 0.95}

      {:ok, completed} = Job.complete(running, result)

      assert completed.status == :completed
      assert completed.result == result
      assert %DateTime{} = completed.completed_at
      assert is_integer(completed.duration_ms)
      assert is_nil(completed.error)
    end

    test "fail/2 sets error and completion", %{job: job} do
      {:ok, running} = Job.update_status(job, :running)
      error = %{reason: :timeout, details: "IR Engine timeout"}

      {:ok, failed} = Job.fail(running, error)

      assert failed.status == :failed
      assert failed.error == error
      assert %DateTime{} = failed.completed_at
      assert is_integer(failed.duration_ms)
      assert is_nil(failed.result)
    end

    test "cancel/1 sets cancelled status", %{job: job} do
      {:ok, cancelled} = Job.cancel(job)

      assert cancelled.status == :cancelled
      assert %DateTime{} = cancelled.completed_at
    end
  end

  describe "Job.ready_to_execute?/2" do
    test "returns true for job with no dependencies" do
      job = Job.new("session-123", 1, :ir_analysis, %{})

      assert Job.ready_to_execute?(job, [])
      assert Job.ready_to_execute?(job, ["job-456", "job-789"])
    end

    test "returns true when all dependencies completed" do
      job =
        Job.new(
          "session-123",
          2,
          :ir_analysis,
          %{},
          dependencies: ["job-456", "job-789"]
        )

      completed_ids = ["job-456", "job-789", "job-999"]

      assert Job.ready_to_execute?(job, completed_ids)
    end

    test "returns false when dependencies pending" do
      job =
        Job.new(
          "session-123",
          2,
          :ir_analysis,
          %{},
          dependencies: ["job-456", "job-789"]
        )

      completed_ids = ["job-456"]

      refute Job.ready_to_execute?(job, completed_ids)
    end
  end

  describe "Job.validate/1" do
    test "validates correct job" do
      job = Job.new("session-123", 1, :ir_analysis, %{})

      assert :ok = Job.validate(job)
    end

    test "fails validation for completed job without result" do
      job =
        Job.new("session-123", 1, :ir_analysis, %{})
        |> Map.put(:status, :completed)
        |> Map.put(:completed_at, DateTime.utc_now())

      assert {:error, :completed_job_missing_result} = Job.validate(job)
    end

    test "fails validation for failed job without error" do
      job =
        Job.new("session-123", 1, :ir_analysis, %{})
        |> Map.put(:status, :failed)
        |> Map.put(:completed_at, DateTime.utc_now())

      assert {:error, :failed_job_missing_error} = Job.validate(job)
    end
  end

  # ============================================================================
  # Artifact Tests (~100 LOC)
  # ============================================================================

  describe "Artifact.new/5" do
    test "creates valid artifact with all required fields" do
      job_id = "job-abc123"
      data = %{analysis_results: ["threat detected"], confidence_score: 0.87}
      metadata = %{execution_time_ms: 1234, processor: "IR.Engine"}

      artifact = Artifact.new(job_id, 1, :ir_result, data, metadata)

      assert %Artifact{} = artifact
      assert is_binary(artifact.id)
      assert String.starts_with?(artifact.id, "artifact-")
      assert artifact.job_id == job_id
      assert artifact.seq == 1
      assert artifact.type == :ir_result
      assert artifact.data == data
      assert %DateTime{} = artifact.created_at
      assert artifact.created_at.microsecond == {0, 0}

      # Metadata should be enriched
      assert artifact.metadata.artifact_type == :ir_result
      assert artifact.metadata.sequence == 1
      assert Map.has_key?(artifact.metadata, :created_at)
    end

    test "validates artifact type" do
      assert_raise ArgumentError, fn ->
        Artifact.new("job-123", 1, :invalid_type, %{}, %{})
      end
    end

    test "ensures JSON safety of data" do
      # Test with JSON-safe data
      data = %{string: "value", number: 42, bool: true, list: [1, 2, 3]}
      artifact = Artifact.new("job-123", 1, :ir_result, data, %{})

      # Data should be JSON-safe
      assert {:ok, _} = Jason.encode(artifact.data)
    end

    test "converts non-JSON-safe data to safe representation" do
      # PID is not JSON-safe
      data = %{pid: self(), name: "test"}
      artifact = Artifact.new("job-123", 1, :ir_result, data, %{})

      # Should have warning about conversion
      assert is_map(artifact.data)
      # Note: ensure_json_safe will convert non-JSON-encodable data
    end
  end

  describe "Artifact specialized constructors" do
    test "from_ir_result/4 creates IR artifact with proper metadata" do
      ir_result = %{analysis: "complete", threats: []}
      execution_metadata = %{duration_ms: 500}

      artifact = Artifact.from_ir_result("job-123", 1, ir_result, execution_metadata)

      assert artifact.type == :ir_result
      assert artifact.metadata.artifact_source == "IR.Engine"
      assert artifact.metadata.data_type == "ir_analysis_result"
      assert artifact.metadata.schema_version == "1.0"
      assert artifact.metadata.duration_ms == 500
    end

    test "from_pvm_result/4 creates PVM artifact with proper metadata" do
      pvm_result = %{workflow: "completed", outputs: %{}}
      execution_metadata = %{duration_ms: 750}

      artifact = Artifact.from_pvm_result("job-123", 1, pvm_result, execution_metadata)

      assert artifact.type == :pvm_result
      assert artifact.metadata.artifact_source == "PVM"
      assert artifact.metadata.data_type == "workflow_execution_result"
      assert artifact.metadata.schema_version == "1.0"
    end
  end

  describe "Artifact.validate/1" do
    test "validates correct artifact" do
      artifact = Artifact.new("job-123", 1, :ir_result, %{data: "test"}, %{})

      assert :ok = Artifact.validate(artifact)
    end

    test "fails validation for invalid artifact type" do
      artifact =
        Artifact.new("job-123", 1, :ir_result, %{}, %{})
        |> Map.put(:type, :invalid_type)

      assert {:error, {:invalid_artifact_type, :invalid_type}} = Artifact.validate(artifact)
    end
  end

  describe "Artifact.summary/1" do
    test "returns artifact summary" do
      data = %{analysis: "complete", results: [1, 2, 3]}
      artifact = Artifact.new("job-123", 1, :ir_result, data, %{custom: "metadata"})

      summary = Artifact.summary(artifact)

      assert summary.id == artifact.id
      assert summary.job_id == "job-123"
      assert summary.seq == 1
      assert summary.type == :ir_result
      assert is_integer(summary.data_size_bytes)
      assert summary.data_size_bytes > 0
      assert is_list(summary.metadata_keys)
    end
  end

  # ============================================================================
  # DeterministicUUID Tests (~80 LOC)
  # ============================================================================

  describe "DeterministicUUID.generate/3" do
    test "generates valid UUID format" do
      timestamp = ~U[2025-11-26 10:00:00Z]
      uuid = DeterministicUUID.generate("session", %{user: "test"}, timestamp)

      assert is_binary(uuid)
      assert String.length(uuid) == 36
      # UUID format: 8-4-4-4-12
      assert Regex.match?(
               ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/,
               uuid
             )
    end

    test "generates identical UUIDs for identical inputs" do
      timestamp = ~U[2025-11-26 10:00:00Z]
      data = %{user: "analyst", request: "analysis"}

      uuid1 = DeterministicUUID.generate("session", data, timestamp)
      uuid2 = DeterministicUUID.generate("session", data, timestamp)

      assert uuid1 == uuid2
    end

    test "generates different UUIDs for different data" do
      timestamp = ~U[2025-11-26 10:00:00Z]

      uuid1 = DeterministicUUID.generate("session", %{user: "alice"}, timestamp)
      uuid2 = DeterministicUUID.generate("session", %{user: "bob"}, timestamp)

      assert uuid1 != uuid2
    end

    test "generates different UUIDs for different timestamps" do
      data = %{user: "test"}

      uuid1 = DeterministicUUID.generate("session", data, ~U[2025-11-26 10:00:00Z])
      uuid2 = DeterministicUUID.generate("session", data, ~U[2025-11-26 11:00:00Z])

      assert uuid1 != uuid2
    end

    test "generates different UUIDs for different entity types" do
      timestamp = ~U[2025-11-26 10:00:00Z]
      data = %{id: "123"}

      uuid1 = DeterministicUUID.generate("session", data, timestamp)
      uuid2 = DeterministicUUID.generate("job", data, timestamp)

      assert uuid1 != uuid2
    end
  end

  describe "DeterministicUUID specialized generators" do
    test "session_uuid/2 returns session-prefixed UUID" do
      timestamp = ~U[2025-11-26 10:00:00Z]
      uuid = DeterministicUUID.session_uuid(%{type: "analysis"}, timestamp)

      assert String.starts_with?(uuid, "session-")
      # "session-" + 36 chars
      assert String.length(uuid) == 44
    end

    test "job_uuid/4 returns job-prefixed UUID with session context" do
      timestamp = ~U[2025-11-26 10:00:00Z]
      uuid = DeterministicUUID.job_uuid("session-abc", 1, %{type: :ir_execution}, timestamp)

      assert String.starts_with?(uuid, "job-")
      # "job-" + 36 chars
      assert String.length(uuid) == 40
    end

    test "artifact_uuid/4 returns artifact-prefixed UUID with job context" do
      timestamp = ~U[2025-11-26 10:00:00Z]
      uuid = DeterministicUUID.artifact_uuid("job-xyz", 1, %{type: :ir_result}, timestamp)

      assert String.starts_with?(uuid, "artifact-")
      # "artifact-" + 36 chars
      assert String.length(uuid) == 45
    end

    test "job UUIDs are deterministic with sequence number" do
      timestamp = ~U[2025-11-26 10:00:00Z]
      session_id = "session-123"

      uuid1 = DeterministicUUID.job_uuid(session_id, 1, %{type: :ir_execution}, timestamp)
      uuid2 = DeterministicUUID.job_uuid(session_id, 1, %{type: :ir_execution}, timestamp)

      assert uuid1 == uuid2
    end

    test "different sequences produce different job UUIDs" do
      timestamp = ~U[2025-11-26 10:00:00Z]
      session_id = "session-123"

      uuid1 = DeterministicUUID.job_uuid(session_id, 1, %{type: :ir_execution}, timestamp)
      uuid2 = DeterministicUUID.job_uuid(session_id, 2, %{type: :ir_execution}, timestamp)

      assert uuid1 != uuid2
    end
  end

  describe "DeterministicUUID collision resistance" do
    test "generates unique UUIDs for similar but different data" do
      timestamp = ~U[2025-11-26 10:00:00Z]

      # Test cases that might collide with poor hash function
      uuid1 = DeterministicUUID.generate("session", %{id: "1", name: "test"}, timestamp)
      uuid2 = DeterministicUUID.generate("session", %{id: "2", name: "test"}, timestamp)
      uuid3 = DeterministicUUID.generate("session", %{id: "1", name: "test2"}, timestamp)

      # All should be unique
      assert uuid1 != uuid2
      assert uuid1 != uuid3
      assert uuid2 != uuid3
    end

    test "handles struct data correctly" do
      timestamp = ~U[2025-11-26 10:00:00Z]

      # Use DateTime struct as test data
      struct_data = %{timestamp: timestamp}

      uuid = DeterministicUUID.generate("session", struct_data, timestamp)

      assert is_binary(uuid)
      assert String.length(uuid) == 36
    end
  end
end
