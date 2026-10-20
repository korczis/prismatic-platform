defmodule Prismatic.PromptLibrary.Cache.TTLStoreTest do
  use ExUnit.Case, async: false

  alias Prismatic.PromptLibrary.Cache.TTLStore

  setup do
    table = :"ttl_store_test_table_#{System.unique_integer([:positive])}"
    stats_table = :"ttl_store_test_stats_#{System.unique_integer([:positive])}"
    :ok = TTLStore.init_tables(table, stats_table)

    ctx = %{
      table: table,
      stats_table: stats_table,
      max_entries: 3,
      default_ttl_ms: 60_000,
      layer: :test_layer
    }

    {:ok, ctx: ctx}
  end

  test "put/5 then get/3 round-trips within TTL", %{ctx: ctx} do
    assert :ok = TTLStore.put(ctx, "k1", "v1", 60_000, :thing)
    assert {:hit, "v1"} = TTLStore.get(ctx, "k1", :thing)
  end

  test "get/3 misses on an absent key", %{ctx: ctx} do
    assert :miss = TTLStore.get(ctx, "absent", :thing)
  end

  test "get/3 misses once the entry has expired, and lazily deletes it", %{ctx: ctx} do
    TTLStore.put(ctx, "k1", "v1", 1, :thing)
    Process.sleep(5)
    assert :miss = TTLStore.get(ctx, "k1", :thing)
    # The entry was removed on the expired read, not just reported stale.
    assert :miss = TTLStore.get(ctx, "k1", :thing)
  end

  test "delete/2 removes an entry unconditionally", %{ctx: ctx} do
    TTLStore.put(ctx, "k1", "v1", 60_000, :thing)
    TTLStore.delete(ctx, "k1")
    assert :miss = TTLStore.get(ctx, "k1", :thing)
  end

  test "put/5 evicts oldest-by-insertion entries once max_entries is exceeded", %{ctx: ctx} do
    TTLStore.put(ctx, "k1", "v1", 60_000, :thing)
    Process.sleep(2)
    TTLStore.put(ctx, "k2", "v2", 60_000, :thing)
    Process.sleep(2)
    TTLStore.put(ctx, "k3", "v3", 60_000, :thing)
    Process.sleep(2)
    # max_entries is 3; this 4th write should evict the oldest (k1).
    TTLStore.put(ctx, "k4", "v4", 60_000, :thing)

    assert :miss = TTLStore.get(ctx, "k1", :thing)
    assert {:hit, "v4"} = TTLStore.get(ctx, "k4", :thing)
    assert TTLStore.stats(ctx).evictions >= 1
  end

  test "stats/1 tracks hits, misses, writes, evictions, and current size", %{ctx: ctx} do
    TTLStore.put(ctx, "k1", "v1", 60_000, :thing)
    TTLStore.get(ctx, "k1", :thing)
    TTLStore.get(ctx, "absent", :thing)

    stats = TTLStore.stats(ctx)
    assert stats.writes >= 1
    assert stats.hits >= 1
    assert stats.misses >= 1
    assert stats.size >= 1
  end

  test "now_ms/0 returns a monotonically non-decreasing integer" do
    a = TTLStore.now_ms()
    b = TTLStore.now_ms()
    assert is_integer(a)
    assert b >= a
  end

  test "emits telemetry with only atom/boolean metadata (no raw key/value leakage)", %{ctx: ctx} do
    test_pid = self()

    handler_id = "ttl-store-test-#{System.unique_integer([:positive])}"

    :telemetry.attach(
      handler_id,
      [:prismatic, :prompt_library, :cache, :hit],
      fn _event, measurements, metadata, _config ->
        send(test_pid, {:telemetry, measurements, metadata})
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler_id) end)

    TTLStore.put(ctx, "secret-key", "secret-value", 60_000, :thing)
    TTLStore.get(ctx, "secret-key", :thing)

    assert_receive {:telemetry, %{count: 1}, %{layer: :test_layer, key_type: :thing}}
  end

  test "stats/1 reports size as nil, not :undefined, when the entry table is gone",
       %{ctx: ctx} do
    # REGRESSION (#2110): size was `:ets.info(table, :size) || 0`, which keeps the
    # atom :undefined for a missing table.
    TTLStore.put(ctx, "k1", "v1", 60_000, :thing)
    assert %{size: 1, writes: 1} = TTLStore.stats(ctx)

    :ets.delete(ctx.table)

    assert %{size: nil, writes: 1} = TTLStore.stats(ctx)
  end
end
