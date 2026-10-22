defmodule PrismaticCer.CacheTest do
  @moduledoc """
  `PrismaticCer.Cache`: declared tables, TTL handling and the read paths.

  GitLab #2142: `:cer_osint` and `:cer_supplier_risk` were not declared, so the first put
  created them in the calling process (a short-lived task owned them), the periodic cleanup
  never swept them, and that first entry got a fixed 3600 s whatever TTL was asked for.
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.Cache

  # A table of this test's own, created by the cache's put path, so no test shares state.
  defp own_table, do: :"cer_cache_test_#{System.unique_integer([:positive])}"

  describe "declared tables (#2142)" do
    test "the risk-profile tables are created and owned by the cache" do
      cache = Process.whereis(Cache)
      assert is_pid(cache)

      for table <- [:cer_osint, :cer_supplier_risk] do
        assert Cache.table_exists?(table)
        assert :ets.info(table, :owner) == cache
      end
    end

    test "a put that creates its table keeps the TTL it was given" do
      table = own_table()
      key = make_ref()

      :ok = Cache.put(table, key, :value, ttl: 60)

      [{^key, :value, expires_at}] = :ets.lookup(table, key)
      remaining = expires_at - System.monotonic_time(:second)
      assert remaining <= 60
      # Not already expired, nor a TTL far below the one asked for.
      assert remaining >= 55
    end
  end

  describe "get/2 and put/4" do
    test "a put value is read back until it expires" do
      table = own_table()

      :ok = Cache.put(table, :fresh, 1, ttl: 60)
      :ok = Cache.put(table, :expired, 2, ttl: -1)
      :ok = Cache.put(table, :forever, 3, ttl: :infinity)

      assert Cache.get(table, :fresh) == {:ok, 1}
      assert Cache.get(table, :forever) == {:ok, 3}
      assert Cache.get(table, :expired) == :miss
      # An expired entry is removed when it is read.
      assert :ets.lookup(table, :expired) == []
    end

    test "an absent key or an absent table is a miss" do
      table = own_table()
      :ok = Cache.put(table, :present, :value, ttl: 60)

      assert Cache.get(table, :absent) == :miss
      assert Cache.get(own_table(), :anything) == :miss
    end

    test "entries/1 leaves out expired entries; delete/2 removes one" do
      table = own_table()
      :ok = Cache.put(table, :fresh, 1, ttl: 60)
      :ok = Cache.put(table, :expired, 2, ttl: -1)

      assert Cache.entries(table) == [{:fresh, 1}]

      :ok = Cache.delete(table, :fresh)
      assert Cache.get(table, :fresh) == :miss
    end
  end

  describe "fetch_or_compute/4" do
    test "computes on a miss, caches the answer and reads it back on a hit" do
      table = own_table()
      parent = self()

      compute = fn ->
        send(parent, :computed)
        {:ok, :answer}
      end

      assert Cache.fetch_or_compute(table, :key, compute, ttl: 60) == {:ok, :answer}
      assert_received :computed

      assert Cache.fetch_or_compute(table, :key, compute, ttl: 60) == {:ok, :answer}
      refute_received :computed
    end

    test "an error is returned and not cached" do
      table = own_table()
      :ok = Cache.put(table, :other, :value, ttl: 60)

      assert Cache.fetch_or_compute(table, :key, fn -> {:error, :down} end) == {:error, :down}
      assert Cache.get(table, :key) == :miss
    end
  end
end
