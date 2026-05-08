defmodule Prismatic.Orchestrator.ArtifactStoreTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{Artifact, ArtifactStore}

  @moduletag :artifact_store

  setup do
    # Start ArtifactStore with unique name for parallel tests
    test_id = :erlang.unique_integer([:positive])
    store_name = :"artifact_store_#{test_id}"

    {:ok, store_pid} = ArtifactStore.start_link(name: store_name)

    on_exit(fn ->
      if Process.alive?(store_pid) do
        GenServer.stop(store_pid)
      end
    end)

    %{store: store_name}
  end

  # ============================================================================
  # Unit Tests: Store Operations
  # ============================================================================

  describe "store/1" do
    test "stores artifact successfully", %{store: store} do
      artifact = Artifact.new("job-123", 1, :ir_result, %{data: "test"}, %{source: "test"})

      assert {:ok, stored} = GenServer.call(store, {:store, artifact}, 5_000)
      assert stored.id == artifact.id
      assert stored.type == :ir_result
      assert stored.created_at != nil
    end

    test "auto-generates created_at if missing", %{store: store} do
      artifact = Artifact.new("job-123", 1, :ir_result, %{data: "test"}, %{})

      assert {:ok, stored} = GenServer.call(store, {:store, artifact}, 5_000)
      assert stored.created_at != nil
      assert is_struct(stored.created_at, DateTime)
    end

    test "stores multiple artifacts for same job", %{store: store} do
      job_id = "job-multi-123"

      # Store 3 artifacts
      for seq <- 1..3 do
        artifact = Artifact.new(job_id, seq, :ir_result, %{seq: seq}, %{})
        assert {:ok, _} = GenServer.call(store, {:store, artifact}, 5_000)
      end

      # Retrieve all
      {:ok, artifacts} = GenServer.call(store, {:list_by_job, job_id, []}, 5_000)

      assert length(artifacts) == 3
      assert Enum.all?(artifacts, fn a -> a.job_id == job_id end)
    end

    test "stores artifacts with different types", %{store: store} do
      job_id = "job-types-456"

      types = [:ir_result, :pvm_result, :session_metadata, :audit_trail]

      for {type, seq} <- Enum.with_index(types, 1) do
        artifact = Artifact.new(job_id, seq, type, %{type: type}, %{})
        assert {:ok, _} = GenServer.call(store, {:store, artifact}, 5_000)
      end

      {:ok, artifacts} = GenServer.call(store, {:list_by_job, job_id, []}, 5_000)
      assert length(artifacts) == 4

      # Verify all types present
      stored_types = Enum.map(artifacts, & &1.type) |> Enum.sort()
      assert stored_types == Enum.sort(types)
    end
  end

  # ============================================================================
  # Unit Tests: Retrieve Operations
  # ============================================================================

  describe "get/1" do
    test "retrieves stored artifact", %{store: store} do
      artifact = Artifact.new("job-789", 1, :ir_result, %{data: "retrieve"}, %{})
      {:ok, stored} = GenServer.call(store, {:store, artifact}, 5_000)

      assert {:ok, retrieved} = GenServer.call(store, {:get, stored.id}, 5_000)
      assert retrieved.id == stored.id
      assert retrieved.data == stored.data
    end

    test "returns error for non-existent artifact", %{store: store} do
      assert {:error, :not_found} = GenServer.call(store, {:get, "non-existent-id"}, 5_000)
    end

    test "returns error for nil artifact_id", %{store: store} do
      assert {:error, :not_found} = GenServer.call(store, {:get, nil}, 5_000)
    end
  end

  # ============================================================================
  # Unit Tests: List Operations
  # ============================================================================

  describe "list_by_job/2" do
    test "lists all artifacts for job", %{store: store} do
      job_id = "job-list-123"

      # Store 5 artifacts
      for seq <- 1..5 do
        artifact = Artifact.new(job_id, seq, :ir_result, %{seq: seq}, %{})
        GenServer.call(store, {:store, artifact}, 5_000)
      end

      {:ok, artifacts} = GenServer.call(store, {:list_by_job, job_id, []}, 5_000)

      assert length(artifacts) == 5
      assert Enum.all?(artifacts, fn a -> a.job_id == job_id end)
      # Should be sorted by seq
      assert Enum.map(artifacts, & &1.seq) == [1, 2, 3, 4, 5]
    end

    test "filters by type", %{store: store} do
      job_id = "job-filter-456"

      # Store mixed types
      Artifact.new(job_id, 1, :ir_result, %{}, %{})
      |> then(&GenServer.call(store, {:store, &1}, 5_000))

      Artifact.new(job_id, 2, :pvm_result, %{}, %{})
      |> then(&GenServer.call(store, {:store, &1}, 5_000))

      Artifact.new(job_id, 3, :ir_result, %{}, %{})
      |> then(&GenServer.call(store, {:store, &1}, 5_000))

      {:ok, ir_only} = GenServer.call(store, {:list_by_job, job_id, [type: :ir_result]}, 5_000)

      assert length(ir_only) == 2
      assert Enum.all?(ir_only, fn a -> a.type == :ir_result end)
    end

    test "supports pagination with limit and offset", %{store: store} do
      job_id = "job-page-789"

      # Store 10 artifacts
      for seq <- 1..10 do
        artifact = Artifact.new(job_id, seq, :ir_result, %{}, %{})
        GenServer.call(store, {:store, artifact}, 5_000)
      end

      # Get first 3
      {:ok, page1} = GenServer.call(store, {:list_by_job, job_id, [limit: 3, offset: 0]}, 5_000)
      assert length(page1) == 3
      assert Enum.map(page1, & &1.seq) == [1, 2, 3]

      # Get next 3
      {:ok, page2} = GenServer.call(store, {:list_by_job, job_id, [limit: 3, offset: 3]}, 5_000)
      assert length(page2) == 3
      assert Enum.map(page2, & &1.seq) == [4, 5, 6]
    end

    test "returns empty list for non-existent job", %{store: store} do
      {:ok, artifacts} = GenServer.call(store, {:list_by_job, "non-existent", []}, 5_000)
      assert artifacts == []
    end
  end

  # ============================================================================
  # Unit Tests: Query Operations
  # ============================================================================

  describe "query/1" do
    test "queries by job_id", %{store: store} do
      job_id = "job-query-123"

      # Store artifacts
      for seq <- 1..3 do
        artifact = Artifact.new(job_id, seq, :ir_result, %{}, %{})
        GenServer.call(store, {:store, artifact}, 5_000)
      end

      {:ok, results} = GenServer.call(store, {:query, %{job_id: job_id}}, 5_000)

      assert length(results) == 3
      assert Enum.all?(results, fn a -> a.job_id == job_id end)
    end

    test "queries by type", %{store: store} do
      # Store different types across jobs
      Artifact.new("job-1", 1, :ir_result, %{}, %{})
      |> then(&GenServer.call(store, {:store, &1}, 5_000))

      Artifact.new("job-2", 1, :pvm_result, %{}, %{})
      |> then(&GenServer.call(store, {:store, &1}, 5_000))

      Artifact.new("job-3", 1, :ir_result, %{}, %{})
      |> then(&GenServer.call(store, {:store, &1}, 5_000))

      {:ok, results} = GenServer.call(store, {:query, %{type: :ir_result}}, 5_000)

      assert length(results) == 2
      assert Enum.all?(results, fn a -> a.type == :ir_result end)
    end

    test "queries by created_after", %{store: store} do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      past = DateTime.add(now, -3600, :second)

      # Store old artifact
      old_artifact =
        Artifact.new("job-old", 1, :ir_result, %{}, %{})
        |> Map.put(:created_at, past)

      GenServer.call(store, {:store, old_artifact}, 5_000)

      # Store new artifact
      new_artifact = Artifact.new("job-new", 1, :ir_result, %{}, %{})
      GenServer.call(store, {:store, new_artifact}, 5_000)

      # Query for recent only
      cutoff = DateTime.add(now, -1800, :second)
      {:ok, results} = GenServer.call(store, {:query, %{created_after: cutoff}}, 5_000)

      assert length(results) == 1
      assert hd(results).job_id == "job-new"
    end

    test "queries by created_before", %{store: store} do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      future = DateTime.add(now, 3600, :second)

      # Store artifact with current time
      artifact = Artifact.new("job-current", 1, :ir_result, %{}, %{})
      GenServer.call(store, {:store, artifact}, 5_000)

      # Query for artifacts before future time
      {:ok, results} = GenServer.call(store, {:query, %{created_before: future}}, 5_000)

      assert length(results) == 1
    end

    test "queries with pagination", %{store: store} do
      # Store 10 artifacts
      for i <- 1..10 do
        artifact = Artifact.new("job-#{i}", 1, :ir_result, %{}, %{})
        GenServer.call(store, {:store, artifact}, 5_000)
      end

      # Get first 5
      {:ok, page1} = GenServer.call(store, {:query, %{limit: 5, offset: 0}}, 5_000)
      assert length(page1) == 5

      # Get next 5
      {:ok, page2} = GenServer.call(store, {:query, %{limit: 5, offset: 5}}, 5_000)
      assert length(page2) == 5
    end

    test "queries with multiple filters", %{store: store} do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      job_id = "job-multi-filter"

      # Store artifacts
      Artifact.new(job_id, 1, :ir_result, %{}, %{})
      |> then(&GenServer.call(store, {:store, &1}, 5_000))

      Artifact.new(job_id, 2, :pvm_result, %{}, %{})
      |> then(&GenServer.call(store, {:store, &1}, 5_000))

      Artifact.new(job_id, 3, :ir_result, %{}, %{})
      |> then(&GenServer.call(store, {:store, &1}, 5_000))

      # Query: same job, ir_result type only
      {:ok, results} =
        GenServer.call(store, {:query, %{job_id: job_id, type: :ir_result, limit: 10}}, 5_000)

      assert length(results) == 2
      assert Enum.all?(results, fn a -> a.job_id == job_id && a.type == :ir_result end)
    end
  end

  # ============================================================================
  # Unit Tests: Delete Operations
  # ============================================================================

  describe "delete/1" do
    test "deletes artifact successfully", %{store: store} do
      artifact = Artifact.new("job-delete-123", 1, :ir_result, %{}, %{})
      {:ok, stored} = GenServer.call(store, {:store, artifact}, 5_000)

      assert :ok = GenServer.call(store, {:delete, stored.id}, 5_000)

      # Should be gone
      assert {:error, :not_found} = GenServer.call(store, {:get, stored.id}, 5_000)
    end

    test "returns error for non-existent artifact", %{store: store} do
      assert {:error, :not_found} = GenServer.call(store, {:delete, "non-existent"}, 5_000)
    end

    test "deletion doesn't affect other artifacts", %{store: store} do
      artifact1 = Artifact.new("job-del-456", 1, :ir_result, %{}, %{})
      artifact2 = Artifact.new("job-del-456", 2, :ir_result, %{}, %{})

      {:ok, stored1} = GenServer.call(store, {:store, artifact1}, 5_000)
      {:ok, stored2} = GenServer.call(store, {:store, artifact2}, 5_000)

      # Delete first
      GenServer.call(store, {:delete, stored1.id}, 5_000)

      # Second should still exist
      assert {:ok, retrieved} = GenServer.call(store, {:get, stored2.id}, 5_000)
      assert retrieved.id == stored2.id
    end
  end

  # ============================================================================
  # Unit Tests: Metrics
  # ============================================================================

  describe "get_metrics/0" do
    test "returns initial metrics", %{store: store} do
      {:ok, metrics} = GenServer.call(store, :get_metrics, 5_000)

      assert metrics.total_artifacts == 0
      assert metrics.cache_hits == 0
      assert metrics.cache_misses == 0
      assert metrics.cache_hit_ratio == 0.0
      assert metrics.storage_writes == 0
    end

    test "tracks cache hits", %{store: store} do
      artifact = Artifact.new("job-metrics-123", 1, :ir_result, %{}, %{})
      {:ok, stored} = GenServer.call(store, {:store, artifact}, 5_000)

      # First get (cache hit)
      GenServer.call(store, {:get, stored.id}, 5_000)

      {:ok, metrics} = GenServer.call(store, :get_metrics, 5_000)

      assert metrics.cache_hits == 1
      assert metrics.cache_hit_ratio == 1.0
    end

    test "tracks cache misses", %{store: store} do
      # Try to get non-existent artifact
      GenServer.call(store, {:get, "missing-id"}, 5_000)

      {:ok, metrics} = GenServer.call(store, :get_metrics, 5_000)

      assert metrics.cache_misses == 1
      assert metrics.cache_hit_ratio == 0.0
    end

    test "calculates cache hit ratio correctly", %{store: store} do
      artifact = Artifact.new("job-ratio-123", 1, :ir_result, %{}, %{})
      {:ok, stored} = GenServer.call(store, {:store, artifact}, 5_000)

      # 3 hits
      for _ <- 1..3 do
        GenServer.call(store, {:get, stored.id}, 5_000)
      end

      # 1 miss
      GenServer.call(store, {:get, "missing"}, 5_000)

      {:ok, metrics} = GenServer.call(store, :get_metrics, 5_000)

      assert metrics.cache_hits == 3
      assert metrics.cache_misses == 1
      assert metrics.cache_hit_ratio == 0.75
    end

    test "tracks total artifacts", %{store: store} do
      # Store 5 artifacts
      for i <- 1..5 do
        artifact = Artifact.new("job-count-#{i}", 1, :ir_result, %{}, %{})
        GenServer.call(store, {:store, artifact}, 5_000)
      end

      {:ok, metrics} = GenServer.call(store, :get_metrics, 5_000)

      assert metrics.total_artifacts == 5
    end
  end

  # ============================================================================
  # Integration Tests: Concurrent Access
  # ============================================================================

  describe "concurrent access" do
    test "handles concurrent writes", %{store: store} do
      # Spawn 20 concurrent writes
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            artifact = Artifact.new("job-concurrent-#{i}", 1, :ir_result, %{index: i}, %{})
            GenServer.call(store, {:store, artifact}, 5_000)
          end)
        end

      # Wait for all
      results = Task.await_many(tasks, 30_000)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      {:ok, metrics} = GenServer.call(store, :get_metrics, 5_000)
      assert metrics.total_artifacts == 20
    end

    test "handles concurrent reads", %{store: store} do
      # Store artifact
      artifact = Artifact.new("job-read-concurrent", 1, :ir_result, %{}, %{})
      {:ok, stored} = GenServer.call(store, {:store, artifact}, 5_000)

      # Spawn 50 concurrent reads
      tasks =
        for _ <- 1..50 do
          Task.async(fn ->
            GenServer.call(store, {:get, stored.id}, 5_000)
          end)
        end

      results = Task.await_many(tasks, 30_000)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)
    end
  end

  # ============================================================================
  # Edge Cases
  # ============================================================================

  describe "edge cases" do
    test "handles artifact with nil created_at", %{store: store} do
      artifact = Artifact.new("job-nil-time", 1, :ir_result, %{}, %{})
      artifact = %{artifact | created_at: nil}

      {:ok, stored} = GenServer.call(store, {:store, artifact}, 5_000)
      assert stored.created_at != nil
    end

    test "handles empty query", %{store: store} do
      {:ok, results} = GenServer.call(store, {:query, %{}}, 5_000)
      assert is_list(results)
    end

    test "handles query with nil values", %{store: store} do
      {:ok, results} = GenServer.call(store, {:query, %{job_id: nil, type: nil}}, 5_000)
      assert is_list(results)
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance" do
    @tag :performance
    test "stores 1000 artifacts efficiently", %{store: store} do
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..1000 do
        artifact = Artifact.new("job-perf-#{rem(i, 10)}", i, :ir_result, %{index: i}, %{})
        GenServer.call(store, {:store, artifact}, 5_000)
      end

      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Should complete in under 5 seconds
      assert duration_ms < 5000

      IO.puts("Stored 1000 artifacts in #{duration_ms}ms (avg: #{div(duration_ms, 1000)}ms)")

      {:ok, metrics} = GenServer.call(store, :get_metrics, 5_000)
      assert metrics.total_artifacts == 1000
    end

    @tag :performance
    test "retrieves artifacts with high cache hit rate", %{store: store} do
      # Store 100 artifacts
      artifacts =
        for i <- 1..100 do
          artifact = Artifact.new("job-cache-#{i}", 1, :ir_result, %{}, %{})
          {:ok, stored} = GenServer.call(store, {:store, artifact}, 5_000)
          stored
        end

      # Read each 10 times
      for artifact <- artifacts do
        for _ <- 1..10 do
          GenServer.call(store, {:get, artifact.id}, 5_000)
        end
      end

      {:ok, metrics} = GenServer.call(store, :get_metrics, 5_000)

      # Should have 1000 hits, 0 misses
      assert metrics.cache_hits == 1000
      assert metrics.cache_misses == 0
      assert metrics.cache_hit_ratio == 1.0
    end
  end
end
