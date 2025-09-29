defmodule PrismaticStorageMeilisearchTest do
  use ExUnit.Case

  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageMeilisearch,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ]

  doctest PrismaticStorageMeilisearch

  describe "meilisearch specific functionality" do
    @tag :skip
    test "search server required tests" do
      # These tests would require a running Meilisearch instance
      assert true
    end
  end
end
