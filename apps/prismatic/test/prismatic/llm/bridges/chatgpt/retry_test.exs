defmodule Prismatic.LLM.Bridges.ChatGPT.RetryTest do
  @moduledoc """
  Test suite for ChatGPT Retry module.
  """

  use ExUnit.Case, async: true

  alias Prismatic.LLM.Bridges.ChatGPT.Retry

  describe "with_retry/2" do
    test "returns success immediately on first try" do
      attempts = :counters.new(1, [:atomics])

      result =
        Retry.with_retry(fn ->
          :counters.add(attempts, 1, 1)
          {:ok, "success"}
        end)

      assert result == {:ok, "success"}
      assert :counters.get(attempts, 1) == 1
    end

    test "retries on retryable errors" do
      attempts = :counters.new(1, [:atomics])

      result =
        Retry.with_retry(
          fn ->
            count = :counters.get(attempts, 1)
            :counters.add(attempts, 1, 1)

            if count < 2 do
              {:error, :timeout}
            else
              {:ok, "success after retry"}
            end
          end,
          max_attempts: 3,
          initial_delay_ms: 1
        )

      assert result == {:ok, "success after retry"}
      assert :counters.get(attempts, 1) == 3
    end

    test "fails after max attempts" do
      attempts = :counters.new(1, [:atomics])

      result =
        Retry.with_retry(
          fn ->
            :counters.add(attempts, 1, 1)
            {:error, :timeout}
          end,
          max_attempts: 3,
          initial_delay_ms: 1
        )

      assert {:error, {:error, :timeout}, attempts: 3} = result
      assert :counters.get(attempts, 1) == 3
    end

    test "does not retry non-retryable errors" do
      attempts = :counters.new(1, [:atomics])

      result =
        Retry.with_retry(
          fn ->
            :counters.add(attempts, 1, 1)
            {:error, :invalid_api_key}
          end,
          max_attempts: 3,
          initial_delay_ms: 1
        )

      assert {:error, {:error, :invalid_api_key}, attempts: 1} = result
      assert :counters.get(attempts, 1) == 1
    end

    test "calls on_retry callback" do
      callback_data = :ets.new(:callback_data, [:set, :public])
      :ets.insert(callback_data, {:calls, []})

      attempts = :counters.new(1, [:atomics])

      Retry.with_retry(
        fn ->
          count = :counters.get(attempts, 1)
          :counters.add(attempts, 1, 1)

          if count < 2 do
            {:error, :timeout}
          else
            {:ok, "success"}
          end
        end,
        max_attempts: 3,
        initial_delay_ms: 1,
        on_retry: fn attempt, reason, delay ->
          [{:calls, calls}] = :ets.lookup(callback_data, :calls)
          :ets.insert(callback_data, {:calls, [{attempt, reason, delay} | calls]})
        end
      )

      [{:calls, calls}] = :ets.lookup(callback_data, :calls)
      :ets.delete(callback_data)

      assert length(calls) == 2
    end

    test "uses custom error classifier" do
      attempts = :counters.new(1, [:atomics])

      result =
        Retry.with_retry(
          fn ->
            :counters.add(attempts, 1, 1)
            {:error, :custom_retryable}
          end,
          max_attempts: 3,
          initial_delay_ms: 1,
          classify_error: fn
            {:error, :custom_retryable} -> {:retry, :custom}
            _ -> :no_retry
          end
        )

      assert {:error, _, attempts: 3} = result
      assert :counters.get(attempts, 1) == 3
    end

    test "handles exceptions as retryable" do
      attempts = :counters.new(1, [:atomics])

      result =
        Retry.with_retry(
          fn ->
            count = :counters.get(attempts, 1)
            :counters.add(attempts, 1, 1)

            if count < 2 do
              raise "simulated error"
            else
              {:ok, "recovered"}
            end
          end,
          max_attempts: 3,
          initial_delay_ms: 1
        )

      assert {:ok, "recovered"} = result
      assert :counters.get(attempts, 1) == 3
    end
  end

  describe "classify_error/1" do
    test "classifies rate limit errors as retryable" do
      assert {:retry, :rate_limit} = Retry.classify_error({:error, :rate_limit})

      assert {:retry, :rate_limit, 60_000} =
               Retry.classify_error({:error, :rate_limit, %{retry_after: 60}})
    end

    test "classifies timeout errors as retryable" do
      assert {:retry, :timeout} = Retry.classify_error({:error, :timeout})
      assert {:retry, :timeout} = Retry.classify_error({:error, {:timeout, :some_detail}})
    end

    test "classifies server errors as retryable" do
      assert {:retry, :server_error} = Retry.classify_error({:error, :server_error})

      assert {:retry, :server_error} =
               Retry.classify_error({:error, {:server_error, 500, "body"}})

      assert {:retry, :server_error} =
               Retry.classify_error({:error, {:api_error, 502, "bad gateway"}})
    end

    test "classifies connection errors as retryable" do
      assert {:retry, :connection_error} = Retry.classify_error({:error, :connection_error})
      assert {:retry, :connection_closed} = Retry.classify_error({:error, :closed})
      assert {:retry, :connection_error} = Retry.classify_error({:error, :econnrefused})

      assert {:retry, :connection_error} =
               Retry.classify_error({:error, {:network_error, :econnrefused}})
    end

    test "classifies API key errors as non-retryable" do
      assert :no_retry = Retry.classify_error({:error, :invalid_api_key})
      assert :no_retry = Retry.classify_error({:error, :missing_api_key})
    end

    test "classifies content filter as non-retryable" do
      assert :no_retry = Retry.classify_error({:error, :content_filter})
    end

    test "classifies 4xx errors as non-retryable" do
      assert :no_retry = Retry.classify_error({:error, {:api_error, 400, "bad request"}})
      assert :no_retry = Retry.classify_error({:error, {:api_error, 401, "unauthorized"}})
      assert :no_retry = Retry.classify_error({:error, {:api_error, 403, "forbidden"}})
      assert :no_retry = Retry.classify_error({:error, {:api_error, 404, "not found"}})
    end

    test "classifies unknown errors as retryable" do
      assert {:retry, :unknown} = Retry.classify_error({:error, :something_weird})
    end
  end

  describe "calculate_delay/2" do
    test "uses exponential backoff" do
      # Default: initial=1000, multiplier=2.0
      delay1 = Retry.calculate_delay(1)
      delay2 = Retry.calculate_delay(2)
      delay3 = Retry.calculate_delay(3)

      # With jitter, delays should be approximately:
      # attempt 1: ~1000ms (1000 * 2^0)
      # attempt 2: ~2000ms (1000 * 2^1)
      # attempt 3: ~4000ms (1000 * 2^2)

      assert delay1 >= 750 and delay1 <= 1250
      assert delay2 >= 1500 and delay2 <= 2500
      assert delay3 >= 3000 and delay3 <= 5000
    end

    test "respects max delay" do
      delay = Retry.calculate_delay(20, max_delay_ms: 5000)

      # 5000 + 25% jitter max
      assert delay <= 6250
    end

    test "uses custom parameters" do
      delay =
        Retry.calculate_delay(1,
          initial_delay_ms: 100,
          multiplier: 1.5,
          jitter_factor: 0
        )

      assert delay == 100
    end

    test "adds jitter" do
      delays =
        for _ <- 1..10 do
          Retry.calculate_delay(1,
            initial_delay_ms: 1000,
            jitter_factor: 0.25
          )
        end

      # With jitter, not all delays should be identical
      unique_delays = Enum.uniq(delays)
      assert length(unique_delays) > 1
    end
  end

  describe "parse_retry_after/1" do
    test "parses integer seconds" do
      assert {:ok, 60_000} = Retry.parse_retry_after(60)
    end

    test "parses string seconds" do
      assert {:ok, 30_000} = Retry.parse_retry_after("30")
    end

    test "returns error for invalid format" do
      assert {:error, :invalid_format} = Retry.parse_retry_after("invalid")
    end
  end
end
