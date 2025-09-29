defmodule PrismaticStorageRedisTest do
  use ExUnit.Case

  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageRedis,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ]

  doctest PrismaticStorageRedis

  describe "redis specific functionality" do
    @tag :skip
    test "redis server required tests" do
      # These tests would require a running Redis instance
      assert true
    end
  end
end
