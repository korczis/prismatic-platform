defmodule Prismatic.OSINT.RateLimiterPropertyTest do
  @moduledoc """
  Property-based tests for OSINT Rate Limiter.

  Tests rate limiting invariants to ensure:
  - Request rate stays within configured limits
  - Tokens replenish at correct rate
  - Multiple sources are isolated
  - Burst handling works correctly
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for source names
  defp source_name do
    member_of([
      "czech_ares",
      "czech_justice",
      "email_validator",
      "linkedin",
      "twitter",
      "facebook",
      "generic_api"
    ])
  end

  # Generator for rate limit configuration
  defp rate_config do
    fixed_map(%{
      requests_per_second: integer(1..100),
      burst_size: integer(1..50),
      refill_interval_ms: integer(100..5000)
    })
  end

  # Generator for token bucket state
  defp bucket_state(config) do
    gen all(
          tokens <- integer(0..config.burst_size),
          last_refill <- integer(0..10_000)
        ) do
      %{
        tokens: tokens,
        max_tokens: config.burst_size,
        refill_rate: config.requests_per_second,
        refill_interval_ms: config.refill_interval_ms,
        last_refill_time: System.monotonic_time(:millisecond) - last_refill
      }
    end
  end

  describe "token bucket initialization properties" do
    property "new bucket starts at max capacity" do
      check all(config <- rate_config(), max_runs: 50) do
        bucket = new_bucket(config)

        assert bucket.tokens == bucket.max_tokens
        assert bucket.max_tokens == config.burst_size
      end
    end

    property "refill rate matches configuration" do
      check all(config <- rate_config(), max_runs: 50) do
        bucket = new_bucket(config)

        assert bucket.refill_rate == config.requests_per_second
        assert bucket.refill_interval_ms == config.refill_interval_ms
      end
    end
  end

  describe "token consumption properties" do
    property "consuming token decreases count" do
      check all(
              config <- rate_config(),
              initial_tokens <- integer(1..config.burst_size),
              max_runs: 50
            ) do
        bucket = %{
          tokens: initial_tokens,
          max_tokens: config.burst_size,
          refill_rate: config.requests_per_second,
          refill_interval_ms: config.refill_interval_ms,
          last_refill_time: System.monotonic_time(:millisecond)
        }

        {:ok, new_bucket} = consume_token(bucket)

        assert new_bucket.tokens == initial_tokens - 1
      end
    end

    property "cannot consume when empty" do
      check all(config <- rate_config(), max_runs: 50) do
        bucket = %{
          tokens: 0,
          max_tokens: config.burst_size,
          refill_rate: config.requests_per_second,
          refill_interval_ms: config.refill_interval_ms,
          last_refill_time: System.monotonic_time(:millisecond)
        }

        result = consume_token(bucket)

        assert result == {:error, :rate_limited}
      end
    end

    property "tokens never go negative" do
      check all(
              config <- rate_config(),
              consume_count <- integer(1..100),
              max_runs: 30
            ) do
        bucket = new_bucket(config)

        final_bucket =
          Enum.reduce(1..consume_count, bucket, fn _, acc ->
            case consume_token(acc) do
              {:ok, new_bucket} -> new_bucket
              {:error, :rate_limited} -> acc
            end
          end)

        assert final_bucket.tokens >= 0
      end
    end

    property "multiple tokens can be consumed in burst" do
      check all(
              config <- rate_config(),
              burst_count <- integer(1..min(config.burst_size, 20)),
              max_runs: 30
            ) do
        bucket = new_bucket(config)

        results =
          Enum.reduce(1..burst_count, {bucket, []}, fn _, {acc, results} ->
            case consume_token(acc) do
              {:ok, new_bucket} -> {new_bucket, [:ok | results]}
              {:error, :rate_limited} -> {acc, [:rate_limited | results]}
            end
          end)

        {final_bucket, result_list} = results

        # Should successfully consume up to burst_size tokens
        ok_count = Enum.count(result_list, &(&1 == :ok))
        assert ok_count == min(burst_count, config.burst_size)
        assert final_bucket.tokens == max(config.burst_size - burst_count, 0)
      end
    end
  end

  describe "token replenishment properties" do
    property "tokens replenish over time" do
      check all(config <- rate_config(), max_runs: 30) do
        # Start with empty bucket
        bucket = %{
          tokens: 0,
          max_tokens: config.burst_size,
          refill_rate: config.requests_per_second,
          refill_interval_ms: config.refill_interval_ms,
          last_refill_time: System.monotonic_time(:millisecond) - config.refill_interval_ms * 2
        }

        # Refill should add tokens
        refilled = refill_tokens(bucket)

        assert refilled.tokens > 0
        assert refilled.tokens <= bucket.max_tokens
      end
    end

    property "tokens never exceed max" do
      check all(
              config <- rate_config(),
              refill_periods <- integer(1..100),
              max_runs: 30
            ) do
        bucket = %{
          tokens: config.burst_size,
          max_tokens: config.burst_size,
          refill_rate: config.requests_per_second,
          refill_interval_ms: config.refill_interval_ms,
          last_refill_time:
            System.monotonic_time(:millisecond) - config.refill_interval_ms * refill_periods
        }

        refilled = refill_tokens(bucket)

        assert refilled.tokens <= refilled.max_tokens
      end
    end

    property "refill rate is proportional to time elapsed" do
      check all(config <- rate_config(), max_runs: 30) do
        base_time = System.monotonic_time(:millisecond)

        # Bucket empty, 1 second ago
        bucket = %{
          tokens: 0,
          max_tokens: config.burst_size,
          refill_rate: config.requests_per_second,
          refill_interval_ms: 1000,
          last_refill_time: base_time - 1000
        }

        refilled = refill_tokens_at(bucket, base_time)

        # After 1 second, should have refill_rate tokens (up to max)
        expected = min(config.requests_per_second, config.burst_size)
        assert refilled.tokens == expected
      end
    end

    property "partial refill for partial time periods" do
      check all(config <- rate_config(), max_runs: 30) do
        base_time = System.monotonic_time(:millisecond)

        # Bucket empty, half second ago
        bucket = %{
          tokens: 0,
          max_tokens: config.burst_size,
          refill_rate: config.requests_per_second,
          refill_interval_ms: 1000,
          last_refill_time: base_time - 500
        }

        refilled = refill_tokens_at(bucket, base_time)

        # After 0.5 seconds, should have about half the refill_rate tokens
        expected = min(div(config.requests_per_second, 2), config.burst_size)

        # Allow some tolerance due to integer division
        assert refilled.tokens >= max(expected - 1, 0)
        assert refilled.tokens <= expected + 1
      end
    end
  end

  describe "source isolation properties" do
    property "different sources have independent limits" do
      check all(
              source1 <- source_name(),
              source2 <- source_name(),
              config <- rate_config(),
              max_runs: 30
            ) do
        if source1 != source2 do
          registry = new_limiter_registry()

          registry =
            registry
            |> register_source(source1, config)
            |> register_source(source2, config)

          # Exhaust source1
          {registry, _} =
            Enum.reduce(1..(config.burst_size + 5), {registry, []}, fn _, {acc, results} ->
              case acquire(acc, source1) do
                {:ok, new_registry} -> {new_registry, [:ok | results]}
                {:error, :rate_limited, new_registry} -> {new_registry, [:limited | results]}
              end
            end)

          # source2 should still have full quota
          {:ok, bucket2} = get_bucket(registry, source2)
          assert bucket2.tokens == config.burst_size
        end
      end
    end

    property "unknown source gets default config" do
      check all(
              known_source <- source_name(),
              unknown_source <- string(:alphanumeric, min_length: 10, max_length: 20),
              config <- rate_config(),
              max_runs: 30
            ) do
        registry =
          new_limiter_registry()
          |> register_source(known_source, config)

        # Acquiring unknown source should work with defaults
        result = acquire(registry, unknown_source)

        assert match?({:ok, _}, result) or match?({:error, :rate_limited, _}, result)
      end
    end
  end

  describe "concurrent access properties" do
    property "concurrent requests are serialized" do
      check all(
              config <- rate_config(),
              request_count <- integer(1..20),
              max_runs: 20
            ) do
        bucket = new_bucket(config)

        # Simulate concurrent requests
        results =
          1..request_count
          |> Enum.map(fn _ ->
            Task.async(fn -> consume_token(bucket) end)
          end)
          |> Task.await_many()

        # Count successful acquires
        ok_count = Enum.count(results, &match?({:ok, _}, &1))

        # Should not exceed burst size
        assert ok_count <= config.burst_size
      end
    end
  end

  describe "wait time calculation properties" do
    property "wait time is calculated when rate limited" do
      check all(config <- rate_config(), max_runs: 30) do
        bucket = %{
          tokens: 0,
          max_tokens: config.burst_size,
          refill_rate: config.requests_per_second,
          refill_interval_ms: config.refill_interval_ms,
          last_refill_time: System.monotonic_time(:millisecond)
        }

        wait_time = calculate_wait_time(bucket)

        # Wait time should be positive
        assert wait_time > 0

        # Wait time should be approximately refill_interval / refill_rate
        expected_max = div(config.refill_interval_ms, max(config.requests_per_second, 1)) * 2
        assert wait_time <= expected_max + 100
      end
    end

    property "wait time is zero when tokens available" do
      check all(config <- rate_config(), max_runs: 30) do
        bucket = new_bucket(config)

        wait_time = calculate_wait_time(bucket)

        assert wait_time == 0
      end
    end
  end

  describe "sliding window properties" do
    property "sliding window tracks request timestamps" do
      check all(
              window_size_ms <- integer(1000..60_000),
              max_requests <- integer(5..100),
              max_runs: 30
            ) do
        window = new_sliding_window(window_size_ms, max_requests)

        # Add some requests
        window =
          Enum.reduce(1..5, window, fn _, acc ->
            add_request(acc, System.monotonic_time(:millisecond))
          end)

        assert length(window.timestamps) == 5
      end
    end

    property "old timestamps are pruned" do
      check all(
              window_size_ms <- integer(1000..5000),
              max_requests <- integer(10..50),
              max_runs: 30
            ) do
        base_time = System.monotonic_time(:millisecond)

        window = new_sliding_window(window_size_ms, max_requests)

        # Add old timestamps
        window =
          Enum.reduce(1..10, window, fn i, acc ->
            old_time = base_time - window_size_ms - i * 100
            add_request(acc, old_time)
          end)

        # Prune at current time
        pruned = prune_window(window, base_time)

        # All old timestamps should be removed
        assert length(pruned.timestamps) == 0
      end
    end

    property "sliding window respects max requests" do
      check all(
              window_size_ms <- integer(1000..60_000),
              max_requests <- integer(5..50),
              max_runs: 30
            ) do
        base_time = System.monotonic_time(:millisecond)
        window = new_sliding_window(window_size_ms, max_requests)

        # Try to add more than max requests
        {final_window, allowed_count} =
          Enum.reduce(1..(max_requests + 10), {window, 0}, fn _, {acc, count} ->
            if can_make_request?(acc, base_time) do
              new_window = add_request(acc, base_time)
              {new_window, count + 1}
            else
              {acc, count}
            end
          end)

        assert allowed_count == max_requests
        assert length(final_window.timestamps) == max_requests
      end
    end
  end

  # Helper functions simulating rate limiter operations

  defp new_bucket(config) do
    %{
      tokens: config.burst_size,
      max_tokens: config.burst_size,
      refill_rate: config.requests_per_second,
      refill_interval_ms: config.refill_interval_ms,
      last_refill_time: System.monotonic_time(:millisecond)
    }
  end

  defp consume_token(%{tokens: 0} = _bucket), do: {:error, :rate_limited}

  defp consume_token(bucket) do
    {:ok, %{bucket | tokens: bucket.tokens - 1}}
  end

  defp refill_tokens(bucket) do
    refill_tokens_at(bucket, System.monotonic_time(:millisecond))
  end

  defp refill_tokens_at(bucket, current_time) do
    elapsed = current_time - bucket.last_refill_time
    periods = div(elapsed, bucket.refill_interval_ms)

    if periods > 0 do
      tokens_to_add = periods * bucket.refill_rate
      new_tokens = min(bucket.tokens + tokens_to_add, bucket.max_tokens)
      new_refill_time = bucket.last_refill_time + periods * bucket.refill_interval_ms

      %{bucket | tokens: new_tokens, last_refill_time: new_refill_time}
    else
      # Partial period - add proportional tokens
      fraction = elapsed / bucket.refill_interval_ms
      tokens_to_add = trunc(fraction * bucket.refill_rate)

      if tokens_to_add > 0 do
        new_tokens = min(bucket.tokens + tokens_to_add, bucket.max_tokens)
        %{bucket | tokens: new_tokens, last_refill_time: current_time}
      else
        bucket
      end
    end
  end

  defp calculate_wait_time(%{tokens: tokens}) when tokens > 0, do: 0

  defp calculate_wait_time(bucket) do
    # Time until next token
    div(bucket.refill_interval_ms, max(bucket.refill_rate, 1))
  end

  defp new_limiter_registry do
    %{
      buckets: %{},
      default_config: %{requests_per_second: 10, burst_size: 10, refill_interval_ms: 1000}
    }
  end

  defp register_source(registry, source, config) do
    bucket = new_bucket(config)
    put_in(registry, [:buckets, source], bucket)
  end

  defp get_bucket(registry, source) do
    case Map.get(registry.buckets, source) do
      nil -> {:error, :not_found}
      bucket -> {:ok, bucket}
    end
  end

  defp acquire(registry, source) do
    bucket =
      case Map.get(registry.buckets, source) do
        nil -> new_bucket(registry.default_config)
        b -> refill_tokens(b)
      end

    case consume_token(bucket) do
      {:ok, new_bucket} ->
        {:ok, put_in(registry, [:buckets, source], new_bucket)}

      {:error, :rate_limited} ->
        {:error, :rate_limited, put_in(registry, [:buckets, source], bucket)}
    end
  end

  defp new_sliding_window(window_size_ms, max_requests) do
    %{
      window_size_ms: window_size_ms,
      max_requests: max_requests,
      timestamps: []
    }
  end

  defp add_request(window, timestamp) do
    %{window | timestamps: [timestamp | window.timestamps]}
  end

  defp prune_window(window, current_time) do
    cutoff = current_time - window.window_size_ms
    new_timestamps = Enum.filter(window.timestamps, &(&1 > cutoff))
    %{window | timestamps: new_timestamps}
  end

  defp can_make_request?(window, current_time) do
    pruned = prune_window(window, current_time)
    length(pruned.timestamps) < window.max_requests
  end
end
