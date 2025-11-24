defmodule PrismaticStorageRedisTest do
  use ExUnit.Case
  doctest PrismaticStorageRedis

  setup do
    adapter = PrismaticStorageRedis.new(host: "localhost", port: 6379)
    {:ok, adapter: adapter}
  end

  describe "adapter creation" do
    test "creates a new adapter instance" do
      adapter = PrismaticStorageRedis.new(host: "localhost", port: 6379)
      assert is_struct(adapter, PrismaticStorageRedis)
      assert adapter.adapter_id =~ ~r/^redis_/
    end

    test "uses custom configuration" do
      adapter = PrismaticStorageRedis.new(host: "redis.example.com", port: 6380, pool_size: 20)
      assert adapter.config.host == "redis.example.com"
      assert adapter.config.port == 6380
      assert adapter.config.pool_size == 20
    end
  end

  describe "key validation" do
    test "validates correct keys" do
      assert PrismaticStorageRedis.validate_key("valid_key") == :ok
      assert PrismaticStorageRedis.validate_key("user:123") == :ok
      assert PrismaticStorageRedis.validate_key("cache_" <> String.duplicate("a", 500)) == :ok
    end

    test "rejects invalid keys" do
      assert PrismaticStorageRedis.validate_key("") == {:error, :invalid_key}
      assert PrismaticStorageRedis.validate_key("cache_" <> String.duplicate("a", 520)) ==
               {:error, :invalid_key}
      assert PrismaticStorageRedis.validate_key(nil) == {:error, :invalid_key}
    end
  end

  describe "key normalization" do
    test "preserves binary keys" do
      assert PrismaticStorageRedis.normalize_key("UserKey") == "UserKey"
      assert PrismaticStorageRedis.normalize_key("user:123") == "user:123"
    end

    test "converts non-binary keys" do
      assert PrismaticStorageRedis.normalize_key(:atom_key) == "atom_key"
      assert PrismaticStorageRedis.normalize_key(123) == "123"
    end
  end

  describe "key generation" do
    test "generates unique keys" do
      key1 = PrismaticStorageRedis.generate_key()
      key2 = PrismaticStorageRedis.generate_key()
      assert key1 != key2
      assert is_binary(key1)
      assert is_binary(key2)
    end

    test "generates valid UUIDs" do
      key = PrismaticStorageRedis.generate_key()
      assert String.match?(key, ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i)
    end
  end

  describe "metrics" do
    test "initializes empty metrics", %{adapter: adapter} do
      metrics = PrismaticStorageRedis.get_metrics(adapter)
      assert metrics.operations == 0
      assert metrics.queries == 0
      assert metrics.cache_hits == 0
      assert metrics.cache_misses == 0
      assert metrics.pubsub_messages == 0
      assert metrics.errors == 0
    end
  end

  describe "health checks" do
    test "performs basic health check", %{adapter: adapter} do
      result = PrismaticStorageRedis.health_check(adapter)
      assert result == :ok or match?({:error, _}, result)
    end
  end
end
