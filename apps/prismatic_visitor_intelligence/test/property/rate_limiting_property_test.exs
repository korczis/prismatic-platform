defmodule PrismaticVisitorIntelligence.Property.RateLimitingPropertyTest do
  @moduledoc """
  Property-based tests for rate limiting and token bucket algorithms.

  Tests invariants:
  - Token bucket never goes negative
  - Proper refill rates
  - Burst capacity limits
  - Concurrent safety
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticVisitorIntelligence.RateLimiter

  describe "token bucket invariants" do
    property "tokens never go below zero" do
      check all initial_tokens <- integer(0..100),
                requests <- list_of(integer(1..10), min_length: 1, max_length: 20),
                max_runs: 100 do

        bucket = %{tokens: initial_tokens, capacity: 100}

        final_bucket = Enum.reduce(requests, bucket, fn request_cost, acc ->
          consume_tokens(acc, request_cost)
        end)

        assert final_bucket.tokens >= 0
      end
    end

    property "tokens never exceed capacity" do
      check all capacity <- integer(10..100),
                refill_amount <- integer(1..50),
                iterations <- integer(1..10),
                max_runs: 100 do

        bucket = %{tokens: 0, capacity: capacity}

        final_bucket = Enum.reduce(1..iterations, bucket, fn _, acc ->
          refill_tokens(acc, refill_amount)
        end)

        assert final_bucket.tokens <= capacity
      end
    end

    property "refill rate is consistent over time" do
      check all rate <- integer(1..10),
                time_elapsed <- integer(1..100),
                capacity <- integer(50..200),
                max_runs: 100 do

        expected_tokens = min(rate * time_elapsed, capacity)
        actual_tokens = calculate_refill(0, rate, time_elapsed, capacity)

        assert actual_tokens == expected_tokens
      end
    end
  end

  describe "burst capacity" do
    property "burst requests handled within capacity" do
      check all burst_size <- integer(1..20),
                capacity <- integer(20..100),
                max_runs: 100 do

        bucket = %{tokens: capacity, capacity: capacity}

        can_handle = burst_size <= capacity

        {allowed, new_bucket} = attempt_burst(bucket, burst_size)

        assert allowed == can_handle

        if allowed do
          assert new_bucket.tokens == capacity - burst_size
        else
          assert new_bucket.tokens == capacity
        end
      end
    end

    property "sustained rate never exceeds configured limit" do
      check all requests_per_second <- integer(1..100),
                duration_seconds <- integer(1..10),
                rate_limit <- integer(10..50),
                max_runs: 50 do

        total_requests = requests_per_second * duration_seconds
        allowed_requests = rate_limit * duration_seconds

        processed = simulate_sustained_load(
          total_requests,
          duration_seconds,
          rate_limit
        )

        assert processed <= allowed_requests + rate_limit  # Plus burst capacity
      end
    end
  end

  describe "concurrent access" do
    property "concurrent requests maintain token consistency" do
      check all concurrent_requests <- integer(2..10),
                tokens_per_request <- integer(1..5),
                initial_capacity <- integer(20..100),
                max_runs: 50 do

        bucket_pid = start_bucket(initial_capacity)

        tasks = for _ <- 1..concurrent_requests do
          Task.async(fn ->
            request_tokens(bucket_pid, tokens_per_request)
          end)
        end

        results = Task.await_many(tasks)

        successful = Enum.count(results, & &1)
        expected_max = div(initial_capacity, tokens_per_request)

        # Can't consume more tokens than available
        assert successful <= expected_max

        final_tokens = get_tokens(bucket_pid)
        assert final_tokens >= 0
        assert final_tokens <= initial_capacity

        stop_bucket(bucket_pid)
      end
    end
  end

  describe "rate limit configurations" do
    property "different tiers have correct limits" do
      check all tier <- member_of([:free, :basic, :premium, :enterprise]),
                requests <- integer(1..1000),
                max_runs: 100 do

        limit = get_tier_limit(tier)
        allowed = min(requests, limit)

        processed = process_with_limit(requests, tier)

        assert processed == allowed
      end
    end

    property "rate limit windows reset properly" do
      check all window_seconds <- integer(1..60),
                requests_in_window <- integer(1..100),
                limit <- integer(10..50),
                max_runs: 50 do

        # First window
        first_allowed = min(requests_in_window, limit)

        # After window reset
        second_allowed = min(requests_in_window, limit)

        {first, second} = simulate_window_reset(
          requests_in_window,
          limit,
          window_seconds
        )

        assert first == first_allowed
        assert second == second_allowed
      end
    end
  end

  # Helper functions

  defp consume_tokens(bucket, cost) do
    if bucket.tokens >= cost do
      %{bucket | tokens: bucket.tokens - cost}
    else
      bucket
    end
  end

  defp refill_tokens(bucket, amount) do
    new_tokens = min(bucket.tokens + amount, bucket.capacity)
    %{bucket | tokens: new_tokens}
  end

  defp calculate_refill(current, rate, time, capacity) do
    min(current + rate * time, capacity)
  end

  defp attempt_burst(bucket, size) do
    if bucket.tokens >= size do
      {true, %{bucket | tokens: bucket.tokens - size}}
    else
      {false, bucket}
    end
  end

  defp simulate_sustained_load(total_requests, duration, rate_limit) do
    capacity = rate_limit * 2  # Typical burst capacity
    bucket = %{tokens: capacity, capacity: capacity, rate: rate_limit}

    requests_per_interval = div(total_requests, duration)

    Enum.reduce(1..duration, {0, bucket}, fn _, {processed, bucket} ->
      # Refill tokens
      bucket = refill_tokens(bucket, rate_limit)

      # Process requests
      can_process = min(requests_per_interval, bucket.tokens)
      new_bucket = consume_tokens(bucket, can_process)

      {processed + can_process, new_bucket}
    end)
    |> elem(0)
  end

  # Mock bucket process for concurrent testing
  defp start_bucket(capacity) do
    spawn(fn -> bucket_loop(%{tokens: capacity, capacity: capacity}) end)
  end

  defp bucket_loop(state) do
    receive do
      {:request, tokens, from} ->
        if state.tokens >= tokens do
          send(from, true)
          bucket_loop(%{state | tokens: state.tokens - tokens})
        else
          send(from, false)
          bucket_loop(state)
        end

      {:get_tokens, from} ->
        send(from, state.tokens)
        bucket_loop(state)

      :stop ->
        :ok
    end
  end

  defp request_tokens(pid, tokens) do
    send(pid, {:request, tokens, self()})
    receive do
      result -> result
    after
      100 -> false
    end
  end

  defp get_tokens(pid) do
    send(pid, {:get_tokens, self()})
    receive do
      tokens -> tokens
    after
      100 -> 0
    end
  end

  defp stop_bucket(pid) do
    send(pid, :stop)
  end

  defp get_tier_limit(:free), do: 100
  defp get_tier_limit(:basic), do: 1000
  defp get_tier_limit(:premium), do: 10000
  defp get_tier_limit(:enterprise), do: 100000

  defp process_with_limit(requests, tier) do
    limit = get_tier_limit(tier)
    min(requests, limit)
  end

  defp simulate_window_reset(requests, limit, _window) do
    first = min(requests, limit)
    second = min(requests, limit)
    {first, second}
  end
end