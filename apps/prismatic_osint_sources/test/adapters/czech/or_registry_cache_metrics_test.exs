defmodule PrismaticOsintSources.Adapters.Czech.OrRegistryCacheMetricsTest do
  @moduledoc """
  Cache metrics of the OR registry GenServer when its cache table is present
  and when it is gone.

  REGRESSION (#2140): `compile_cache_metrics/1` read
  `:ets.info(state.cache_table, :size | :memory) || 0`. For a missing table
  `:ets.info/2` answers `:undefined`, which is truthy, so `|| 0` kept it and the
  MB conversion raised ArithmeticError inside the GenServer. The cache hit rate
  compared `:undefined == 0` (false) and then divided by it. Both now report an
  unmeasured value as `nil`.

  The table goes missing in production when `init/1` reuses a cache table that
  another process created (`initialize_cache_table/0` returns the existing name)
  and that owner exits. The tests reproduce exactly that: the test process
  creates the table, the registry adopts it, the test process deletes it.

  `OrRegistry` is a named singleton with named tables and no supervisor starts
  it, so this module is synchronous and starts it itself.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Adapters.Czech.OrRegistry

  @moduletag :capture_log

  @cache_table :or_enhanced_cache
  @registry_opts [ml_enhancement: false, auto_evolution: false]

  setup do
    assert Process.whereis(OrRegistry) == nil
    assert :ets.whereis(@cache_table) == :undefined
    :ok
  end

  describe "get_analytics/0 cache metrics" do
    test "are measured while the cache table exists" do
      start_supervised!({OrRegistry, @registry_opts})
      true = :ets.insert(@cache_table, {"b24-key", %{}, 0, 1_000})

      assert {:ok, %{cache_metrics: metrics}} = OrRegistry.get_analytics()

      assert metrics.cache_size == 1
      assert is_integer(metrics.cache_memory_words) and metrics.cache_memory_words > 0
      assert is_float(metrics.cache_memory_mb)
    end

    test "are nil, not 0 and not a crash, once the cache table is gone" do
      adopt_then_drop_cache_table()

      assert {:ok, %{cache_metrics: metrics}} = OrRegistry.get_analytics()

      assert metrics.cache_size == nil
      assert metrics.cache_memory_words == nil
      assert metrics.cache_memory_mb == nil
    end
  end

  describe "evolve/0 cache hit rate" do
    test "is nil once the cache table is gone, and proposes no cache tuning" do
      pid = adopt_then_drop_cache_table()
      record_requests(pid, 3)

      assert {:ok, result} = OrRegistry.evolve()

      assert result.performance_analysis.cache_hit_rate == nil
      assert result.candidates_tested == 0
    end

    # Before any request the missing table must still read as unmeasured, not
    # as the 0.0 baseline that would propose TTL tuning for a missing cache.
    test "is nil once the cache table is gone, even before any request" do
      adopt_then_drop_cache_table()

      assert {:ok, result} = OrRegistry.evolve()

      assert result.performance_analysis.cache_hit_rate == nil
      assert result.candidates_tested == 0
    end

    test "is measured with the cache table present, and a low rate proposes tuning" do
      pid = start_supervised!({OrRegistry, @registry_opts})
      record_requests(pid, 3)

      assert {:ok, result} = OrRegistry.evolve()

      # Empty cache, 3 requests: all misses.
      assert result.performance_analysis.cache_hit_rate == 0.0
      assert result.candidates_tested == 1
    end
  end

  # The test process creates the cache table, the registry adopts it in init/1,
  # and the test process (its owner) deletes it.
  defp adopt_then_drop_cache_table do
    @cache_table = :ets.new(@cache_table, [:set, :named_table, :public])
    pid = start_supervised!({OrRegistry, @registry_opts})
    assert %{cache_table: @cache_table} = :sys.get_state(pid)

    true = :ets.delete(@cache_table)
    assert :ets.whereis(@cache_table) == :undefined
    pid
  end

  # success_rate stays 0.0 and the ML table stays empty, so the only candidate
  # evolve/0 can propose is the cache TTL one.
  defp record_requests(pid, count) do
    :sys.replace_state(pid, fn state ->
      %{state | request_stats: %{state.request_stats | total_requests: count}}
    end)
  end
end
