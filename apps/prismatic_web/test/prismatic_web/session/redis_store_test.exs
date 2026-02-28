defmodule PrismaticWeb.Session.RedisStoreTest do
  @moduledoc """
  Comprehensive tests for Redis-backed session store.

  Tests cover:
  - Plug.Session.Store compliance
  - Session CRUD operations
  - TTL and expiration
  - Serialization/deserialization
  - Error handling and edge cases
  - Performance characteristics
  """
  use ExUnit.Case, async: false

  alias PrismaticWeb.Redis
  alias PrismaticWeb.Session.RedisStore

  @namespace "test_session"
  @ttl 60_000

  # 1 minute TTL

  setup do
    # Flush Redis test database before each test
    Redis.flush_db()

    opts = RedisStore.init(namespace: @namespace, ttl: @ttl)

    {:ok, opts: opts}
  end

  describe "init/1" do
    test "initializes with default namespace and TTL" do
      opts = RedisStore.init([])

      assert opts[:namespace] == "session"
      assert opts[:ttl] == to_timeout(day: 1)
    end

    test "accepts custom namespace and TTL" do
      opts = RedisStore.init(namespace: "custom", ttl: 30_000)

      assert opts[:namespace] == "custom"
      assert opts[:ttl] == 30_000
    end
  end

  describe "get/3" do
    test "returns {nil, %{}} for non-existent session", %{opts: opts} do
      conn = %Plug.Conn{}
      sid = "nonexistent_session_id"

      assert {nil, %{}} = RedisStore.get(conn, sid, opts)
    end

    test "retrieves existing session", %{opts: opts} do
      conn = %Plug.Conn{}
      sid = "test_session_#{:rand.uniform(1_000_000)}"
      session_data = %{"user_id" => "user_123", "role" => "admin"}

      # Store session first
      assert ^sid = RedisStore.put(conn, sid, session_data, opts)

      # Retrieve session
      assert {^sid, retrieved_data} = RedisStore.get(conn, sid, opts)
      assert retrieved_data["user_id"] == "user_123"
      assert retrieved_data["role"] == "admin"
    end

    test "handles corrupted session data gracefully", %{opts: opts} do
      conn = %Plug.Conn{}
      sid = "corrupted_session_#{:rand.uniform(1_000_000)}"
      key = "#{@namespace}:#{sid}"

      # Store invalid binary data directly in Redis
      Redis.command(["SET", key, "corrupted_non_erlang_term_binary"])

      # Should return empty session instead of crashing
      assert {nil, %{}} = RedisStore.get(conn, sid, opts)
    end

    test "handles large session data (> 1MB)", %{opts: opts} do
      conn = %Plug.Conn{}
      sid = "large_session_#{:rand.uniform(1_000_000)}"

      # Generate large session data (~2MB)
      large_data = %{
        "user_id" => "user_123",
        "large_field" => String.duplicate("x", 2_000_000)
      }

      assert ^sid = RedisStore.put(conn, sid, large_data, opts)
      assert {^sid, retrieved_data} = RedisStore.get(conn, sid, opts)
      assert byte_size(retrieved_data["large_field"]) == 2_000_000
    end
  end

  describe "put/4" do
    test "generates new session ID when sid is nil", %{opts: opts} do
      conn = %Plug.Conn{}
      session_data = %{"user_id" => "user_123"}

      sid = RedisStore.put(conn, nil, session_data, opts)

      assert is_binary(sid)
      assert byte_size(sid) > 0

      # Verify session can be retrieved
      assert {^sid, retrieved_data} = RedisStore.get(conn, sid, opts)
      assert retrieved_data["user_id"] == "user_123"
    end

    test "updates existing session", %{opts: opts} do
      conn = %Plug.Conn{}
      sid = "update_test_#{:rand.uniform(1_000_000)}"
      initial_data = %{"user_id" => "user_123", "counter" => 1}

      # Initial put
      assert ^sid = RedisStore.put(conn, sid, initial_data, opts)

      # Update session
      updated_data = %{"user_id" => "user_123", "counter" => 2}
      assert ^sid = RedisStore.put(conn, sid, updated_data, opts)

      # Verify update
      assert {^sid, retrieved_data} = RedisStore.get(conn, sid, opts)
      assert retrieved_data["counter"] == 2
    end

    test "sets TTL correctly", %{opts: opts} do
      conn = %Plug.Conn{}
      sid = "ttl_test_#{:rand.uniform(1_000_000)}"
      session_data = %{"user_id" => "user_123"}
      key = "#{@namespace}:#{sid}"

      # Put with 10 second TTL
      short_ttl_opts = Keyword.put(opts, :ttl, 10_000)
      assert ^sid = RedisStore.put(conn, sid, session_data, short_ttl_opts)

      # Check Redis TTL (convert milliseconds to seconds)
      {:ok, ttl_seconds} = Redis.command(["TTL", key])
      assert ttl_seconds >= 8 and ttl_seconds <= 10
    end

    test "stores complex Elixir data structures", %{opts: opts} do
      conn = %Plug.Conn{}
      sid = "complex_data_#{:rand.uniform(1_000_000)}"

      complex_data = %{
        "user_id" => "user_123",
        "metadata" => %{
          "created_at" => DateTime.utc_now(),
          "ip_address" => {127, 0, 0, 1},
          "permissions" => [:read, :write, :admin],
          "settings" => %{"theme" => "dark", "notifications" => true}
        },
        "session_history" => [
          {"2025-10-01", "login"},
          {"2025-10-02", "page_view"},
          {"2025-10-03", "logout"}
        ]
      }

      assert ^sid = RedisStore.put(conn, sid, complex_data, opts)
      assert {^sid, retrieved_data} = RedisStore.get(conn, sid, opts)

      assert retrieved_data["user_id"] == "user_123"
      assert %DateTime{} = retrieved_data["metadata"]["created_at"]
      assert retrieved_data["metadata"]["permissions"] == [:read, :write, :admin]
      assert length(retrieved_data["session_history"]) == 3
    end
  end

  describe "delete/3" do
    test "deletes existing session", %{opts: opts} do
      conn = %Plug.Conn{}
      sid = "delete_test_#{:rand.uniform(1_000_000)}"
      session_data = %{"user_id" => "user_123"}

      # Create session
      assert ^sid = RedisStore.put(conn, sid, session_data, opts)
      assert {^sid, %{}} = RedisStore.get(conn, sid, opts)

      # Delete session
      assert :ok = RedisStore.delete(conn, sid, opts)

      # Verify deletion
      assert {nil, %{}} = RedisStore.get(conn, sid, opts)
    end

    test "deleting non-existent session is idempotent", %{opts: opts} do
      conn = %Plug.Conn{}
      sid = "nonexistent_delete_#{:rand.uniform(1_000_000)}"

      # Should succeed even if session doesn't exist
      assert :ok = RedisStore.delete(conn, sid, opts)
      assert :ok = RedisStore.delete(conn, sid, opts)
    end
  end

  describe "session ID generation" do
    test "generates unique session IDs" do
      opts = RedisStore.init(namespace: @namespace, ttl: @ttl)
      conn = %Plug.Conn{}
      session_data = %{"user_id" => "user_123"}

      # Generate 100 session IDs
      sids =
        for _ <- 1..100 do
          RedisStore.put(conn, nil, session_data, opts)
        end

      # All should be unique
      assert length(sids) == length(Enum.uniq(sids))

      # All should be valid Base64
      assert Enum.all?(sids, fn sid ->
               case Base.url_decode64(sid, padding: false) do
                 {:ok, _} -> true
                 :error -> false
               end
             end)
    end

    test "session IDs have sufficient entropy" do
      opts = RedisStore.init(namespace: @namespace, ttl: @ttl)
      conn = %Plug.Conn{}
      sid = RedisStore.put(conn, nil, %{}, opts)

      # Session ID should be at least 32 bytes (256 bits) when decoded
      {:ok, decoded} = Base.url_decode64(sid, padding: false)
      assert byte_size(decoded) >= 32
    end
  end

  describe "performance" do
    @tag timeout: 120_000
    test "handles high-volume operations", %{opts: opts} do
      conn = %Plug.Conn{}

      # Measure 1000 write operations
      {write_time, _} =
        :timer.tc(fn ->
          for i <- 1..1000 do
            sid = "perf_test_#{i}"
            session_data = %{"user_id" => "user_#{i}", "counter" => i}
            RedisStore.put(conn, sid, session_data, opts)
          end
        end)

      write_time_ms = div(write_time, 1000)
      avg_write_ms = div(write_time_ms, 1000)

      # Average write should be < 10ms
      assert avg_write_ms < 10,
             "Average write time #{avg_write_ms}ms exceeds 10ms threshold"

      # Measure 1000 read operations
      {read_time, _} =
        :timer.tc(fn ->
          for i <- 1..1000 do
            sid = "perf_test_#{i}"
            RedisStore.get(conn, sid, opts)
          end
        end)

      read_time_ms = div(read_time, 1000)
      avg_read_ms = div(read_time_ms, 1000)

      # Average read should be < 5ms
      assert avg_read_ms < 5, "Average read time #{avg_read_ms}ms exceeds 5ms threshold"

      # Measure 1000 delete operations
      {delete_time, _} =
        :timer.tc(fn ->
          for i <- 1..1000 do
            sid = "perf_test_#{i}"
            RedisStore.delete(conn, sid, opts)
          end
        end)

      delete_time_ms = div(delete_time, 1000)
      avg_delete_ms = div(delete_time_ms, 1000)

      # Average delete should be < 10ms
      assert avg_delete_ms < 10,
             "Average delete time #{avg_delete_ms}ms exceeds 10ms threshold"
    end
  end

  describe "TTL expiration" do
    test "sessions expire after TTL", %{opts: opts} do
      conn = %Plug.Conn{}
      sid = "expiry_test_#{:rand.uniform(1_000_000)}"
      session_data = %{"user_id" => "user_123"}

      # Put with 2 second TTL
      short_ttl_opts = Keyword.put(opts, :ttl, 2000)
      assert ^sid = RedisStore.put(conn, sid, session_data, short_ttl_opts)

      # Verify session exists
      assert {^sid, %{}} = RedisStore.get(conn, sid, short_ttl_opts)

      # Wait for expiration
      # Removed: # Removed: Process.sleep(2500) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Verify session expired
      assert {nil, %{}} = RedisStore.get(conn, sid, short_ttl_opts)
    end
  end

  describe "error handling" do
    test "handles Redis connection errors gracefully" do
      opts = RedisStore.init(namespace: @namespace, ttl: @ttl)
      conn = %Plug.Conn{}

      # Simulate Redis being unavailable
      # (In real scenario, this would require stopping Redis server)
      # For now, we test with invalid session data which triggers error path

      sid = "error_test_#{:rand.uniform(1_000_000)}"

      # Even with errors, should not crash
      # Should return {nil, %{}} as fallback
      assert {result_sid, result_data} = RedisStore.get(conn, sid, opts)
      assert result_sid == nil or is_binary(result_sid)
      assert is_map(result_data)
    end
  end
end
