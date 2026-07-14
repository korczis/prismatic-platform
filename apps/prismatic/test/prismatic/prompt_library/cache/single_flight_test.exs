defmodule Prismatic.PromptLibrary.Cache.SingleFlightTest do
  use ExUnit.Case, async: false

  alias Prismatic.PromptLibrary.Cache.SingleFlight

  setup do
    start_supervised!(SingleFlight)
    :ok
  end

  describe "single-flight dedup (the core guarantee)" do
    test "N concurrent calls with the same key execute fun EXACTLY ONCE" do
      counter = :counters.new(1, [])
      n = 20

      tasks =
        for _ <- 1..n do
          Task.async(fn ->
            SingleFlight.run("same-key", fn ->
              # Sleep long enough that all N callers overlap and register as
              # waiters before the leader completes — proving true dedup, not
              # merely eventual consistency.
              Process.sleep(100)
              :counters.add(counter, 1, 1)
              {:ok, :computed}
            end)
          end)
        end

      results = Task.await_many(tasks, 5_000)

      # fun ran exactly once...
      assert :counters.get(counter, 1) == 1
      # ...and every caller got the same result.
      assert Enum.all?(results, &(&1 == {:ok, :computed}))
    end
  end

  describe "independence across keys" do
    test "different keys run concurrently without blocking each other" do
      sleep_ms = 200
      n = 5

      started = System.monotonic_time(:millisecond)

      tasks =
        for i <- 1..n do
          Task.async(fn ->
            SingleFlight.run("key-#{i}", fn ->
              Process.sleep(sleep_ms)
              {:ok, i}
            end)
          end)
        end

      results = Task.await_many(tasks, 5_000)
      elapsed = System.monotonic_time(:millisecond) - started

      assert Enum.sort(results) == Enum.sort(for i <- 1..n, do: {:ok, i})
      # Concurrent, not serialised: total time is ~one fun duration, well under
      # N × sleep_ms (which would be #{n * sleep_ms}ms).
      assert elapsed < sleep_ms * n,
             "expected concurrent execution (~#{sleep_ms}ms), took #{elapsed}ms"
    end
  end

  describe "error propagation" do
    test "an {:error, reason} from fun is delivered to all waiters" do
      counter = :counters.new(1, [])
      n = 10

      tasks =
        for _ <- 1..n do
          Task.async(fn ->
            SingleFlight.run("error-key", fn ->
              Process.sleep(80)
              :counters.add(counter, 1, 1)
              {:error, :boom}
            end)
          end)
        end

      results = Task.await_many(tasks, 5_000)

      assert :counters.get(counter, 1) == 1
      assert Enum.all?(results, &(&1 == {:error, :boom}))
    end
  end

  describe "crash safety" do
    test "a raising fun yields a clean {:error, _} to all callers (no hang)" do
      n = 10

      tasks =
        for _ <- 1..n do
          Task.async(fn ->
            SingleFlight.run(
              "crash-key",
              fn ->
                Process.sleep(80)
                raise "kaboom"
              end,
              timeout_ms: 2_000
            )
          end)
        end

      results = Task.await_many(tasks, 5_000)

      assert length(results) == n

      assert Enum.all?(results, fn
               {:error, _} -> true
               _ -> false
             end)
    end
  end

  describe "sequential re-execution" do
    test "once nothing is in-flight, the next call executes fresh" do
      counter = :counters.new(1, [])

      run = fn ->
        SingleFlight.run("seq-key", fn ->
          :counters.add(counter, 1, 1)
          {:ok, :done}
        end)
      end

      assert {:ok, :done} = run.()
      assert {:ok, :done} = run.()

      # Two NON-overlapping calls both execute — single-flight only coalesces
      # concurrent calls, it is not a cache.
      assert :counters.get(counter, 1) == 2
    end
  end

  describe "graceful degradation" do
    test "run/3 executes fun directly when the coordinator is not running" do
      counter = :counters.new(1, [])

      result =
        SingleFlight.run(
          "no-coordinator",
          fn ->
            :counters.add(counter, 1, 1)
            {:ok, :direct}
          end,
          name: :nonexistent_single_flight_coordinator
        )

      assert result == {:ok, :direct}
      assert :counters.get(counter, 1) == 1
    end
  end
end
