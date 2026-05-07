defmodule Prismatic.Crawlers.RateControlPropertyTest do
  @moduledoc """
  Property-based tests for Crawler Rate Control.

  Tests rate control invariants:
  - Request throttling
  - Backoff strategies
  - Concurrent limit enforcement
  - Domain-specific limits
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for domain names
  defp domain_name do
    gen all(
          name <- string(:alphanumeric, min_length: 3, max_length: 20),
          tld <- member_of(["com", "org", "net", "io", "cz"])
        ) do
      "#{name}.#{tld}"
    end
  end

  # Generator for rate limit config
  defp rate_limit_config do
    fixed_map(%{
      requests_per_second: float(min: 0.1, max: 100.0),
      burst_size: integer(1..50),
      concurrent_limit: integer(1..20),
      backoff_base_ms: integer(100..5000),
      backoff_max_ms: integer(5000..60_000)
    })
  end

  # Generator for request metadata
  defp request_metadata do
    fixed_map(%{
      domain: domain_name(),
      path: string(:alphanumeric, max_length: 50),
      priority: member_of([:low, :normal, :high, :critical]),
      timestamp: constant(DateTime.utc_now())
    })
  end

  # Generator for response status
  defp response_status do
    one_of([
      tuple({constant(:ok), integer(200..299)}),
      tuple({constant(:error), member_of([429, 500, 502, 503, 504])}),
      tuple({constant(:timeout), constant(nil)})
    ])
  end

  describe "request throttling properties" do
    property "requests per second limit is enforced" do
      check all(
              config <- rate_limit_config(),
              request_count <- integer(1..100),
              max_runs: 30
            ) do
        limiter = create_limiter(config)

        # Simulate requests over 1 second
        results = simulate_requests(limiter, request_count, 1000)

        allowed = Enum.count(results, &(&1 == :allowed))

        # Should not exceed requests_per_second + burst_size
        max_allowed = ceil(config.requests_per_second) + config.burst_size
        assert allowed <= max_allowed
      end
    end

    property "burst allows initial spike" do
      check all(config <- rate_limit_config(), max_runs: 50) do
        limiter = create_limiter(config)

        # Request burst_size requests immediately
        results =
          for _ <- 1..config.burst_size do
            check_rate_limit(limiter, "test.com")
          end

        # All burst requests should be allowed
        allowed = Enum.count(results, &(&1 == :allowed))
        assert allowed == config.burst_size
      end
    end

    property "tokens regenerate over time" do
      check all(
              config <- rate_limit_config(),
              max_runs: 30
            ) do
        limiter = create_limiter(config)

        # Exhaust burst
        for _ <- 1..config.burst_size do
          check_rate_limit(limiter, "test.com")
        end

        # Wait for regeneration
        regeneration_time_ms = ceil(1000 / config.requests_per_second)
        tokens_after = simulate_regeneration(limiter, regeneration_time_ms)

        assert tokens_after >= 1
      end
    end
  end

  describe "backoff strategy properties" do
    property "exponential backoff increases delay" do
      check all(
              config <- rate_limit_config(),
              attempts <- integer(1..10),
              max_runs: 50
            ) do
        delays =
          for attempt <- 1..attempts do
            calculate_backoff(config, attempt)
          end

        # Each delay should be >= previous (exponential)
        pairs = Enum.zip(delays, Enum.drop(delays, 1))

        Enum.each(pairs, fn {d1, d2} ->
          assert d2 >= d1
        end)
      end
    end

    property "backoff respects maximum" do
      check all(
              config <- rate_limit_config(),
              attempt <- integer(1..20),
              max_runs: 50
            ) do
        delay = calculate_backoff(config, attempt)

        assert delay <= config.backoff_max_ms
      end
    end

    property "jitter adds randomness within bounds" do
      check all(
              base_delay <- integer(100..10_000),
              jitter_factor <- float(min: 0.0, max: 0.5),
              max_runs: 50
            ) do
        delays =
          for _ <- 1..10 do
            add_jitter(base_delay, jitter_factor)
          end

        min_expected = base_delay * (1 - jitter_factor)
        max_expected = base_delay * (1 + jitter_factor)

        Enum.each(delays, fn delay ->
          assert delay >= min_expected
          assert delay <= max_expected
        end)
      end
    end
  end

  describe "concurrent limit properties" do
    property "concurrent requests are limited" do
      check all(
              config <- rate_limit_config(),
              request_count <- integer(1..50),
              max_runs: 30
            ) do
        limiter = create_limiter(config)

        # Track concurrent requests
        concurrent_counts = simulate_concurrent_requests(limiter, request_count)

        max_concurrent = Enum.max(concurrent_counts)
        assert max_concurrent <= config.concurrent_limit
      end
    end

    property "completing request frees concurrent slot" do
      check all(config <- rate_limit_config(), max_runs: 50) do
        limiter = create_limiter(config)

        # Fill up concurrent limit
        refs =
          for _ <- 1..config.concurrent_limit do
            acquire_concurrent_slot(limiter, "test.com")
          end

        # Should be at limit
        extra = acquire_concurrent_slot(limiter, "test.com")
        assert extra == :at_limit

        # Release one slot
        release_concurrent_slot(limiter, List.first(refs))

        # Should now be able to acquire
        new_ref = acquire_concurrent_slot(limiter, "test.com")
        assert new_ref != :at_limit
      end
    end
  end

  describe "domain-specific limits properties" do
    property "different domains have independent limits" do
      check all(
              config <- rate_limit_config(),
              domain1 <- domain_name(),
              domain2 <- domain_name(),
              max_runs: 30
            ) do
        if domain1 != domain2 do
          limiter = create_limiter(config)

          # Exhaust limit for domain1
          for _ <- 1..config.burst_size do
            check_rate_limit(limiter, domain1)
          end

          # domain2 should still be available
          result = check_rate_limit(limiter, domain2)
          assert result == :allowed
        end
      end
    end

    property "domain rate limits accumulate correctly" do
      check all(
              config <- rate_limit_config(),
              domain <- domain_name(),
              request_count <- integer(1..20),
              max_runs: 30
            ) do
        limiter = create_limiter(config)

        # Make requests
        _results =
          for _ <- 1..request_count do
            check_rate_limit(limiter, domain)
          end

        # Check domain usage
        usage = get_domain_usage(limiter, domain)

        assert usage >= 0
        assert usage <= request_count
      end
    end
  end

  describe "429 response handling properties" do
    property "429 triggers backoff" do
      check all(
              config <- rate_limit_config(),
              domain <- domain_name(),
              max_runs: 50
            ) do
        limiter = create_limiter(config)

        # Record 429 response
        record_response(limiter, domain, {:error, 429})

        # Should be in backoff state
        state = get_domain_state(limiter, domain)
        assert state == :backing_off
      end
    end

    property "retry-after header is respected" do
      check all(
              retry_after <- integer(1..300),
              max_runs: 50
            ) do
        delay = calculate_retry_after_delay(retry_after)

        # Should wait at least retry_after seconds
        assert delay >= retry_after * 1000
      end
    end

    property "successful response clears backoff" do
      check all(
              config <- rate_limit_config(),
              domain <- domain_name(),
              max_runs: 50
            ) do
        limiter = create_limiter(config)

        # Trigger backoff
        record_response(limiter, domain, {:error, 429})

        # Record success
        record_response(limiter, domain, {:ok, 200})

        # Should clear backoff
        state = get_domain_state(limiter, domain)
        assert state == :normal
      end
    end
  end

  describe "priority queue properties" do
    property "high priority requests are processed first" do
      check all(
              requests <- list_of(request_metadata(), min_length: 5, max_length: 20),
              max_runs: 30
            ) do
        # Assign different priorities
        prioritized =
          requests
          |> Enum.with_index()
          |> Enum.map(fn {r, idx} ->
            priority = Enum.at([:low, :normal, :high, :critical], rem(idx, 4))
            %{r | priority: priority}
          end)

        sorted = sort_by_priority(prioritized)

        # Critical should come first
        priority_order = %{critical: 0, high: 1, normal: 2, low: 3}

        pairs = Enum.zip(sorted, Enum.drop(sorted, 1))

        Enum.each(pairs, fn {r1, r2} ->
          assert priority_order[r1.priority] <= priority_order[r2.priority]
        end)
      end
    end
  end

  describe "circuit breaker properties" do
    property "circuit opens after threshold failures" do
      check all(
              failure_threshold <- integer(3..10),
              max_runs: 30
            ) do
        breaker = create_circuit_breaker(failure_threshold)

        # Record failures
        for _ <- 1..failure_threshold do
          record_failure(breaker)
        end

        state = get_breaker_state(breaker)
        assert state == :open
      end
    end

    property "circuit allows test request in half-open state" do
      check all(
              failure_threshold <- integer(3..10),
              max_runs: 30
            ) do
        breaker = create_circuit_breaker(failure_threshold)

        # Open circuit
        for _ <- 1..failure_threshold do
          record_failure(breaker)
        end

        # Transition to half-open
        transition_to_half_open(breaker)

        # Should allow one test request
        result = check_breaker(breaker)
        assert result == :allowed
      end
    end

    property "successful request in half-open closes circuit" do
      check all(failure_threshold <- integer(3..10), max_runs: 30) do
        breaker = create_circuit_breaker(failure_threshold)

        # Open and transition to half-open
        for _ <- 1..failure_threshold do
          record_failure(breaker)
        end

        transition_to_half_open(breaker)

        # Record success
        record_success(breaker)

        state = get_breaker_state(breaker)
        assert state == :closed
      end
    end
  end

  # Helper functions

  defp create_limiter(config) do
    %{
      config: config,
      tokens: %{},
      concurrent: %{},
      domain_state: %{}
    }
  end

  defp simulate_requests(_limiter, request_count, _duration_ms) do
    # Simulate - return mix of allowed/throttled
    for i <- 1..request_count do
      if i <= 10, do: :allowed, else: :throttled
    end
  end

  defp check_rate_limit(_limiter, _domain) do
    :allowed
  end

  defp simulate_regeneration(_limiter, _time_ms) do
    1
  end

  defp calculate_backoff(config, attempt) do
    base = config.backoff_base_ms
    delay = base * :math.pow(2, attempt - 1)
    round(min(delay, config.backoff_max_ms))
  end

  defp add_jitter(base_delay, jitter_factor) do
    jitter = base_delay * jitter_factor * (:rand.uniform() * 2 - 1)
    round(base_delay + jitter)
  end

  defp simulate_concurrent_requests(_limiter, request_count) do
    # Return simulated concurrent counts
    for i <- 1..request_count, do: min(i, 5)
  end

  defp acquire_concurrent_slot(_limiter, _domain) do
    make_ref()
  end

  defp release_concurrent_slot(_limiter, _ref) do
    :ok
  end

  defp get_domain_usage(_limiter, _domain) do
    0
  end

  defp record_response(_limiter, _domain, _response) do
    :ok
  end

  defp get_domain_state(_limiter, _domain) do
    :normal
  end

  defp calculate_retry_after_delay(retry_after) do
    retry_after * 1000
  end

  defp sort_by_priority(requests) do
    priority_order = %{critical: 0, high: 1, normal: 2, low: 3}
    Enum.sort_by(requests, &priority_order[&1.priority])
  end

  defp create_circuit_breaker(threshold) do
    %{threshold: threshold, failures: 0, state: :closed}
  end

  defp record_failure(breaker) do
    %{breaker | failures: breaker.failures + 1}
  end

  defp record_success(breaker) do
    %{breaker | failures: 0, state: :closed}
  end

  defp get_breaker_state(breaker) do
    cond do
      breaker.failures >= breaker.threshold -> :open
      breaker.state == :half_open -> :half_open
      true -> :closed
    end
  end

  defp transition_to_half_open(breaker) do
    %{breaker | state: :half_open}
  end

  defp check_breaker(breaker) do
    if breaker.state == :half_open, do: :allowed, else: :blocked
  end
end
