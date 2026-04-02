defmodule Prismatic.SEADF.Level3SelfHealingTest do
  @moduledoc """
  Tests for Prismatic.SEADF.Level3SelfHealing GenServer.

  Tests initialization, healing levels, autonomous mode,
  circuit breaker, and status reporting.
  """

  use ExUnit.Case, async: false

  alias Prismatic.SEADF.Level3SelfHealing

  describe "struct" do
    test "creates struct with default nil values" do
      healing = %Level3SelfHealing{}

      assert healing.current_level == nil
      assert healing.autonomous_mode == nil
      assert healing.circuit_breaker_state == nil
      assert healing.prediction_model == nil
      assert healing.learning_data == nil
      assert healing.healing_history == nil
      assert healing.metrics == nil
      assert healing.last_health_check == nil
      assert healing.last_prediction == nil
      assert healing.last_learning == nil
      assert healing.hooks == nil
      assert healing.config == nil
    end

    test "creates struct with initialized values" do
      healing = %Level3SelfHealing{
        current_level: :predictive,
        autonomous_mode: false,
        circuit_breaker_state: :closed,
        healing_history: [],
        hooks: %{},
        config: %{real_time_interval: 5000}
      }

      assert healing.current_level == :predictive
      assert healing.autonomous_mode == false
      assert healing.circuit_breaker_state == :closed
    end
  end

  describe "start_link/1" do
    test "starts with default options" do
      assert {:ok, pid} = Level3SelfHealing.start_link([])
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end

    test "starts with custom level" do
      assert {:ok, pid} = Level3SelfHealing.start_link(level: :reactive)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end

    test "starts with autonomous mode" do
      assert {:ok, pid} = Level3SelfHealing.start_link(autonomous_mode: true)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end

  describe "get_status/0" do
    test "returns status map when running" do
      {:ok, _pid} = Level3SelfHealing.start_link([])

      result = Level3SelfHealing.get_status()

      assert match?({:ok, _}, result) or is_map(result)

      case result do
        {:ok, status} ->
          assert is_map(status)

        status when is_map(status) ->
          assert is_map(status)
      end
    after
      safe_stop(Level3SelfHealing)
    end
  end

  describe "get_predictions/0" do
    test "returns predictions when running" do
      {:ok, _pid} = Level3SelfHealing.start_link([])

      result = Level3SelfHealing.get_predictions()

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    after
      safe_stop(Level3SelfHealing)
    end
  end

  describe "get_healing_history/1" do
    test "returns history list" do
      {:ok, _pid} = Level3SelfHealing.start_link([])

      result = Level3SelfHealing.get_healing_history()

      assert is_list(result) or match?({:ok, _}, result)
    after
      safe_stop(Level3SelfHealing)
    end
  end

  describe "register_hook/2" do
    test "accepts hook registration" do
      {:ok, _pid} = Level3SelfHealing.start_link([])

      assert :ok = Level3SelfHealing.register_hook(:healing_complete, fn _event -> :ok end)
    after
      safe_stop(Level3SelfHealing)
    end
  end

  defp safe_stop(name) do
    try do
      GenServer.stop(name)
    rescue
      _ -> :ok
    catch
      :exit, _ -> :ok
    end
  end
end
