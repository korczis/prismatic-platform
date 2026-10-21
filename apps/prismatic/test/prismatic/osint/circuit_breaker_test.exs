defmodule Prismatic.OSINT.CircuitBreakerTest do
  @moduledoc """
  Tests for Prismatic.OSINT.CircuitBreaker: the closed, open and half-open
  transitions, manual open/reset, and failure accounting.

  Every test uses its own unknown source name, so it gets the "default"
  configuration (failure_threshold 5, timeout 60 s, one half-open call) and
  never touches the state of a configured source.
  """

  # async: false: the breaker is a named singleton that owns a named ETS table.
  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CircuitBreaker

  @table_name :osint_circuit_breakers
  @default_threshold 5

  setup do
    pid =
      case GenServer.whereis(CircuitBreaker) do
        nil -> start_supervised!(CircuitBreaker)
        existing -> existing
      end

    source = "test_source_#{System.unique_integer([:positive])}"
    on_exit(fn -> safe_delete(source) end)

    %{pid: pid, source: source}
  end

  describe "closed circuit" do
    test "returns the function result and keeps the circuit closed", %{source: source} do
      assert {:ok, :data} = CircuitBreaker.call(source, fn -> {:ok, :data} end)

      assert %{state: :closed, failures: 0, source: ^source} = CircuitBreaker.get_status(source)
    end

    test "an unknown source gets the default configuration", %{source: source} do
      status = CircuitBreaker.get_status(source)

      assert status.state == :closed
      assert status.config.failure_threshold == @default_threshold
      assert status.config.half_open_max_calls == 1
    end

    test "a raised error is returned and counted, not propagated", %{source: source} do
      assert {:error, %RuntimeError{message: "boom"}} =
               CircuitBreaker.call(source, fn -> raise "boom" end)

      assert %{state: :closed, failures: 1} = CircuitBreaker.get_status(source)
    end

    test "an exit is returned and counted", %{source: source} do
      assert {:error, {:exit, :went_away}} =
               CircuitBreaker.call(source, fn -> exit(:went_away) end)

      assert %{state: :closed, failures: 1} = CircuitBreaker.get_status(source)
    end

    test "a success resets the failure counter", %{source: source} do
      fail(source, 2)
      assert %{failures: 2} = CircuitBreaker.get_status(source)

      assert :ok = CircuitBreaker.call(source, fn -> :ok end)
      assert %{state: :closed, failures: 0} = CircuitBreaker.get_status(source)
    end
  end

  describe "opening" do
    test "opens after the threshold and then blocks without calling", %{source: source} do
      fail(source, @default_threshold - 1)
      assert %{state: :closed, failures: 4} = CircuitBreaker.get_status(source)

      fail(source, 1)
      assert %{state: :open, failures: @default_threshold} = CircuitBreaker.get_status(source)

      test_pid = self()

      assert {:error, :circuit_open} =
               CircuitBreaker.call(source, fn -> send(test_pid, :called) end)

      refute_received :called
    end

    test "open/1 blocks calls and reset/1 closes the circuit again", %{source: source} do
      assert :ok = CircuitBreaker.open(source)
      assert %{state: :open} = CircuitBreaker.get_status(source)
      assert {:error, :circuit_open} = CircuitBreaker.call(source, fn -> :ok end)

      assert :ok = CircuitBreaker.reset(source)

      assert %{state: :closed, failures: 0, last_failure_time: nil} =
               CircuitBreaker.get_status(source)

      assert :ok = CircuitBreaker.call(source, fn -> :ok end)
    end

    test "list_all/0 reports the source with its state", %{source: source} do
      :ok = CircuitBreaker.open(source)

      assert Enum.any?(CircuitBreaker.list_all(), fn entry ->
               entry.source == source and entry.state == :open
             end)
    end
  end

  describe "half-open recovery" do
    test "a successful test call closes the circuit", %{pid: pid, source: source} do
      open_past_timeout(source)
      run_check(pid)
      assert %{state: :half_open, half_open_calls: 0} = CircuitBreaker.get_status(source)

      assert {:ok, :recovered} = CircuitBreaker.call(source, fn -> {:ok, :recovered} end)

      assert %{state: :closed, failures: 0, half_open_calls: 0} =
               CircuitBreaker.get_status(source)
    end

    test "a failed test call reopens the circuit", %{pid: pid, source: source} do
      open_past_timeout(source)
      run_check(pid)

      assert {:error, %RuntimeError{}} = CircuitBreaker.call(source, fn -> raise "still down" end)
      assert %{state: :open, half_open_calls: 0} = CircuitBreaker.get_status(source)
    end

    test "admits only half_open_max_calls test calls", %{pid: pid, source: source} do
      open_past_timeout(source)
      run_check(pid)

      # Mark the single allowed test call as already in flight.
      status = CircuitBreaker.get_status(source)
      :ets.insert(@table_name, {source, %{Map.delete(status, :source) | half_open_calls: 1}})

      assert {:error, :circuit_open} = CircuitBreaker.call(source, fn -> :ok end)
    end

    test "a circuit opened within the timeout stays open", %{pid: pid, source: source} do
      :ok = CircuitBreaker.open(source)
      run_check(pid)

      assert %{state: :open} = CircuitBreaker.get_status(source)
    end
  end

  # Drives `count` failing calls through the breaker.
  defp fail(source, count) do
    Enum.each(1..count//1, fn _ ->
      {:error, _} = CircuitBreaker.call(source, fn -> raise "failure" end)
    end)
  end

  # Opens the circuit with a last failure older than the default timeout. The
  # table is :public, so the test can backdate it instead of sleeping 60 s.
  defp open_past_timeout(source) do
    :ok = CircuitBreaker.open(source)
    status = CircuitBreaker.get_status(source)
    backdated = System.monotonic_time(:millisecond) - status.config.timeout_ms - 1

    :ets.insert(
      @table_name,
      {source, %{Map.delete(status, :source) | last_failure_time: backdated}}
    )
  end

  # Runs the periodic half-open check now and waits until it was handled.
  defp run_check(pid) do
    send(pid, :check_circuits)
    _state = :sys.get_state(pid)
    :ok
  end

  defp safe_delete(source) do
    if :ets.whereis(@table_name) != :undefined do
      :ets.delete(@table_name, source)
    end
  end
end
