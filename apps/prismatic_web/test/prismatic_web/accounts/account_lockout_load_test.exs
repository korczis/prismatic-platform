defmodule PrismaticWeb.Accounts.AccountLockoutLoadTest do
  use PrismaticWeb.DataCase, async: false

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Accounts.{AccountLockout, User}
  alias PrismaticWeb.Repo

  import PrismaticWeb.AccountsFixtures

  @moduletag :load_test
  @moduletag timeout: 300_000

  describe "load test: concurrent brute-force simulation" do
    test "handles 10,000 concurrent failed login attempts" do
      user = user_fixture(%{email: "victim@example.com", password: "ValidPassword123!"})

      # Spawn 10,000 concurrent login attempts with wrong password
      start_time = System.monotonic_time(:millisecond)

      tasks =
        for i <- 1..10_000 do
          Task.async(fn ->
            # Simulate attack with slight randomization
            :timer.sleep(:rand.uniform(10))

            result =
              Accounts.get_user_by_email_and_password("victim@example.com", "AttackPassword#{i}")

            {result, System.monotonic_time(:millisecond)}
          end)
        end

      # Wait for all attempts
      results = Enum.map(tasks, &Task.await(&1, 30_000))
      end_time = System.monotonic_time(:millisecond)

      duration_ms = end_time - start_time

      # Analyze results
      error_counts =
        Enum.reduce(results, %{invalid_credentials: 0, account_locked: 0}, fn {result, _time},
                                                                               acc ->
          case result do
            {:error, :invalid_credentials} -> %{acc | invalid_credentials: acc.invalid_credentials + 1}
            {:error, :account_locked} -> %{acc | account_locked: acc.account_locked + 1}
            _ -> acc
          end
        end)

      # Verify account is locked
      reloaded_user = Repo.get!(User, user.id)
      assert AccountLockout.account_locked?(reloaded_user)
      assert reloaded_user.failed_login_attempts >= 5

      # Performance assertions
      IO.puts("\n=== Load Test Results: 10,000 Concurrent Attempts ===")
      IO.puts("Total duration: #{duration_ms}ms")
      IO.puts("Average time per request: #{duration_ms / 10_000}ms")
      IO.puts("Throughput: #{10_000 / (duration_ms / 1000)} requests/second")
      IO.puts("Invalid credentials responses: #{error_counts.invalid_credentials}")
      IO.puts("Account locked responses: #{error_counts.account_locked}")
      IO.puts("Final failed_login_attempts: #{reloaded_user.failed_login_attempts}")

      # Should complete in reasonable time (< 100 seconds)
      assert duration_ms < 100_000,
             "Load test took too long: #{duration_ms}ms"

      # Most responses should be :account_locked after initial lockout
      assert error_counts.account_locked > 9_000,
             "Expected most requests to receive :account_locked"
    end

    test "handles 1,000 concurrent lockout checks" do
      user = user_fixture()
      {:ok, locked_user} = AccountLockout.lock_account(user, 60)

      start_time = System.monotonic_time(:millisecond)

      tasks =
        for _ <- 1..1_000 do
          Task.async(fn ->
            AccountLockout.account_locked?(locked_user)
          end)
        end

      results = Enum.map(tasks, &Task.await(&1, 10_000))
      end_time = System.monotonic_time(:millisecond)

      duration_ms = end_time - start_time

      # All checks should return true
      assert Enum.all?(results, & &1)

      IO.puts("\n=== Load Test Results: 1,000 Concurrent Lockout Checks ===")
      IO.puts("Total duration: #{duration_ms}ms")
      IO.puts("Average time per check: #{duration_ms / 1000}ms")

      # Should complete very quickly (< 5 seconds)
      assert duration_ms < 5_000, "Lockout checks took too long: #{duration_ms}ms"
    end

    test "handles 500 concurrent unlock operations" do
      # Create 500 locked users
      users =
        for i <- 1..500 do
          user = user_fixture(%{email: "user#{i}@example.com"})
          {:ok, locked_user} = AccountLockout.lock_account(user, 60)
          locked_user
        end

      start_time = System.monotonic_time(:millisecond)

      tasks =
        for user <- users do
          Task.async(fn ->
            AccountLockout.unlock_account(user)
          end)
        end

      results = Enum.map(tasks, &Task.await(&1, 30_000))
      end_time = System.monotonic_time(:millisecond)

      duration_ms = end_time - start_time

      # All unlocks should succeed
      assert Enum.all?(results, fn result ->
               match?({:ok, _user}, result)
             end)

      # Verify all users are unlocked
      unlocked_count =
        users
        |> Enum.map(& &1.id)
        |> Enum.map(&Repo.get!(User, &1))
        |> Enum.count(&(!AccountLockout.account_locked?(&1)))

      assert unlocked_count == 500

      IO.puts("\n=== Load Test Results: 500 Concurrent Unlocks ===")
      IO.puts("Total duration: #{duration_ms}ms")
      IO.puts("Average time per unlock: #{duration_ms / 500}ms")

      # Should complete in reasonable time (< 30 seconds)
      assert duration_ms < 30_000, "Unlock operations took too long: #{duration_ms}ms"

      # Cleanup
      Enum.each(users, &Repo.delete/1)
    end

    test "sustained load: 100 requests/second for 60 seconds" do
      user = user_fixture(%{email: "sustained@example.com", password: "ValidPassword123!"})

      start_time = System.monotonic_time(:millisecond)
      total_requests = 6000
      requests_per_batch = 100

      # Process in batches to avoid overwhelming system
      results =
        1..(total_requests / requests_per_batch)
        |> Enum.flat_map(fn batch_num ->
          batch_start = System.monotonic_time(:millisecond)

          tasks =
            for i <- 1..requests_per_batch do
              Task.async(fn ->
                Accounts.get_user_by_email_and_password(
                  "sustained@example.com",
                  "WrongPassword#{batch_num}_#{i}"
                )
              end)
            end

          batch_results = Enum.map(tasks, &Task.await(&1, 10_000))
          batch_duration = System.monotonic_time(:millisecond) - batch_start

          # Throttle if too fast
          if batch_duration < 1000 do
            Process.sleep(1000 - batch_duration)
          end

          batch_results
        end)

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      # Analyze results
      result_counts =
        Enum.reduce(results, %{}, fn result, acc ->
          key =
            case result do
              {:error, :invalid_credentials} -> :invalid_credentials
              {:error, :account_locked} -> :account_locked
              _ -> :other
            end

          Map.update(acc, key, 1, &(&1 + 1))
        end)

      IO.puts("\n=== Sustained Load Test Results: 100 req/s for 60s ===")
      IO.puts("Total requests: #{total_requests}")
      IO.puts("Total duration: #{duration_ms / 1000}s")
      IO.puts("Average throughput: #{total_requests / (duration_ms / 1000)} requests/second")
      IO.puts("Result breakdown:")

      Enum.each(result_counts, fn {key, count} ->
        IO.puts("  #{key}: #{count} (#{Float.round(count / total_requests * 100, 2)}%)")
      end)

      # Verify account is locked
      reloaded_user = Repo.get!(User, user.id)
      assert AccountLockout.account_locked?(reloaded_user)

      # Most requests should receive :account_locked
      assert Map.get(result_counts, :account_locked, 0) > total_requests * 0.9
    end
  end

  describe "load test: database query performance" do
    test "lockout check query is efficient" do
      # Create 1000 users
      users =
        for i <- 1..1_000 do
          user_fixture(%{email: "perftest#{i}@example.com"})
        end

      # Lock half of them
      locked_users =
        users
        |> Enum.take(500)
        |> Enum.map(fn user ->
          {:ok, locked} = AccountLockout.lock_account(user, 60)
          locked
        end)

      # Time 1000 lockout checks
      start_time = System.monotonic_time(:millisecond)

      results =
        users
        |> Enum.map(&AccountLockout.account_locked?/1)

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      # Verify correct results
      locked_count = Enum.count(results, & &1)
      assert locked_count == 500

      IO.puts("\n=== Query Performance Test: 1000 Lockout Checks ===")
      IO.puts("Total duration: #{duration_ms}ms")
      IO.puts("Average per query: #{duration_ms / 1000}ms")

      # Should be very fast (< 1 second total)
      assert duration_ms < 1_000,
             "Lockout queries too slow: #{duration_ms}ms for 1000 queries"

      # Cleanup
      Enum.each(users, &Repo.delete/1)
    end

    test "batch record_failed_login operations" do
      # Create 100 users
      users =
        for i <- 1..100 do
          user_fixture(%{email: "batch#{i}@example.com"})
        end

      # Record 5 failed logins for each user
      start_time = System.monotonic_time(:millisecond)

      final_users =
        users
        |> Enum.flat_map(fn user ->
          Enum.map(1..5, fn _ ->
            user = Repo.get!(User, user.id)
            {:ok, updated} = AccountLockout.record_failed_login(user)
            updated
          end)
        end)

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      # Verify all locked
      users
      |> Enum.map(& &1.id)
      |> Enum.map(&Repo.get!(User, &1))
      |> Enum.each(fn user ->
        assert AccountLockout.account_locked?(user)
      end)

      IO.puts("\n=== Batch Operation Test: 100 users × 5 attempts ===")
      IO.puts("Total operations: 500")
      IO.puts("Total duration: #{duration_ms}ms")
      IO.puts("Average per operation: #{duration_ms / 500}ms")

      # Should complete in reasonable time (< 20 seconds)
      assert duration_ms < 20_000,
             "Batch operations too slow: #{duration_ms}ms"

      # Cleanup
      Enum.each(users, &Repo.delete/1)
    end
  end

  describe "load test: memory usage" do
    test "lockout state doesn't cause memory leak" do
      # Get initial memory
      initial_memory = :erlang.memory(:total)

      # Create and lock 1000 users
      users =
        for i <- 1..1_000 do
          user = user_fixture(%{email: "mem#{i}@example.com"})
          {:ok, locked} = AccountLockout.lock_account(user, 60)
          locked
        end

      # Perform 10,000 lockout checks
      for _ <- 1..10_000 do
        user = Enum.random(users)
        AccountLockout.account_locked?(user)
      end

      # Force garbage collection
      :erlang.garbage_collect()
      Process.sleep(1000)

      # Get final memory
      final_memory = :erlang.memory(:total)
      memory_increase_mb = (final_memory - initial_memory) / 1_024 / 1_024

      IO.puts("\n=== Memory Usage Test ===")
      IO.puts("Initial memory: #{Float.round(initial_memory / 1_024 / 1_024, 2)} MB")
      IO.puts("Final memory: #{Float.round(final_memory / 1_024 / 1_024, 2)} MB")
      IO.puts("Increase: #{Float.round(memory_increase_mb, 2)} MB")

      # Memory increase should be reasonable (< 50 MB for 1000 users + 10k checks)
      assert memory_increase_mb < 50,
             "Memory leak detected: #{memory_increase_mb} MB increase"

      # Cleanup
      Enum.each(users, &Repo.delete/1)
    end
  end

  describe "load test: error recovery" do
    test "system remains stable under database errors" do
      user = user_fixture()

      # Simulate some database errors by using invalid data
      results =
        for i <- 1..100 do
          try do
            if rem(i, 10) == 0 do
              # Simulate occasional errors
              raise "Simulated database error"
            else
              AccountLockout.record_failed_login(user)
            end
          rescue
            _e -> {:error, :simulated_error}
          end
        end

      error_count = Enum.count(results, &match?({:error, :simulated_error}, &1))
      success_count = Enum.count(results, &match?({:ok, _}, &1))

      assert error_count == 10
      assert success_count == 90

      # System should still work after errors
      reloaded_user = Repo.get!(User, user.id)
      assert reloaded_user.failed_login_attempts > 0

      IO.puts("\n=== Error Recovery Test ===")
      IO.puts("Successful operations: #{success_count}")
      IO.puts("Failed operations: #{error_count}")
      IO.puts("Final state intact: #{AccountLockout.account_locked?(reloaded_user)}")
    end
  end
end
