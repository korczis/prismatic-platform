defmodule Prismatic.Orchestrator.StepRunnerTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{StepRunner, Job, Session}

  @moduletag :step_runner

  setup do
    # Start StepRunner with unique name for parallel tests
    test_id = :erlang.unique_integer([:positive])
    runner_name = :"step_runner_#{test_id}"

    {:ok, runner_pid} = StepRunner.start_link(name: runner_name)

    # Create test session
    session = Session.new(%{type: "test"}, %{}, %{})

    on_exit(fn ->
      if Process.alive?(runner_pid) do
        GenServer.stop(runner_pid)
      end
    end)

    %{runner: runner_name, session: session}
  end

  # ============================================================================
  # Unit Tests: Job Execution
  # ============================================================================

  describe "execute_job/3" do
    test "executes IR analysis job successfully", %{runner: runner, session: session} do
      job = Job.new(session.id, 1, :ir_analysis, %{target: "example.com"})

      assert {:ok, result} = GenServer.call(runner, {:execute_job, job, session, []}, :infinity)
      assert is_map(result)
    end

    test "executes PVM workflow job successfully", %{runner: runner, session: session} do
      job = Job.new(session.id, 2, :pvm_workflow, %{workflow_type: "test"})

      assert {:ok, result} = GenServer.call(runner, {:execute_job, job, session, []}, :infinity)
      assert is_map(result)
    end

    test "executes hybrid execution job", %{runner: runner, session: session} do
      job = Job.new(session.id, 3, :hybrid_execution, %{type: "comprehensive"})

      assert {:ok, result} = GenServer.call(runner, {:execute_job, job, session, []}, :infinity)
      assert is_map(result)
      assert Map.has_key?(result, :ir_result)
      assert Map.has_key?(result, :pvm_result)
    end

    test "executes blackboard operation job", %{runner: runner, session: session} do
      job = Job.new(session.id, 4, :blackboard_operation, %{operation: "test"})

      assert {:ok, result} = GenServer.call(runner, {:execute_job, job, session, []}, :infinity)
      assert result.status == :blackboard_operation_completed
    end

    test "executes knowledge saver job", %{runner: runner, session: session} do
      job = Job.new(session.id, 5, :knowledge_saver, %{data: "test"})

      assert {:ok, result} = GenServer.call(runner, {:execute_job, job, session, []}, :infinity)
      assert result.status == :knowledge_saved
    end

    test "returns error for unknown job type", %{runner: runner, session: session} do
      job = Job.new(session.id, 6, :ir_analysis, %{})
      job = %{job | type: :unknown_type}

      assert {:ok, result} = GenServer.call(runner, {:execute_job, job, session, []}, :infinity)
      assert match?({:error, {:unknown_job_type, :unknown_type}}, result)
    end

    test "respects custom timeout", %{runner: runner, session: session} do
      job = Job.new(session.id, 7, :ir_analysis, %{})

      # Execute with very short timeout (will complete before timeout)
      assert {:ok, _result} =
               GenServer.call(runner, {:execute_job, job, session, [timeout: 10_000]}, :infinity)
    end
  end

  # ============================================================================
  # Unit Tests: Metrics
  # ============================================================================

  describe "get_metrics/0" do
    test "returns initial metrics after startup", %{runner: runner} do
      assert {:ok, metrics} = GenServer.call(runner, :get_metrics, 5_000)

      assert metrics.total_executed == 0
      assert metrics.total_succeeded == 0
      assert metrics.total_failed == 0
      assert metrics.total_timeout == 0
      assert metrics.avg_duration_ms == 0
    end

    test "updates metrics after successful execution", %{runner: runner, session: session} do
      job = Job.new(session.id, 1, :ir_analysis, %{})

      # Execute job
      {:ok, _result} = GenServer.call(runner, {:execute_job, job, session, []}, :infinity)

      # Check metrics
      {:ok, metrics} = GenServer.call(runner, :get_metrics, 5_000)

      assert metrics.total_executed == 1
      assert metrics.total_succeeded == 1
      assert metrics.total_failed == 0
      assert metrics.avg_duration_ms > 0
    end

    test "tracks multiple executions", %{runner: runner, session: session} do
      # Execute multiple jobs
      for i <- 1..5 do
        job = Job.new(session.id, i, :ir_analysis, %{})
        {:ok, _result} = GenServer.call(runner, {:execute_job, job, session, []}, :infinity)
      end

      {:ok, metrics} = GenServer.call(runner, :get_metrics, 5_000)

      assert metrics.total_executed == 5
      assert metrics.total_succeeded == 5
      assert metrics.avg_duration_ms > 0
    end
  end

  # ============================================================================
  # Unit Tests: Active Job Tracking
  # ============================================================================

  describe "list_active_jobs/0" do
    test "returns empty list initially", %{runner: runner} do
      assert {:ok, jobs} = GenServer.call(runner, :list_active_jobs, 5_000)
      assert jobs == []
    end
  end

  # ============================================================================
  # Integration Tests: Concurrent Execution
  # ============================================================================

  describe "concurrent execution" do
    test "handles multiple jobs in parallel", %{runner: runner, session: session} do
      # Create 10 jobs
      jobs = for i <- 1..10, do: Job.new(session.id, i, :ir_analysis, %{index: i})

      # Execute all concurrently
      tasks =
        Enum.map(jobs, fn job ->
          Task.async(fn ->
            GenServer.call(runner, {:execute_job, job, session, []}, :infinity)
          end)
        end)

      # Wait for all to complete
      results = Task.await_many(tasks, 30_000)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      # Metrics should reflect 10 executions
      {:ok, metrics} = GenServer.call(runner, :get_metrics, 5_000)
      assert metrics.total_executed == 10
    end
  end

  # ============================================================================
  # Integration Tests: Telemetry
  # ============================================================================

  describe "telemetry events" do
    test "emits start event on job execution", %{runner: runner, session: session} do
      # Attach telemetry handler
      test_pid = self()

      :telemetry.attach(
        "test-step-runner-start",
        [:orchestrator, :step_runner, :job, :start],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event_name, measurements, metadata})
        end,
        nil
      )

      job = Job.new(session.id, 1, :ir_analysis, %{})
      {:ok, _result} = GenServer.call(runner, {:execute_job, job, session, []}, :infinity)

      # Should receive start event
      assert_receive {:telemetry_event, [:orchestrator, :step_runner, :job, :start], measurements,
                      metadata}

      assert Map.has_key?(measurements, :system_time)
      assert metadata.job_id == job.id
      assert metadata.job_type == :ir_analysis

      # Cleanup
      :telemetry.detach("test-step-runner-start")
    end

    test "emits stop event on job completion", %{runner: runner, session: session} do
      # Attach telemetry handler
      test_pid = self()

      :telemetry.attach(
        "test-step-runner-stop",
        [:orchestrator, :step_runner, :job, :stop],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event_name, measurements, metadata})
        end,
        nil
      )

      job = Job.new(session.id, 1, :ir_analysis, %{})
      {:ok, _result} = GenServer.call(runner, {:execute_job, job, session, []}, :infinity)

      # Should receive stop event
      assert_receive {:telemetry_event, [:orchestrator, :step_runner, :job, :stop], measurements,
                      metadata}

      assert Map.has_key?(measurements, :duration)
      assert measurements.duration > 0
      assert metadata.job_id == job.id

      # Cleanup
      :telemetry.detach("test-step-runner-stop")
    end
  end

  # ============================================================================
  # Edge Cases
  # ============================================================================

  describe "edge cases" do
    test "handles job with nil metadata", %{runner: runner, session: session} do
      job = Job.new(session.id, 1, :ir_analysis, %{})
      job = %{job | metadata: nil}

      assert {:ok, _result} =
               GenServer.call(runner, {:execute_job, job, session, []}, :infinity)
    end

    test "handles job with empty payload", %{runner: runner, session: session} do
      job = Job.new(session.id, 1, :ir_analysis, %{})

      assert {:ok, _result} =
               GenServer.call(runner, {:execute_job, job, session, []}, :infinity)
    end

    test "handles rapid successive executions", %{runner: runner, session: session} do
      for i <- 1..20 do
        job = Job.new(session.id, i, :ir_analysis, %{})
        {:ok, _result} = GenServer.call(runner, {:execute_job, job, session, []}, :infinity)
      end

      {:ok, metrics} = GenServer.call(runner, :get_metrics, 5_000)
      assert metrics.total_executed == 20
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance" do
    @tag :performance
    test "executes 100 jobs within reasonable time", %{runner: runner, session: session} do
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..100 do
        job = Job.new(session.id, i, :ir_analysis, %{})
        {:ok, _result} = GenServer.call(runner, {:execute_job, job, session, []}, :infinity)
      end

      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Should complete 100 jobs in under 10 seconds (mocked executors are fast)
      assert duration_ms < 10_000

      IO.puts("Executed 100 jobs in #{duration_ms}ms (avg: #{div(duration_ms, 100)}ms per job)")
    end
  end
end
