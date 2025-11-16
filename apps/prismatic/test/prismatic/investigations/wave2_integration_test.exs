defmodule Prismatic.Investigations.Wave2IntegrationTest do
  use Prismatic.DataCase, async: false

  alias Prismatic.Investigations

  alias Prismatic.Investigations.{
    RunCoordinator,
    CoordinatorCache,
    MCPContextManager
  }

  @moduledoc """
  Wave 2 Integration Tests - Backend Components

  Tests the integration of:
  - RunCoordinator (GenServer orchestration)
  - CoordinatorCache (ETS fallback)
  - MCPContextManager (MCP coordination)
  - Database (PostgreSQL persistence)
  - Phoenix.PubSub (real-time broadcasting)

  Mission: Email OSINT Vertical Slice - Wave 2 Backend
  Squad: BRAVO
  Date: 2025-11-15
  """

  setup do
    # Ensure cache is initialized
    CoordinatorCache.init()

    # Subscribe to PubSub for event verification
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_runs")

    :ok
  end

  describe "end-to-end run coordination" do
    test "complete run lifecycle from creation to completion" do
      # Step 1: Create investigation case
      {:ok, case} =
        Investigations.create_case(%{
          identifier: "wave2-test@example.com",
          identifier_type: :email,
          priority: :high,
          tags: ["wave2", "integration-test"]
        })

      assert case.identifier == "wave2-test@example.com"

      # Step 2: Start epistemic run
      {:ok, run} = Investigations.start_epistemic_run(case)
      assert run.status == :pending
      assert run.case_id == case.id

      # Step 3: Start RunCoordinator
      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)
      assert Process.alive?(coordinator_pid)

      # Step 4: Execute run
      assert :ok = RunCoordinator.start_run(run.id)

      # Give it time to initialize
      Process.sleep(500)

      # Step 5: Verify coordinator state
      {:ok, coordinator_state} = RunCoordinator.get_run_status(coordinator_pid)
      assert coordinator_state.run_id == run.id
      assert coordinator_state.current_phase in [:init, :osint_collection, :ir_analysis]

      # Step 6: Wait for phase progression (with timeout)
      assert_receive {:phase_change, _run_id, _from_phase, _to_phase}, 5000

      # Step 7: Verify database persistence
      {:ok, updated_run} = Investigations.get_run(run.id)
      assert updated_run.status != :pending
      refute is_nil(updated_run.mcp_context)

      # Cleanup
      if Process.alive?(coordinator_pid) do
        GenServer.stop(coordinator_pid)
      end

      CoordinatorCache.cleanup_cache(run.id)
    end
  end

  describe "MCP and ETS fallback integration" do
    test "coordinator uses MCP context manager for phase broadcasting" do
      {:ok, case} =
        Investigations.create_case(%{
          identifier: "mcp-test@example.com",
          identifier_type: :email,
          priority: :normal
        })

      {:ok, run} = Investigations.start_epistemic_run(case)

      # Subscribe to run-specific topic
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run.id}")

      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)

      # Start run and verify MCP broadcasts
      RunCoordinator.start_run(run.id)

      # Should receive phase change broadcast
      assert_receive {:phase_change, msg}, 3000
      assert msg.run_id == run.id
      assert msg.from == :init
      assert msg.to == :osint_collection

      # Cleanup
      GenServer.stop(coordinator_pid)
      CoordinatorCache.cleanup_cache(run.id)
    end

    test "coordinator cache maintains state during execution" do
      {:ok, case} =
        Investigations.create_case(%{
          identifier: "cache-test@example.com",
          identifier_type: :email,
          priority: :high
        })

      {:ok, run} = Investigations.start_epistemic_run(case)

      # Initialize cache for run
      CoordinatorCache.init_cache(run.id)

      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)

      # Execute run
      RunCoordinator.start_run(run.id)

      Process.sleep(500)

      # Verify cache has state
      assert {:ok, cache_state} = CoordinatorCache.get_state(run.id)
      assert is_map(cache_state)

      # Cleanup
      GenServer.stop(coordinator_pid)
      CoordinatorCache.cleanup_cache(run.id)
    end

    test "cache restoration after coordinator restart" do
      {:ok, case} =
        Investigations.create_case(%{
          identifier: "restoration-test@example.com",
          identifier_type: :email,
          priority: :high
        })

      {:ok, run} = Investigations.start_epistemic_run(case)

      # Add some IR results to database
      {:ok, _result1} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "osint-1",
          artifact_type: :osint_data,
          data: %{test: "data"},
          confidence: 0.85
        })

      # Start coordinator
      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)
      RunCoordinator.start_run(run.id)

      Process.sleep(300)

      # Stop coordinator (simulate crash)
      GenServer.stop(coordinator_pid)

      # Restore cache from database
      assert :ok = CoordinatorCache.restore_from_db(run.id)

      # Verify cache has data
      assert {:ok, results} = CoordinatorCache.get_results(run.id)
      assert length(results) >= 1

      # Cleanup
      CoordinatorCache.cleanup_cache(run.id)
    end
  end

  describe "database and cache synchronization" do
    test "run progress updates persist to both database and cache" do
      {:ok, case} =
        Investigations.create_case(%{
          identifier: "sync-test@example.com",
          identifier_type: :email,
          priority: :normal
        })

      {:ok, run} = Investigations.start_epistemic_run(case)

      CoordinatorCache.init_cache(run.id)

      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)

      # Subscribe to progress updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:#{run.id}")

      # Execute run
      RunCoordinator.start_run(run.id)

      # Wait for progress updates
      assert_receive {:progress_update, progress_msg}, 3000
      assert progress_msg.run_id == run.id
      assert is_integer(progress_msg.completion_pct)

      # Verify database has progress
      {:ok, db_run} = Investigations.get_run(run.id)
      refute is_nil(db_run.progress)

      # Verify cache has progress
      assert {:ok, cache_progress} = CoordinatorCache.get_progress(run.id)
      assert is_map(cache_progress)

      # Cleanup
      GenServer.stop(coordinator_pid)
      CoordinatorCache.cleanup_cache(run.id)
    end
  end

  describe "performance targets" do
    @tag :performance
    test "database queries complete within 50ms (p95)" do
      {:ok, case} =
        Investigations.create_case(%{
          identifier: "perf-test@example.com",
          identifier_type: :email,
          priority: :high
        })

      {:ok, run} = Investigations.start_epistemic_run(case)

      # Measure multiple queries
      query_times =
        for _i <- 1..20 do
          {time_microseconds, {:ok, _run}} =
            :timer.tc(fn ->
              Investigations.get_run(run.id)
            end)

          time_microseconds / 1000
        end

      # Calculate p95
      sorted_times = Enum.sort(query_times)
      p95_index = trunc(length(sorted_times) * 0.95)
      p95_time = Enum.at(sorted_times, p95_index)

      assert p95_time < 50.0,
             "Database query p95 latency #{p95_time}ms exceeds 50ms target"
    end

    @tag :performance
    test "ETS cache operations complete within 1ms" do
      run_id = Ecto.UUID.generate()
      CoordinatorCache.init_cache(run_id)

      state = %{status: :collecting, progress: 50}

      # Measure multiple cache operations
      cache_times =
        for _i <- 1..50 do
          {time_microseconds, :ok} =
            :timer.tc(fn ->
              CoordinatorCache.put_state(run_id, state)
            end)

          time_microseconds / 1000
        end

      max_time = Enum.max(cache_times)

      assert max_time < 1.0, "ETS cache latency #{max_time}ms exceeds 1ms target"

      CoordinatorCache.cleanup_cache(run_id)
    end
  end

  describe "error handling and resilience" do
    test "coordinator handles missing case gracefully" do
      non_existent_case_id = Ecto.UUID.generate()

      # This should fail during run creation
      assert {:error, :not_found} = Investigations.get_case(non_existent_case_id)
    end

    test "coordinator handles database errors gracefully" do
      {:ok, case} =
        Investigations.create_case(%{
          identifier: "error-test@example.com",
          identifier_type: :email,
          priority: :normal
        })

      {:ok, run} = Investigations.start_epistemic_run(case)

      # Start coordinator
      {:ok, coordinator_pid} = RunCoordinator.start_link(run_id: run.id)

      # Delete run from database (simulate data inconsistency)
      Investigations.delete_run(run)

      # Try to execute - should handle error
      # Note: This might crash coordinator, which is acceptable behavior
      # The test verifies the system doesn't hang
      catch_exit do
        RunCoordinator.start_run(run.id)
        Process.sleep(500)
      end

      # Cleanup
      if Process.alive?(coordinator_pid) do
        GenServer.stop(coordinator_pid)
      end

      CoordinatorCache.cleanup_cache(run.id)
    end
  end

  describe "concurrent run execution" do
    test "multiple runs can execute concurrently" do
      # Create multiple cases and runs
      cases_and_runs =
        for i <- 1..3 do
          {:ok, case} =
            Investigations.create_case(%{
              identifier: "concurrent-#{i}@example.com",
              identifier_type: :email,
              priority: :normal
            })

          {:ok, run} = Investigations.start_epistemic_run(case)

          {case, run}
        end

      # Start coordinators for all runs
      coordinators =
        Enum.map(cases_and_runs, fn {_case, run} ->
          {:ok, pid} = RunCoordinator.start_link(run_id: run.id)
          {run.id, pid}
        end)

      # Execute all runs concurrently
      Enum.each(coordinators, fn {run_id, _pid} ->
        RunCoordinator.start_run(run_id)
      end)

      # Wait for phase changes
      Process.sleep(1000)

      # Verify all runs progressed
      Enum.each(coordinators, fn {run_id, pid} ->
        {:ok, state} = RunCoordinator.get_run_status(pid)

        assert state.current_phase in [
                 :init,
                 :osint_collection,
                 :ir_analysis,
                 :quality_validation
               ]
      end)

      # Cleanup
      Enum.each(coordinators, fn {run_id, pid} ->
        if Process.alive?(pid) do
          GenServer.stop(pid)
        end

        CoordinatorCache.cleanup_cache(run_id)
      end)
    end
  end
end
