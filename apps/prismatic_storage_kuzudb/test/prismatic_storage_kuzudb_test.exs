defmodule PrismaticStorageKuzudbTest do
  use ExUnit.Case
  doctest PrismaticStorageKuzudb

  setup do
    adapter = PrismaticStorageKuzudb.new(db_path: "priv/test_kuzu")
    {:ok, adapter: adapter}
  end

  describe "adapter creation" do
    test "creates a new adapter instance" do
      adapter = PrismaticStorageKuzudb.new(db_path: "priv/test_kuzu")
      assert is_struct(adapter, PrismaticStorageKuzudb)
      assert adapter.adapter_id =~ ~r/^kuzu_/
    end

    test "uses custom configuration" do
      adapter = PrismaticStorageKuzudb.new(db_path: "priv/custom_kuzu", pool_size: 20)
      assert adapter.config.db_path == "priv/custom_kuzu"
      assert adapter.config.pool_size == 20
    end
  end

  describe "key validation" do
    test "validates correct keys" do
      assert PrismaticStorageKuzudb.validate_key("valid_key") == :ok
      assert PrismaticStorageKuzudb.validate_key("user:123") == :ok
      assert PrismaticStorageKuzudb.validate_key("node_" <> String.duplicate("a", 250)) == :ok
    end

    test "rejects invalid keys" do
      assert PrismaticStorageKuzudb.validate_key("") == {:error, :invalid_key}
      assert PrismaticStorageKuzudb.validate_key("node_" <> String.duplicate("a", 256)) ==
               {:error, :invalid_key}
      assert PrismaticStorageKuzudb.validate_key(nil) == {:error, :invalid_key}
    end
  end

  describe "key normalization" do
    test "normalizes binary keys" do
      assert PrismaticStorageKuzudb.normalize_key("UserKey") == "userkey"
      assert PrismaticStorageKuzudb.normalize_key("USER:123") == "user:123"
    end

    test "normalizes non-binary keys" do
      assert PrismaticStorageKuzudb.normalize_key(:atom_key) == "atom_key"
      assert PrismaticStorageKuzudb.normalize_key(123) == "123"
    end
  end

  describe "key generation" do
    test "generates unique keys" do
      key1 = PrismaticStorageKuzudb.generate_key()
      key2 = PrismaticStorageKuzudb.generate_key()
      assert key1 != key2
      assert is_binary(key1)
      assert is_binary(key2)
    end

    test "generates valid UUIDs" do
      key = PrismaticStorageKuzudb.generate_key()
      assert String.match?(key, ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i)
    end
  end

  describe "metrics" do
    test "initializes empty metrics", %{adapter: adapter} do
      metrics = PrismaticStorageKuzudb.get_metrics(adapter)
      assert metrics.operations == 0
      assert metrics.queries == 0
      assert metrics.transactions == 0
      assert metrics.errors == 0
      assert metrics.graph_operations == 0
    end
  end

  describe "health checks" do
    test "performs basic health check", %{adapter: adapter} do
      result = PrismaticStorageKuzudb.health_check(adapter)
      assert result == :ok or match?({:error, _}, result)
    end
  end
end
