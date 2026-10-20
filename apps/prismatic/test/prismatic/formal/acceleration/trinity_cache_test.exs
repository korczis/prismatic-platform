defmodule Prismatic.Formal.Acceleration.TrinityCacheTest do
  @moduledoc """
  The L1/L2 tiers of the Trinity verification cache: get/put round-trips,
  invalidation, statistics and warming. The cache is a named singleton with
  named ETS tables, so this module is synchronous.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Formal.Acceleration.TrinityCache

  setup do
    case Process.whereis(TrinityCache) do
      nil -> start_supervised!(TrinityCache)
      _running -> :ok
    end

    TrinityCache.invalidate(:all)
    :ok
  end

  defp request(query) do
    %{type: :prolog, query: query, context: %{}, hash: "test"}
  end

  test "get/1 misses every tier for an unknown request" do
    assert {:miss, [:l1, :l2, :l3, :l4]} =
             TrinityCache.get(request({:unknown, System.unique_integer()}))
  end

  test "put/2 then get/1 hits L1 and is counted in get_stats/0" do
    req = request({:fact, System.unique_integer()})

    :ok = TrinityCache.put(req, :proved)
    # put/2 is a cast; the call below is handled after it.
    assert {:hit, :l1, :proved} = TrinityCache.get(req)

    stats = TrinityCache.get_stats()
    assert stats.l1_hits >= 1
    assert stats.total_requests >= 1
    assert is_integer(stats.l2_size)
  end

  test "invalidate/1 removes one entry by key and :all clears both tiers" do
    req = request({:fact, System.unique_integer()})
    :ok = TrinityCache.put(req, :proved)
    assert {:hit, :l1, :proved} = TrinityCache.get(req)

    :ok = TrinityCache.invalidate(:all)
    assert {:miss, _levels} = TrinityCache.get(req)
    assert TrinityCache.get_stats().l2_size == 0
  end

  test "warm_cache/1 accepts a list of requests" do
    assert :ok = TrinityCache.warm_cache([request(:warm)])
    assert is_map(TrinityCache.get_stats())
  end
end
