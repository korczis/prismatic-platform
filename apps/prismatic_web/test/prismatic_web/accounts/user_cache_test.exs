defmodule PrismaticWeb.Accounts.UserCacheTest do
  use ExUnit.Case, async: false

  alias PrismaticWeb.Accounts.UserCache

  # doctest disabled: source doctests have compilation errors (undefined variables)
  # doctest UserCache

  setup do
    # Start cache for each test
    {:ok, pid} = start_supervised(UserCache)

    # Clean ETS table
    :ets.delete_all_objects(:user_cache)

    {:ok, cache_pid: pid}
  end

  describe "get_user_by_session_token/1" do
    test "returns :miss when token not in cache" do
      assert :miss = UserCache.get_user_by_session_token("nonexistent_token")
    end

    test "returns {:ok, user} when token is cached" do
      user = %{id: 1, email: "test@example.com"}
      token = "valid_token_123"

      UserCache.put_user(user, token)

      assert {:ok, ^user} = UserCache.get_user_by_session_token(token)
    end

    test "returns :miss when cached entry has expired" do
      user = %{id: 1, email: "test@example.com"}
      token = "expired_token"

      # Manually insert expired entry (expires_at in past)
      expires_at = System.monotonic_time(:second) - 1
      :ets.insert(:user_cache, {{:session_token, token}, user, expires_at})

      # Should return :miss and delete expired entry
      assert :miss = UserCache.get_user_by_session_token(token)

      # Verify entry was deleted
      assert [] = :ets.lookup(:user_cache, {:session_token, token})
    end
  end

  describe "get_user_by_id/1" do
    test "returns :miss when user ID not in cache" do
      assert :miss = UserCache.get_user_by_id(999)
    end

    test "returns {:ok, user} when user ID is cached" do
      user = %{id: 1, email: "test@example.com"}

      UserCache.put_user(user)

      assert {:ok, ^user} = UserCache.get_user_by_id(1)
    end
  end

  describe "put_user/2" do
    test "stores user under user_id key" do
      user = %{id: 1, email: "test@example.com"}

      UserCache.put_user(user)

      assert {:ok, ^user} = UserCache.get_user_by_id(1)
    end

    test "stores user under session_token key when token provided" do
      user = %{id: 1, email: "test@example.com"}
      token = "session_token_123"

      UserCache.put_user(user, token)

      assert {:ok, ^user} = UserCache.get_user_by_session_token(token)
    end

    test "stores user under multiple keys simultaneously" do
      user = %{id: 1, email: "test@example.com"}
      token = "token_123"

      UserCache.put_user(user, token)

      # Verify all three lookups work
      assert {:ok, ^user} = UserCache.get_user_by_id(1)
      assert {:ok, ^user} = UserCache.get_user_by_session_token(token)
    end

    test "overwrites existing entry with same key" do
      user1 = %{id: 1, email: "old@example.com"}
      user2 = %{id: 1, email: "new@example.com"}

      UserCache.put_user(user1)
      UserCache.put_user(user2)

      # Should return most recent entry
      assert {:ok, ^user2} = UserCache.get_user_by_id(1)
    end
  end

  describe "invalidate_user/1" do
    test "removes user from cache by user_id" do
      user = %{id: 1, email: "test@example.com"}
      token = "token_123"

      UserCache.put_user(user, token)

      # Verify entries exist
      assert {:ok, ^user} = UserCache.get_user_by_id(1)

      # Invalidate
      UserCache.invalidate_user(1)

      # Allow async cast to process
      :timer.sleep(100)

      # Verify entries removed
      assert :miss = UserCache.get_user_by_id(1)
    end
  end

  describe "invalidate_session_token/1" do
    test "removes session token entry from cache" do
      user = %{id: 1, email: "test@example.com"}
      token = "token_123"

      UserCache.put_user(user, token)

      # Verify entry exists
      assert {:ok, ^user} = UserCache.get_user_by_session_token(token)

      # Invalidate
      UserCache.invalidate_session_token(token)

      # Verify entry removed
      assert :miss = UserCache.get_user_by_session_token(token)

      # User ID lookup should still work
      assert {:ok, ^user} = UserCache.get_user_by_id(1)
    end
  end

  describe "stats/0" do
    test "returns cache statistics" do
      stats = UserCache.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :size)
      assert Map.has_key?(stats, :memory_bytes)
      assert Map.has_key?(stats, :table_name)
      assert stats.table_name == :user_cache
    end

    test "size reflects number of entries" do
      stats_before = UserCache.stats()

      user1 = %{id: 1, email: "user1@example.com"}
      user2 = %{id: 2, email: "user2@example.com"}

      UserCache.put_user(user1, "token1")
      UserCache.put_user(user2, "token2")

      stats_after = UserCache.stats()

      # Each put_user creates 3 entries (user_id, email, session_token)
      assert stats_after.size > stats_before.size
    end
  end

  describe "cache expiration (cleanup)" do
    test "expired entries are removed during cleanup" do
      user = %{id: 1, email: "test@example.com"}

      # Manually insert expired entries
      expires_at = System.monotonic_time(:second) - 1
      :ets.insert(:user_cache, {{:user_id, 1}, user, expires_at})
      :ets.insert(:user_cache, {{:email, "test@example.com"}, user, expires_at})

      # Verify entries exist
      assert [{_, _, _}] = :ets.lookup(:user_cache, {:user_id, 1})

      # Trigger cleanup manually
      send(Process.whereis(UserCache), :cleanup)

      # Allow cleanup to process
      :timer.sleep(100)

      # Verify entries removed
      assert [] = :ets.lookup(:user_cache, {:user_id, 1})
      assert [] = :ets.lookup(:user_cache, {:email, "test@example.com"})
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "cache lookups are faster than 0.1ms" do
      user = %{id: 1, email: "test@example.com"}
      token = "perf_token"

      UserCache.put_user(user, token)

      # Measure 1000 cache hits
      {elapsed_microseconds, _} =
        :timer.tc(fn ->
          for _ <- 1..1000 do
            UserCache.get_user_by_session_token(token)
          end
        end)

      avg_microseconds = elapsed_microseconds / 1000

      # Should be under 100 microseconds (0.1ms) per lookup
      assert avg_microseconds < 100,
             "Average lookup time #{avg_microseconds}μs exceeds 100μs threshold"
    end

    @tag :performance
    test "handles 10,000 concurrent users efficiently" do
      # Simulate 10,000 cached users
      users =
        for i <- 1..10_000 do
          user = %{id: i, email: "user#{i}@example.com"}
          token = "token_#{i}"
          UserCache.put_user(user, token)
          {user, token}
        end

      stats = UserCache.stats()

      # Verify all entries stored
      assert stats.size >= 10_000

      # Verify memory usage is reasonable (< 50MB for 10k users)
      assert stats.memory_bytes < 50_000_000

      # Random lookups should still be fast
      {elapsed_microseconds, _} =
        :timer.tc(fn ->
          for _ <- 1..1000 do
            {_user, token} = Enum.random(users)
            UserCache.get_user_by_session_token(token)
          end
        end)

      avg_microseconds = elapsed_microseconds / 1000

      assert avg_microseconds < 100,
             "Average lookup with 10k entries: #{avg_microseconds}μs"
    end
  end

  describe "telemetry events" do
    test "emits :hit event on cache hit" do
      user = %{id: 1, email: "test@example.com"}
      token = "telemetry_token"

      UserCache.put_user(user, token)

      # Attach telemetry handler
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-cache-hit",
        [:prismatic_web, :accounts, :user_cache, :hit],
        fn _event_name, measurements, metadata, _config ->
          send(test_pid, {ref, :hit, measurements, metadata})
        end,
        nil
      )

      # Trigger cache hit
      UserCache.get_user_by_session_token(token)

      # Verify telemetry event received
      assert_receive {^ref, :hit, %{count: 1}, %{type: :session_token}}, 1000

      :telemetry.detach("test-cache-hit")
    end

    test "emits :miss event on cache miss" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-cache-miss",
        [:prismatic_web, :accounts, :user_cache, :miss],
        fn _event_name, measurements, metadata, _config ->
          send(test_pid, {ref, :miss, measurements, metadata})
        end,
        nil
      )

      # Trigger cache miss
      UserCache.get_user_by_session_token("nonexistent")

      # Verify telemetry event received
      assert_receive {^ref, :miss, %{count: 1}, %{type: :session_token}}, 1000

      :telemetry.detach("test-cache-miss")
    end

    test "emits :write event on cache write" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-cache-write",
        [:prismatic_web, :accounts, :user_cache, :write],
        fn _event_name, measurements, metadata, _config ->
          send(test_pid, {ref, :write, measurements, metadata})
        end,
        nil
      )

      # Trigger cache write
      user = %{id: 1, email: "test@example.com"}
      UserCache.put_user(user)

      # Verify telemetry event received
      assert_receive {^ref, :write, %{count: 1}, %{type: :user}}, 1000

      :telemetry.detach("test-cache-write")
    end
  end

  describe "edge cases" do
    test "handles nil user gracefully" do
      # Should not crash
      assert :ok = UserCache.put_user(%{id: 1, email: nil})
    end

    test "handles concurrent writes to same key" do
      user = %{id: 1, email: "test@example.com"}

      # Simulate concurrent writes
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            UserCache.put_user(%{user | email: "user#{i}@example.com"})
          end)
        end

      # Wait for all writes
      Enum.each(tasks, &Task.await/1)

      # Should not crash, some write should succeed
      assert {:ok, _user} = UserCache.get_user_by_id(1)
    end

    test "handles very long session tokens" do
      user = %{id: 1, email: "test@example.com"}
      # Generate 10KB token
      long_token = String.duplicate("a", 10_000)

      UserCache.put_user(user, long_token)

      assert {:ok, ^user} = UserCache.get_user_by_session_token(long_token)
    end
  end
end
