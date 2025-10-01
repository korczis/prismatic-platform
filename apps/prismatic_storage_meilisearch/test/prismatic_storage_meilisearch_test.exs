defmodule PrismaticStorageMeilisearchTest do
  use ExUnit.Case

  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageMeilisearch,
    adapter_opts: [host: "http://localhost:7700", index_name: "test_index"],
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ]

  # NOTE: Doctests skipped - require running Meilisearch server
  # TODO: Add integration tests with test Meilisearch instance in Phase 2
  # doctest PrismaticStorageMeilisearch

  describe "meilisearch specific functionality" do
    @tag :skip
    test "search server required tests" do
      # These tests would require a running Meilisearch instance
      assert true
    end
  end
end
