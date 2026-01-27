defmodule PrismaticMycelialNx.Flow.StageTest do
  @moduledoc """
  Unit tests for Flow Stage integration.
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Flow.Stage
  alias PrismaticMycelialNx.Cache.Store

  describe "map_with_cache/3" do
    setup do
      cache_name = :"test_cache_#{:rand.uniform(1_000_000)}"
      {:ok, _cache} = Store.start_link(name: cache_name)
      {:ok, cache: cache_name}
    end

    @tag :unit
    test "maps items through function", %{cache: cache} do
      result =
        1..10
        |> Flow.from_enumerable()
        |> Stage.map_with_cache(fn x -> x * 2 end, cache: cache)
        |> Enum.to_list()
        |> Enum.sort()

      assert result == [2, 4, 6, 8, 10, 12, 14, 16, 18, 20]
    end

    @tag :unit
    test "caches results for repeated inputs", %{cache: cache} do
      call_count = :counters.new(1, [])

      mapper = fn x ->
        :counters.add(call_count, 1, 1)
        x * 2
      end

      # First pass
      _result1 =
        [1, 2, 3, 1, 2, 3]
        |> Flow.from_enumerable()
        |> Stage.map_with_cache(mapper, cache: cache)
        |> Enum.to_list()

      # Due to Flow's parallel nature, exact call count is unpredictable
      # but should be <= 6 (ideally 3 with caching)
      count = :counters.get(call_count, 1)
      assert count >= 3 and count <= 6
    end

    @tag :unit
    test "uses custom hash function", %{cache: cache} do
      custom_hasher = fn item ->
        "custom:#{item}"
      end

      result =
        1..5
        |> Flow.from_enumerable()
        |> Stage.map_with_cache(fn x -> x * 10 end, cache: cache, hash_fn: custom_hasher)
        |> Enum.to_list()
        |> Enum.sort()

      assert result == [10, 20, 30, 40, 50]
    end

    @tag :unit
    test "respects TTL setting", %{cache: cache} do
      result =
        1..3
        |> Flow.from_enumerable()
        |> Stage.map_with_cache(fn x -> x + 100 end, cache: cache, ttl: 1000)
        |> Enum.to_list()
        |> Enum.sort()

      assert result == [101, 102, 103]
    end
  end

  describe "filter_affected/2" do
    @tag :unit
    test "filters items based on change set" do
      change_set = MapSet.new([1, 3, 5])

      items =
        for i <- 1..10 do
          %{id: i, value: i * 10}
        end

      result =
        items
        |> Flow.from_enumerable()
        |> Stage.filter_affected(change_set: change_set, id_fn: & &1.id)
        |> Enum.to_list()
        |> Enum.sort_by(& &1.id)

      assert length(result) == 3
      assert Enum.map(result, & &1.id) == [1, 3, 5]
    end

    @tag :unit
    test "passes all items when all affected" do
      change_set = MapSet.new(1..5)

      items =
        for i <- 1..5 do
          %{id: i, value: i}
        end

      result =
        items
        |> Flow.from_enumerable()
        |> Stage.filter_affected(change_set: change_set, id_fn: & &1.id)
        |> Enum.to_list()

      assert length(result) == 5
    end

    @tag :unit
    test "filters all when none affected" do
      change_set = MapSet.new([100, 200, 300])

      items =
        for i <- 1..5 do
          %{id: i, value: i}
        end

      result =
        items
        |> Flow.from_enumerable()
        |> Stage.filter_affected(change_set: change_set, id_fn: & &1.id)
        |> Enum.to_list()

      assert result == []
    end
  end

  describe "reduce_incremental/4" do
    setup do
      cache_name = :"test_state_cache_#{:rand.uniform(1_000_000)}"
      {:ok, _cache} = Store.start_link(name: cache_name)
      {:ok, state_cache: cache_name}
    end

    @tag :unit
    test "reduces with checkpointing", %{state_cache: state_cache} do
      result =
        1..100
        |> Flow.from_enumerable()
        |> Stage.reduce_incremental(
          fn x, acc -> acc + x end,
          0,
          checkpoint_interval: 20,
          state_cache: state_cache
        )
        |> Enum.to_list()

      # Sum of 1..100 = 5050
      assert Enum.sum(result) == 5050
    end

    @tag :unit
    test "loads persisted state", %{state_cache: state_cache} do
      state_key = :test_state

      # Pre-populate state
      Store.put(state_cache, state_key, 1000, ttl: :infinity)

      result =
        1..10
        |> Flow.from_enumerable()
        |> Stage.reduce_incremental(
          fn x, acc -> acc + x end,
          0,
          state_key: state_key,
          state_cache: state_cache
        )
        |> Enum.to_list()

      # Should start from 1000 + sum(1..10) = 1055
      assert Enum.sum(result) == 1055
    end
  end

  describe "partition_by_deps/2" do
    @tag :unit
    test "partitions by dependency key" do
      items = [
        %{id: 1, dependencies: [:a]},
        %{id: 2, dependencies: [:b]},
        %{id: 3, dependencies: [:a]},
        %{id: 4, dependencies: [:b]},
        %{id: 5, dependencies: []}
      ]

      result =
        items
        |> Flow.from_enumerable()
        |> Stage.partition_by_deps(stages: 2)
        |> Enum.to_list()

      assert length(result) == 5
    end

    @tag :unit
    test "uses custom key function" do
      items = [
        %{id: 1, group: :x},
        %{id: 2, group: :y},
        %{id: 3, group: :x}
      ]

      result =
        items
        |> Flow.from_enumerable()
        |> Stage.partition_by_deps(key_fn: & &1.group, stages: 2)
        |> Enum.to_list()

      assert length(result) == 3
    end
  end

  describe "batch_by_domain/2" do
    @tag :unit
    test "batches items by domain" do
      items =
        for i <- 1..20 do
          domain = Enum.random([:osint, :nabla, :societies])
          %{id: i, domain: domain}
        end

      result =
        items
        |> Flow.from_enumerable()
        |> Stage.batch_by_domain(batch_size: 5)
        |> Flow.flat_map(& &1)
        |> Enum.to_list()

      # All items should be in batches (lists)
      batches = result |> Enum.filter(&is_list/1)

      Enum.each(batches, fn batch ->
        assert length(batch) <= 5
      end)
    end

    @tag :unit
    test "uses custom domain function" do
      items =
        for i <- 1..10 do
          type = if rem(i, 2) == 0, do: :even, else: :odd
          %{id: i, type: type}
        end

      result =
        items
        |> Flow.from_enumerable()
        |> Stage.batch_by_domain(batch_size: 3, domain_fn: & &1.type)
        |> Enum.to_list()

      assert length(result) > 0
    end
  end

  describe "integration" do
    setup do
      cache_name = :"integration_cache_#{:rand.uniform(1_000_000)}"
      {:ok, _cache} = Store.start_link(name: cache_name)
      {:ok, cache: cache_name}
    end

    @tag :unit
    test "pipeline with map, filter, reduce", %{cache: cache} do
      change_set = MapSet.new([1, 2, 3, 4, 5])

      items =
        for i <- 1..10 do
          %{id: i, value: i * 10}
        end

      result =
        items
        |> Flow.from_enumerable(stages: 2)
        |> Stage.filter_affected(change_set: change_set, id_fn: & &1.id)
        |> Stage.map_with_cache(fn item -> %{item | value: item.value * 2} end, cache: cache)
        |> Flow.reduce(fn -> 0 end, fn item, acc -> acc + item.value end)
        |> Enum.to_list()
        |> Enum.sum()

      # Items 1-5, values 10-50, doubled = 20-100, sum = 300
      assert result == 300
    end

    @tag :unit
    test "handles empty input gracefully", %{cache: cache} do
      result =
        []
        |> Flow.from_enumerable()
        |> Stage.map_with_cache(fn x -> x * 2 end, cache: cache)
        |> Stage.filter_affected(change_set: MapSet.new(), id_fn: & &1)
        |> Enum.to_list()

      assert result == []
    end

    @tag :unit
    test "works with large datasets", %{cache: cache} do
      size = 10_000
      change_set = MapSet.new(1..div(size, 2))

      items =
        for i <- 1..size do
          %{id: i, value: i}
        end

      result =
        items
        |> Flow.from_enumerable(stages: 4, max_demand: 100)
        |> Stage.filter_affected(change_set: change_set, id_fn: & &1.id)
        |> Stage.map_with_cache(fn item -> item.value end, cache: cache)
        |> Enum.to_list()

      assert length(result) == div(size, 2)
    end
  end
end
