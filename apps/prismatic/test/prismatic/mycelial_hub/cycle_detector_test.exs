defmodule Prismatic.MycelialHub.CycleDetectorTest do
  @moduledoc """
  Propagation-cycle detection: path cycles, hop limits, content cycles from a
  recorded propagation, statistics and clearing. The detector is a named
  singleton with a named ETS table, so this module is synchronous.
  """

  use ExUnit.Case, async: false

  alias Prismatic.MycelialHub.{CycleDetector, Events}

  setup do
    case Process.whereis(CycleDetector) do
      nil -> start_supervised!(CycleDetector)
      _running -> :ok
    end

    CycleDetector.clear_all()
    :ok
  end

  defp event(opts \\ []) do
    Events.new(:mcp_tool_created, :mcp, :aiad, %{n: System.unique_integer()}, opts)
  end

  describe "check_path/1" do
    test "a path that revisits a node is a cycle" do
      assert {:ok, :safe} = CycleDetector.check_path(["mcp", "aiad", "claude"])
      assert {:error, :cycle_detected} = CycleDetector.check_path(["mcp", "aiad", "mcp"])
    end
  end

  describe "check_event/1" do
    test "a fresh event is safe" do
      assert {:ok, :safe} = CycleDetector.check_event(event())
    end

    test "an event at its hop limit is refused" do
      assert {:error, :max_hops_exceeded} =
               CycleDetector.check_event(event(propagation_path: ["a", "b"], max_hops: 2))
    end

    test "an event whose path already contains a cycle is refused" do
      assert {:error, :cycle_detected} =
               CycleDetector.check_event(event(propagation_path: ["mcp", "aiad"]))
    end

    test "re-propagating recorded content is a cycle" do
      recorded = event()
      :ok = CycleDetector.record_propagation(recorded)

      # record_propagation/1 is a cast; the call below is handled after it.
      assert {:error, :cycle_detected} = CycleDetector.check_event(recorded)
    end
  end

  describe "stats/0 and clear_all/0" do
    test "stats count tracked events and checks; clear_all resets them" do
      :ok = CycleDetector.record_propagation(event())
      {:ok, :safe} = CycleDetector.check_event(event())

      assert {:ok, stats} = CycleDetector.stats()
      assert stats.tracked_events == 1
      assert stats.total_events_checked == 1
      assert is_float(stats.avg_path_length)

      :ok = CycleDetector.clear_all()
      assert {:ok, %{tracked_events: 0, total_events_checked: 0}} = CycleDetector.stats()
    end
  end
end
