defmodule PrismaticBlackboardTest do
  use ExUnit.Case, async: true

  # Run doctests for all modules
  doctest PrismaticBlackboard
  doctest PrismaticBlackboard.Memory
  doctest PrismaticBlackboard.Query.Builder
  doctest PrismaticBlackboard.Query.Language

  describe "basic functionality" do
    setup do
      name = :"basic_test_#{System.unique_integer()}"
      {:ok, pid} = start_supervised({PrismaticBlackboard, name: name})
      %{blackboard: pid}
    end

    test "blackboard starts and is alive", %{blackboard: pid} do
      assert Process.alive?(pid)
    end

    test "can store and retrieve a frame", %{blackboard: pid} do
      frame = %{
        id: "test-1",
        type: "task",
        content: %{status: "active"},
        metadata: %{}
      }

      assert :ok = PrismaticBlackboard.put(pid, frame)
      assert {:ok, retrieved} = PrismaticBlackboard.get(pid, "test-1")
      assert retrieved.id == "test-1"
    end

    test "returns error for non-existent frame", %{blackboard: pid} do
      assert {:error, :not_found} = PrismaticBlackboard.get(pid, "does-not-exist")
    end

    test "health check works", %{blackboard: pid} do
      health = PrismaticBlackboard.health(pid)
      assert is_map(health)
      assert Map.has_key?(health, :status)
    end

    test "memory stats work", %{blackboard: pid} do
      stats = PrismaticBlackboard.memory_stats(pid)
      assert is_map(stats)
      assert Map.has_key?(stats, :total_count)
    end

    test "metrics collection works", %{blackboard: pid} do
      metrics = PrismaticBlackboard.metrics(pid)
      assert is_map(metrics)
      assert Map.has_key?(metrics, :memory)
      assert Map.has_key?(metrics, :performance)
    end
  end
end
