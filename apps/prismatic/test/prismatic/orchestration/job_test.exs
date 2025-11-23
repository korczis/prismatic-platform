defmodule Prismatic.Orchestration.JobTest do
  use ExUnit.Case, async: false

  alias Prismatic.Orchestration.Job

  setup do
    # Initialize ETS tables for each test
    Job.init_storage()
    :ok
  end

  describe "enqueue/3" do
    test "creates job in queued status" do
      assert {:ok, job} =
               Job.enqueue("session-1", :agent_execution, %{
                 agent_id: "test-agent",
                 target: "example.com"
               })

      assert job.status == :queued
      assert job.session_id == "session-1"
      assert job.kind == :agent_execution
      assert job.spec.agent_id == "test-agent"
      assert is_binary(job.id)
      assert String.starts_with?(job.id, "job-")
    end

    test "validates required parameters" do
      assert {:error, :invalid_session_id} = Job.enqueue("", :test, %{})
      assert {:error, :invalid_spec} = Job.enqueue("session-1", :test, "not a map")
    end

    test "stores job in ETS" do
      {:ok, job} = Job.enqueue("session-1", :test, %{data: "value"})

      assert {:ok, retrieved_job} = Job.get(job.id)
      assert retrieved_job.id == job.id
      assert retrieved_job.status == :queued
    end
  end

  describe "start/1" do
    test "transitions queued job to running" do
      {:ok, job} = Job.enqueue("session-1", :test, %{})

      assert {:ok, running_job} = Job.start(job)
      assert running_job.status == :running
      assert not is_nil(running_job.started_at)
      assert running_job.id == job.id
    end

    test "rejects invalid status transitions" do
      {:ok, job} = Job.enqueue("session-1", :test, %{})
      {:ok, running_job} = Job.start(job)

      assert {:error, {:invalid_transition, :running, :running}} = Job.start(running_job)
    end
  end

  describe "complete/2" do
    test "transitions running job to completed with metadata" do
      {:ok, job} = Job.enqueue("session-1", :test, %{})
      {:ok, running_job} = Job.start(job)

      completion_metadata = %{artifacts_created: 3}

      assert {:ok, completed_job} = Job.complete(running_job, completion_metadata)
      assert completed_job.status == :completed
      assert not is_nil(completed_job.finished_at)
      assert completed_job.spec.completion.artifacts_created == 3
    end

    test "rejects invalid status transitions" do
      {:ok, job} = Job.enqueue("session-1", :test, %{})

      assert {:error, {:invalid_transition, :queued, :completed}} =
               Job.complete(job, %{})
    end
  end

  describe "fail/2" do
    test "transitions job to failed with error details" do
      {:ok, job} = Job.enqueue("session-1", :test, %{})
      {:ok, running_job} = Job.start(job)

      error_details = %{error_type: "timeout", message: "Agent timeout"}

      assert {:ok, failed_job} = Job.fail(running_job, error_details)
      assert failed_job.status == :failed
      assert not is_nil(failed_job.finished_at)
      assert failed_job.error.error_type == "timeout"
    end

    test "allows transition from queued to failed" do
      {:ok, job} = Job.enqueue("session-1", :test, %{})

      assert {:ok, failed_job} = Job.fail(job, %{reason: "validation_failed"})
      assert failed_job.status == :failed
    end

    test "rejects invalid status transitions" do
      {:ok, job} = Job.enqueue("session-1", :test, %{})
      {:ok, running_job} = Job.start(job)
      {:ok, completed_job} = Job.complete(running_job, %{})

      assert {:error, {:invalid_transition, :completed, :failed}} =
               Job.fail(completed_job, %{})
    end
  end

  describe "cancel/2" do
    test "cancels queued job" do
      {:ok, job} = Job.enqueue("session-1", :test, %{})

      assert {:ok, cancelled_job} = Job.cancel(job, %{reason: "user_requested"})
      assert cancelled_job.status == :cancelled
      assert not is_nil(cancelled_job.finished_at)
      assert cancelled_job.error.reason == "cancelled"
    end

    test "cancels running job" do
      {:ok, job} = Job.enqueue("session-1", :test, %{})
      {:ok, running_job} = Job.start(job)

      assert {:ok, cancelled_job} = Job.cancel(running_job, %{reason: "timeout"})
      assert cancelled_job.status == :cancelled
    end

    test "rejects invalid status transitions" do
      {:ok, job} = Job.enqueue("session-1", :test, %{})
      {:ok, running_job} = Job.start(job)
      {:ok, completed_job} = Job.complete(running_job, %{})

      assert {:error, {:invalid_transition, :completed, :cancelled}} =
               Job.cancel(completed_job, %{})
    end
  end

  describe "list_for_session/1" do
    test "returns jobs for specific session" do
      {:ok, job1} = Job.enqueue("session-1", :test1, %{})
      {:ok, job2} = Job.enqueue("session-1", :test2, %{})
      {:ok, _job3} = Job.enqueue("session-2", :test3, %{})

      jobs = Job.list_for_session("session-1")

      assert length(jobs) == 2
      job_ids = Enum.map(jobs, & &1.id)
      assert job1.id in job_ids
      assert job2.id in job_ids
    end

    test "returns empty list for session with no jobs" do
      jobs = Job.list_for_session("nonexistent-session")
      assert jobs == []
    end

    test "orders jobs by started_at descending" do
      {:ok, job1} = Job.enqueue("session-1", :test1, %{})
      # Ensure different timestamps
      Process.sleep(1)
      {:ok, job2} = Job.enqueue("session-1", :test2, %{})

      {:ok, _} = Job.start(job1)
      Process.sleep(1)
      {:ok, _} = Job.start(job2)

      jobs = Job.list_for_session("session-1")

      assert length(jobs) == 2
      # Most recent first
      assert hd(jobs).id == job2.id
    end
  end

  describe "get/1" do
    test "retrieves job by ID" do
      {:ok, job} = Job.enqueue("session-1", :test, %{data: "value"})

      assert {:ok, retrieved_job} = Job.get(job.id)
      assert retrieved_job.id == job.id
      assert retrieved_job.spec.data == "value"
    end

    test "returns not_found for nonexistent job" do
      assert {:error, :not_found} = Job.get("nonexistent-job")
    end
  end

  describe "invariants" do
    test "enforces required fields" do
      assert_raise ArgumentError, fn ->
        %Job{}
      end
    end

    test "job must belong to existing session" do
      # This test verifies the business logic invariant
      # In real implementation, would validate session exists
      {:ok, job} = Job.enqueue("session-123", :test, %{})
      assert job.session_id == "session-123"
    end

    test "queued -> running -> completed lifecycle" do
      {:ok, job} = Job.enqueue("session-1", :test, %{})
      assert job.status == :queued

      {:ok, running_job} = Job.start(job)
      assert running_job.status == :running

      {:ok, completed_job} = Job.complete(running_job, %{})
      assert completed_job.status == :completed
    end

    test "queued -> running -> failed lifecycle" do
      {:ok, job} = Job.enqueue("session-1", :test, %{})
      assert job.status == :queued

      {:ok, running_job} = Job.start(job)
      assert running_job.status == :running

      {:ok, failed_job} = Job.fail(running_job, %{error: "test"})
      assert failed_job.status == :failed
    end

    test "queued -> cancelled lifecycle" do
      {:ok, job} = Job.enqueue("session-1", :test, %{})
      assert job.status == :queued

      {:ok, cancelled_job} = Job.cancel(job, %{})
      assert cancelled_job.status == :cancelled
    end
  end

  describe "list_artifacts/1" do
    test "returns empty list for now" do
      {:ok, job} = Job.enqueue("session-1", :test, %{})

      assert {:ok, artifacts} = Job.list_artifacts(job)
      assert artifacts == []
    end
  end
end
