defmodule Prismatic.OrchestratorDAGTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{DAGScheduler, DependencyGraph, Job, Session}

  setup do
    # Start EventWriter for DAGScheduler tests
    start_supervised!(Prismatic.Orchestrator.EventWriter)

    :ok
  end

  describe "DependencyGraph.build/1" do
    test "builds graph from jobs with no dependencies" do
      jobs = [
        Job.new("sess-1", 1, :task_a, %{}, dependencies: []),
        Job.new("sess-1", 2, :task_b, %{}, dependencies: [])
      ]

      {:ok, graph} = DependencyGraph.build(jobs)

      assert MapSet.size(graph.nodes) == 2
      assert graph.in_degree[Enum.at(jobs, 0).id] == 0
      assert graph.in_degree[Enum.at(jobs, 1).id] == 0
    end

    test "builds graph with linear dependencies" do
      job1 = Job.new("sess-1", 1, :task_a, %{}, dependencies: [])
      job2 = Job.new("sess-1", 2, :task_b, %{}, dependencies: [job1.id])
      job3 = Job.new("sess-1", 3, :task_c, %{}, dependencies: [job2.id])

      jobs = [job1, job2, job3]

      {:ok, graph} = DependencyGraph.build(jobs)

      assert MapSet.size(graph.nodes) == 3
      assert graph.in_degree[job1.id] == 0
      assert graph.in_degree[job2.id] == 1
      assert graph.in_degree[job3.id] == 1
    end

    test "builds graph with parallel dependencies" do
      job1 = Job.new("sess-1", 1, :task_a, %{}, dependencies: [])
      job2 = Job.new("sess-1", 2, :task_b, %{}, dependencies: [job1.id])
      job3 = Job.new("sess-1", 3, :task_c, %{}, dependencies: [job1.id])
      job4 = Job.new("sess-1", 4, :task_d, %{}, dependencies: [job2.id, job3.id])

      jobs = [job1, job2, job3, job4]

      {:ok, graph} = DependencyGraph.build(jobs)

      assert graph.in_degree[job1.id] == 0
      assert graph.in_degree[job2.id] == 1
      assert graph.in_degree[job3.id] == 1
      assert graph.in_degree[job4.id] == 2
    end
  end

  describe "DependencyGraph.validate/1" do
    test "validates DAG with no cycles" do
      job1 = Job.new("sess-1", 1, :task_a, %{}, dependencies: [])
      job2 = Job.new("sess-1", 2, :task_b, %{}, dependencies: [job1.id])

      {:ok, graph} = DependencyGraph.build([job1, job2])

      assert DependencyGraph.validate(graph) == :ok
    end

    test "detects simple cycle" do
      job1 = Job.new("sess-1", 1, :task_a, %{}, dependencies: ["job-2-id"])
      job2 = Job.new("sess-1", 2, :task_b, %{}, dependencies: [job1.id])

      # Manually override job2 id to create cycle
      job2 = %{job2 | id: "job-2-id"}

      {:ok, graph} = DependencyGraph.build([job1, job2])

      assert {:error, :cycle_detected} = DependencyGraph.validate(graph)
    end

    test "detects complex cycle" do
      # A -> B -> C -> D -> B (cycle)
      job_a = Job.new("sess-1", 1, :task_a, %{}, dependencies: [])
      job_b_id = "job-b-id"
      job_c_id = "job-c-id"
      job_d_id = "job-d-id"

      job_b = Job.new("sess-1", 2, :task_b, %{}, dependencies: [job_a.id])
      job_c = Job.new("sess-1", 3, :task_c, %{}, dependencies: [job_b_id])
      job_d = Job.new("sess-1", 4, :task_d, %{}, dependencies: [job_c_id])

      # Override IDs
      job_b = %{job_b | id: job_b_id, dependencies: [job_a.id]}
      job_c = %{job_c | id: job_c_id, dependencies: [job_b_id]}
      job_d = %{job_d | id: job_d_id, dependencies: [job_c_id]}

      # Create cycle: D -> B
      job_b = %{job_b | dependencies: [job_a.id, job_d_id]}

      {:ok, graph} = DependencyGraph.build([job_a, job_b, job_c, job_d])

      assert {:error, :cycle_detected} = DependencyGraph.validate(graph)
    end
  end

  describe "DependencyGraph.topological_sort/1" do
    test "sorts independent jobs (any order valid)" do
      job1 = Job.new("sess-1", 1, :task_a, %{}, dependencies: [])
      job2 = Job.new("sess-1", 2, :task_b, %{}, dependencies: [])

      {:ok, sorted} = DependencyGraph.topological_sort([job1, job2])

      assert length(sorted) == 2
      assert job1.id in sorted
      assert job2.id in sorted
    end

    test "sorts linear dependencies correctly" do
      job1 = Job.new("sess-1", 1, :task_a, %{}, dependencies: [])
      job2 = Job.new("sess-1", 2, :task_b, %{}, dependencies: [job1.id])
      job3 = Job.new("sess-1", 3, :task_c, %{}, dependencies: [job2.id])

      {:ok, sorted} = DependencyGraph.topological_sort([job3, job1, job2])

      assert sorted == [job1.id, job2.id, job3.id]
    end

    test "sorts diamond dependency pattern" do
      #     A
      #    / \
      #   B   C
      #    \ /
      #     D
      job_a = Job.new("sess-1", 1, :task_a, %{}, dependencies: [])
      job_b = Job.new("sess-1", 2, :task_b, %{}, dependencies: [job_a.id])
      job_c = Job.new("sess-1", 3, :task_c, %{}, dependencies: [job_a.id])
      job_d = Job.new("sess-1", 4, :task_d, %{}, dependencies: [job_b.id, job_c.id])

      {:ok, sorted} = DependencyGraph.topological_sort([job_d, job_c, job_a, job_b])

      # A must be first
      assert hd(sorted) == job_a.id

      # D must be last
      assert List.last(sorted) == job_d.id

      # B and C must be between A and D
      [_a, middle1, middle2, _d] = sorted
      assert MapSet.new([middle1, middle2]) == MapSet.new([job_b.id, job_c.id])
    end
  end

  describe "DependencyGraph.execution_levels/1" do
    test "calculates levels for independent jobs" do
      job1 = Job.new("sess-1", 1, :task_a, %{}, dependencies: [])
      job2 = Job.new("sess-1", 2, :task_b, %{}, dependencies: [])

      {:ok, levels} = DependencyGraph.execution_levels([job1, job2])

      assert length(levels) == 1
      assert Enum.sort(hd(levels)) == Enum.sort([job1.id, job2.id])
    end

    test "calculates levels for linear dependencies" do
      job1 = Job.new("sess-1", 1, :task_a, %{}, dependencies: [])
      job2 = Job.new("sess-1", 2, :task_b, %{}, dependencies: [job1.id])
      job3 = Job.new("sess-1", 3, :task_c, %{}, dependencies: [job2.id])

      {:ok, levels} = DependencyGraph.execution_levels([job1, job2, job3])

      assert length(levels) == 3
      assert Enum.at(levels, 0) == [job1.id]
      assert Enum.at(levels, 1) == [job2.id]
      assert Enum.at(levels, 2) == [job3.id]
    end

    test "calculates levels for diamond pattern" do
      #     A
      #    / \
      #   B   C
      #    \ /
      #     D
      job_a = Job.new("sess-1", 1, :task_a, %{}, dependencies: [])
      job_b = Job.new("sess-1", 2, :task_b, %{}, dependencies: [job_a.id])
      job_c = Job.new("sess-1", 3, :task_c, %{}, dependencies: [job_a.id])
      job_d = Job.new("sess-1", 4, :task_d, %{}, dependencies: [job_b.id, job_c.id])

      {:ok, levels} = DependencyGraph.execution_levels([job_a, job_b, job_c, job_d])

      assert length(levels) == 3
      assert Enum.at(levels, 0) == [job_a.id]
      assert Enum.sort(Enum.at(levels, 1)) == Enum.sort([job_b.id, job_c.id])
      assert Enum.at(levels, 2) == [job_d.id]
    end

    test "calculates levels for complex graph" do
      # Complex: multiple levels with varying parallelism
      job1 = Job.new("sess-1", 1, :task_1, %{}, dependencies: [])
      job2 = Job.new("sess-1", 2, :task_2, %{}, dependencies: [])
      job3 = Job.new("sess-1", 3, :task_3, %{}, dependencies: [job1.id])
      job4 = Job.new("sess-1", 4, :task_4, %{}, dependencies: [job1.id])
      job5 = Job.new("sess-1", 5, :task_5, %{}, dependencies: [job2.id, job3.id])
      job6 = Job.new("sess-1", 6, :task_6, %{}, dependencies: [job4.id, job5.id])

      {:ok, levels} = DependencyGraph.execution_levels([job1, job2, job3, job4, job5, job6])

      assert length(levels) == 4
      # Level 0: job1, job2 (independent)
      assert Enum.sort(Enum.at(levels, 0)) == Enum.sort([job1.id, job2.id])
      # Level 1: job3, job4 (depend on job1)
      assert Enum.sort(Enum.at(levels, 1)) == Enum.sort([job3.id, job4.id])
      # Level 2: job5 (depends on job2, job3)
      assert Enum.at(levels, 2) == [job5.id]
      # Level 3: job6 (depends on job4, job5)
      assert Enum.at(levels, 3) == [job6.id]
    end
  end

  describe "DependencyGraph.ready_jobs/2" do
    test "returns jobs with no dependencies" do
      job1 = Job.new("sess-1", 1, :task_a, %{}, dependencies: [])
      job2 = Job.new("sess-1", 2, :task_b, %{}, dependencies: [job1.id])

      ready = DependencyGraph.ready_jobs([job1, job2], MapSet.new())

      assert ready == [job1.id]
    end

    test "returns jobs whose dependencies are completed" do
      job1 = Job.new("sess-1", 1, :task_a, %{}, dependencies: [])
      job2 = Job.new("sess-1", 2, :task_b, %{}, dependencies: [job1.id])
      job3 = Job.new("sess-1", 3, :task_c, %{}, dependencies: [job1.id])

      ready = DependencyGraph.ready_jobs([job1, job2, job3], MapSet.new([job1.id]))

      assert Enum.sort(ready) == Enum.sort([job2.id, job3.id])
    end

    test "excludes already completed jobs" do
      job1 = Job.new("sess-1", 1, :task_a, %{}, dependencies: [])
      job2 = Job.new("sess-1", 2, :task_b, %{}, dependencies: [job1.id])

      ready = DependencyGraph.ready_jobs([job1, job2], MapSet.new([job1.id]))

      assert ready == [job2.id]
      refute job1.id in ready
    end
  end

  describe "DAGScheduler.execute/2 - sequential workflows" do
    test "executes jobs in sequential order" do
      # Create session
      request = %{type: "test", payload: %{}, context: %{}}
      metadata = %{test: true}
      session = Session.new(request, metadata, %{})

      # Create jobs
      job1 = Job.new(session.id, 1, :data_collection, %{}, dependencies: [])
      job2 = Job.new(session.id, 2, :data_collection, %{}, dependencies: [job1.id])
      job3 = Job.new(session.id, 3, :data_collection, %{}, dependencies: [job2.id])

      state = %{
        session: session,
        jobs: [job1, job2, job3],
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, final_state} = DAGScheduler.execute(state)

      assert length(final_state.completed_jobs) == 3
      assert length(final_state.artifacts) == 3
      assert final_state.errors == []

      # Verify execution order through timestamps
      [completed1, completed2, completed3] = final_state.completed_jobs
      assert DateTime.compare(completed1.completed_at, completed2.started_at) == :lt
      assert DateTime.compare(completed2.completed_at, completed3.started_at) == :lt
    end
  end

  describe "DAGScheduler.execute/2 - parallel workflows" do
    test "executes independent jobs in parallel" do
      request = %{type: "test", payload: %{}, context: %{}}
      session = Session.new(request, %{}, %{})

      # Create jobs
      job1 = Job.new(session.id, 1, :data_collection, %{}, dependencies: [])
      job2 = Job.new(session.id, 2, :data_collection, %{}, dependencies: [])
      job3 = Job.new(session.id, 3, :data_collection, %{}, dependencies: [])

      state = %{
        session: session,
        jobs: [job1, job2, job3],
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, final_state} = DAGScheduler.execute(state, max_concurrency: 3)

      assert length(final_state.completed_jobs) == 3
      assert length(final_state.artifacts) == 3

      # All jobs should have overlapping execution (parallel)
      [c1, c2, c3] = final_state.completed_jobs

      # At least one job should start before another completes (parallel indicator)
      parallel_execution =
        DateTime.compare(c2.started_at, c1.completed_at) == :lt or
          DateTime.compare(c3.started_at, c1.completed_at) == :lt or
          DateTime.compare(c3.started_at, c2.completed_at) == :lt

      assert parallel_execution
    end

    test "respects max_concurrency limit" do
      request = %{type: "test", payload: %{}, context: %{}}
      session = Session.new(request, %{}, %{})

      # Create jobs - parallel execution
      # Create 10 independent jobs
      jobs =
        Enum.map(1..10, fn i ->
          Job.new(session.id, i, :data_collection, %{}, dependencies: [])
        end)

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, final_state} = DAGScheduler.execute(state, max_concurrency: 2)

      assert length(final_state.completed_jobs) == 10
      assert length(final_state.artifacts) == 10
    end
  end

  describe "DAGScheduler.execute/2 - mixed workflows" do
    test "executes diamond pattern correctly" do
      request = %{type: "test", payload: %{}, context: %{}}
      session = Session.new(request, %{}, %{})

      # Diamond pattern: A -> (B, C) -> D
      #     A
      #    / \
      #   B   C
      #    \ /
      #     D
      job_a = Job.new(session.id, 1, :data_collection, %{}, dependencies: [])
      job_b = Job.new(session.id, 2, :data_collection, %{}, dependencies: [job_a.id])
      job_c = Job.new(session.id, 3, :data_collection, %{}, dependencies: [job_a.id])
      job_d = Job.new(session.id, 4, :data_collection, %{}, dependencies: [job_b.id, job_c.id])

      state = %{
        session: session,
        jobs: [job_a, job_b, job_c, job_d],
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, final_state} = DAGScheduler.execute(state, max_concurrency: 4)

      assert length(final_state.completed_jobs) == 4

      # Find completed jobs by ID
      completed_map = Map.new(final_state.completed_jobs, &{&1.id, &1})

      # A must complete before B and C start
      assert DateTime.compare(
               Map.get(completed_map, job_a.id).completed_at,
               Map.get(completed_map, job_b.id).started_at
             ) == :lt

      assert DateTime.compare(
               Map.get(completed_map, job_a.id).completed_at,
               Map.get(completed_map, job_c.id).started_at
             ) == :lt

      # D must start after both B and C complete
      assert DateTime.compare(
               Map.get(completed_map, job_b.id).completed_at,
               Map.get(completed_map, job_d.id).started_at
             ) == :lt

      assert DateTime.compare(
               Map.get(completed_map, job_c.id).completed_at,
               Map.get(completed_map, job_d.id).started_at
             ) == :lt

      # B and C should execute in parallel
      parallel =
        DateTime.compare(
          Map.get(completed_map, job_b.id).started_at,
          Map.get(completed_map, job_c.id).completed_at
        ) == :lt

      assert parallel
    end

    test "executes complex graph with multiple levels" do
      request = %{type: "test", payload: %{}, context: %{}}
      session = Session.new(request, %{}, %{})

      # Complex multi-level graph
      job1 = Job.new(session.id, 1, :data_collection, %{}, dependencies: [])
      job2 = Job.new(session.id, 2, :data_collection, %{}, dependencies: [])
      job3 = Job.new(session.id, 3, :data_collection, %{}, dependencies: [job1.id])
      job4 = Job.new(session.id, 4, :data_collection, %{}, dependencies: [job1.id])
      job5 = Job.new(session.id, 5, :data_collection, %{}, dependencies: [job2.id, job3.id])
      job6 = Job.new(session.id, 6, :data_collection, %{}, dependencies: [job4.id, job5.id])

      state = %{
        session: session,
        jobs: [job1, job2, job3, job4, job5, job6],
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, final_state} = DAGScheduler.execute(state, max_concurrency: 4)

      assert length(final_state.completed_jobs) == 6
      assert length(final_state.artifacts) == 6
    end
  end

  describe "DAGScheduler.execute/2 - error handling" do
    test "continues execution with fail_fast false" do
      request = %{type: "test", payload: %{}, context: %{}}
      session = Session.new(request, %{}, %{})

      # Create jobs with one failing
      job1 = Job.new(session.id, 1, :invalid_type, %{}, dependencies: [])
      job2 = Job.new(session.id, 2, :data_collection, %{}, dependencies: [])

      state = %{
        session: session,
        jobs: [job1, job2],
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, final_state} = DAGScheduler.execute(state, fail_fast: false)

      # Job 2 should complete even if job 1 fails
      assert !Enum.empty?(final_state.completed_jobs)
    end
  end

  describe "DAGScheduler.execution_stats/1" do
    test "calculates statistics correctly" do
      session = Session.new(%{type: "test", payload: %{}, context: %{}}, %{}, %{})

      completed_job = Job.new(session.id, 1, :task, %{}, dependencies: [])
      completed_job = %{completed_job | status: :completed}

      state = %{
        session: session,
        jobs: [completed_job, Job.new(session.id, 2, :task, %{})],
        artifacts: [
          Prismatic.Orchestrator.Artifact.new("job-1", 1, :job_metadata, %{}, %{})
        ],
        completed_jobs: [completed_job],
        errors: []
      }

      stats = DAGScheduler.execution_stats(state)

      assert stats.total_jobs == 2
      assert stats.completed_jobs == 1
      assert stats.pending_jobs == 1
      assert stats.artifacts_created == 1
      assert stats.success_rate == 50.0
    end
  end
end
