defmodule Prismatic.MCP.ContextTest do
  use ExUnit.Case, async: false
  doctest Prismatic.MCP.Context
  alias Prismatic.MCP.Context

  setup do
    # Clear context before each test
    Context.clear()
    :ok
  end

  describe "put/3 and get/2" do
    test "stores and retrieves a value" do
      assert :ok = Context.put("user:123", %{name: "Alice"})
      assert {:ok, %{name: "Alice"}} = Context.get("user:123")
    end

    test "stores value with custom namespace" do
      assert :ok = Context.put("session:abc", %{user_id: 123}, namespace: "session")
      assert {:ok, %{user_id: 123}} = Context.get("session:abc", namespace: "session")
    end

    test "returns error for non-existent key" do
      assert {:error, :not_found} = Context.get("nonexistent")
    end

    test "namespace isolation - same key different namespaces" do
      Context.put("key1", "value-cache", namespace: "cache")
      Context.put("key1", "value-session", namespace: "session")

      assert {:ok, "value-cache"} = Context.get("key1", namespace: "cache")
      assert {:ok, "value-session"} = Context.get("key1", namespace: "session")
    end

    test "stores value with metadata" do
      metadata = %{source: "test", priority: :high}
      Context.put("task:1", %{status: :running}, namespace: "task", metadata: metadata)

      # Metadata is stored but not returned in get (internal use)
      assert {:ok, %{status: :running}} = Context.get("task:1", namespace: "task")
    end
  end

  describe "TTL expiration" do
    test "value expires after TTL" do
      # Store with 1 second TTL
      Context.put("temp", "value", ttl: 1)

      # Should be available immediately
      assert {:ok, "value"} = Context.get("temp")

      # Wait for expiration
      # Removed: # Removed: Process.sleep(1100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Should be expired
      assert {:error, :not_found} = Context.get("temp")
    end

    test "uses default TTL for namespace" do
      # Session namespace has default 30min TTL
      Context.put("session:123", %{user: "test"}, namespace: "session")

      # Should be available (hasn't expired yet)
      assert {:ok, %{user: "test"}} = Context.get("session:123", namespace: "session")
    end

    test "config namespace has no expiration" do
      Context.put("app:config", %{version: "1.0"}, namespace: "config")

      # Should remain available indefinitely
      assert {:ok, %{version: "1.0"}} = Context.get("app:config", namespace: "config")
    end

    test "custom TTL overrides namespace default" do
      # Override session default (30min) with 2 seconds
      Context.put("session:temp", %{data: "test"}, namespace: "session", ttl: 2)

      assert {:ok, %{data: "test"}} = Context.get("session:temp", namespace: "session")

      # Removed: # Removed: Process.sleep(2100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      assert {:error, :not_found} = Context.get("session:temp", namespace: "session")
    end
  end

  describe "delete/2" do
    test "deletes a value" do
      Context.put("key1", "value1")
      assert {:ok, "value1"} = Context.get("key1")

      Context.delete("key1")
      assert {:error, :not_found} = Context.get("key1")
    end

    test "deletes value from specific namespace" do
      Context.put("key1", "value1", namespace: "session")
      Context.put("key1", "value2", namespace: "cache")

      Context.delete("key1", namespace: "session")

      assert {:error, :not_found} = Context.get("key1", namespace: "session")
      assert {:ok, "value2"} = Context.get("key1", namespace: "cache")
    end

    test "deleting non-existent key succeeds" do
      assert :ok = Context.delete("nonexistent")
    end
  end

  describe "update/3" do
    test "creates new value if not exists" do
      result =
        Context.update("counter", fn
          nil -> 1
          count -> count + 1
        end)

      assert {:ok, 1} = result
      assert {:ok, 1} = Context.get("counter")
    end

    test "updates existing value" do
      Context.put("counter", 5)

      result =
        Context.update("counter", fn
          nil -> 1
          count -> count + 1
        end)

      assert {:ok, 6} = result
      assert {:ok, 6} = Context.get("counter")
    end

    test "atomic increment counter" do
      Context.put("counter", 0)

      # Simulate 10 concurrent increments
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            Context.update("counter", fn
              nil -> 1
              count -> count + 1
            end)
          end)
        end

      Task.await_many(tasks)

      assert {:ok, 10} = Context.get("counter")
    end

    test "update with custom namespace" do
      Context.put("task:1", %{count: 0}, namespace: "task")

      Context.update(
        "task:1",
        fn
          nil -> %{count: 1}
          %{count: c} -> %{count: c + 1}
        end,
        namespace: "task"
      )

      assert {:ok, %{count: 1}} = Context.get("task:1", namespace: "task")
    end

    test "update expired entry treats as nil" do
      Context.put("temp", 5, ttl: 1)

      # Removed: # Removed: Process.sleep(1100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      result =
        Context.update("temp", fn
          nil -> 1
          count -> count + 1
        end)

      assert {:ok, 1} = result
    end
  end

  describe "list_keys/1" do
    test "lists all keys in default namespace" do
      Context.put("key1", "value1")
      Context.put("key2", "value2")
      Context.put("key3", "value3")

      keys = Context.list_keys()
      assert "key1" in keys
      assert "key2" in keys
      assert "key3" in keys
    end

    test "lists keys in specific namespace" do
      Context.put("key1", "value1", namespace: "session")
      Context.put("key2", "value2", namespace: "session")
      Context.put("key3", "value3", namespace: "cache")

      session_keys = Context.list_keys(namespace: "session")
      assert "key1" in session_keys
      assert "key2" in session_keys
      refute "key3" in session_keys

      cache_keys = Context.list_keys(namespace: "cache")
      assert "key3" in cache_keys
      refute "key1" in cache_keys
    end

    test "returns empty list for namespace with no keys" do
      keys = Context.list_keys(namespace: "empty")
      assert keys == []
    end
  end

  describe "stats/0" do
    test "returns statistics" do
      Context.put("key1", "value1", namespace: "cache")
      Context.put("key2", "value2", namespace: "session")
      Context.put("key3", "value3", namespace: "session")

      stats = Context.stats()

      assert stats.total_entries == 3
      assert stats.by_namespace["cache"] == 1
      assert stats.by_namespace["session"] == 2
      assert is_integer(stats.expired_entries)
    end

    test "counts expired entries" do
      Context.put("temp1", "value1", ttl: 1)
      Context.put("temp2", "value2", ttl: 1)
      Context.put("permanent", "value3", namespace: "config")

      # Removed: # Removed: Process.sleep(1100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      stats = Context.stats()
      assert stats.expired_entries == 2
    end

    test "returns zero for empty context" do
      Context.clear()
      stats = Context.stats()

      assert stats.total_entries == 0
      assert stats.by_namespace == %{}
      assert stats.expired_entries == 0
    end
  end

  describe "clear/1" do
    test "clears all entries when no namespace specified" do
      Context.put("key1", "value1", namespace: "cache")
      Context.put("key2", "value2", namespace: "session")

      Context.clear()

      assert {:error, :not_found} = Context.get("key1", namespace: "cache")
      assert {:error, :not_found} = Context.get("key2", namespace: "session")
    end

    test "clears specific namespace only" do
      Context.put("key1", "value1", namespace: "cache")
      Context.put("key2", "value2", namespace: "session")

      Context.clear(namespace: "cache")

      assert {:error, :not_found} = Context.get("key1", namespace: "cache")
      assert {:ok, "value2"} = Context.get("key2", namespace: "session")
    end
  end

  describe "automatic cleanup" do
    test "expired entries are removed by cleanup process" do
      # Store entries with short TTL
      Context.put("temp1", "value1", ttl: 1)
      Context.put("temp2", "value2", ttl: 1)
      Context.put("permanent", "value3", namespace: "config")

      stats_before = Context.stats()
      assert stats_before.total_entries == 3

      # Wait for expiration and cleanup
      # Removed: # Removed: Process.sleep(1100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Trigger cleanup by checking stats (which checks expiration)
      # In production, cleanup runs every minute automatically
      stats_after = Context.stats()

      # Expired entries are detected
      assert stats_after.expired_entries == 2

      # Manual get will trigger removal
      Context.get("temp1")
      Context.get("temp2")

      stats_final = Context.stats()
      assert stats_final.total_entries == 1
    end
  end

  describe "telemetry integration" do
    test "emits telemetry on put" do
      test_pid = self()
      handler_id = "test-context-put-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :context, :put],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_put, metadata})
        end,
        nil
      )

      Context.put("key1", "value1", namespace: "session", ttl: 600)

      assert_receive {:telemetry_put, metadata}, 1000
      assert metadata.namespace == "session"
      assert metadata.ttl == 600

      :telemetry.detach(handler_id)
    end

    test "emits telemetry on delete" do
      test_pid = self()
      handler_id = "test-context-delete-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :context, :delete],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_delete, metadata})
        end,
        nil
      )

      Context.put("key1", "value1", namespace: "cache")
      Context.delete("key1", namespace: "cache")

      assert_receive {:telemetry_delete, metadata}, 1000
      assert metadata.namespace == "cache"

      :telemetry.detach(handler_id)
    end
  end

  describe "concurrent access" do
    test "handles concurrent writes to different keys" do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            Context.put("key#{i}", "value#{i}")
            Context.get("key#{i}")
          end)
        end

      results = Task.await_many(tasks)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      stats = Context.stats()
      assert stats.total_entries == 50
    end

    test "handles concurrent updates to same key" do
      Context.put("shared", 0)

      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            Context.update("shared", fn
              nil -> 1
              count -> count + 1
            end)
          end)
        end

      Task.await_many(tasks)

      assert {:ok, 20} = Context.get("shared")
    end
  end
end
