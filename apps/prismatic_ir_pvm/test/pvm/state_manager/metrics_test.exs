defmodule PVM.StateManager.MetricsTest do
  use ExUnit.Case, async: true

  alias PVM.StateManager.Metrics

  @moduletag :unit

  describe "PVM.StateManager.Metrics" do
    test "module is loaded" do
      assert Code.ensure_loaded?(Metrics)
    end

    test "init/1 creates metrics entry for execution" do
      exec_id = "test-metrics-#{System.unique_integer()}"
      assert :ok = Metrics.init(exec_id)
      Metrics.cleanup(exec_id)
    end

    test "get_current/1 returns metrics for known execution" do
      exec_id = "test-metrics-get-#{System.unique_integer()}"
      Metrics.init(exec_id)
      assert {:ok, _metrics} = Metrics.get_current(exec_id)
      Metrics.cleanup(exec_id)
    end

    test "get_current/1 returns error for unknown execution" do
      assert {:error, :not_found} = Metrics.get_current("nonexistent-#{System.unique_integer()}")
    end

    test "cleanup/1 removes execution metrics" do
      exec_id = "test-metrics-cleanup-#{System.unique_integer()}"
      Metrics.init(exec_id)
      assert :ok = Metrics.cleanup(exec_id)
      assert {:error, :not_found} = Metrics.get_current(exec_id)
    end
  end
end
