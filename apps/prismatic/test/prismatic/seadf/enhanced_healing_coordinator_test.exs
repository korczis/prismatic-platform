defmodule Prismatic.SEADF.EnhancedHealingCoordinatorTest do
  @moduledoc """
  Tests for Prismatic.SEADF.EnhancedHealingCoordinator GenServer.

  Tests initialization, healing levels, predictive mode,
  and status reporting.
  """

  use ExUnit.Case, async: false

  alias Prismatic.SEADF.EnhancedHealingCoordinator

  describe "struct" do
    test "creates struct with default nil values" do
      ehc = %EnhancedHealingCoordinator{}

      assert ehc.healing_level == nil
      assert ehc.active_healings == nil
      assert ehc.prediction_models == nil
      assert ehc.learning_data == nil
      assert ehc.coordination_state == nil
      assert ehc.performance_metrics == nil
      assert ehc.last_health_check == nil
      assert ehc.autonomous_mode == nil
    end

    test "creates struct with initialized values" do
      ehc = %EnhancedHealingCoordinator{
        healing_level: :predictive,
        active_healings: %{},
        autonomous_mode: false,
        coordination_state: %{},
        last_health_check: DateTime.utc_now()
      }

      assert ehc.healing_level == :predictive
      assert ehc.autonomous_mode == false
      assert ehc.active_healings == %{}
    end
  end

  describe "start_link/1" do
    test "starts with default options" do
      assert {:ok, pid} = EnhancedHealingCoordinator.start_link([])
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end

    test "starts with custom healing level" do
      assert {:ok, pid} = EnhancedHealingCoordinator.start_link(healing_level: :reactive)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end

  describe "get_healing_status/0" do
    test "returns status when running" do
      {:ok, _pid} = EnhancedHealingCoordinator.start_link([])

      status = EnhancedHealingCoordinator.get_healing_status()

      assert is_map(status) or match?({:ok, _}, status)
    after
      safe_stop(EnhancedHealingCoordinator)
    end
  end

  describe "set_healing_level/1" do
    test "accepts valid healing level" do
      {:ok, _pid} = EnhancedHealingCoordinator.start_link([])

      result = EnhancedHealingCoordinator.set_healing_level(:reactive)

      assert result == :ok or match?({:ok, _}, result)
    after
      safe_stop(EnhancedHealingCoordinator)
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
