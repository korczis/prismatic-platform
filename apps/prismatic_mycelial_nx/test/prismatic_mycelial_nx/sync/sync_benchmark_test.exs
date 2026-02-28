defmodule PrismaticMycelialNx.Sync.SyncBenchmarkTest do
  @moduledoc """
  Benchee benchmarks for the synchronization system.

  Tests performance of:
  - Vector clock operations
  - CRDT merge operations
  - Knowledge state serialization
  - Stream producer throughput

  ## Running Benchmarks

      mix test test/prismatic_mycelial_nx/sync/sync_benchmark_test.exs --include benchmark

  """

  use ExUnit.Case, async: false

  alias PrismaticMycelialNx.Sync.{
    VectorClock,
    CRDT.GCounter,
    CRDT.PNCounter,
    CRDT.GSet,
    CRDT.ORSet,
    CRDT.LWWRegister,
    CRDT.MVRegister,
    KnowledgeState,
    StreamProducer
  }

  @moduletag :benchmark

  @benchmark_config [
    warmup: 1,
    time: 3,
    memory_time: 1,
    parallel: 1,
    print: [fast_warning: false]
  ]

  describe "VectorClock benchmarks" do
    @tag :benchmark
    test "vector clock operations" do
      # Setup
      small_clock = VectorClock.from_counters("node-1", generate_counters(3))
      medium_clock = VectorClock.from_counters("node-1", generate_counters(10))
      large_clock = VectorClock.from_counters("node-1", generate_counters(50))

      remote_small = VectorClock.from_counters("node-2", generate_counters(3))
      remote_medium = VectorClock.from_counters("node-2", generate_counters(10))
      remote_large = VectorClock.from_counters("node-2", generate_counters(50))

      benchmarks = %{
        "vc_increment_3_nodes" => fn -> VectorClock.increment(small_clock) end,
        "vc_increment_10_nodes" => fn -> VectorClock.increment(medium_clock) end,
        "vc_increment_50_nodes" => fn -> VectorClock.increment(large_clock) end,
        "vc_merge_3_nodes" => fn -> VectorClock.merge(small_clock, remote_small) end,
        "vc_merge_10_nodes" => fn -> VectorClock.merge(medium_clock, remote_medium) end,
        "vc_merge_50_nodes" => fn -> VectorClock.merge(large_clock, remote_large) end,
        "vc_compare_3_nodes" => fn -> VectorClock.compare(small_clock, remote_small) end,
        "vc_compare_10_nodes" => fn -> VectorClock.compare(medium_clock, remote_medium) end,
        "vc_compare_50_nodes" => fn -> VectorClock.compare(large_clock, remote_large) end,
        "vc_encode_3_nodes" => fn -> VectorClock.encode(small_clock) end,
        "vc_encode_50_nodes" => fn -> VectorClock.encode(large_clock) end,
        "vc_decode_3_nodes" => fn ->
          binary = VectorClock.encode(small_clock)
          VectorClock.decode(binary, "node-1")
        end
      }

      results = Benchee.run(benchmarks, @benchmark_config)

      # Verify all benchmarks completed
      assert length(results.scenarios) == map_size(benchmarks)

      # Performance assertions
      for scenario <- results.scenarios do
        assert scenario.run_time_data.statistics.average < 100_000_000  # < 100ms
      end
    end
  end

  describe "CRDT benchmarks" do
    @tag :benchmark
    test "counter operations" do
      gcounter = build_gcounter(1000)
      pncounter = build_pncounter(1000)

      remote_gc = build_gcounter(1000, "remote")
      remote_pn = build_pncounter(1000, "remote")

      benchmarks = %{
        "gcounter_increment" => fn -> GCounter.increment(gcounter, 1) end,
        "gcounter_merge" => fn -> GCounter.merge(gcounter, remote_gc) end,
        "gcounter_value" => fn -> GCounter.value(gcounter) end,
        "pncounter_increment" => fn -> PNCounter.increment(pncounter, 1) end,
        "pncounter_decrement" => fn -> PNCounter.decrement(pncounter, 1) end,
        "pncounter_merge" => fn -> PNCounter.merge(pncounter, remote_pn) end,
        "pncounter_value" => fn -> PNCounter.value(pncounter) end
      }

      results = Benchee.run(benchmarks, @benchmark_config)

      assert length(results.scenarios) == map_size(benchmarks)
    end

    @tag :benchmark
    test "set operations" do
      gset = build_gset(100)
      orset = build_orset(100)

      remote_gset = build_gset(100, "remote")
      remote_orset = build_orset(100, "remote")

      benchmarks = %{
        "gset_add" => fn -> GSet.add(gset, "new-element") end,
        "gset_member" => fn -> GSet.member?(gset, "elem-50") end,
        "gset_merge_100" => fn -> GSet.merge(gset, remote_gset) end,
        "orset_add" => fn -> ORSet.add(orset, "new-element") end,
        "orset_remove" => fn -> ORSet.remove(orset, "elem-50") end,
        "orset_member" => fn -> ORSet.member?(orset, "elem-50") end,
        "orset_merge_100" => fn -> ORSet.merge(orset, remote_orset) end
      }

      results = Benchee.run(benchmarks, @benchmark_config)

      assert length(results.scenarios) == map_size(benchmarks)
    end

    @tag :benchmark
    test "register operations" do
      lww = LWWRegister.set(LWWRegister.new("node-1"), "value")
      mv = MVRegister.set(MVRegister.new("node-1"), "value")

      remote_lww = LWWRegister.set(LWWRegister.new("node-2"), "other")
      remote_mv = MVRegister.set(MVRegister.new("node-2"), "other")

      benchmarks = %{
        "lww_set" => fn -> LWWRegister.set(lww, "new-value") end,
        "lww_get" => fn -> LWWRegister.get(lww) end,
        "lww_merge" => fn -> LWWRegister.merge(lww, remote_lww) end,
        "mv_set" => fn -> MVRegister.set(mv, "new-value") end,
        "mv_get" => fn -> MVRegister.get(mv) end,
        "mv_merge" => fn -> MVRegister.merge(mv, remote_mv) end
      }

      results = Benchee.run(benchmarks, @benchmark_config)

      assert length(results.scenarios) == map_size(benchmarks)
    end
  end

  describe "KnowledgeState benchmarks" do
    @tag :benchmark
    test "state operations" do
      small_state = create_knowledge_state(10)
      medium_state = create_knowledge_state(100)
      large_state = create_knowledge_state(1000)

      remote_small = create_knowledge_state(10, "remote")
      remote_medium = create_knowledge_state(100, "remote")

      benchmarks = %{
        "ks_create_small" => fn -> create_knowledge_state(10) end,
        "ks_create_medium" => fn -> create_knowledge_state(100) end,
        "ks_create_large" => fn -> create_knowledge_state(1000) end,
        "ks_update" => fn -> KnowledgeState.update(small_state, %{new: "data"}) end,
        "ks_merge_small" => fn -> KnowledgeState.merge(small_state, remote_small) end,
        "ks_merge_medium" => fn -> KnowledgeState.merge(medium_state, remote_medium) end,
        "ks_encode_small" => fn -> KnowledgeState.encode(small_state) end,
        "ks_encode_large" => fn -> KnowledgeState.encode(large_state) end,
        "ks_decode" => fn ->
          binary = KnowledgeState.encode(small_state)
          KnowledgeState.decode(binary)
        end,
        "ks_to_map" => fn -> KnowledgeState.to_map(medium_state) end
      }

      results = Benchee.run(benchmarks, @benchmark_config)

      assert length(results.scenarios) == map_size(benchmarks)
    end
  end

  describe "StreamProducer benchmarks" do
    @tag :benchmark
    test "producer throughput" do
      {:ok, producer} =
        StreamProducer.start_link(
          node_id: "bench-node",
          max_buffer: 100_000
        )

      state = create_knowledge_state(10)

      benchmarks = %{
        "emit_single" => fn ->
          StreamProducer.emit(producer, :local_change, state)
        end,
        "emit_with_priority" => fn ->
          StreamProducer.emit(producer, :sync_request, state, priority: 1)
        end,
        "emit_batch_10" => fn ->
          states = for _ <- 1..10, do: state
          StreamProducer.emit_sync(producer, states)
        end,
        "emit_batch_100" => fn ->
          states = for _ <- 1..100, do: state
          StreamProducer.emit_sync(producer, states)
        end,
        "stats" => fn ->
          StreamProducer.stats(producer)
        end
      }

      results = Benchee.run(benchmarks, @benchmark_config)

      StreamProducer.stop(producer)

      assert length(results.scenarios) == map_size(benchmarks)
    end
  end

  describe "serialization throughput" do
    @tag :benchmark
    test "encode/decode throughput for various sizes" do
      states = %{
        small: create_knowledge_state(10),
        medium: create_knowledge_state(100),
        large: create_knowledge_state(1000)
      }

      encoded = %{
        small: KnowledgeState.encode(states.small),
        medium: KnowledgeState.encode(states.medium),
        large: KnowledgeState.encode(states.large)
      }

      benchmarks = %{
        "encode_10_fields" => fn -> KnowledgeState.encode(states.small) end,
        "encode_100_fields" => fn -> KnowledgeState.encode(states.medium) end,
        "encode_1000_fields" => fn -> KnowledgeState.encode(states.large) end,
        "decode_10_fields" => fn -> KnowledgeState.decode(encoded.small) end,
        "decode_100_fields" => fn -> KnowledgeState.decode(encoded.medium) end,
        "decode_1000_fields" => fn -> KnowledgeState.decode(encoded.large) end
      }

      results = Benchee.run(benchmarks, @benchmark_config)

      # Print size information
      IO.puts("\nSerialized sizes:")
      IO.puts("  Small (10 fields):   #{byte_size(encoded.small)} bytes")
      IO.puts("  Medium (100 fields): #{byte_size(encoded.medium)} bytes")
      IO.puts("  Large (1000 fields): #{byte_size(encoded.large)} bytes")

      assert length(results.scenarios) == map_size(benchmarks)
    end
  end

  # ============================================================================
  # Benchmark Helpers
  # ============================================================================

  defp generate_counters(n) do
    for i <- 1..n, into: %{} do
      {"node-#{i}", :rand.uniform(1000)}
    end
  end

  defp build_gcounter(increments, node_id \\ "local") do
    Enum.reduce(1..increments, GCounter.new(node_id), fn i, counter ->
      GCounter.increment(counter, rem(i, 10) + 1)
    end)
  end

  defp build_pncounter(ops, node_id \\ "local") do
    Enum.reduce(1..ops, PNCounter.new(node_id), fn i, counter ->
      if rem(i, 3) == 0 do
        PNCounter.decrement(counter, rem(i, 5) + 1)
      else
        PNCounter.increment(counter, rem(i, 10) + 1)
      end
    end)
  end

  defp build_gset(elements, node_id \\ "local") do
    Enum.reduce(1..elements, GSet.new(node_id), fn i, set ->
      GSet.add(set, "elem-#{i}")
    end)
  end

  defp build_orset(elements, node_id \\ "local") do
    Enum.reduce(1..elements, ORSet.new(node_id), fn i, set ->
      set = ORSet.add(set, "elem-#{i}")

      # Remove every 5th element
      if rem(i, 5) == 0 do
        ORSet.remove(set, "elem-#{i - 1}")
      else
        set
      end
    end)
  end

  defp create_knowledge_state(field_count, node_id \\ "bench-node") do
    data =
      for i <- 1..field_count, into: %{} do
        {"field_#{i}", %{value: i, nested: %{a: 1, b: 2, c: String.duplicate("x", 10)}}}
      end

    KnowledgeState.new(node_id, :benchmark,
      id: "bench-state-#{System.unique_integer([:positive])}",
      data: data
    )
  end
end
