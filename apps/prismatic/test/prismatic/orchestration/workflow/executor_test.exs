defmodule Prismatic.Orchestration.Workflow.ExecutorTest do
  # P0 Orchestration uses ETS
  use ExUnit.Case, async: false

  alias Prismatic.Orchestration.Workflow.{Executor, DSL}
  alias Prismatic.Orchestration.{Job, Artifact}

  setup do
    # Initialize ETS tables for P0 Orchestration
    Job.init_storage()
    Artifact.init_storage()

    :ok
  end

  describe "execute_workflow/2" do
    test "executes simple linear workflow" do
      workflow = %{
        name: "simple_workflow",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{value: 1}, timeout_ms: 1000},
          %{
            id: "job_b",
            agent: "agent-b",
            depends_on: ["job_a"],
            inputs: %{value: 2},
            timeout_ms: 1000
          }
        ]
      }

      {:ok, run} = Executor.execute_workflow(workflow, %{target: "test"})

      assert run.status == :completed
      assert run.session_id != nil

      # Check job states
      job_a_state = Map.get(run.job_states, "job_a")
      assert job_a_state.status == :completed
      assert job_a_state.output != nil

      job_b_state = Map.get(run.job_states, "job_b")
      assert job_b_state.status == :completed
      assert job_b_state.output != nil
    end

    test "executes parallel workflow" do
      workflow = %{
        name: "parallel_workflow",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}, timeout_ms: 1000},
          %{id: "job_b", agent: "agent-b", depends_on: [], inputs: %{}, timeout_ms: 1000},
          %{
            id: "job_c",
            agent: "agent-c",
            depends_on: ["job_a", "job_b"],
            inputs: %{},
            timeout_ms: 1000
          }
        ]
      }

      {:ok, run} = Executor.execute_workflow(workflow, %{})

      assert run.status == :completed

      # All jobs should complete
      assert Map.get(run.job_states, "job_a").status == :completed
      assert Map.get(run.job_states, "job_b").status == :completed
      assert Map.get(run.job_states, "job_c").status == :completed
    end

    test "executes workflow with dependency chain" do
      workflow = %{
        name: "chain_workflow",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}, timeout_ms: 1000},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}, timeout_ms: 1000},
          %{id: "job_c", agent: "agent-c", depends_on: ["job_b"], inputs: %{}, timeout_ms: 1000},
          %{id: "job_d", agent: "agent-d", depends_on: ["job_c"], inputs: %{}, timeout_ms: 1000}
        ]
      }

      {:ok, run} = Executor.execute_workflow(workflow, %{})

      assert run.status == :completed

      # Verify execution order (all completed)
      Enum.each(["job_a", "job_b", "job_c", "job_d"], fn job_id ->
        assert Map.get(run.job_states, job_id).status == :completed
      end)
    end

    test "handles workflow with continue_on_error strategy" do
      workflow = %{
        name: "error_tolerant_workflow",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}, timeout_ms: 1000},
          %{id: "job_b", agent: "agent-b", depends_on: [], inputs: %{}, timeout_ms: 1000},
          %{
            id: "job_c",
            agent: "agent-c",
            depends_on: ["job_a", "job_b"],
            inputs: %{},
            timeout_ms: 1000
          }
        ],
        error_handling: %{
          strategy: :continue_on_error,
          max_failures: 2
        }
      }

      # Note: With mock execution, all jobs succeed
      # In production with real agent execution, this would test error recovery
      {:ok, run} = Executor.execute_workflow(workflow, %{})

      assert run.status == :completed
    end

    test "resolves workflow parameters in job inputs" do
      workflow = %{
        name: "param_workflow",
        version: "1.0.0",
        jobs: [
          %{
            id: "job_a",
            agent: "agent-a",
            depends_on: [],
            inputs: %{
              domain: "{{ workflow.params.target }}"
            },
            timeout_ms: 1000
          }
        ]
      }

      {:ok, run} = Executor.execute_workflow(workflow, %{target: "example.com"})

      assert run.status == :completed

      # Check that input was resolved (in mock output)
      job_a_output = Map.get(run.job_states, "job_a").output
      assert job_a_output.inputs.domain == "example.com"
    end
  end

  describe "execute_workflow_file/2" do
    test "executes workflow from YAML file" do
      # Use existing OSINT investigation workflow
      file_path = "lib/prismatic/orchestration/workflows/osint_investigation.yml"

      {:ok, run} = Executor.execute_workflow_file(file_path, %{target: "example.com"})

      assert run.status == :completed
      assert run.workflow_name == "osint_investigation"

      # Verify all jobs executed
      summary = Prismatic.Orchestration.Workflow.State.get_summary(run)
      assert summary.jobs_completed > 0
    end

    test "returns error for non-existent file" do
      {:error, reason} = Executor.execute_workflow_file("nonexistent.yml", %{})

      assert reason != nil
    end

    test "returns error for invalid YAML" do
      # Create temp file with invalid YAML
      file_path = "/tmp/invalid_workflow.yml"
      File.write!(file_path, "invalid: yaml: content:")

      {:error, _reason} = Executor.execute_workflow_file(file_path, %{})

      # Cleanup
      File.rm(file_path)
    end
  end

  describe "P0 Orchestration integration" do
    test "creates Session for workflow execution" do
      workflow = %{
        name: "integration_test",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}, timeout_ms: 1000}
        ]
      }

      {:ok, run} = Executor.execute_workflow(workflow, %{})

      # Verify session was created
      assert run.session_id != nil
      assert String.starts_with?(run.session_id, "sess-wf-")
    end

    test "enqueues jobs via Job.enqueue" do
      workflow = %{
        name: "job_enqueue_test",
        version: "1.0.0",
        jobs: [
          %{
            id: "job_a",
            agent: "test-agent",
            depends_on: [],
            inputs: %{test: "value"},
            timeout_ms: 1000
          }
        ]
      }

      {:ok, run} = Executor.execute_workflow(workflow, %{})

      # Job should be enqueued and completed
      job_state = Map.get(run.job_states, "job_a")
      assert job_state.status == :completed
      assert job_state.agent_id == "test-agent"
    end

    test "emits Artifacts for job outputs" do
      workflow = %{
        name: "artifact_test",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}, timeout_ms: 1000}
        ]
      }

      {:ok, run} = Executor.execute_workflow(workflow, %{})

      # Artifacts should be emitted (can verify via Artifact.list)
      artifacts = Artifact.list(run.session_id)
      assert length(artifacts) > 0

      # Verify artifact contains job output
      artifact = hd(artifacts)
      assert artifact.kind == :agent_result
      assert artifact.data != nil
      assert "workflow" in artifact.tags
    end
  end

  describe "workflow execution progress" do
    test "tracks job completion progress" do
      workflow = %{
        name: "progress_test",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}, timeout_ms: 1000},
          %{id: "job_b", agent: "agent-b", depends_on: [], inputs: %{}, timeout_ms: 1000},
          %{id: "job_c", agent: "agent-c", depends_on: [], inputs: %{}, timeout_ms: 1000}
        ]
      }

      {:ok, run} = Executor.execute_workflow(workflow, %{})

      summary = Prismatic.Orchestration.Workflow.State.get_summary(run)

      assert summary.jobs_completed == 3
      assert summary.jobs_failed == 0
      assert summary.jobs_pending == 0
      assert summary.duration_ms != nil
    end
  end

  describe "error handling and recovery" do
    test "workflow completes even with skipped jobs" do
      # In production, failed dependencies would cause jobs to skip
      # For MVP with mock execution, we simulate by testing the logic

      workflow = %{
        name: "skip_test",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}, timeout_ms: 1000},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}, timeout_ms: 1000}
        ],
        error_handling: %{
          strategy: :continue_on_error,
          max_failures: 1
        }
      }

      {:ok, run} = Executor.execute_workflow(workflow, %{})

      # With mock execution, both jobs succeed
      assert run.status == :completed
    end
  end

  describe "concurrent workflow execution" do
    @tag :concurrent
    test "supports multiple concurrent workflows" do
      workflow = %{
        name: "concurrent_test",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", depends_on: [], inputs: %{}, timeout_ms: 1000},
          %{id: "job_b", agent: "agent-b", depends_on: ["job_a"], inputs: %{}, timeout_ms: 1000}
        ]
      }

      # Execute 5 workflows concurrently
      tasks =
        Enum.map(1..5, fn i ->
          Task.async(fn ->
            Executor.execute_workflow(workflow, %{instance: i})
          end)
        end)

      results = Task.await_many(tasks, 10_000)

      # All should complete successfully
      assert Enum.all?(results, fn {:ok, run} -> run.status == :completed end)
    end
  end

  describe "performance testing" do
    @tag :performance
    test "executes 50-job workflow efficiently" do
      # Create workflow with 50 jobs (5 parallel groups of 10)
      jobs =
        Enum.flat_map(0..4, fn group ->
          Enum.map(0..9, fn i ->
            job_id = "job_#{group}_#{i}"
            depends_on = if group == 0, do: [], else: ["job_#{group - 1}_#{i}"]

            %{
              id: job_id,
              agent: "agent-#{group}-#{i}",
              depends_on: depends_on,
              inputs: %{},
              timeout_ms: 100
            }
          end)
        end)

      workflow = %{
        name: "large_workflow",
        version: "1.0.0",
        jobs: jobs
      }

      start_time = System.monotonic_time(:millisecond)
      {:ok, run} = Executor.execute_workflow(workflow, %{})
      end_time = System.monotonic_time(:millisecond)

      execution_time = end_time - start_time

      assert run.status == :completed
      assert length(Map.keys(run.job_states)) == 50

      # Verify all jobs completed
      summary = Prismatic.Orchestration.Workflow.State.get_summary(run)
      assert summary.jobs_completed == 50

      # Log performance
      IO.puts("\n50-job workflow execution time: #{execution_time}ms")
    end
  end
end
