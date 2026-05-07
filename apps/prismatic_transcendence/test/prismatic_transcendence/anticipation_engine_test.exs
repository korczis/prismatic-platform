defmodule PrismaticTranscendence.AnticipationEngineTest do
  @moduledoc """
  Tests for AnticipationEngine, focusing on the self-deadlock regression fix.
  """
  use ExUnit.Case, async: true

  alias PrismaticTranscendence.AnticipationEngine

  describe "background_prediction (regression: self-deadlock fix)" do
    # Regression: handle_cast(:background_prediction) called predict_issues()
    # which did GenServer.call(__MODULE__) causing "process attempted to call itself"

    test "background prediction cast does not deadlock" do
      name = :"test_anticipation_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(AnticipationEngine, [], name: name)

      # Send the background prediction cast - this used to deadlock
      GenServer.cast(name, :background_prediction)

      # Give it time to process
      Process.sleep(200)

      # If the fix works, the process is still alive (no deadlock/crash)
      assert Process.alive?(pid), "AnticipationEngine deadlocked on background_prediction"

      GenServer.stop(pid)
    end

    test "predict_issues via call still works" do
      name = :"test_anticipation_call_#{:rand.uniform(100_000)}"
      {:ok, pid} = GenServer.start_link(AnticipationEngine, [], name: name)

      # The public API (GenServer.call) should still work
      result = GenServer.call(name, :predict_issues, 10_000)

      assert {:ok, predictions} = result
      assert is_list(predictions)

      GenServer.stop(pid)
    end

    test "background_pattern_analysis cast does not deadlock" do
      {:ok, pid} = AnticipationEngine.start_link([])

      # Regression: background_pattern_analysis previously called
      # GenServer.call(__MODULE__, :analyze_historical_patterns, 5_000) which
      # caused self-deadlock. The cast should complete without timeout.
      GenServer.cast(pid, :background_pattern_analysis)

      # If no deadlock, the process should still be alive after a brief wait
      Process.sleep(100)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end
end
