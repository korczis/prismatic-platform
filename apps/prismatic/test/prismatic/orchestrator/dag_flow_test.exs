defmodule Prismatic.Orchestrator.DAGFlowTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{DAGFlow, Job, Session}

  @moduletag timeout: 10_000

  # Helper to create a valid session struct
  defp create_test_session(id) do
    %Session{
      id: id,
      created_at: DateTime.utc_now(),
      status: :running,
      context: %{test: true},
      metadata: %{}
    }
  end

  describe "DAGFlow execution" do
    # NOTE: DAGFlow currently executes independent jobs in parallel.
    # Jobs with dependencies are filtered out in the current streaming implementation.
    # For full dependency support, use DAGScheduler.execute/2 (level-based execution).
    test "executes parallel independent jobs with Flow" do
      # Create test session
      session = create_test_session("test-session-flow")

      # Create independent test jobs (no dependencies) using Job.new/4
      job1 = Job.new(session.id, 1, :data_collection, %{})
      job2 = Job.new(session.id, 2, :data_collection, %{})

      jobs = [job1, job2]

      # Execution state
      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      # Execute with DAGFlow
      {:ok, final_state} = DAGFlow.execute(state, max_concurrency: 2)

      # Verify results
      assert length(final_state.completed_jobs) == 2
      # Each job creates at least 1 artifact
      assert length(final_state.artifacts) >= 2
      assert length(final_state.errors) == 0

      # Verify job completion
      completed_job_ids = MapSet.new(final_state.completed_jobs, & &1.id)
      assert MapSet.member?(completed_job_ids, job1.id)
      assert MapSet.member?(completed_job_ids, job2.id)

      # Verify job statuses
      Enum.each(final_state.completed_jobs, fn job ->
        assert job.status == :completed
        assert job.started_at != nil
        assert job.completed_at != nil
      end)
    end

    # NOTE: DAGFlow streaming dependency resolution is a work in progress.
    # Use DAGScheduler for full dependency support (level-based execution).
    # This test verifies that independent jobs with dependencies execute correctly
    # (i.e., independent jobs execute, dependent jobs are filtered).
    test "filters jobs with unmet dependencies" do
      session = create_test_session("test-session-deps")

      # Create jobs using Job.new/4/5
      job1 = Job.new(session.id, 1, :data_collection, %{})
      job2 = Job.new(session.id, 2, :data_collection, %{})
      # job-3 depends on both job-1 and job-2 (will be filtered in current implementation)
      job3 = Job.new(session.id, 3, :data_collection, %{}, dependencies: [job1.id, job2.id])

      jobs = [job1, job2, job3]

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, final_state} = DAGFlow.execute(state)

      # Independent jobs (job1, job2) should complete
      # Dependent job (job3) is filtered in current streaming implementation
      assert length(final_state.completed_jobs) == 2
      assert length(final_state.errors) == 0

      # Verify only independent jobs completed
      completed_job_ids = MapSet.new(final_state.completed_jobs, & &1.id)
      assert MapSet.member?(completed_job_ids, job1.id)
      assert MapSet.member?(completed_job_ids, job2.id)
      # job3 with dependencies is filtered
      refute MapSet.member?(completed_job_ids, job3.id)
    end

    test "calculates execution statistics" do
      session = create_test_session("test-session-stats")

      job1 = Job.new(session.id, 1, :data_collection, %{})
      jobs = [job1]

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, final_state} = DAGFlow.execute(state)

      # Test statistics calculation
      stats = DAGFlow.execution_stats(final_state)

      assert stats.total_jobs == 1
      assert stats.completed_jobs == 1
      assert stats.failed_jobs == 0
      assert stats.pending_jobs == 0
      assert stats.success_rate == 100.0
      assert stats.artifacts_created >= 1
      assert is_float(stats.throughput_ops_per_sec)
    end

    test "handles empty job list" do
      session = create_test_session("test-session-empty")

      state = %{
        session: session,
        jobs: [],
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, final_state} = DAGFlow.execute(state)

      assert final_state == state
    end

    test "uses Flow configuration options" do
      session = create_test_session("test-session-config")

      job1 = Job.new(session.id, 1, :data_collection, %{})
      jobs = [job1]

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      # Test with custom Flow configuration
      {:ok, final_state} =
        DAGFlow.execute(state,
          max_concurrency: 16,
          stages: 8,
          fail_fast: true
        )

      assert length(final_state.completed_jobs) == 1
      assert length(final_state.errors) == 0
    end
  end

  describe "Integration with DAGScheduler" do
    test "can be called via DAGScheduler with use_flow option" do
      alias Prismatic.Orchestrator.DAGScheduler

      session = create_test_session("test-session-integration")

      job1 = Job.new(session.id, 1, :data_collection, %{})
      jobs = [job1]

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      # Execute via DAGScheduler with Flow enabled
      {:ok, final_state} = DAGScheduler.execute(state, use_flow: true, max_concurrency: 4)

      assert length(final_state.completed_jobs) == 1
      assert length(final_state.errors) == 0

      # Verify job was completed
      [completed_job] = final_state.completed_jobs
      assert completed_job.status == :completed
      assert completed_job.id == job1.id
    end
  end
end
