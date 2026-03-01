defmodule PrismaticResilience do
  @moduledoc """
  Unified resilience library for the Prismatic Platform.

  Provides standardized circuit breaker, rate limiting, and retry patterns
  that consolidate 50+ ad-hoc implementations across the platform.

  ## Circuit Breaker

      {:ok, _pid} = PrismaticResilience.CircuitBreaker.start_link(
        name: :external_api,
        threshold: 5,
        reset_timeout: 30_000
      )

      case PrismaticResilience.CircuitBreaker.call(:external_api, fn ->
        HTTPClient.get("https://api.example.com/data")
      end) do
        {:ok, response} -> handle_response(response)
        {:error, :circuit_open} -> handle_degraded()
        {:error, reason} -> handle_error(reason)
      end

  ## Rate Limiter

      {:ok, _pid} = PrismaticResilience.RateLimiter.start_link(
        name: :api_limiter,
        algorithm: :token_bucket,
        max_tokens: 100,
        refill_rate: 10,
        refill_interval: 1_000
      )

      case PrismaticResilience.RateLimiter.check(:api_limiter, "user:123") do
        :ok -> proceed()
        {:error, :rate_limited, retry_after_ms} -> reject(retry_after_ms)
      end

  ## Retry

      PrismaticResilience.Retry.with_retry(
        fn -> flaky_operation() end,
        max_attempts: 3,
        backoff: :exponential,
        base_delay: 100
      )
  """

  @doc """
  Executes a function through a named circuit breaker.
  """
  @spec through_breaker(atom(), (-> term()), keyword()) ::
          {:ok, term()} | {:error, term()}
  def through_breaker(name, fun, opts \\ []) do
    PrismaticResilience.CircuitBreaker.call(name, fun, opts)
  end

  @doc """
  Checks rate limit for a key against a named limiter.
  """
  @spec check_rate(atom(), String.t(), keyword()) ::
          :ok | {:error, :rate_limited, non_neg_integer()}
  def check_rate(name, key, opts \\ []) do
    PrismaticResilience.RateLimiter.check(name, key, opts)
  end

  @doc """
  Executes a function with automatic retry on failure.
  """
  @spec with_retry((-> term()), keyword()) :: {:ok, term()} | {:error, term()}
  def with_retry(fun, opts \\ []) do
    PrismaticResilience.Retry.with_retry(fun, opts)
  end
end
