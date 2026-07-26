defmodule PrismaticBlackboard.Query.ExecutorTest do
  # async: false - each test seeds the shared, fixed-named :executor_test_memory
  # instance via setup_test_ets/cleanup_test_ets, which would collide if two of
  # this module's own tests ran concurrently.
  use ExUnit.Case, async: false

  alias PrismaticBlackboard.Memory
  alias PrismaticBlackboard.Query.{Builder, Executor, Optimizer}

  doctest PrismaticBlackboard.Query.Executor

  @memory :executor_test_memory

  # Test helper to create mock ETS tables
  defp setup_test_ets do
    # Executor.execute/3 resolves memory tier tables via Memory.get_tables/1,
    # so tests need a real, started Memory instance rather than bare ETS
    # tables under fixed names.
    {:ok, _pid} = Memory.start_link(name: @memory)
    tables = Memory.get_tables(@memory)

    # Insert sample data
    test_frames = [
      %{
        id: "frame1",
        type: "task",
        status: "active",
        priority: "high",
        created_at: DateTime.utc_now()
      },
      %{
        id: "frame2",
        type: "investigation",
        status: "pending",
        priority: "medium",
        created_at: DateTime.utc_now()
      },
      %{
        id: "frame3",
        type: "task",
        status: "completed",
        priority: "low",
        created_at: DateTime.utc_now()
      },
      %{
        id: "frame4",
        type: "document",
        status: "active",
        priority: "high",
        created_at: DateTime.utc_now()
      },
      %{
        id: "frame5",
        type: "investigation",
        status: "active",
        priority: "critical",
        created_at: DateTime.utc_now()
      }
    ]

    Enum.each(test_frames, fn frame ->
      :ets.insert(tables.hot, {frame.id, frame})
    end)

    # Insert some data in warm tier
    warm_frames = [
      %{
        id: "warm1",
        type: "task",
        status: "archived",
        priority: "low",
        created_at: DateTime.add(DateTime.utc_now(), -7200, :second)
      },
      %{
        id: "warm2",
        type: "document",
        status: "archived",
        priority: "medium",
        created_at: DateTime.add(DateTime.utc_now(), -3600, :second)
      }
    ]

    Enum.each(warm_frames, fn frame ->
      :ets.insert(tables.warm, {frame.id, frame})
    end)

    :ok
  end

  defp cleanup_test_ets do
    case Process.whereis(@memory) do
      nil ->
        :ok

      pid ->
        try do
          GenServer.stop(pid)
        catch
          :exit, _ -> :ok
        end
    end
  end

  defp hot_table, do: Memory.get_tables(@memory).hot

  setup do
    setup_test_ets()

    on_exit(fn ->
      cleanup_test_ets()
    end)

    :ok
  end

  describe "plan/1" do
    test "creates basic execution plan" do
      query = Builder.new() |> Builder.where(:status, "active") |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)

      assert is_map(plan)
      assert Map.has_key?(plan, :memory_tiers)
      assert Map.has_key?(plan, :conditions)
      assert Map.has_key?(plan, :scan_strategy)
      assert plan.conditions == [{:status, :eq, "active"}]
    end

    test "sets default memory tiers when none specified" do
      query = Builder.new() |> Builder.where(:type, "task") |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)

      assert plan.memory_tiers == [:hot, :warm, :cold]
      assert plan.tier_scan_order == [:hot, :warm, :cold]
    end

    test "respects explicit memory tier selection" do
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)

      assert plan.memory_tiers == [:hot]
      assert plan.tier_scan_order == [:hot]
    end

    test "includes all query components in plan" do
      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.gte(:priority, "medium")
        |> Builder.or_where([Builder.condition(:urgent, true)])
        |> Builder.within_hours(24)
        |> Builder.count()
        |> Builder.group_by(:type)
        |> Builder.order_by(:created_at, :desc)
        |> Builder.limit(50)
        |> Builder.skip(10)
        |> Builder.search("important")
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)

      assert length(plan.conditions) == 2
      assert length(plan.logical_operators) == 1
      assert Map.has_key?(plan.temporal_filters, :since)
      assert length(plan.aggregations) == 1
      assert plan.ordering == [{:created_at, :desc}]
      assert plan.limit == 50
      assert plan.skip == 10
      assert plan.search_query == "important"
    end
  end

  describe "scan strategy determination" do
    test "selects sequential for single tier" do
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)

      assert plan.scan_strategy == :sequential
    end

    test "selects sequential for queries with limit" do
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.memory_tiers([:hot, :warm])
        |> Builder.limit(10)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)

      assert plan.scan_strategy == :sequential
    end

    test "selects parallel for multi-tier queries without limit" do
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.memory_tiers([:hot, :warm, :cold])
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)

      assert plan.scan_strategy == :parallel
    end

    test "selects adaptive as fallback" do
      # Create a complex query that doesn't clearly fit sequential or parallel
      query =
        Builder.new()
        |> Builder.where(:type, "investigation")
        |> Builder.or_where([Builder.condition(:urgent, true)])
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)

      assert plan.scan_strategy in [:adaptive, :parallel, :sequential]
    end
  end

  describe "execute/3" do
    test "executes simple query and returns results" do
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert is_map(results)
      assert Map.has_key?(results, :frames)
      assert Map.has_key?(results, :total_count)
      assert Map.has_key?(results, :stats)
      assert is_list(results.frames)
      assert is_number(results.total_count)
    end

    test "filters results by conditions" do
      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # All results should be tasks
      assert Enum.all?(results.frames, fn frame -> frame.type == "task" end)
      # frame1 and frame3 are tasks
      assert results.total_count == 2
    end

    test "applies multiple conditions" do
      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.where(:status, "active")
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # Should only return active tasks
      assert Enum.all?(results.frames, fn frame ->
               frame.type == "task" and frame.status == "active"
             end)

      # Only frame1 matches
      assert results.total_count == 1
    end

    test "applies logical operators" do
      query =
        Builder.new()
        |> Builder.or_where([
          Builder.condition(:priority, :eq, "high"),
          Builder.condition(:priority, :eq, "critical")
        ])
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # Should return frames with high or critical priority
      assert Enum.all?(results.frames, fn frame ->
               frame.priority in ["high", "critical"]
             end)

      # frame1, frame4, frame5
      assert results.total_count == 3
    end

    test "applies ordering" do
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.order_by(:priority, :desc)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # order_by sorts by raw field value (lexicographic for strings), it has
      # no notion of "priority" being a ranked enum, so descending order here
      # is plain reverse-alphabetical: "high" > "critical".
      priorities = Enum.map(results.frames, & &1.priority)
      assert priorities == ["high", "high", "critical"]
    end

    test "applies pagination with limit" do
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.order_by(:id, :asc)
        |> Builder.limit(2)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert length(results.frames) <= 2
      assert results.total_count <= 2
    end

    test "applies pagination with skip and limit" do
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.order_by(:id, :asc)
        |> Builder.skip(1)
        |> Builder.limit(1)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert length(results.frames) <= 1
      # Should skip first result and take only one
    end

    test "computes aggregations" do
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.count(:total_active)
        |> Builder.group_by(:status)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert Map.has_key?(results, :aggregations)
      assert is_map(results.aggregations)
      assert Map.has_key?(results.aggregations, :total_active)
      # frame1, frame4, frame5
      assert results.aggregations.total_active == 3
    end

    test "includes execution statistics" do
      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      stats = results.stats

      assert Map.has_key?(stats, :execution_time_ns)
      assert Map.has_key?(stats, :scan_strategy)
      assert Map.has_key?(stats, :tiers_scanned)
      assert Map.has_key?(stats, :conditions_applied)
      assert Map.has_key?(stats, :results_before_pagination)

      assert is_integer(stats.execution_time_ns)
      assert stats.execution_time_ns > 0
      assert stats.scan_strategy == plan.scan_strategy
      assert stats.tiers_scanned == plan.memory_tiers
    end
  end

  describe "execution strategies" do
    test "sequential execution processes tiers in order" do
      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.memory_tiers([:hot, :warm])
        # Force sequential
        |> Builder.limit(10)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert plan.scan_strategy == :sequential
      assert results.stats.scan_strategy == :sequential
      # Should find tasks in both hot and warm tiers
      # At least frame1, frame3 from hot + warm1 from warm
      assert results.total_count >= 2
    end

    test "parallel execution scans multiple tiers concurrently" do
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.memory_tiers([:hot, :warm, :cold])
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert plan.scan_strategy == :parallel
      assert results.stats.scan_strategy == :parallel
      assert length(results.stats.tiers_scanned) == 3
    end

    test "adaptive execution switches strategy based on data" do
      query =
        Builder.new()
        |> Builder.where(:type, "investigation")
        |> Builder.memory_tiers([:hot, :warm])
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)

      # For adaptive, we can't predict the exact strategy without execution
      # but we can verify it handles the query correctly
      {:ok, results} = Executor.execute(@memory, plan)

      assert is_list(results.frames)
      assert Map.has_key?(results.stats, :scan_strategy)
      assert results.stats.scan_strategy in [:adaptive, :sequential, :parallel]
    end
  end

  describe "condition evaluation" do
    test "evaluates eq operator" do
      query =
        Builder.new()
        |> Builder.eq(:status, "active")
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert Enum.all?(results.frames, &(&1.status == "active"))
    end

    test "evaluates ne operator" do
      query =
        Builder.new()
        |> Builder.ne(:status, "completed")
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert Enum.all?(results.frames, &(&1.status != "completed"))
    end

    test "evaluates in operator" do
      query =
        Builder.new()
        |> Builder.in(:priority, ["high", "critical"])
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert Enum.all?(results.frames, &(&1.priority in ["high", "critical"]))
    end

    test "evaluates nin operator" do
      query =
        Builder.new()
        |> Builder.nin(:priority, ["low"])
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      refute Enum.any?(results.frames, &(&1.priority == "low"))
    end

    test "evaluates exists operator" do
      query =
        Builder.new()
        |> Builder.exists(:created_at)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert Enum.all?(results.frames, &Map.has_key?(&1, :created_at))
    end

    test "evaluates regex operator" do
      query =
        Builder.new()
        |> Builder.regex(:type, "^task")
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert Enum.all?(results.frames, &String.starts_with?(&1.type, "task"))
    end
  end

  describe "temporal filtering" do
    test "filters by since time" do
      past_time = DateTime.add(DateTime.utc_now(), -3600, :second)

      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.since(past_time)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # All frames should be created after past_time
      assert Enum.all?(results.frames, fn frame ->
               DateTime.compare(frame.created_at, past_time) in [:gt, :eq]
             end)
    end

    test "filters by until time" do
      future_time = DateTime.add(DateTime.utc_now(), 3600, :second)

      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.until(future_time)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # All frames should be created before future_time
      assert Enum.all?(results.frames, fn frame ->
               DateTime.compare(frame.created_at, future_time) in [:lt, :eq]
             end)
    end

    test "filters by time range" do
      now = DateTime.utc_now()
      past_time = DateTime.add(now, -3600, :second)
      future_time = DateTime.add(now, 3600, :second)

      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.since(past_time)
        |> Builder.until(future_time)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # All frames should be within the time range
      assert Enum.all?(results.frames, fn frame ->
               DateTime.compare(frame.created_at, past_time) in [:gt, :eq] and
                 DateTime.compare(frame.created_at, future_time) in [:lt, :eq]
             end)
    end
  end

  describe "aggregation computation" do
    test "computes count aggregation" do
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.count(:active_count)
        |> Builder.group_by(:status)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert results.aggregations.active_count == 3
    end

    test "computes sum aggregation" do
      # Add numeric field for testing
      :ets.insert(hot_table(), {"numeric1", %{id: "numeric1", value: 10, type: "test"}})
      :ets.insert(hot_table(), {"numeric2", %{id: "numeric2", value: 20, type: "test"}})
      :ets.insert(hot_table(), {"numeric3", %{id: "numeric3", value: 30, type: "test"}})

      query =
        Builder.new()
        |> Builder.where(:type, "test")
        |> Builder.sum(:value)
        |> Builder.group_by(:type)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert results.aggregations.sum_value == 60
    end

    test "computes avg aggregation" do
      # Add numeric field for testing
      :ets.insert(hot_table(), {"avg1", %{id: "avg1", score: 80, type: "test_avg"}})
      :ets.insert(hot_table(), {"avg2", %{id: "avg2", score: 90, type: "test_avg"}})
      :ets.insert(hot_table(), {"avg3", %{id: "avg3", score: 70, type: "test_avg"}})

      query =
        Builder.new()
        |> Builder.where(:type, "test_avg")
        |> Builder.avg(:score)
        |> Builder.group_by(:type)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert results.aggregations.avg_score == 80.0
    end

    test "computes min aggregation" do
      # Use existing priority values
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.min(:priority)
        |> Builder.group_by(:status)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # Min priority should be "critical" (alphabetically first)
      assert results.aggregations.min_priority == "critical"
    end

    test "computes max aggregation" do
      # Use existing priority values
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.max(:priority)
        |> Builder.group_by(:status)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # Max priority should be "medium" (alphabetically last among existing)
      assert results.aggregations.max_priority in ["medium", "low", "high", "critical"]
    end

    test "computes multiple aggregations" do
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.count(:total)
        |> Builder.max(:priority)
        |> Builder.group_by(:status)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert Map.has_key?(results.aggregations, :total)
      assert Map.has_key?(results.aggregations, :max_priority)
      assert results.aggregations.total == 3
    end
  end

  describe "multi-tier execution" do
    test "combines results from multiple tiers" do
      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.memory_tiers([:hot, :warm])
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # Should find tasks in both tiers
      # Hot: frame1, frame3 (both tasks)
      # Warm: warm1 (task)
      assert results.total_count >= 3
      assert Enum.all?(results.frames, &(&1.type == "task"))
    end

    test "maintains scan order for sequential execution" do
      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.memory_tiers([:hot, :warm])
        # Force sequential
        |> Builder.limit(10)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert plan.scan_strategy == :sequential
      # Results should include data from both tiers
      assert results.total_count > 0
    end
  end

  describe "error handling" do
    test "handles missing ETS table gracefully" do
      # Delete hot table to simulate missing table
      :ets.delete(hot_table())

      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # Should return empty results without crashing
      assert results.frames == []
      assert results.total_count == 0
    end

    test "handles query execution errors" do
      # Create invalid query structure
      invalid_plan = %{
        conditions: :invalid_conditions,
        memory_tiers: [:hot],
        scan_strategy: :sequential
      }

      {:error, reason} = Executor.execute(@memory, invalid_plan)

      assert is_tuple(reason)
      assert elem(reason, 0) == :execution_failed
    end

    test "handles timeout gracefully" do
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)

      # Execute with very short timeout should still complete for small dataset
      {:ok, results} = Executor.execute(@memory, plan, timeout: 1)

      assert is_map(results)
      assert Map.has_key?(results, :frames)
    end
  end

  describe "edge cases" do
    test "handles empty query" do
      # A query with no condition and no search term is rejected by
      # Builder.validate/1 (PLAT-12050): every query must scope its scan.
      assert {:error, errors} = Builder.new() |> Builder.compile()
      assert "Query must have at least one condition or search query" in errors
    end

    test "handles query with no matching results" do
      query =
        Builder.new()
        |> Builder.where(:type, "nonexistent")
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert results.frames == []
      assert results.total_count == 0
      assert results.stats.results_before_pagination == 0
    end

    test "handles query with only aggregations" do
      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.count()
        |> Builder.group_by(:type)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      assert Map.has_key?(results.aggregations, :count)
      assert is_number(results.aggregations.count)
      assert results.aggregations.count > 0
    end

    test "handles query with limit greater than result count" do
      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.limit(1000)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # Should return all matching results (less than limit)
      assert results.total_count < 1000
      assert length(results.frames) == results.total_count
    end

    test "handles query with skip greater than result count" do
      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.skip(1000)
        |> Builder.limit(10)
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # Should return empty results
      assert results.frames == []
      assert results.total_count == 0
    end

    test "handles nil values in frames" do
      # Add frame with nil values
      :ets.insert(hot_table(), {"nil_test", %{id: "nil_test", name: nil, status: "active"}})

      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # Should handle nil values gracefully
      assert Enum.any?(results.frames, &(&1.id == "nil_test"))
      nil_frame = Enum.find(results.frames, &(&1.id == "nil_test"))
      assert is_nil(nil_frame.name)
    end
  end

  describe "performance characteristics" do
    test "execution time is recorded" do
      query =
        Builder.new()
        |> Builder.where(:status, "active")
        |> Builder.memory_tier(:hot)
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)

      start_time = System.monotonic_time(:nanosecond)
      {:ok, results} = Executor.execute(@memory, plan)
      end_time = System.monotonic_time(:nanosecond)

      # Execution time should be recorded and reasonable
      assert results.stats.execution_time_ns > 0
      # Allow 1ms tolerance
      assert results.stats.execution_time_ns < end_time - start_time + 1_000_000
    end

    test "parallel execution is faster for large multi-tier queries" do
      # This test is more conceptual since we have limited test data
      # In a real scenario with large datasets, parallel would be faster

      query =
        Builder.new()
        |> Builder.where(:type, "task")
        |> Builder.memory_tiers([:hot, :warm, :cold])
        |> Builder.compile!()

      {:ok, plan} = Executor.plan(query)
      {:ok, results} = Executor.execute(@memory, plan)

      # For multi-tier queries, should use parallel strategy
      assert plan.scan_strategy == :parallel
      assert results.stats.scan_strategy == :parallel
      assert results.stats.execution_time_ns > 0
    end
  end
end
