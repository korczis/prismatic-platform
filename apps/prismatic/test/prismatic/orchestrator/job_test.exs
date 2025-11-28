defmodule Prismatic.Orchestrator.JobTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.Job

  describe "Job.new/5" do
    test "creates job with deterministic ID" do
      job1 = Job.new("session-123", 1, :ir_execution, %{target: "example.com"})
      job2 = Job.new("session-123", 1, :ir_execution, %{target: "example.com"})

      # Same inputs should generate same job ID
      assert job1.id == job2.id
      assert String.starts_with?(job1.id, "job-")
    end

    test "creates job with required fields" do
      job = Job.new("session-123", 1, :ir_execution, %{target: "test.com"})

      assert job.id
      assert job.session_id == "session-123"
      assert job.seq == 1
      assert job.type == :ir_execution
      assert job.status == :pending
      assert job.payload == %{target: "test.com"}
      assert job.dependencies == []
      assert job.priority == :normal
      assert job.created_at != nil
    end

    test "accepts optional dependencies" do
      job = Job.new("session-123", 2, :pvm_workflow, %{}, dependencies: ["job-1", "job-2"])

      assert job.dependencies == ["job-1", "job-2"]
    end

    test "accepts optional priority" do
      job = Job.new("session-123", 1, :ir_execution, %{}, priority: :high)

      assert job.priority == :high
    end

    test "accepts optional metadata" do
      metadata = %{retry_count: 0, timeout: 30_000}
      job = Job.new("session-123", 1, :ir_execution, %{}, metadata: metadata)

      assert job.metadata == metadata
    end
  end

  describe "Job.update_status/2" do
    setup do
      job = Job.new("session-123", 1, :ir_execution, %{})
      {:ok, job: job}
    end

    test "updates to running status with started_at", %{job: job} do
      {:ok, running} = Job.update_status(job, :running)

      assert running.status == :running
      assert running.started_at != nil
      assert running.completed_at == nil
    end

    test "updates to completed status with timestamps and duration", %{job: job} do
      {:ok, running} = Job.update_status(job, :running)
      {:ok, completed} = Job.update_status(running, :completed)

      assert completed.status == :completed
      assert completed.completed_at != nil
      assert completed.duration_ms != nil
      assert completed.duration_ms >= 0
    end

    test "updates to failed status with timestamps and duration", %{job: job} do
      {:ok, running} = Job.update_status(job, :running)
      {:ok, failed} = Job.update_status(running, :failed)

      assert failed.status == :failed
      assert failed.completed_at != nil
      assert failed.duration_ms != nil
    end

    test "updates to cancelled status", %{job: job} do
      {:ok, cancelled} = Job.update_status(job, :cancelled)

      assert cancelled.status == :cancelled
      assert cancelled.completed_at != nil
    end
  end

  describe "Job.complete/2" do
    test "completes job with result" do
      job = Job.new("session-123", 1, :ir_execution, %{})
      {:ok, running} = Job.update_status(job, :running)

      result = %{analysis: "completed", confidence: 0.9}
      {:ok, completed} = Job.complete(running, result)

      assert completed.status == :completed
      assert completed.result == result
      assert completed.error == nil
      assert completed.completed_at != nil
      assert completed.duration_ms != nil
    end

    test "clears previous error on completion" do
      job = Job.new("session-123", 1, :ir_execution, %{})
      job_with_error = %{job | error: "previous error"}

      {:ok, completed} = Job.complete(job_with_error, %{success: true})

      assert completed.error == nil
    end
  end

  describe "Job.fail/2" do
    test "fails job with error" do
      job = Job.new("session-123", 1, :ir_execution, %{})
      {:ok, running} = Job.update_status(job, :running)

      error = {:timeout, "IR Engine timeout"}
      {:ok, failed} = Job.fail(running, error)

      assert failed.status == :failed
      assert failed.error == error
      assert failed.result == nil
      assert failed.completed_at != nil
      assert failed.duration_ms != nil
    end

    test "clears previous result on failure" do
      job = Job.new("session-123", 1, :ir_execution, %{})
      job_with_result = %{job | result: "previous result"}

      {:ok, failed} = Job.fail(job_with_result, "error")

      assert failed.result == nil
    end
  end

  describe "Job.cancel/1" do
    test "cancels job" do
      job = Job.new("session-123", 1, :ir_execution, %{})
      {:ok, cancelled} = Job.cancel(job)

      assert cancelled.status == :cancelled
      assert cancelled.completed_at != nil
    end

    test "cancels running job with duration" do
      job = Job.new("session-123", 1, :ir_execution, %{})
      {:ok, running} = Job.update_status(job, :running)
      {:ok, cancelled} = Job.cancel(running)

      assert cancelled.status == :cancelled
      assert cancelled.duration_ms != nil
    end
  end

  describe "Job.ready_to_execute?/2" do
    test "returns true for job without dependencies" do
      job = Job.new("session-123", 1, :ir_execution, %{})

      assert Job.ready_to_execute?(job, [])
      assert Job.ready_to_execute?(job, ["job-1", "job-2"])
    end

    test "returns true when all dependencies completed" do
      job = Job.new("session-123", 3, :ir_execution, %{}, dependencies: ["job-1", "job-2"])

      assert Job.ready_to_execute?(job, ["job-1", "job-2", "job-3"])
    end

    test "returns false when dependencies pending" do
      job = Job.new("session-123", 3, :ir_execution, %{}, dependencies: ["job-1", "job-2"])

      refute Job.ready_to_execute?(job, ["job-1"])
      refute Job.ready_to_execute?(job, [])
    end
  end

  describe "Job.summary/1" do
    test "returns job summary" do
      job = Job.new("session-123", 1, :ir_execution, %{}, priority: :high)
      summary = Job.summary(job)

      assert summary.id == job.id
      assert summary.session_id == "session-123"
      assert summary.type == :ir_execution
      assert summary.status == :pending
      assert summary.priority == :high
      assert summary.dependencies_count == 0
      assert summary.has_result == false
      assert summary.has_error == false
    end

    test "includes result and error flags" do
      job = Job.new("session-123", 1, :ir_execution, %{})
      {:ok, completed} = Job.complete(job, %{data: "result"})

      summary = Job.summary(completed)
      assert summary.has_result == true
      assert summary.has_error == false
    end
  end

  describe "Job.validate/1" do
    test "validates correct job" do
      job = Job.new("session-123", 1, :ir_execution, %{})
      assert Job.validate(job) == :ok
    end

    test "validates running job with started_at" do
      job = Job.new("session-123", 1, :ir_execution, %{})
      {:ok, running} = Job.update_status(job, :running)

      assert Job.validate(running) == :ok
    end

    test "validates completed job with timestamps" do
      job = Job.new("session-123", 1, :ir_execution, %{})
      {:ok, running} = Job.update_status(job, :running)

      # Ensure started_at is in the past relative to completed_at
      # by setting started_at to 1 second ago
      past_time = DateTime.add(DateTime.utc_now(), -1, :second)
      running_with_past_start = %{running | started_at: past_time}

      {:ok, completed} = Job.complete(running_with_past_start, %{})

      assert Job.validate(completed) == :ok
    end
  end
end
