defmodule Prismatic.MCP.RateLimiterPropertyTest do
  # Not async due to GenServer state
  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.MCP.RateLimiter

  @moduledoc """
  Property-based tests for MCP RateLimiter service using StreamData.

  Tests invariants and properties that should hold for all rate limiting operations,
  sliding window behavior, concurrent access, and cleanup mechanisms.
  """

  @default_window_ms 60_000
  @default_max_requests 120

  setup do
    # RateLimiter is started by Application supervision tree
    # Just ensure it's clean by resetting state
    # Clear all rate limit data from ETS table
    table_name = :mcp_rate_limiter

    if :ets.whereis(table_name) != :undefined do
      :ets.delete_all_objects(table_name)
    end

    :ok
  end

  describe "rate limiting properties" do
    property "never allows more than max_requests within window" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_requests <- integer(1..10),
              max_runs: 20
            ) do
        # Reset before test
        RateLimiter.reset_rate_limit(identifier)

        # Make max_requests + 5 requests
        results =
          for _i <- 1..(max_requests + 5) do
            RateLimiter.check_rate_limit(identifier, max: max_requests, window_ms: 10_000)
          end

        # First max_requests should succeed
        allowed = Enum.take(results, max_requests)
        assert Enum.all?(allowed, &(&1 == :ok))

        # Remaining should be denied
        denied = Enum.drop(results, max_requests)

        assert Enum.all?(denied, fn
                 {:error, :rate_limit_exceeded, _retry_after} -> true
                 _ -> false
               end)
      end
    end

    property "retry_after decreases over time" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 10
            ) do
        RateLimiter.reset_rate_limit(identifier)
        max_requests = 3
        window_ms = 5_000

        # Fill up rate limit
        for _i <- 1..max_requests do
          RateLimiter.check_rate_limit(identifier, max: max_requests, window_ms: window_ms)
        end

        # Get first retry_after
        {:error, :rate_limit_exceeded, retry_after_1} =
          RateLimiter.check_rate_limit(identifier, max: max_requests, window_ms: window_ms)

        # Wait a bit
        :timer.sleep(100)

        # Get second retry_after - should be less or equal
        {:error, :rate_limit_exceeded, retry_after_2} =
          RateLimiter.check_rate_limit(identifier, max: max_requests, window_ms: window_ms)

        assert retry_after_2 <= retry_after_1
      end
    end

    property "allows exactly max_requests within window" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_requests <- integer(1..20),
              max_runs: 20
            ) do
        RateLimiter.reset_rate_limit(identifier)

        # Make exactly max_requests
        results =
          for _i <- 1..max_requests do
            RateLimiter.check_rate_limit(identifier,
              max: max_requests,
              window_ms: 10_000
            )
          end

        # All should succeed
        assert Enum.all?(results, &(&1 == :ok))
      end
    end
  end

  describe "sliding window properties" do
    property "old requests outside window don't count" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 10
            ) do
        RateLimiter.reset_rate_limit(identifier)
        window_ms = 500
        max_requests = 5

        # Make max_requests
        for _i <- 1..max_requests do
          RateLimiter.check_rate_limit(identifier, max: max_requests, window_ms: window_ms)
        end

        # Wait for window to pass
        :timer.sleep(window_ms + 100)

        # Should be able to make max_requests again
        results =
          for _i <- 1..max_requests do
            RateLimiter.check_rate_limit(identifier, max: max_requests, window_ms: window_ms)
          end

        assert Enum.all?(results, &(&1 == :ok))
      end
    end

    property "requests within window always count" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 10
            ) do
        RateLimiter.reset_rate_limit(identifier)
        max_requests = 5

        # Make max_requests quickly
        for _i <- 1..max_requests do
          RateLimiter.check_rate_limit(identifier, max: max_requests, window_ms: 10_000)
        end

        # Get count
        {:ok, count} = RateLimiter.get_request_count(identifier)
        assert count == max_requests
      end
    end
  end

  describe "reset properties" do
    property "reset clears all requests for identifier" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              count <- integer(1..20),
              max_runs: 20
            ) do
        RateLimiter.reset_rate_limit(identifier)

        # Make some requests
        for _i <- 1..count do
          RateLimiter.check_rate_limit(identifier, max: 100)
        end

        # Verify count
        {:ok, before_count} = RateLimiter.get_request_count(identifier)
        assert before_count == count

        # Reset
        :ok = RateLimiter.reset_rate_limit(identifier)

        # Count should be 0
        {:ok, after_count} = RateLimiter.get_request_count(identifier)
        assert after_count == 0
      end
    end

    property "reset doesn't affect other identifiers" do
      check all(
              id1 <- string(:alphanumeric, min_length: 5, max_length: 20),
              id2 <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 20
            ) do
        # Skip if same identifier
        if id1 != id2 do
          RateLimiter.reset_rate_limit(id1)
          RateLimiter.reset_rate_limit(id2)

          # Make requests for both
          RateLimiter.check_rate_limit(id1, max: 100)
          RateLimiter.check_rate_limit(id2, max: 100)

          {:ok, count1_before} = RateLimiter.get_request_count(id1)
          {:ok, count2_before} = RateLimiter.get_request_count(id2)

          assert count1_before == 1
          assert count2_before == 1

          # Reset only id1
          RateLimiter.reset_rate_limit(id1)

          {:ok, count1_after} = RateLimiter.get_request_count(id1)
          {:ok, count2_after} = RateLimiter.get_request_count(id2)

          # id1 should be 0, id2 unchanged
          assert count1_after == 0
          assert count2_after == 1
        end
      end
    end

    property "after reset, max_requests available again" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_requests <- integer(1..10),
              max_runs: 20
            ) do
        RateLimiter.reset_rate_limit(identifier)

        # Fill up rate limit
        for _i <- 1..max_requests do
          RateLimiter.check_rate_limit(identifier, max: max_requests, window_ms: 10_000)
        end

        # Next should fail
        assert {:error, :rate_limit_exceeded, _} =
                 RateLimiter.check_rate_limit(identifier, max: max_requests, window_ms: 10_000)

        # Reset
        RateLimiter.reset_rate_limit(identifier)

        # Should be able to make max_requests again
        results =
          for _i <- 1..max_requests do
            RateLimiter.check_rate_limit(identifier, max: max_requests, window_ms: 10_000)
          end

        assert Enum.all?(results, &(&1 == :ok))
      end
    end
  end

  describe "concurrent access properties" do
    property "multiple identifiers don't interfere" do
      check all(
              identifiers <-
                list_of(string(:alphanumeric, min_length: 5, max_length: 20),
                  min_length: 2,
                  max_length: 5
                ),
              max_runs: 10
            ) do
        unique_identifiers = Enum.uniq(identifiers)

        if length(unique_identifiers) >= 2 do
          # Reset all
          Enum.each(unique_identifiers, &RateLimiter.reset_rate_limit/1)

          # Make requests for each identifier
          Enum.each(unique_identifiers, fn id ->
            RateLimiter.check_rate_limit(id, max: 100)
          end)

          # Each should have exactly 1 request
          counts =
            Enum.map(unique_identifiers, fn id ->
              {:ok, count} = RateLimiter.get_request_count(id)
              count
            end)

          assert Enum.all?(counts, &(&1 == 1))
        end
      end
    end

    property "same identifier concurrent requests work correctly" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              parallel_count <- integer(2..10),
              max_runs: 10
            ) do
        RateLimiter.reset_rate_limit(identifier)

        # Make parallel requests
        tasks =
          for _i <- 1..parallel_count do
            Task.async(fn ->
              RateLimiter.check_rate_limit(identifier, max: 100, window_ms: 10_000)
            end)
          end

        results = Task.await_many(tasks, 5000)

        # Give a small delay for all ETS writes to complete
        :timer.sleep(50)

        # All should succeed (under limit)
        assert Enum.all?(results, &(&1 == :ok))

        # Count should match
        {:ok, count} = RateLimiter.get_request_count(identifier)
        assert count == parallel_count
      end
    end
  end

  describe "stats properties" do
    property "total_identifiers counts unique identifiers" do
      check all(
              identifiers <-
                list_of(string(:alphanumeric, min_length: 5, max_length: 20),
                  min_length: 1,
                  max_length: 10
                ),
              max_runs: 10
            ) do
        unique_identifiers = Enum.uniq(identifiers)

        # Reset all identifiers to start fresh
        Enum.each(unique_identifiers, &RateLimiter.reset_rate_limit/1)

        # Make one request per identifier
        Enum.each(unique_identifiers, fn id ->
          RateLimiter.check_rate_limit(id, max: 100)
        end)

        stats = RateLimiter.get_stats()

        # Should have at least as many identifiers (may have more from previous tests)
        assert stats.total_identifiers >= length(unique_identifiers)
      end
    end

    property "stats are consistent with actual state" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              request_count <- integer(1..20),
              max_runs: 10
            ) do
        RateLimiter.reset_rate_limit(identifier)

        # Make requests
        for _i <- 1..request_count do
          RateLimiter.check_rate_limit(identifier, max: 100)
        end

        stats = RateLimiter.get_stats()

        # Stats should have reasonable values
        assert stats.total_identifiers >= 1
        assert stats.total_requests_tracked >= request_count
        assert is_integer(stats.window_ms)
        assert is_integer(stats.max_requests)
      end
    end

    property "default configuration values are present" do
      check all(_ <- constant(:ok), max_runs: 5) do
        stats = RateLimiter.get_stats()

        # Should have default or configured values
        assert stats.window_ms > 0
        assert stats.max_requests > 0
      end
    end
  end

  describe "configuration override properties" do
    property "custom window_ms works correctly" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              custom_window <- integer(500..2000),
              max_runs: 10
            ) do
        RateLimiter.reset_rate_limit(identifier)
        max_requests = 3

        # Fill up rate limit with custom window
        for _i <- 1..max_requests do
          RateLimiter.check_rate_limit(identifier,
            max: max_requests,
            window_ms: custom_window
          )
        end

        # Should be rate limited
        assert {:error, :rate_limit_exceeded, _} =
                 RateLimiter.check_rate_limit(identifier,
                   max: max_requests,
                   window_ms: custom_window
                 )

        # Wait for custom window to expire
        :timer.sleep(custom_window + 100)

        # Should work again
        assert :ok =
                 RateLimiter.check_rate_limit(identifier,
                   max: max_requests,
                   window_ms: custom_window
                 )
      end
    end

    property "custom max_requests works correctly" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              custom_max <- integer(1..15),
              max_runs: 20
            ) do
        RateLimiter.reset_rate_limit(identifier)

        # Make exactly custom_max requests
        results =
          for _i <- 1..custom_max do
            RateLimiter.check_rate_limit(identifier, max: custom_max, window_ms: 10_000)
          end

        # All should succeed
        assert Enum.all?(results, &(&1 == :ok))

        # Next should fail
        assert {:error, :rate_limit_exceeded, _} =
                 RateLimiter.check_rate_limit(identifier, max: custom_max, window_ms: 10_000)
      end
    end
  end

  describe "timestamp precision properties" do
    property "microsecond precision prevents collisions" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 10
            ) do
        RateLimiter.reset_rate_limit(identifier)

        # Make rapid requests (should all be recorded separately)
        count = 10

        for _i <- 1..count do
          RateLimiter.check_rate_limit(identifier, max: 100, window_ms: 10_000)
        end

        {:ok, recorded_count} = RateLimiter.get_request_count(identifier)

        # All requests should be recorded
        assert recorded_count == count
      end
    end
  end

  describe "boundary conditions" do
    property "zero requests returns zero count" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 20
            ) do
        RateLimiter.reset_rate_limit(identifier)

        {:ok, count} = RateLimiter.get_request_count(identifier)
        assert count == 0
      end
    end

    property "handles max_requests = 1 correctly" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 20
            ) do
        RateLimiter.reset_rate_limit(identifier)

        # First request should succeed
        assert :ok = RateLimiter.check_rate_limit(identifier, max: 1, window_ms: 10_000)

        # Second should fail
        assert {:error, :rate_limit_exceeded, _} =
                 RateLimiter.check_rate_limit(identifier, max: 1, window_ms: 10_000)
      end
    end

    property "handles very small window correctly" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 10
            ) do
        RateLimiter.reset_rate_limit(identifier)
        small_window = 100

        # Make request
        RateLimiter.check_rate_limit(identifier, max: 5, window_ms: small_window)

        # Wait for window to expire
        :timer.sleep(small_window + 50)

        # Should work again
        assert :ok = RateLimiter.check_rate_limit(identifier, max: 5, window_ms: small_window)
      end
    end
  end

  describe "idempotency properties" do
    property "get_request_count is idempotent" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 20
            ) do
        RateLimiter.reset_rate_limit(identifier)

        # Make some requests
        RateLimiter.check_rate_limit(identifier, max: 100)
        RateLimiter.check_rate_limit(identifier, max: 100)

        # Multiple get_request_count calls should return same result
        {:ok, count1} = RateLimiter.get_request_count(identifier)
        {:ok, count2} = RateLimiter.get_request_count(identifier)
        {:ok, count3} = RateLimiter.get_request_count(identifier)

        assert count1 == count2
        assert count2 == count3
      end
    end

    property "get_stats is idempotent" do
      check all(_ <- constant(:ok), max_runs: 10) do
        stats1 = RateLimiter.get_stats()
        stats2 = RateLimiter.get_stats()

        # Configuration fields should be identical
        assert stats1.window_ms == stats2.window_ms
        assert stats1.max_requests == stats2.max_requests

        # Counts might vary slightly due to concurrent access
        # but should be close
        assert abs(stats1.total_identifiers - stats2.total_identifiers) <= 1
        assert abs(stats1.total_requests_tracked - stats2.total_requests_tracked) <= 1
      end
    end

    property "reset is idempotent" do
      check all(
              identifier <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 20
            ) do
        # Make some requests
        RateLimiter.check_rate_limit(identifier, max: 100)

        # Multiple resets should have same effect
        :ok = RateLimiter.reset_rate_limit(identifier)
        :ok = RateLimiter.reset_rate_limit(identifier)
        :ok = RateLimiter.reset_rate_limit(identifier)

        {:ok, count} = RateLimiter.get_request_count(identifier)
        assert count == 0
      end
    end
  end
end
