defmodule Prismatic.Test.OrchestratorCaseTest do
  @moduledoc """
  Tests for OrchestratorCase test support utilities.

  Verifies Process.sleep elimination (PLAT-4001) and async coordination patterns.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Test.OrchestratorCase

  # Test GenServer for state waiting
  defmodule TestServer do
    use GenServer

    def start_link(initial_state) do
      GenServer.start_link(__MODULE__, initial_state)
    end

    def init(state), do: {:ok, %{status: state, counter: 0}}

    def update_status(pid, new_status) do
      GenServer.cast(pid, {:update_status, new_status})
    end

    def handle_cast({:update_status, new_status}, state) do
      {:noreply, %{state | status: new_status}}
    end
  end

  describe "wait_for_state/3 - async implementation (PLAT-4001)" do
    test "successfully waits for state change without Process.sleep" do
      {:ok, pid} = TestServer.start_link(:idle)

      # Schedule state change after 200ms
      spawn(fn ->
        Process.sleep(200)
        TestServer.update_status(pid, :running)
      end)

      # Measure wait time
      {time_micros, result} =
        :timer.tc(fn ->
          OrchestratorCase.wait_for_state(
            pid,
            fn state -> state.status == :running end,
            poll_interval: 50,
            timeout: 5_000
          )
        end)

      # Verify success
      assert {:ok, state} = result
      assert state.status == :running

      # Verify timing is close to actual state change time
      time_ms = time_micros / 1000
      # Should be ~200ms (state change time) + minimal overhead
      # Allow for some variance in test execution
      assert time_ms >= 200.0
      assert time_ms < 350.0, "Expected ~200ms, got #{time_ms}ms - too much overhead"
    end

    test "returns timeout error when condition never met" do
      {:ok, pid} = TestServer.start_link(:idle)

      {time_micros, result} =
        :timer.tc(fn ->
          OrchestratorCase.wait_for_state(
            pid,
            fn state -> state.status == :never_reached end,
            poll_interval: 50,
            timeout: 300
          )
        end)

      assert {:error, :timeout} = result

      # Verify timeout is respected
      time_ms = time_micros / 1000
      assert time_ms >= 300.0
      assert time_ms < 400.0, "Timeout should be ~300ms, got #{time_ms}ms"
    end

    test "returns process_not_available when process dies" do
      {:ok, pid} = TestServer.start_link(:idle)

      # Trap exits to prevent test from crashing
      Process.flag(:trap_exit, true)

      # Kill the process
      Process.exit(pid, :kill)
      Process.sleep(10)

      result =
        OrchestratorCase.wait_for_state(
          pid,
          fn state -> state.status == :running end,
          poll_interval: 50,
          timeout: 1_000
        )

      assert {:error, :process_not_available} = result
    end

    test "immediately returns when condition already met" do
      {:ok, pid} = TestServer.start_link(:running)

      {time_micros, result} =
        :timer.tc(fn ->
          OrchestratorCase.wait_for_state(
            pid,
            fn state -> state.status == :running end,
            poll_interval: 50,
            timeout: 5_000
          )
        end)

      assert {:ok, state} = result
      assert state.status == :running

      # Should return almost immediately (< 10ms)
      time_ms = time_micros / 1000
      assert time_ms < 10.0, "Should return immediately, took #{time_ms}ms"
    end

    test "handles multiple rapid state changes" do
      {:ok, pid} = TestServer.start_link(:idle)

      # Schedule multiple state changes
      spawn(fn ->
        Process.sleep(50)
        TestServer.update_status(pid, :starting)
        Process.sleep(50)
        TestServer.update_status(pid, :running)
        Process.sleep(50)
        TestServer.update_status(pid, :completed)
      end)

      # Wait for final state
      result =
        OrchestratorCase.wait_for_state(
          pid,
          fn state -> state.status == :completed end,
          poll_interval: 30,
          timeout: 5_000
        )

      assert {:ok, state} = result
      assert state.status == :completed
    end
  end

  describe "performance comparison (PLAT-4001 validation)" do
    test "async implementation has minimal overhead compared to state change time" do
      {:ok, pid} = TestServer.start_link(:idle)

      state_change_delay = 500

      # Schedule state change
      spawn(fn ->
        Process.sleep(state_change_delay)
        TestServer.update_status(pid, :completed)
      end)

      # Measure wait time
      {time_micros, result} =
        :timer.tc(fn ->
          OrchestratorCase.wait_for_state(
            pid,
            fn state -> state.status == :completed end,
            poll_interval: 50,
            timeout: 5_000
          )
        end)

      assert {:ok, _state} = result

      time_ms = time_micros / 1000
      overhead_ms = time_ms - state_change_delay

      # Overhead should be minimal (< 20% of state change time)
      max_acceptable_overhead = state_change_delay * 0.2

      assert overhead_ms < max_acceptable_overhead,
             """
             Performance regression detected:
             State change time: #{state_change_delay}ms
             Actual wait time: #{time_ms}ms
             Overhead: #{overhead_ms}ms (#{Float.round(overhead_ms / state_change_delay * 100, 1)}%)
             Max acceptable: #{max_acceptable_overhead}ms (20%)

             Expected: 40-80% performance improvement from Process.sleep elimination
             """
    end
  end

  describe "measure/1" do
    test "measures execution time accurately" do
      {duration_ms, result} =
        OrchestratorCase.measure(fn ->
          Process.sleep(100)
          :test_result
        end)

      assert result == :test_result
      assert duration_ms >= 100.0
      assert duration_ms < 150.0
    end
  end

  describe "test_id/1" do
    test "generates unique test IDs" do
      id1 = OrchestratorCase.test_id("test")
      id2 = OrchestratorCase.test_id("test")

      assert id1 != id2
      assert String.starts_with?(id1, "test-")
      assert String.starts_with?(id2, "test-")
    end
  end

  describe "assert_performance_metrics/2" do
    test "passes when metrics meet expectations" do
      metrics = %{
        mean: 50.0,
        p95: 75.0,
        throughput: 20.0
      }

      assert OrchestratorCase.assert_performance_metrics(metrics,
               mean: [:<, 100],
               p95: [:<, 100],
               throughput: [:>, 10]
             ) == :ok
    end

    test "fails when metrics don't meet expectations" do
      metrics = %{
        mean: 150.0,
        p95: 200.0,
        throughput: 5.0
      }

      assert_raise ExUnit.AssertionError, fn ->
        OrchestratorCase.assert_performance_metrics(metrics,
          mean: [:<, 100],
          p95: [:<, 100],
          throughput: [:>, 10]
        )
      end
    end
  end
end
