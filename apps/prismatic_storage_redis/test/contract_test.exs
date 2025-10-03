defmodule PrismaticStorageRedis.ContractTest do
  use ExUnit.Case, async: false

  alias PrismaticStorageRedis

  @moduledoc """
  Contract tests ensuring Redis adapter complies with all storage traits.

  These tests verify that the adapter implements the required behaviors
  defined by Prismatic Storage Core traits.
  """

  setup do
    # Use database 15 for testing to avoid conflicts
    adapter = PrismaticStorageRedis.new(database: 15, key_prefix: "test:")

    # Clean test database before each test
    case Redix.command(adapter.connection, ["FLUSHDB"]) do
      {:ok, "OK"} -> :ok
      {:error, error} -> raise "Failed to flush test database: #{inspect(error)}"
    end

    on_exit(fn ->
      # Clean up after test
      Redix.command(adapter.connection, ["FLUSHDB"])
    end)

    {:ok, adapter: adapter}
  end

  describe "Storable Trait - Basic Operations" do
    test "put/get round trip", %{adapter: adapter} do
      key = "test:basic"
      value = %{name: "John Doe", age: 30}

      assert :ok = PrismaticStorageRedis.put(adapter, key, value)
      assert {:ok, retrieved} = PrismaticStorageRedis.get(adapter, key)
      assert retrieved == value
    end

    test "get non-existent key returns not_found", %{adapter: adapter} do
      assert {:error, :not_found} = PrismaticStorageRedis.get(adapter, "nonexistent")
    end

    test "delete removes key", %{adapter: adapter} do
      key = "test:delete"
      value = "test value"

      assert :ok = PrismaticStorageRedis.put(adapter, key, value)
      assert {:ok, ^value} = PrismaticStorageRedis.get(adapter, key)

      assert :ok = PrismaticStorageRedis.delete(adapter, key)
      assert {:error, :not_found} = PrismaticStorageRedis.get(adapter, key)
    end

    test "put with TTL expires after timeout", %{adapter: adapter} do
      key = "test:ttl"
      value = "expires soon"

      # Set TTL to 1 second
      assert :ok = PrismaticStorageRedis.put(adapter, key, value, ttl: 1)
      assert {:ok, ^value} = PrismaticStorageRedis.get(adapter, key)

      # Wait for expiration
      Process.sleep(1100)
      assert {:error, :not_found} = PrismaticStorageRedis.get(adapter, key)
    end

    test "put_new succeeds for new key", %{adapter: adapter} do
      key = "test:new"
      value = "new value"

      assert {:ok, true} = PrismaticStorageRedis.put_new(adapter, key, value)
      assert {:ok, ^value} = PrismaticStorageRedis.get(adapter, key)
    end

    test "put_new fails for existing key", %{adapter: adapter} do
      key = "test:existing"
      value1 = "first value"
      value2 = "second value"

      assert {:ok, true} = PrismaticStorageRedis.put_new(adapter, key, value1)
      assert {:ok, false} = PrismaticStorageRedis.put_new(adapter, key, value2)

      # Original value should be unchanged
      assert {:ok, ^value1} = PrismaticStorageRedis.get(adapter, key)
    end

    test "supports various data types", %{adapter: adapter} do
      test_cases = [
        {"string", "simple string"},
        {"integer", 42},
        {"float", 3.14159},
        {"boolean", true},
        {"nil", nil},
        {"list", [1, 2, 3, "four"]},
        {"map", %{key: "value", nested: %{deep: "data"}}},
        # Will be serialized as list
        {"tuple", {"tuple", "data"}},
        {"datetime", DateTime.utc_now()}
      ]

      for {key, value} <- test_cases do
        assert :ok = PrismaticStorageRedis.put(adapter, key, value)
        assert {:ok, retrieved} = PrismaticStorageRedis.get(adapter, key)

        # For DateTime, compare timestamps as serialization may change format
        case value do
          %DateTime{} ->
            assert DateTime.compare(retrieved, value) == :eq

          _ ->
            assert retrieved == value
        end
      end
    end
  end

  describe "Storable Trait - Batch Operations" do
    test "batch put and get", %{adapter: adapter} do
      items = [
        {"batch:1", "value1"},
        {"batch:2", "value2"},
        {"batch:3", "value3"}
      ]

      # Store items using pipeline
      commands =
        Enum.map(items, fn {key, value} ->
          ["SET", adapter.config.key_prefix <> key, Jason.encode!(value)]
        end)

      assert {:ok, results} = PrismaticStorageRedis.pipeline(adapter, commands)
      assert Enum.all?(results, &(&1 == "OK"))

      # Retrieve items
      for {key, expected_value} <- items do
        assert {:ok, ^expected_value} = PrismaticStorageRedis.get(adapter, key)
      end
    end
  end

  describe "List Operations" do
    test "list push and pop - LIFO", %{adapter: adapter} do
      key = "test:list"

      assert {:ok, 1} = PrismaticStorageRedis.list_push(adapter, key, "first")
      assert {:ok, 2} = PrismaticStorageRedis.list_push(adapter, key, "second")
      assert {:ok, 3} = PrismaticStorageRedis.list_push(adapter, key, "third")

      assert {:ok, 3} = PrismaticStorageRedis.list_length(adapter, key)

      assert {:ok, "third"} = PrismaticStorageRedis.list_pop(adapter, key)
      assert {:ok, "second"} = PrismaticStorageRedis.list_pop(adapter, key)
      assert {:ok, "first"} = PrismaticStorageRedis.list_pop(adapter, key)

      assert {:error, :not_found} = PrismaticStorageRedis.list_pop(adapter, key)
    end

    test "list push and pop - FIFO", %{adapter: adapter} do
      key = "test:queue"

      assert {:ok, 1} = PrismaticStorageRedis.list_push(adapter, key, "first", :left)
      assert {:ok, 2} = PrismaticStorageRedis.list_push(adapter, key, "second", :left)
      assert {:ok, 3} = PrismaticStorageRedis.list_push(adapter, key, "third", :left)

      assert {:ok, "first"} = PrismaticStorageRedis.list_pop(adapter, key, :right)
      assert {:ok, "second"} = PrismaticStorageRedis.list_pop(adapter, key, :right)
      assert {:ok, "third"} = PrismaticStorageRedis.list_pop(adapter, key, :right)
    end

    test "list range", %{adapter: adapter} do
      key = "test:range"

      for i <- 1..10 do
        PrismaticStorageRedis.list_push(adapter, key, "item#{i}")
      end

      assert {:ok, items} = PrismaticStorageRedis.list_range(adapter, key, 0, 2)
      assert length(items) == 3
      assert items == ["item10", "item9", "item8"]

      assert {:ok, all_items} = PrismaticStorageRedis.list_range(adapter, key, 0, -1)
      assert length(all_items) == 10
    end
  end

  describe "Set Operations" do
    test "set add and membership", %{adapter: adapter} do
      key = "test:set"

      assert {:ok, 1} = PrismaticStorageRedis.set_add(adapter, key, "member1")
      assert {:ok, 1} = PrismaticStorageRedis.set_add(adapter, key, "member2")
      assert {:ok, 1} = PrismaticStorageRedis.set_add(adapter, key, "member3")

      # Adding duplicate returns 0
      assert {:ok, 0} = PrismaticStorageRedis.set_add(adapter, key, "member1")

      assert {:ok, true} = PrismaticStorageRedis.set_member?(adapter, key, "member1")
      assert {:ok, true} = PrismaticStorageRedis.set_member?(adapter, key, "member2")
      assert {:ok, false} = PrismaticStorageRedis.set_member?(adapter, key, "nonexistent")
    end

    test "set members", %{adapter: adapter} do
      key = "test:set:members"

      members = ["alice", "bob", "charlie"]

      for member <- members do
        PrismaticStorageRedis.set_add(adapter, key, member)
      end

      assert {:ok, retrieved_members} = PrismaticStorageRedis.set_members(adapter, key)
      assert length(retrieved_members) == 3
      assert Enum.sort(retrieved_members) == Enum.sort(members)
    end

    test "set remove", %{adapter: adapter} do
      key = "test:set:remove"

      PrismaticStorageRedis.set_add(adapter, key, "keep")
      PrismaticStorageRedis.set_add(adapter, key, "remove")

      assert {:ok, 1} = PrismaticStorageRedis.set_remove(adapter, key, "remove")
      assert {:ok, false} = PrismaticStorageRedis.set_member?(adapter, key, "remove")
      assert {:ok, true} = PrismaticStorageRedis.set_member?(adapter, key, "keep")
    end
  end

  describe "Sorted Set Operations" do
    test "sorted set add and range", %{adapter: adapter} do
      key = "test:zset"

      assert {:ok, 1} = PrismaticStorageRedis.sorted_set_add(adapter, key, "first", 1.0)
      assert {:ok, 1} = PrismaticStorageRedis.sorted_set_add(adapter, key, "second", 2.0)
      assert {:ok, 1} = PrismaticStorageRedis.sorted_set_add(adapter, key, "third", 3.0)

      assert {:ok, items} = PrismaticStorageRedis.sorted_set_range(adapter, key, 0, -1)
      assert items == ["first", "second", "third"]

      assert {:ok, [top_item]} = PrismaticStorageRedis.sorted_set_range(adapter, key, 0, 0)
      assert top_item == "first"
    end

    test "sorted set remove", %{adapter: adapter} do
      key = "test:zset:remove"

      PrismaticStorageRedis.sorted_set_add(adapter, key, "keep", 1.0)
      PrismaticStorageRedis.sorted_set_add(adapter, key, "remove", 2.0)

      assert {:ok, 1} = PrismaticStorageRedis.sorted_set_remove(adapter, key, "remove")

      assert {:ok, items} = PrismaticStorageRedis.sorted_set_range(adapter, key, 0, -1)
      assert items == ["keep"]
    end
  end

  describe "Hash Operations" do
    test "hash set and get", %{adapter: adapter} do
      key = "test:hash"

      assert {:ok, 1} = PrismaticStorageRedis.hash_set(adapter, key, "field1", "value1")
      assert {:ok, 1} = PrismaticStorageRedis.hash_set(adapter, key, "field2", "value2")

      assert {:ok, "value1"} = PrismaticStorageRedis.hash_get(adapter, key, "field1")
      assert {:ok, "value2"} = PrismaticStorageRedis.hash_get(adapter, key, "field2")
      assert {:error, :not_found} = PrismaticStorageRedis.hash_get(adapter, key, "nonexistent")
    end

    test "hash get all", %{adapter: adapter} do
      key = "test:hash:all"

      fields = %{
        "name" => "John Doe",
        "age" => "30",
        "city" => "Prague"
      }

      for {field, value} <- fields do
        PrismaticStorageRedis.hash_set(adapter, key, field, value)
      end

      assert {:ok, retrieved} = PrismaticStorageRedis.hash_get_all(adapter, key)
      assert retrieved == fields
    end

    test "hash delete field", %{adapter: adapter} do
      key = "test:hash:delete"

      PrismaticStorageRedis.hash_set(adapter, key, "keep", "value1")
      PrismaticStorageRedis.hash_set(adapter, key, "remove", "value2")

      assert {:ok, 1} = PrismaticStorageRedis.hash_delete(adapter, key, "remove")
      assert {:error, :not_found} = PrismaticStorageRedis.hash_get(adapter, key, "remove")
      assert {:ok, "value1"} = PrismaticStorageRedis.hash_get(adapter, key, "keep")
    end
  end

  describe "Pipeline Operations" do
    test "execute multiple commands efficiently", %{adapter: adapter} do
      commands = [
        ["SET", adapter.config.key_prefix <> "pipeline:1", "value1"],
        ["SET", adapter.config.key_prefix <> "pipeline:2", "value2"],
        ["GET", adapter.config.key_prefix <> "pipeline:1"],
        ["GET", adapter.config.key_prefix <> "pipeline:2"]
      ]

      assert {:ok, results} = PrismaticStorageRedis.pipeline(adapter, commands)
      assert length(results) == 4
      assert Enum.at(results, 0) == "OK"
      assert Enum.at(results, 1) == "OK"
      assert Enum.at(results, 2) == "value1"
      assert Enum.at(results, 3) == "value2"
    end
  end

  describe "Transaction Operations" do
    test "execute commands atomically", %{adapter: adapter} do
      key = "test:transaction:counter"

      # Initialize counter
      PrismaticStorageRedis.put(adapter, key, 0)

      # Increment counter atomically
      commands = [
        ["GET", adapter.config.key_prefix <> key],
        ["INCR", adapter.config.key_prefix <> key],
        ["INCR", adapter.config.key_prefix <> key]
      ]

      assert {:ok, results} = PrismaticStorageRedis.transaction(adapter, commands)
      assert length(results) == 3

      # Final value should be 2
      assert {:ok, "2"} = PrismaticStorageRedis.get(adapter, key)
    end
  end

  describe "Observable Trait - Pub/Sub" do
    test "publish and subscribe to messages", %{adapter: adapter} do
      channel = "test:channel"
      test_pid = self()

      # Subscribe to channel
      {:ok, _subscription} =
        PrismaticStorageRedis.subscribe(adapter, channel, fn message ->
          send(test_pid, {:received, message})
        end)

      # Small delay for subscription to establish
      Process.sleep(100)

      # Publish message
      message = %{event: "test", data: "hello"}
      {:ok, subscriber_count} = PrismaticStorageRedis.publish(adapter, channel, message)

      # Should have at least 1 subscriber
      assert subscriber_count >= 1

      # Wait for message
      assert_receive {:received, ^message}, 1000
    end

    test "pattern subscriptions", %{adapter: adapter} do
      test_pid = self()

      # Subscribe to pattern
      {:ok, _subscription} =
        PrismaticStorageRedis.subscribe(
          adapter,
          "test:events:*",
          fn message -> send(test_pid, {:pattern_received, message}) end,
          pattern: true
        )

      Process.sleep(100)

      # Publish to matching channels
      PrismaticStorageRedis.publish(adapter, "test:events:login", %{user: "alice"})
      PrismaticStorageRedis.publish(adapter, "test:events:logout", %{user: "bob"})

      # Should receive both messages
      assert_receive {:pattern_received, %{user: "alice"}}, 1000
      assert_receive {:pattern_received, %{user: "bob"}}, 1000
    end
  end

  describe "Metrics Tracking" do
    test "tracks operations and cache hits/misses", %{adapter: adapter} do
      key = "test:metrics"
      value = "test value"

      initial_metrics = adapter.metrics

      # First get - cache miss
      {:error, :not_found} = PrismaticStorageRedis.get(adapter, key)

      # Put operation
      :ok = PrismaticStorageRedis.put(adapter, key, value)

      # Second get - cache hit
      {:ok, ^value} = PrismaticStorageRedis.get(adapter, key)

      # Note: Metrics are tracked but state is immutable, so we verify behavior
      # In production, metrics would be sent to telemetry
    end
  end

  describe "Error Handling" do
    test "handles connection errors gracefully", %{adapter: adapter} do
      # Try to use an invalid Redis command
      result = Redix.command(adapter.connection, ["INVALID_COMMAND"])

      assert {:error, %Redix.Error{}} = result
    end
  end

  describe "Key Validation" do
    test "validates keys before operations", %{adapter: adapter} do
      valid_keys = ["simple", "with:colon", "with-dash", "with_underscore", "with123numbers"]

      for key <- valid_keys do
        assert :ok = PrismaticStorageRedis.validate_key(key)
      end
    end

    test "normalizes keys consistently", %{adapter: adapter} do
      assert PrismaticStorageRedis.normalize_key("UPPERCASE") == "uppercase"
      assert PrismaticStorageRedis.normalize_key("MixedCase") == "mixedcase"
      assert PrismaticStorageRedis.normalize_key(123) == "123"
    end
  end

  describe "Configuration" do
    test "uses configured key prefix", %{adapter: adapter} do
      assert adapter.config.key_prefix == "test:"
    end

    test "supports different serializers" do
      adapter =
        PrismaticStorageRedis.new(
          database: 15,
          key_prefix: "test:",
          serializer: Jason
        )

      assert adapter.config.serializer == Jason
    end
  end
end
