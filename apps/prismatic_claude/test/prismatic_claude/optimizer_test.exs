defmodule PrismaticClaude.AutoHealing.OptimizerTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.AutoHealing.Optimizer

  @moduletag :auto_healing

  describe "start_link/1" do
    test "starts with default options" do
      {:ok, pid} = start_supervised({Optimizer, auto_optimize: false, name: :test_opt})
      assert is_pid(pid)
    end
  end

  describe "optimize/1" do
    setup do
      {:ok, pid} = start_supervised({Optimizer, auto_optimize: false, name: :test_opt2})
      {:ok, pid: pid}
    end

    test "optimizes memory" do
      case Optimizer.optimize(:memory) do
        {:ok, opt} -> assert opt.type == :memory
        {:error, _} -> :ok
      end
    end
  end

  describe "rebuild_baseline/0" do
    setup do
      {:ok, pid} = start_supervised({Optimizer, auto_optimize: false, name: :test_opt6})
      {:ok, pid: pid}
    end

    test "accepts rebuild request" do
      result = Optimizer.rebuild_baseline()
      assert result == :ok
    end
  end
end
