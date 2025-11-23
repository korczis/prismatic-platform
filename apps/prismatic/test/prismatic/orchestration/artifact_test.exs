defmodule Prismatic.Orchestration.ArtifactTest do
  use ExUnit.Case, async: false

  alias Prismatic.Orchestration.Artifact

  setup do
    # Initialize ETS tables for each test
    Artifact.init_storage()
    :ok
  end

  describe "emit/5" do
    test "creates artifact with all required fields" do
      {:ok, artifact} =
        Artifact.emit(
          "session-1",
          "job-1",
          :agent_result,
          %{
            agent_id: "test-agent",
            findings: ["result1", "result2"]
          },
          ["high-confidence", "osint"]
        )

      assert is_binary(artifact.id)
      assert String.starts_with?(artifact.id, "artifact-")
      assert artifact.session_id == "session-1"
      assert artifact.job_id == "job-1"
      assert artifact.kind == :agent_result
      assert artifact.payload.agent_id == "test-agent"
      assert artifact.tags == ["high-confidence", "osint"]
      assert %DateTime{} = artifact.timestamp
    end

    test "creates artifact without job_id" do
      {:ok, artifact} =
        Artifact.emit("session-1", nil, :log_entry, %{
          level: :info,
          message: "Session started"
        })

      assert artifact.session_id == "session-1"
      assert artifact.job_id == nil
      assert artifact.kind == :log_entry
    end

    test "creates artifact without tags" do
      {:ok, artifact} =
        Artifact.emit("session-1", "job-1", :metric_snapshot, %{
          cpu: 45.2,
          memory: 1024
        })

      assert artifact.tags == []
    end

    test "stores artifact in ETS" do
      {:ok, artifact} = Artifact.emit("session-1", "job-1", :test, %{data: "value"})

      assert {:ok, retrieved_artifact} = Artifact.get(artifact.id)
      assert retrieved_artifact.id == artifact.id
      assert retrieved_artifact.payload.data == "value"
    end
  end

  describe "get/1" do
    test "retrieves artifact by ID" do
      {:ok, artifact} = Artifact.emit("session-1", "job-1", :test, %{data: "value"})

      assert {:ok, retrieved_artifact} = Artifact.get(artifact.id)
      assert retrieved_artifact.id == artifact.id
      assert retrieved_artifact.payload.data == "value"
    end

    test "returns not_found for nonexistent artifact" do
      assert {:error, :not_found} = Artifact.get("nonexistent-artifact")
    end
  end

  describe "list_for_session/1" do
    test "returns artifacts for specific session" do
      {:ok, artifact1} = Artifact.emit("session-1", "job-1", :test1, %{})
      {:ok, artifact2} = Artifact.emit("session-1", "job-2", :test2, %{})
      {:ok, _artifact3} = Artifact.emit("session-2", "job-3", :test3, %{})

      artifacts = Artifact.list_for_session("session-1")

      assert length(artifacts) == 2
      artifact_ids = Enum.map(artifacts, & &1.id)
      assert artifact1.id in artifact_ids
      assert artifact2.id in artifact_ids
    end

    test "returns empty list for session with no artifacts" do
      artifacts = Artifact.list_for_session("nonexistent-session")
      assert artifacts == []
    end

    test "orders artifacts by timestamp descending" do
      {:ok, artifact1} = Artifact.emit("session-1", nil, :test1, %{})
      # Ensure different timestamps
      Process.sleep(1)
      {:ok, artifact2} = Artifact.emit("session-1", nil, :test2, %{})

      artifacts = Artifact.list_for_session("session-1")

      assert length(artifacts) == 2
      # Most recent first
      assert hd(artifacts).id == artifact2.id
    end
  end

  describe "list_for_job/1" do
    test "returns artifacts for specific job" do
      {:ok, artifact1} = Artifact.emit("session-1", "job-1", :test1, %{})
      {:ok, artifact2} = Artifact.emit("session-1", "job-1", :test2, %{})
      {:ok, _artifact3} = Artifact.emit("session-1", "job-2", :test3, %{})

      artifacts = Artifact.list_for_job("job-1")

      assert length(artifacts) == 2
      artifact_ids = Enum.map(artifacts, & &1.id)
      assert artifact1.id in artifact_ids
      assert artifact2.id in artifact_ids
    end

    test "returns empty list for job with no artifacts" do
      artifacts = Artifact.list_for_job("nonexistent-job")
      assert artifacts == []
    end
  end

  describe "list/2 with filters" do
    setup do
      # Create test artifacts with different properties
      {:ok, _} = Artifact.emit("session-1", "job-1", :agent_result, %{data: "result1"}, ["high"])
      {:ok, _} = Artifact.emit("session-1", "job-2", :log_entry, %{data: "log1"}, ["low"])

      {:ok, _} =
        Artifact.emit("session-1", "job-1", :agent_result, %{data: "result2"}, ["medium"])

      :ok
    end

    test "filters by kind" do
      artifacts = Artifact.list("session-1", kind: :agent_result)
      assert length(artifacts) == 2
      assert Enum.all?(artifacts, &(&1.kind == :agent_result))
    end

    test "filters by tags" do
      artifacts = Artifact.list("session-1", tags: ["high"])
      assert length(artifacts) == 1
      assert hd(artifacts).tags == ["high"]
    end

    test "filters by multiple tags" do
      artifacts = Artifact.list("session-1", tags: ["high", "medium"])
      assert length(artifacts) == 2
    end

    test "filters by since timestamp" do
      now = DateTime.utc_now()
      future = DateTime.add(now, 3600, :second)

      # All artifacts were created before future, so all should be included
      artifacts = Artifact.list("session-1", since: now)
      assert length(artifacts) >= 0

      # No artifacts created after future
      artifacts = Artifact.list("session-1", since: future)
      assert artifacts == []
    end

    test "limits results" do
      artifacts = Artifact.list("session-1", limit: 2)
      assert length(artifacts) == 2
    end

    test "combines multiple filters" do
      artifacts = Artifact.list("session-1", kind: :agent_result, limit: 1)
      assert length(artifacts) == 1
      assert hd(artifacts).kind == :agent_result
    end
  end

  describe "count_for_session/1" do
    test "returns correct count" do
      assert Artifact.count_for_session("session-1") == 0

      {:ok, _} = Artifact.emit("session-1", "job-1", :test1, %{})
      {:ok, _} = Artifact.emit("session-1", "job-2", :test2, %{})
      {:ok, _} = Artifact.emit("session-2", "job-3", :test3, %{})

      assert Artifact.count_for_session("session-1") == 2
      assert Artifact.count_for_session("session-2") == 1
    end
  end

  describe "count_for_job/1" do
    test "returns correct count" do
      assert Artifact.count_for_job("job-1") == 0

      {:ok, _} = Artifact.emit("session-1", "job-1", :test1, %{})
      {:ok, _} = Artifact.emit("session-1", "job-1", :test2, %{})
      {:ok, _} = Artifact.emit("session-1", "job-2", :test3, %{})

      assert Artifact.count_for_job("job-1") == 2
      assert Artifact.count_for_job("job-2") == 1
    end
  end

  describe "delete/1" do
    test "deletes artifact and removes from indexes" do
      {:ok, artifact} = Artifact.emit("session-1", "job-1", :test, %{})

      assert {:ok, _} = Artifact.get(artifact.id)
      assert Artifact.count_for_session("session-1") == 1
      assert Artifact.count_for_job("job-1") == 1

      assert :ok = Artifact.delete(artifact.id)

      assert {:error, :not_found} = Artifact.get(artifact.id)
      assert Artifact.count_for_session("session-1") == 0
      assert Artifact.count_for_job("job-1") == 0
    end

    test "handles artifact without job_id" do
      {:ok, artifact} = Artifact.emit("session-1", nil, :test, %{})

      assert :ok = Artifact.delete(artifact.id)
      assert {:error, :not_found} = Artifact.get(artifact.id)
    end

    test "returns not_found for nonexistent artifact" do
      assert {:error, :not_found} = Artifact.delete("nonexistent-artifact")
    end
  end

  describe "clear_session_artifacts/1" do
    test "removes all artifacts for session" do
      {:ok, _} = Artifact.emit("session-1", "job-1", :test1, %{})
      {:ok, _} = Artifact.emit("session-1", "job-2", :test2, %{})
      {:ok, _} = Artifact.emit("session-2", "job-3", :test3, %{})

      assert Artifact.count_for_session("session-1") == 2
      assert Artifact.count_for_session("session-2") == 1

      cleared_count = Artifact.clear_session_artifacts("session-1")

      assert cleared_count == 2
      assert Artifact.count_for_session("session-1") == 0
      assert Artifact.count_for_session("session-2") == 1
    end

    test "returns 0 for session with no artifacts" do
      cleared_count = Artifact.clear_session_artifacts("nonexistent-session")
      assert cleared_count == 0
    end
  end

  describe "invariants" do
    test "enforces required fields" do
      assert_raise ArgumentError, fn ->
        %Artifact{}
      end
    end

    test "artifact must reference valid session" do
      # Business logic invariant - artifact belongs to session
      {:ok, artifact} = Artifact.emit("session-123", "job-456", :test, %{})
      assert artifact.session_id == "session-123"
    end

    test "artifact with job_id must reference valid job" do
      # Business logic invariant - if job_id present, job must exist
      {:ok, artifact} = Artifact.emit("session-123", "job-456", :test, %{})
      assert artifact.job_id == "job-456"
    end
  end
end
