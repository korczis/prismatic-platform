defmodule PrismaticOsintSources.AresTestHelper do
  @moduledoc """
  Shared helper for integration tests that reach the live ARES service.

  Every ARES reader — the identity endpoint and each sub-register — draws on one
  `czech_ares` token bucket, because they all call the same upstream host. That
  sharing is deliberate: separate buckets would let a single logical lookup
  spend several requests' allowance while accounting for one.

  The consequence for tests is that a suite running several live lookups will
  exhaust the bucket and see `{:error, :rate_limited}`, which says the limiter
  works rather than that the code under test is broken.
  `with_ares_capacity/1` retries such a refusal after a pause, so a live
  assertion fails only when ARES actually answers wrongly.
  """

  @source "czech_ares"
  # The bucket holds 10 tokens and refills 2 per second, while these suites make
  # roughly twenty live calls. That is a mismatch between the throttle and the
  # test harness, not a defect in the adapters, so the helper waits it out. A
  # pause slightly longer than the refill interval means each attempt finds
  # capacity that the previous one did not consume.
  @max_attempts 12
  @retry_pause 1_000

  @doc """
  Runs `fun` once the shared ARES bucket has capacity, retrying it if the
  limiter refuses part-way through.

  Waiting for a single token is not enough on its own: an enriched
  `get_details/2` spends two — one on the identity document and one on the
  sub-register — so the second can still be refused after the first succeeded.
  Retrying the whole operation covers any number of internal calls without the
  helper needing to know how many there are.

  Only `{:error, :rate_limited}` is retried. Every other outcome, success or
  failure, is returned immediately, so a real defect still fails the test on the
  first attempt rather than being masked by repetition.
  """
  @spec with_ares_capacity((-> result)) :: result when result: term()
  def with_ares_capacity(fun) when is_function(fun, 0), do: attempt(fun, @max_attempts)

  defp attempt(fun, attempts_left) do
    # Deliberately *not* calling `wait_for_rate_limit/2` first: it polls
    # `check_rate_limit/1`, which consumes a token when it succeeds. Reserving a
    # token here and then letting the operation ask for its own made the
    # shortage worse rather than better. The operation does its own check; this
    # helper only gives the bucket time to refill between attempts.
    case fun.() do
      {:error, :rate_limited} when attempts_left > 1 ->
        retry(fun, attempts_left)

      # `get_details/2` degrades rather than failing: if the identity lookup
      # succeeds and the sub-register call is refused, it reports success and
      # records the reason instead of discarding the half it did obtain. That is
      # the right behaviour, but it means a limiter refusal can arrive inside an
      # {:ok, _}, where a plain error match would miss it.
      {:ok, %{registry_lookup_error: :rate_limited}} when attempts_left > 1 ->
        retry(fun, attempts_left)

      result ->
        result
    end
  end

  defp retry(fun, attempts_left) do
    Process.sleep(@retry_pause)
    attempt(fun, attempts_left - 1)
  end

  @doc "Name of the bucket every ARES reader shares."
  @spec source_name() :: String.t()
  def source_name, do: @source
end
