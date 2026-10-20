defmodule PrismaticWeb.CzechLegal.CacheManagerTest do
  @moduledoc """
  CzechLegal.CacheManager without its GenServer (no supervisor starts it).

  REGRESSION (#2140): `put_l1/2` compared `:ets.info(l1_table, :size)` with the
  size limit. For a missing table that is `:undefined`, which Erlang term order
  puts above every number, so the check took the eviction path and failed in
  `:ets.foldl/3` with a bare ArgumentError. It now raises
  `PrismaticCore.Utils.EtsInfo.NoTableError`, which names the table.

  `put/4` read its keyword options with `Map.get/2`, so every call raised
  BadMapError before reaching any tier; it now uses `Keyword.get/2`.

  Only the degrade path is covered here: a `:hot` put reaches L1 before any
  Postgres (L3) access. The happy path writes L3 and needs the Repo.
  """

  # The L1 table is a global named table, so this module is synchronous.
  use ExUnit.Case, async: false

  alias PrismaticCore.Utils.EtsInfo
  alias PrismaticWeb.CzechLegal.CacheManager

  @l1_table :czech_legal_hot_cache

  test "module loaded" do
    assert Code.ensure_loaded?(CacheManager)
  end

  describe "put/4 with priority: :hot and no L1 table" do
    test "raises NoTableError naming the L1 table" do
      assert Process.whereis(CacheManager) == nil
      assert :ets.whereis(@l1_table) == :undefined

      entity_id = "b24-#{System.unique_integer([:positive])}"

      error =
        assert_raise EtsInfo.NoTableError, fn ->
          CacheManager.put(entity_id, :company, %{}, priority: :hot)
        end

      assert error.table == @l1_table
      assert error.item == :size
    end
  end
end
