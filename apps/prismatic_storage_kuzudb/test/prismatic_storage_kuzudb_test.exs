defmodule PrismaticStorageKuzudbTest do
  use ExUnit.Case

  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageKuzudb,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ]

  doctest PrismaticStorageKuzudb

  describe "kuzudb specific functionality" do
    @tag :skip
    test "graph database required tests" do
      # These tests would require a running KuzuDB instance
      assert true
    end
  end
end
