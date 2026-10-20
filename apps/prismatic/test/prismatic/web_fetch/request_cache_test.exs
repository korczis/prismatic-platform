defmodule Prismatic.WebFetch.RequestCacheTest do
  @moduledoc """
  Behaviour of the TTL request cache: get/put/delete/clear, statistics, expiry
  cleanup and the health check.

  REGRESSION (#2110): `health_check/1` read the table's memory with
  `:ets.info(t, :memory) || 0`. For a missing table that is `:undefined`, which
  the `||` does not replace, so the next line's arithmetic raised and the cache
  process crashed: the health check could not report the very condition it
  checks first (`:ets_table_undefined`).
  """

  use ExUnit.Case, async: true

  alias Prismatic.WebFetch.RequestCache

  setup do
    {:ok, pid: start_supervised!({RequestCache, []})}
  end

  describe "get/2 and put/3" do
    test "a stored value is returned until it is deleted", %{pid: pid} do
      assert {:error, :not_found} = RequestCache.get(pid, "url:missing")

      assert :ok = RequestCache.put(pid, "url:a", %{status: 200})
      assert {:ok, %{status: 200}} = RequestCache.get(pid, "url:a")

      assert :ok = RequestCache.delete(pid, "url:a")
      assert {:error, :not_found} = RequestCache.get(pid, "url:a")
    end

    test "a disabled cache stores nothing" do
      pid = start_supervised!({RequestCache, [enabled: false]}, id: :disabled_cache)

      assert :ok = RequestCache.put(pid, "url:a", :value)
      assert {:error, :not_found} = RequestCache.get(pid, "url:a")
    end

    test "an entry past its TTL is not returned and is cleaned up" do
      pid = start_supervised!({RequestCache, [ttl: 0]}, id: :expiring_cache)

      :ok = RequestCache.put(pid, "url:a", :value)
      # ttl 0: the entry is expired as soon as the monotonic clock moves on.
      wait_until_clock_moves()

      assert {:ok, cleaned} = RequestCache.cleanup_expired(pid)
      assert cleaned == 1
      assert {:error, :not_found} = RequestCache.get(pid, "url:a")
    end
  end

  describe "clear/1, get_stats/1 and reset_stats/1" do
    test "statistics count hits, misses and puts, and reset keeps the size", %{pid: pid} do
      :ok = RequestCache.put(pid, "url:a", 1)
      :ok = RequestCache.put(pid, "url:b", 2)
      {:ok, 1} = RequestCache.get(pid, "url:a")
      {:error, :not_found} = RequestCache.get(pid, "url:c")

      stats = RequestCache.get_stats(pid)
      assert stats.size == 2
      assert stats.hits == 1
      assert stats.misses == 1
      assert stats.puts == 2
      assert is_integer(stats.memory_usage_words) and stats.memory_usage_words > 0

      assert :ok = RequestCache.reset_stats(pid)
      assert %{hits: 0, misses: 0, puts: 0, size: 2} = RequestCache.get_stats(pid)

      assert :ok = RequestCache.clear(pid)
      assert %{size: 0} = RequestCache.get_stats(pid)
      assert {:error, :not_found} = RequestCache.get(pid, "url:b")
    end
  end

  describe "health_check/1" do
    test "a healthy cache reports :ok", %{pid: pid} do
      assert RequestCache.health_check(pid) == :ok
    end

    test "a missing table is reported as :ets_table_undefined instead of crashing",
         %{pid: pid} do
      gone = :ets.new(:request_cache_health_test_gone, [:set, :public])
      :ets.delete(gone)

      original = :sys.get_state(pid).ets_table
      :sys.replace_state(pid, &%{&1 | ets_table: gone})

      assert RequestCache.health_check(pid) == {:error, [:ets_table_undefined]}
      assert Process.alive?(pid)

      # Hand the real table back so terminate/2 deletes the table it owns.
      :sys.replace_state(pid, &%{&1 | ets_table: original})
    end
  end

  defp wait_until_clock_moves do
    start = System.monotonic_time(:millisecond)
    wait_until_clock_moves(start)
  end

  defp wait_until_clock_moves(start) do
    if System.monotonic_time(:millisecond) > start, do: :ok, else: wait_until_clock_moves(start)
  end
end
