defmodule Prismatic.Orchestration.Workflow.StateTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestration.Workflow.{State, Scheduler}

  describe "new_workflow_run/3" do
    test "creates new workflow run in pending state" do
      run = State.new_workflow_run("test_workflow", "sess-123", %{target: "example.com"})

      assert run.workflow_name == "test_workflow"
      assert run.session_id == "sess-123"
      assert run.status == :pending
      assert run.params == %{target: "example.com"}
      assert run.job_states == %{}
      assert run.current_phase == :init
      assert is_binary(run.id)
    end

    test "generates unique run IDs" do
      run1 = State.new_workflow_run("test", "sess-1")
      run2 = State.new_workflow_run("test", "sess-1")

      assert run1.id != run2.id
    end
  end

  describe "start_execution/2" do
    test "transitions to running and initializes job states" do
      workflow = %{
        name: "test_workflow",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}}
        ]
      }

      {:ok, plan} = Scheduler.create_execution_plan(workflow)
      run = State.new_workflow_run("test_workflow", "sess-123")

      run = State.start_execution(run, plan)

      assert run.status == :running
      assert map_size(run.job_states) == 2
      assert run.started_at != nil
      assert run.current_phase == :osint_collection

      # Check job states initialized
      assert Map.has_key?(run.job_states, "job_a")
      assert Map.has_key?(run.job_states, "job_b")

      job_a_state = Map.get(run.job_states, "job_a")
      assert job_a_state.status == :pending
      assert job_a_state.agent_id == "agent-a"
    end
  end

  describe "update_job_state/3" do
    test "updates job status and timestamps" do
      run = create_test_run()

      # Update to running
      run = State.update_job_state(run, "job_a", :running)

      job_state = Map.get(run.job_states, "job_a")
      assert job_state.status == :running
      assert job_state.started_at != nil

      # Update to completed
      run = State.update_job_state(run, "job_a", :completed)

      job_state = Map.get(run.job_states, "job_a")
      assert job_state.status == :completed
      assert job_state.finished_at != nil
    end

    test "handles non-existent job gracefully" do
      run = create_test_run()

      # Should not crash
      run = State.update_job_state(run, "nonexistent", :running)

      # Run unchanged
      assert run.status == :running
    end
  end

  describe "record_job_output/3" do
    test "records output and marks job complete" do
      run = create_test_run()

      output = %{result: "success", data: [1, 2, 3]}
      run = State.record_job_output(run, "job_a", output)

      job_state = Map.get(run.job_states, "job_a")
      assert job_state.status == :completed
      assert job_state.output == output
      assert job_state.finished_at != nil
    end

    test "handles complex output structures" do
      run = create_test_run()

      output = %{
        dns_records: [
          %{type: "A", value: "1.2.3.4"},
          %{type: "MX", value: "mail.example.com"}
        ],
        metadata: %{source: "dig", timestamp: "2025-11-23T10:00:00Z"}
      }

      run = State.record_job_output(run, "job_a", output)

      job_state = Map.get(run.job_states, "job_a")
      assert job_state.output == output
    end
  end

  describe "record_job_error/3" do
    test "records error and increments retry count" do
      run = create_test_run()

      run = State.record_job_error(run, "job_a", "Connection timeout")

      job_state = Map.get(run.job_states, "job_a")
      assert job_state.status == :failed
      assert job_state.error == "Connection timeout"
      assert job_state.retry_count == 1
      assert job_state.finished_at != nil
    end

    test "increments retry count on multiple failures" do
      run = create_test_run()

      run = State.record_job_error(run, "job_a", "Error 1")
      job_state = Map.get(run.job_states, "job_a")
      assert job_state.retry_count == 1

      run = State.record_job_error(run, "job_a", "Error 2")
      job_state = Map.get(run.job_states, "job_a")
      assert job_state.retry_count == 2
    end
  end

  describe "update_phase/2" do
    test "updates current execution phase" do
      run = create_test_run()

      run = State.update_phase(run, :ir_analysis)
      assert run.current_phase == :ir_analysis

      run = State.update_phase(run, :synthesis)
      assert run.current_phase == :synthesis
    end
  end

  describe "complete_workflow/1" do
    test "marks workflow as completed" do
      run = create_test_run()

      run = State.complete_workflow(run)

      assert run.status == :completed
      assert run.finished_at != nil
      assert run.current_phase == :complete
    end

    test "calculates execution duration" do
      run = create_test_run()

      # Simulate execution time
      Process.sleep(10)

      run = State.complete_workflow(run)

      assert run.finished_at != nil
      duration_ms = DateTime.diff(run.finished_at, run.started_at, :millisecond)
      assert duration_ms >= 10
    end
  end

  describe "fail_workflow/2" do
    test "marks workflow as failed with error" do
      run = create_test_run()

      run = State.fail_workflow(run, "Too many job failures")

      assert run.status == :failed
      assert run.error == "Too many job failures"
      assert run.finished_at != nil
    end
  end

  describe "cancel_workflow/1" do
    test "marks workflow as cancelled" do
      run = create_test_run()

      run = State.cancel_workflow(run)

      assert run.status == :cancelled
      assert run.finished_at != nil
    end
  end

  describe "get_summary/1" do
    test "returns execution summary with job counts" do
      run = create_test_run()

      # Complete one job, fail another
      run = State.record_job_output(run, "job_a", %{result: "ok"})
      run = State.record_job_error(run, "job_b", "Error")

      summary = State.get_summary(run)

      assert summary.run_id == run.id
      assert summary.workflow_name == run.workflow_name
      assert summary.session_id == run.session_id
      assert summary.status == :running
      assert summary.jobs_completed == 1
      assert summary.jobs_failed == 1
      # job_c still pending
      assert summary.jobs_pending == 1
    end

    test "includes duration when workflow complete" do
      run = create_test_run()

      Process.sleep(10)
      run = State.complete_workflow(run)

      summary = State.get_summary(run)

      assert summary.duration_ms != nil
      assert summary.duration_ms >= 10
    end

    test "returns nil duration for running workflow" do
      run = create_test_run()

      summary = State.get_summary(run)

      assert summary.duration_ms == nil
    end
  end

  describe "get_job_output/2" do
    test "returns job output if available" do
      run = create_test_run()

      output = %{result: "success"}
      run = State.record_job_output(run, "job_a", output)

      assert State.get_job_output(run, "job_a") == output
    end

    test "returns nil for job without output" do
      run = create_test_run()

      assert State.get_job_output(run, "job_a") == nil
    end

    test "returns nil for non-existent job" do
      run = create_test_run()

      assert State.get_job_output(run, "nonexistent") == nil
    end
  end

  describe "should_retry_job?/3" do
    test "returns true if job failed and under retry limit" do
      run = create_test_run()

      run = State.record_job_error(run, "job_a", "Error")

      assert State.should_retry_job?(run, "job_a", max_attempts: 3) == true
    end

    test "returns false if job reached retry limit" do
      run = create_test_run()

      # Fail 3 times
      run = State.record_job_error(run, "job_a", "Error 1")
      run = State.record_job_error(run, "job_a", "Error 2")
      run = State.record_job_error(run, "job_a", "Error 3")

      assert State.should_retry_job?(run, "job_a", max_attempts: 3) == false
    end

    test "returns false if job not failed" do
      run = create_test_run()

      run = State.record_job_output(run, "job_a", %{result: "ok"})

      assert State.should_retry_job?(run, "job_a", max_attempts: 3) == false
    end

    test "returns false for non-existent job" do
      run = create_test_run()

      assert State.should_retry_job?(run, "nonexistent", max_attempts: 3) == false
    end

    test "uses default max_attempts of 1" do
      run = create_test_run()

      run = State.record_job_error(run, "job_a", "Error")

      # First failure, should not retry (default max_attempts: 1)
      assert State.should_retry_job?(run, "job_a") == false
    end
  end

  # Helper Functions

  defp create_test_run do
    workflow = %{
      name: "test_workflow",
      jobs: [
        %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}},
        %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}},
        %{id: "job_c", agent: "agent-c", depends_on: ["job_b"], inputs: %{}}
      ]
    }

    {:ok, plan} = Scheduler.create_execution_plan(workflow)
    run = State.new_workflow_run("test_workflow", "sess-123", %{target: "example.com"})

    State.start_execution(run, plan)
  end
end
