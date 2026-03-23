defmodule Prismatic.OrchestrationHealthTest do
  @moduledoc """
  Tests for OrchestrationHealth - pre/post orchestration health snapshots.
  """

  use ExUnit.Case, async: false

  alias Prismatic.ErrorLedger.PatternTracker
  alias Prismatic.OrchestrationHealth

  setup do
    # Ensure PatternTracker is running
    case GenServer.whereis(PatternTracker) do
      nil ->
        {:ok, _pid} = PatternTracker.start_link([])

      _pid ->
        try do
          :ets.delete_all_objects(:error_pattern_tracker)
        rescue
          ArgumentError -> :ok
        end
    end

    :ok
  end

  describe "quick_snapshot/0" do
    test "returns snapshot with expected keys" do
      {:ok, snap} = OrchestrationHealth.quick_snapshot()

      assert is_integer(snap.total_patterns)
      assert is_integer(snap.total_errors)
      assert is_integer(snap.new_patterns)
      assert is_integer(snap.errors_last_5min)
      assert %DateTime{} = snap.timestamp
    end

    test "returns zero values when no errors tracked" do
      {:ok, snap} = OrchestrationHealth.quick_snapshot()

      assert snap.total_patterns == 0
      assert snap.total_errors == 0
      assert snap.new_patterns == 0
      assert snap.errors_last_5min == 0
    end

    test "reflects errors after they are tracked" do
      tracker = Process.whereis(PatternTracker)

      send(
        tracker,
        %Phoenix.Socket.Broadcast{
          topic: "errors",
          event: "new_error",
          payload: %{level: :error, message: "test crash", component: "TestMod"}
        }
      )

      Process.sleep(50)

      {:ok, snap} = OrchestrationHealth.quick_snapshot()
      assert snap.total_patterns == 1
      assert snap.total_errors == 1
      assert snap.new_patterns == 1
    end
  end

  describe "full_snapshot/0" do
    test "returns snapshot with health_status" do
      {:ok, snap} = OrchestrationHealth.full_snapshot()

      assert Map.has_key?(snap, :health_status)
      assert snap.health_status in [:healthy, :degraded, :unhealthy, :unknown]
      assert Map.has_key?(snap, :components)
      assert is_list(snap.components)
    end
  end

  describe "compare/2" do
    test "detects regression when new patterns appear" do
      before = %{
        total_patterns: 2,
        total_errors: 10,
        new_patterns: 0,
        errors_last_5min: 3,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      after_snap = %{
        total_patterns: 4,
        total_errors: 15,
        new_patterns: 2,
        errors_last_5min: 8,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      delta = OrchestrationHealth.compare(before, after_snap)

      assert delta.new_patterns_delta == 2
      assert delta.errors_5min_delta == 5
      assert delta.total_errors_delta == 5
      assert delta.regressed? == true
    end

    test "no regression when metrics stable" do
      snap = %{
        total_patterns: 5,
        total_errors: 20,
        new_patterns: 0,
        errors_last_5min: 2,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      delta = OrchestrationHealth.compare(snap, snap)

      assert delta.new_patterns_delta == 0
      assert delta.errors_5min_delta == 0
      assert delta.regressed? == false
    end

    test "regression on high error rate increase" do
      before = %{
        total_patterns: 5,
        total_errors: 20,
        new_patterns: 0,
        errors_last_5min: 2,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      after_snap = %{
        total_patterns: 5,
        total_errors: 30,
        new_patterns: 0,
        errors_last_5min: 12,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      delta = OrchestrationHealth.compare(before, after_snap)

      assert delta.errors_5min_delta == 10
      assert delta.regressed? == true
    end
  end

  describe "summary_line/0" do
    test "returns CLEAN when no errors" do
      line = OrchestrationHealth.summary_line()
      assert line =~ "CLEAN"
      assert line =~ "patterns:0"
      assert line =~ "errors_5m:0"
      assert line =~ "new:0"
    end

    test "returns NEW_ERRORS when new patterns exist" do
      tracker = Process.whereis(PatternTracker)

      send(
        tracker,
        %Phoenix.Socket.Broadcast{
          topic: "errors",
          event: "new_error",
          payload: %{level: :error, message: "brand new crash", component: "NewMod"}
        }
      )

      Process.sleep(50)

      line = OrchestrationHealth.summary_line()
      assert line =~ "NEW_ERRORS"
    end
  end
end
