defmodule Prismatic.ErrorLedger.PatternTrackerTest do
  @moduledoc """
  Tests for ErrorLedger.PatternTracker - ETS-based error pattern tracking.
  """

  use ExUnit.Case, async: false

  alias Prismatic.ErrorLedger.PatternTracker

  setup do
    # Ensure PatternTracker is running (may be started by ApplicationSupervisor)
    case GenServer.whereis(PatternTracker) do
      nil ->
        {:ok, pid} = PatternTracker.start_link([])
        on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

      _pid ->
        # Already running - clear ETS table for test isolation
        try do
          :ets.delete_all_objects(:error_pattern_tracker)
        rescue
          ArgumentError -> :ok
        end
    end

    :ok
  end

  describe "start_link/1" do
    test "starts the pattern tracker" do
      assert Process.whereis(PatternTracker) != nil
    end
  end

  describe "list_patterns/0" do
    test "returns empty list when no patterns tracked" do
      assert {:ok, []} = PatternTracker.list_patterns()
    end
  end

  describe "summary/0" do
    test "returns zero summary when no patterns tracked" do
      {:ok, summary} = PatternTracker.summary()

      assert summary.total_patterns == 0
      assert summary.total_errors == 0
      assert summary.new_patterns == 0
      assert summary.errors_last_5min == 0
    end
  end

  describe "recent_patterns/1" do
    test "returns empty list when no patterns tracked" do
      assert {:ok, []} = PatternTracker.recent_patterns(minutes: 60)
    end
  end

  describe "pattern_info/1" do
    test "returns not_found for unknown pattern" do
      assert {:error, :not_found} = PatternTracker.pattern_info("nonexistent")
    end
  end

  describe "error tracking via PubSub" do
    test "tracks error event broadcast" do
      # Simulate what ErrorLedger.LoggerBackend broadcasts
      event_map = %{
        id: "evt_test_001",
        level: :error,
        message: "GenServer crashed with timeout",
        component: "Elixir.MyModule",
        ts: DateTime.utc_now() |> DateTime.to_iso8601(),
        node: to_string(node())
      }

      # Send directly to the tracker (simulating PubSub)
      send(
        Process.whereis(PatternTracker),
        %Phoenix.Socket.Broadcast{
          topic: "errors",
          event: "new_error",
          payload: event_map
        }
      )

      # Give it time to process
      Process.sleep(50)

      {:ok, patterns} = PatternTracker.list_patterns()
      assert length(patterns) == 1

      [pattern] = patterns
      assert pattern.module == "Elixir.MyModule"
      assert pattern.count == 1
      assert pattern.is_new == true
      assert pattern.level == :error
    end

    test "deduplicates same pattern" do
      event_map = %{
        level: :warning,
        message: "Connection pool exhausted",
        component: "Elixir.DBPool"
      }

      tracker = Process.whereis(PatternTracker)

      # Send same pattern 5 times
      for _i <- 1..5 do
        send(
          tracker,
          %Phoenix.Socket.Broadcast{
            topic: "errors",
            event: "new_error",
            payload: event_map
          }
        )
      end

      Process.sleep(100)

      {:ok, patterns} = PatternTracker.list_patterns()
      assert length(patterns) == 1

      [pattern] = patterns
      assert pattern.count == 5
      # count >= threshold (3), so no longer "new"
      assert pattern.is_new == false
    end

    test "tracks different patterns separately" do
      tracker = Process.whereis(PatternTracker)

      event1 = %{level: :error, message: "Timeout error", component: "ModuleA"}
      event2 = %{level: :warning, message: "Memory warning", component: "ModuleB"}

      send(tracker, %Phoenix.Socket.Broadcast{
        topic: "errors",
        event: "new_error",
        payload: event1
      })

      send(tracker, %Phoenix.Socket.Broadcast{
        topic: "errors",
        event: "new_error",
        payload: event2
      })

      Process.sleep(50)

      {:ok, patterns} = PatternTracker.list_patterns()
      assert length(patterns) == 2
    end

    test "normalizes PIDs and timestamps in pattern keys" do
      tracker = Process.whereis(PatternTracker)

      event1 = %{level: :error, message: "Process #PID<0.123.0> crashed", component: "Supervisor"}
      event2 = %{level: :error, message: "Process #PID<0.456.0> crashed", component: "Supervisor"}

      send(tracker, %Phoenix.Socket.Broadcast{
        topic: "errors",
        event: "new_error",
        payload: event1
      })

      send(tracker, %Phoenix.Socket.Broadcast{
        topic: "errors",
        event: "new_error",
        payload: event2
      })

      Process.sleep(50)

      {:ok, patterns} = PatternTracker.list_patterns()
      # Both should match the same pattern due to PID normalization
      assert length(patterns) == 1

      [pattern] = patterns
      assert pattern.count == 2
    end

    test "summary reflects tracked errors" do
      tracker = Process.whereis(PatternTracker)

      for i <- 1..3 do
        send(
          tracker,
          %Phoenix.Socket.Broadcast{
            topic: "errors",
            event: "new_error",
            payload: %{level: :error, message: "Error #{i}", component: "Mod#{i}"}
          }
        )
      end

      Process.sleep(100)

      {:ok, summary} = PatternTracker.summary()
      assert summary.total_patterns == 3
      assert summary.total_errors == 3
      assert summary.new_patterns == 3
      assert summary.errors_last_5min == 3
    end
  end
end
