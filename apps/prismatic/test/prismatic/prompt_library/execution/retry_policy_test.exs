defmodule Prismatic.PromptLibrary.Execution.RetryPolicyTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.Execution.RetryPolicy

  describe "backoff_ms/2 (no jitter)" do
    test "grows exponentially from the base" do
      policy = %RetryPolicy{base_backoff_ms: 100, max_backoff_ms: 100_000, jitter: false}

      assert RetryPolicy.backoff_ms(policy, 1) == 100
      assert RetryPolicy.backoff_ms(policy, 2) == 200
      assert RetryPolicy.backoff_ms(policy, 3) == 400
      assert RetryPolicy.backoff_ms(policy, 4) == 800
    end

    test "is monotonically non-decreasing across attempts" do
      policy = %RetryPolicy{base_backoff_ms: 50, max_backoff_ms: 5_000, jitter: false}

      values = Enum.map(1..10, &RetryPolicy.backoff_ms(policy, &1))

      assert values == Enum.sort(values)
    end

    test "is capped at max_backoff_ms" do
      policy = %RetryPolicy{base_backoff_ms: 100, max_backoff_ms: 5_000, jitter: false}

      # Large attempt numbers must not overflow or exceed the cap.
      assert RetryPolicy.backoff_ms(policy, 20) == 5_000
      assert RetryPolicy.backoff_ms(policy, 100) == 5_000
    end

    test "a zero base yields zero backoff (fast-path for tests)" do
      policy = %RetryPolicy{base_backoff_ms: 0, max_backoff_ms: 0, jitter: false}

      assert RetryPolicy.backoff_ms(policy, 1) == 0
      assert RetryPolicy.backoff_ms(policy, 5) == 0
    end
  end

  describe "backoff_ms/2 (with jitter)" do
    test "stays within [capped, max_backoff_ms] bounds over many samples" do
      policy = %RetryPolicy{base_backoff_ms: 100, max_backoff_ms: 5_000, jitter: true}

      for attempt <- 1..8, _ <- 1..200 do
        capped = min(100 * Integer.pow(2, attempt - 1), 5_000)
        value = RetryPolicy.backoff_ms(policy, attempt)

        assert value >= capped,
               "attempt #{attempt}: #{value} should be >= capped #{capped}"

        assert value <= 5_000,
               "attempt #{attempt}: #{value} should never exceed max_backoff_ms"
      end
    end
  end

  describe "retryable_error?/1" do
    test "classifies each of the 4 retryable codes as true" do
      for code <- [:rate_limited, :request_timeout, :provider_unavailable, :provider_error] do
        assert RetryPolicy.retryable_error?(Error.new(code)),
               "#{inspect(code)} should be retryable"
      end
    end

    test "classifies deterministic-failure codes as false" do
      non_retryable = [
        :response_validation_error,
        :output_contract_error,
        :invalid_request,
        :provider_not_configured,
        :model_not_available,
        :response_parse_error
      ]

      for code <- non_retryable do
        refute RetryPolicy.retryable_error?(Error.new(code)),
               "#{inspect(code)} should NOT be retryable"
      end
    end

    test "exhaustively returns a boolean for every code in the closed set" do
      for code <- Error.codes() do
        result = RetryPolicy.retryable_error?(Error.new(code))
        assert is_boolean(result)
        assert result == code in RetryPolicy.retryable_codes()
      end
    end
  end
end
