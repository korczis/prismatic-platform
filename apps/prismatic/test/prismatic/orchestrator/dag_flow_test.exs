defmodule Prismatic.Orchestrator.DAGFlowTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{DAGFlow, Job, Session}

  @moduletag timeout: 10_000

  describe "DAGFlow execution" do
    test "executes simple job sequence with Flow" do
      # Create test session
      session = %Session{
        id: "test-session-flow",
        created_at: DateTime.utc_now(),
        status: :running,
        context: %{test: true}
      }

      # Create test jobs with dependencies
      jobs = [
        %Job{
          id: "job-1",
          session_id: session.id,
          seq: 1,
          type: :data_collection,
          payload: %{},
          dependencies: [],
          status: :pending
        },
        %Job{
          id: "job-2",
          session_id: session.id,
          seq: 2,
          type: :data_collection,
          payload: %{},
          dependencies: ["job-1"],
          status: :pending
        }
      ]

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
      assert MapSet.member?(completed_job_ids, "job-1")
      assert MapSet.member?(completed_job_ids, "job-2")

      # Verify job statuses
      Enum.each(final_state.completed_jobs, fn job ->
        assert job.status == :completed
        assert job.started_at != nil
        assert job.completed_at != nil
      end)
    end

    test "handles job dependencies correctly" do
      session = %Session{
        id: "test-session-deps",
        created_at: DateTime.utc_now(),
        status: :running,
        context: %{}
      }

      # Complex dependency chain: job-3 depends on both job-1 and job-2
      jobs = [
        %Job{
          id: "job-1",
          session_id: session.id,
          seq: 1,
          type: :data_collection,
          payload: %{},
          dependencies: [],
          status: :pending
        },
        %Job{
          id: "job-2",
          session_id: session.id,
          seq: 2,
          type: :data_collection,
          payload: %{},
          dependencies: [],
          status: :pending
        },
        %Job{
          id: "job-3",
          session_id: session.id,
          seq: 3,
          type: :data_collection,
          payload: %{},
          dependencies: ["job-1", "job-2"],
          status: :pending
        }
      ]

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, final_state} = DAGFlow.execute(state)

      # All jobs should complete
      assert length(final_state.completed_jobs) == 3
      assert length(final_state.errors) == 0

      # Verify dependency order (job-3 should complete after job-1 and job-2)
      job_completion_times =
        final_state.completed_jobs
        |> Map.new(fn job -> {job.id, job.completed_at} end)

      job1_time = job_completion_times["job-1"]
      job2_time = job_completion_times["job-2"]
      job3_time = job_completion_times["job-3"]

      # job-3 should complete after both dependencies
      assert DateTime.compare(job3_time, job1_time) != :lt
      assert DateTime.compare(job3_time, job2_time) != :lt
    end

    test "calculates execution statistics" do
      session = %Session{
        id: "test-session-stats",
        created_at: DateTime.utc_now(),
        status: :running,
        context: %{}
      }

      jobs = [
        %Job{
          id: "job-1",
          session_id: session.id,
          seq: 1,
          type: :data_collection,
          payload: %{},
          dependencies: [],
          status: :pending
        }
      ]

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
      session = %Session{
        id: "test-session-empty",
        created_at: DateTime.utc_now(),
        status: :running,
        context: %{}
      }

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
      session = %Session{
        id: "test-session-config",
        created_at: DateTime.utc_now(),
        status: :running,
        context: %{}
      }

      jobs = [
        %Job{
          id: "job-1",
          session_id: session.id,
          seq: 1,
          type: :data_collection,
          payload: %{},
          dependencies: [],
          status: :pending
        }
      ]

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

      session = %Session{
        id: "test-session-integration",
        created_at: DateTime.utc_now(),
        status: :running,
        context: %{}
      }

      jobs = [
        %Job{
          id: "job-1",
          session_id: session.id,
          seq: 1,
          type: :data_collection,
          payload: %{},
          dependencies: [],
          status: :pending
        }
      ]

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
      assert completed_job.id == "job-1"
    end
  end
end
