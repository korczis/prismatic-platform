defmodule Prismatic.Investigations.CoordinatorCacheTest do
  # doctest  Prismatic.Investigations.CoordinatorCache
  # (broken: %{...} placeholder in @doc)

  use Prismatic.DataCase, async: true

  alias Prismatic.Investigations
  alias Prismatic.Investigations.CoordinatorCache

  describe "cache initialization" do
    test "init/0 creates global ETS table" do
      assert :ok = CoordinatorCache.init()
      # :ets.whereis/1 returns a table identifier or :undefined — never the name
      # atom — so the former `name != :ets.whereis(name)` held whether or not the
      # table existed (#2110). Compare against :undefined.
      assert :ets.whereis(:investigations_coordinator_cache) != :undefined
    end

    test "init_cache/1 creates run-specific cache entries" do
      run_id = Ecto.UUID.generate()
      assert :ok = CoordinatorCache.init_cache(run_id)

      assert true = CoordinatorCache.initialized?(run_id)
    end

    test "init_cache/1 is idempotent" do
      run_id = Ecto.UUID.generate()
      assert :ok = CoordinatorCache.init_cache(run_id)
      assert :ok = CoordinatorCache.init_cache(run_id)

      assert true = CoordinatorCache.initialized?(run_id)
    end
  end

  describe "state management" do
    setup do
      run_id = Ecto.UUID.generate()
      CoordinatorCache.init_cache(run_id)
      {:ok, run_id: run_id}
    end

    test "put_state/2 and get_state/1 round-trip", %{run_id: run_id} do
      state = %{
        status: :collecting,
        progress: 50,
        agents_active: ["osint-1", "osint-2"]
      }

      assert :ok = CoordinatorCache.put_state(run_id, state)
      assert {:ok, ^state} = CoordinatorCache.get_state(run_id)
    end

    test "put_state/2 overwrites previous state", %{run_id: run_id} do
      state1 = %{status: :collecting, progress: 25}
      state2 = %{status: :analyzing, progress: 75}

      assert :ok = CoordinatorCache.put_state(run_id, state1)
      assert :ok = CoordinatorCache.put_state(run_id, state2)

      assert {:ok, ^state2} = CoordinatorCache.get_state(run_id)
    end

    test "get_state/1 returns error when no state exists" do
      non_existent_run_id = Ecto.UUID.generate()
      assert {:error, :not_found} = CoordinatorCache.get_state(non_existent_run_id)
    end
  end

  describe "result management" do
    setup do
      run_id = Ecto.UUID.generate()
      CoordinatorCache.init_cache(run_id)
      {:ok, run_id: run_id}
    end

    test "put_result/3 and get_results/1 round-trip", %{run_id: run_id} do
      result1 = %{data: "osint data 1", confidence: 0.85}
      result2 = %{data: "osint data 2", confidence: 0.92}

      assert :ok = CoordinatorCache.put_result(run_id, "osint-1", result1)
      assert :ok = CoordinatorCache.put_result(run_id, "osint-2", result2)

      assert {:ok, results} = CoordinatorCache.get_results(run_id)
      assert length(results) == 2

      assert Enum.any?(results, fn r -> r.agent_id == "osint-1" end)
      assert Enum.any?(results, fn r -> r.agent_id == "osint-2" end)
    end

    test "get_result/2 returns specific agent result", %{run_id: run_id} do
      result = %{data: "osint data", confidence: 0.88}

      assert :ok = CoordinatorCache.put_result(run_id, "osint-1", result)
      assert {:ok, cached} = CoordinatorCache.get_result(run_id, "osint-1")

      assert cached.agent_id == "osint-1"
      assert cached.result == result
    end

    test "get_result/2 returns error when result not found", %{run_id: run_id} do
      assert {:error, :not_found} = CoordinatorCache.get_result(run_id, "nonexistent-agent")
    end

    test "get_result_count/1 tracks result count", %{run_id: run_id} do
      assert 0 = CoordinatorCache.get_result_count(run_id)

      CoordinatorCache.put_result(run_id, "osint-1", %{data: "test"})
      assert 1 = CoordinatorCache.get_result_count(run_id)

      CoordinatorCache.put_result(run_id, "osint-2", %{data: "test"})
      assert 2 = CoordinatorCache.get_result_count(run_id)
    end

    test "put_result/3 enforces max results limit", %{run_id: run_id} do
      # Simulate hitting limit by manually setting counter
      :ets.insert(:investigations_coordinator_cache, {{run_id, :result_count}, 1000})

      assert {:error, :limit_exceeded} =
               CoordinatorCache.put_result(run_id, "osint-overflow", %{data: "test"})
    end
  end

  describe "progress tracking" do
    setup do
      run_id = Ecto.UUID.generate()
      CoordinatorCache.init_cache(run_id)
      {:ok, run_id: run_id}
    end

    test "put_progress/2 and get_progress/1 round-trip", %{run_id: run_id} do
      progress = %{
        completion_pct: 65,
        current_phase: :analyzing,
        agents_active: ["risk-intel"]
      }

      assert :ok = CoordinatorCache.put_progress(run_id, progress)
      assert {:ok, cached_progress} = CoordinatorCache.get_progress(run_id)

      assert cached_progress.completion_pct == 65
      assert cached_progress.current_phase == :analyzing
      assert Map.has_key?(cached_progress, :updated_at)
    end

    test "put_progress/2 overwrites previous progress", %{run_id: run_id} do
      progress1 = %{completion_pct: 30}
      progress2 = %{completion_pct: 70}

      CoordinatorCache.put_progress(run_id, progress1)
      CoordinatorCache.put_progress(run_id, progress2)

      assert {:ok, cached} = CoordinatorCache.get_progress(run_id)
      assert cached.completion_pct == 70
    end
  end

  describe "cleanup" do
    setup do
      run_id = Ecto.UUID.generate()
      CoordinatorCache.init_cache(run_id)

      # Add some data
      CoordinatorCache.put_state(run_id, %{status: :completed})
      CoordinatorCache.put_result(run_id, "osint-1", %{data: "test"})
      CoordinatorCache.put_progress(run_id, %{completion_pct: 100})

      {:ok, run_id: run_id}
    end

    test "cleanup_cache/1 removes all entries for run", %{run_id: run_id} do
      assert true = CoordinatorCache.initialized?(run_id)
      assert {:ok, _} = CoordinatorCache.get_state(run_id)
      assert {:ok, _} = CoordinatorCache.get_results(run_id)

      assert :ok = CoordinatorCache.cleanup_cache(run_id)

      assert false = CoordinatorCache.initialized?(run_id)
      assert {:error, :not_found} = CoordinatorCache.get_state(run_id)
      assert {:ok, []} = CoordinatorCache.get_results(run_id)
    end

    test "cleanup_cache/1 doesn't affect other runs" do
      run_id1 = Ecto.UUID.generate()
      run_id2 = Ecto.UUID.generate()

      CoordinatorCache.init_cache(run_id1)
      CoordinatorCache.init_cache(run_id2)

      CoordinatorCache.put_state(run_id1, %{status: :collecting})
      CoordinatorCache.put_state(run_id2, %{status: :analyzing})

      assert :ok = CoordinatorCache.cleanup_cache(run_id1)

      assert false = CoordinatorCache.initialized?(run_id1)
      assert true = CoordinatorCache.initialized?(run_id2)
      assert {:ok, %{status: :analyzing}} = CoordinatorCache.get_state(run_id2)
    end
  end

  describe "database restoration" do
    setup do
      # Create case and run in database
      {:ok, case} =
        Investigations.create_case(%{
          identifier: "restore-test@example.com",
          identifier_type: :email,
          priority: :high
        })

      {:ok, run} = Investigations.start_epistemic_run(case)

      # Add some IR results
      {:ok, _result1} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "osint-1",
          artifact_type: :osint_data,
          data: %{test: "data1"},
          confidence: 0.8
        })

      {:ok, _result2} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "osint-2",
          artifact_type: :analysis,
          data: %{test: "data2"},
          confidence: 0.9
        })

      {:ok, run_id: run.id}
    end

    test "restore_from_db/1 rebuilds cache from database", %{run_id: run_id} do
      assert :ok = CoordinatorCache.restore_from_db(run_id)

      # Verify cache was initialized
      assert true = CoordinatorCache.initialized?(run_id)

      # Verify state was restored
      assert {:ok, state} = CoordinatorCache.get_state(run_id)
      assert state.status == :pending

      # Verify results were restored
      assert {:ok, results} = CoordinatorCache.get_results(run_id)
      assert length(results) == 2

      assert Enum.any?(results, fn r -> r.agent_id == "osint-1" end)
      assert Enum.any?(results, fn r -> r.agent_id == "osint-2" end)
    end
  end

  describe "stats and monitoring" do
    test "stats/0 returns cache statistics" do
      run_id1 = Ecto.UUID.generate()
      run_id2 = Ecto.UUID.generate()

      CoordinatorCache.init_cache(run_id1)
      CoordinatorCache.init_cache(run_id2)

      CoordinatorCache.put_result(run_id1, "osint-1", %{data: "test"})
      CoordinatorCache.put_result(run_id1, "osint-2", %{data: "test"})
      CoordinatorCache.put_result(run_id2, "osint-3", %{data: "test"})

      stats = CoordinatorCache.stats()

      assert stats.total_runs == 2
      assert stats.total_results == 3
      assert is_integer(stats.memory_kb)
      assert is_integer(stats.table_size)
    end

    test "list_runs/0 returns all run IDs in cache" do
      run_id1 = Ecto.UUID.generate()
      run_id2 = Ecto.UUID.generate()

      CoordinatorCache.init_cache(run_id1)
      CoordinatorCache.init_cache(run_id2)

      run_ids = CoordinatorCache.list_runs()

      assert run_id1 in run_ids
      assert run_id2 in run_ids
      assert length(run_ids) == 2
    end
  end

  describe "performance characteristics" do
    test "supports concurrent reads and writes" do
      run_id = Ecto.UUID.generate()
      CoordinatorCache.init_cache(run_id)

      # Spawn multiple concurrent tasks
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            CoordinatorCache.put_result(run_id, "agent-#{i}", %{data: "test-#{i}"})
            CoordinatorCache.get_results(run_id)
          end)
        end

      # Wait for all tasks to complete
      results = Task.await_many(tasks, 5000)

      # Verify all completed successfully
      assert length(results) == 50

      # Verify final result count
      assert {:ok, cached_results} = CoordinatorCache.get_results(run_id)
      assert length(cached_results) == 50
    end

    @tag :performance
    test "achieves <1ms read latency" do
      run_id = Ecto.UUID.generate()
      CoordinatorCache.init_cache(run_id)

      state = %{status: :collecting, progress: 50}
      CoordinatorCache.put_state(run_id, state)

      {time_microseconds, {:ok, ^state}} =
        :timer.tc(fn ->
          CoordinatorCache.get_state(run_id)
        end)

      time_ms = time_microseconds / 1000
      assert time_ms < 1.0, "Read latency #{time_ms}ms exceeds 1ms target"
    end

    @tag :performance
    test "achieves <1ms write latency" do
      run_id = Ecto.UUID.generate()
      CoordinatorCache.init_cache(run_id)

      state = %{status: :analyzing, progress: 75}

      {time_microseconds, :ok} =
        :timer.tc(fn ->
          CoordinatorCache.put_state(run_id, state)
        end)

      time_ms = time_microseconds / 1000
      assert time_ms < 1.0, "Write latency #{time_ms}ms exceeds 1ms target"
    end
  end
end
