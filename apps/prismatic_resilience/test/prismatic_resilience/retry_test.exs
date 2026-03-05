defmodule PrismaticResilience.RetryTest do
  use ExUnit.Case, async: true

  alias PrismaticResilience.Retry

  describe "with_retry/2" do
    test "returns result on first success" do
      assert {:ok, 42} = Retry.with_retry(fn -> {:ok, 42} end)
    end

    test "wraps non-tagged return values" do
      assert {:ok, "hello"} = Retry.with_retry(fn -> "hello" end)
    end

    test "retries on failure and succeeds" do
      counter = :counters.new(1, [:atomics])

      fun = fn ->
        count = :counters.get(counter, 1)
        :counters.add(counter, 1, 1)

        if count < 2 do
          {:error, :temporary}
        else
          {:ok, :recovered}
        end
      end

      assert {:ok, :recovered} =
               Retry.with_retry(fun, max_attempts: 5, base_delay: 1, jitter: false)
    end

    test "returns error after exhausting attempts" do
      assert {:error, :permanent} =
               Retry.with_retry(
                 fn -> {:error, :permanent} end,
                 max_attempts: 3,
                 base_delay: 1,
                 jitter: false
               )
    end

    test "respects retryable filter" do
      counter = :counters.new(1, [:atomics])

      fun = fn ->
        :counters.add(counter, 1, 1)
        {:error, :not_retryable}
      end

      assert {:error, :not_retryable} =
               Retry.with_retry(
                 fun,
                 max_attempts: 5,
                 base_delay: 1,
                 retryable: fn reason -> reason != :not_retryable end
               )

      # Should have only been called once
      assert :counters.get(counter, 1) == 1
    end

    test "handles exceptions" do
      counter = :counters.new(1, [:atomics])

      fun = fn ->
        count = :counters.get(counter, 1)
        :counters.add(counter, 1, 1)

        if count < 1 do
          raise "boom"
        else
          {:ok, :recovered}
        end
      end

      assert {:ok, :recovered} =
               Retry.with_retry(fun, max_attempts: 3, base_delay: 1, jitter: false)
    end

    test "handles :ok and :error atoms" do
      assert {:ok, :ok} = Retry.with_retry(fn -> :ok end)
      assert {:error, :error} = Retry.with_retry(fn -> :error end, max_attempts: 1)
    end
  end

  describe "calculate_delay/2" do
    test "exponential backoff" do
      config = %{backoff: :exponential, base_delay: 100, max_delay: 10_000, jitter: false}

      assert Retry.calculate_delay(config, 1) == 100
      assert Retry.calculate_delay(config, 2) == 200
      assert Retry.calculate_delay(config, 3) == 400
      assert Retry.calculate_delay(config, 4) == 800
    end

    test "linear backoff" do
      config = %{backoff: :linear, base_delay: 100, max_delay: 10_000, jitter: false}

      assert Retry.calculate_delay(config, 1) == 100
      assert Retry.calculate_delay(config, 2) == 200
      assert Retry.calculate_delay(config, 3) == 300
    end

    test "constant backoff" do
      config = %{backoff: :constant, base_delay: 500, max_delay: 10_000, jitter: false}

      assert Retry.calculate_delay(config, 1) == 500
      assert Retry.calculate_delay(config, 2) == 500
      assert Retry.calculate_delay(config, 5) == 500
    end

    test "respects max_delay cap" do
      config = %{backoff: :exponential, base_delay: 1000, max_delay: 5000, jitter: false}

      assert Retry.calculate_delay(config, 1) == 1000
      assert Retry.calculate_delay(config, 2) == 2000
      assert Retry.calculate_delay(config, 3) == 4000
      assert Retry.calculate_delay(config, 4) == 5000
      assert Retry.calculate_delay(config, 10) == 5000
    end

    test "jitter produces value within range" do
      config = %{backoff: :constant, base_delay: 1000, max_delay: 10_000, jitter: true}

      delays = for _ <- 1..100, do: Retry.calculate_delay(config, 1)

      assert Enum.all?(delays, &(&1 >= 1 and &1 <= 1000))
      # With 100 samples, we should see some variation
      assert Enum.uniq(delays) |> length() > 1
    end
  end
end
