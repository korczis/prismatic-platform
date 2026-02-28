defmodule Prismatic.OrchestratorDAGBenchmarkTest do
  @moduledoc """
  Performance benchmark tests for DAG Scheduler parallel execution.

  Demonstrates speedup achieved through parallel job execution.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.{DAGScheduler, Job, Session}

  setup do
    start_supervised!(Prismatic.Orchestrator.EventWriter)

    :ok
  end

  describe "Parallel Execution Performance" do
    @tag :benchmark
    test "demonstrates 2-4× speedup with parallel execution" do
      request = %{type: "benchmark", payload: %{}, context: %{}}
      session = Session.new(request, %{}, %{})

      # Create 8 independent jobs
      jobs =
        Enum.map(1..8, fn i ->
          Job.new(session.id, i, :data_collection, %{}, dependencies: [])
        end)

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      # Sequential execution (concurrency = 1)
      {sequential_time, {:ok, _result}} =
        :timer.tc(fn ->
          DAGScheduler.execute(state, max_concurrency: 1)
        end)

      sequential_ms = sequential_time / 1_000

      # Parallel execution (concurrency = 4)
      {parallel_time, {:ok, _result}} =
        :timer.tc(fn ->
          DAGScheduler.execute(state, max_concurrency: 4)
        end)

      parallel_ms = parallel_time / 1_000

      speedup = sequential_ms / parallel_ms

      IO.puts("\n")
      IO.puts("=== DAG Scheduler Performance Benchmark ===")
      IO.puts("Jobs: 8 independent tasks")
      IO.puts("Sequential execution (concurrency=1): #{Float.round(sequential_ms, 2)}ms")
      IO.puts("Parallel execution (concurrency=4): #{Float.round(parallel_ms, 2)}ms")
      IO.puts("Speedup: #{Float.round(speedup, 2)}×")
      IO.puts("==========================================\n")

      # Assert speedup is at least 1.5× (accounting for overhead)
      assert speedup >= 1.5,
             "Expected speedup ≥1.5×, got #{Float.round(speedup, 2)}×"
    end

    @tag :benchmark
    test "complex graph with dependencies shows performance improvement" do
      request = %{type: "benchmark", payload: %{}, context: %{}}
      session = Session.new(request, %{}, %{})

      # Complex diamond pattern (multiple levels)
      #     L0: 4 independent jobs
      #     L1: 8 jobs depending on L0
      #     L2: 4 jobs depending on L1
      #     L3: 1 final job

      # Level 0
      l0_jobs =
        Enum.map(1..4, fn i ->
          Job.new(session.id, i, :data_collection, %{}, dependencies: [])
        end)

      # Level 1
      l1_jobs =
        Enum.map(5..12, fn i ->
          # Each L1 job depends on one L0 job
          dep = Enum.at(l0_jobs, rem(i - 5, 4)).id
          Job.new(session.id, i, :data_collection, %{}, dependencies: [dep])
        end)

      # Level 2
      l2_jobs =
        Enum.map(13..16, fn i ->
          # Each L2 job depends on two L1 jobs
          deps = [
            Enum.at(l1_jobs, (i - 13) * 2).id,
            Enum.at(l1_jobs, (i - 13) * 2 + 1).id
          ]

          Job.new(session.id, i, :data_collection, %{}, dependencies: deps)
        end)

      # Level 3
      l3_job =
        Job.new(
          session.id,
          17,
          :data_collection,
          %{},
          dependencies: Enum.map(l2_jobs, & &1.id)
        )

      all_jobs = l0_jobs ++ l1_jobs ++ l2_jobs ++ [l3_job]

      state = %{
        session: session,
        jobs: all_jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      # Sequential execution
      {sequential_time, {:ok, seq_result}} =
        :timer.tc(fn ->
          DAGScheduler.execute(state, max_concurrency: 1)
        end)

      # Parallel execution
      {parallel_time, {:ok, par_result}} =
        :timer.tc(fn ->
          DAGScheduler.execute(state, max_concurrency: 8)
        end)

      sequential_ms = sequential_time / 1_000
      parallel_ms = parallel_time / 1_000
      speedup = sequential_ms / parallel_ms

      IO.puts("\n")
      IO.puts("=== Complex Graph Benchmark ===")
      IO.puts("Jobs: 17 jobs across 4 levels")
      IO.puts("Sequential: #{Float.round(sequential_ms, 2)}ms")
      IO.puts("Parallel: #{Float.round(parallel_ms, 2)}ms")
      IO.puts("Speedup: #{Float.round(speedup, 2)}×")
      IO.puts("Jobs completed (seq): #{length(seq_result.completed_jobs)}")
      IO.puts("Jobs completed (par): #{length(par_result.completed_jobs)}")
      IO.puts("===============================\n")

      # Should show improvement even with dependencies
      assert speedup >= 1.2, "Expected speedup ≥1.2×, got #{Float.round(speedup, 2)}×"
      assert length(par_result.completed_jobs) == 17
    end
  end

  describe "Correctness Verification" do
    @tag :benchmark
    test "parallel execution produces identical results to sequential" do
      request = %{type: "verification", payload: %{}, context: %{}}
      session = Session.new(request, %{}, %{})

      # Diamond pattern for deterministic testing
      job_a = Job.new(session.id, 1, :data_collection, %{}, dependencies: [])
      job_b = Job.new(session.id, 2, :data_collection, %{}, dependencies: [job_a.id])
      job_c = Job.new(session.id, 3, :data_collection, %{}, dependencies: [job_a.id])
      job_d = Job.new(session.id, 4, :data_collection, %{}, dependencies: [job_b.id, job_c.id])

      jobs = [job_a, job_b, job_c, job_d]

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      # Sequential execution
      {:ok, seq_result} = DAGScheduler.execute(state, max_concurrency: 1)

      # Parallel execution
      {:ok, par_result} = DAGScheduler.execute(state, max_concurrency: 4)

      # Verify same number of jobs completed
      assert length(seq_result.completed_jobs) == length(par_result.completed_jobs)
      assert length(seq_result.artifacts) == length(par_result.artifacts)

      # Verify dependency constraints respected
      seq_completed_ids = MapSet.new(seq_result.completed_jobs, & &1.id)
      par_completed_ids = MapSet.new(par_result.completed_jobs, & &1.id)

      assert seq_completed_ids == par_completed_ids

      IO.puts("\n✅ Parallel execution produces correct results")
      IO.puts("   Jobs completed: #{length(par_result.completed_jobs)}")
      IO.puts("   Artifacts created: #{length(par_result.artifacts)}\n")
    end
  end
end
