defmodule PrismaticQualityIntelligence.PerformanceOptimizerTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Tests for PrismaticQualityIntelligence.PerformanceOptimizer.
  """

  alias PrismaticQualityIntelligence.PerformanceOptimizer

  describe "module exports" do
    test "exports GenServer start_link" do
      assert function_exported?(PerformanceOptimizer, :start_link, 0)
      assert function_exported?(PerformanceOptimizer, :start_link, 1)
    end

    test "exports all public optimization functions" do
      assert function_exported?(PerformanceOptimizer, :optimize_component, 1)
      assert function_exported?(PerformanceOptimizer, :optimize_component, 2)
      assert function_exported?(PerformanceOptimizer, :optimize_ets_caches, 0)
      assert function_exported?(PerformanceOptimizer, :optimize_database_queries, 0)
      assert function_exported?(PerformanceOptimizer, :optimize_redis_sessions, 0)
      assert function_exported?(PerformanceOptimizer, :get_optimization_status, 0)
      assert function_exported?(PerformanceOptimizer, :force_memory_cleanup, 0)
      assert function_exported?(PerformanceOptimizer, :analyze_bottlenecks, 0)
    end
  end

  describe "GenServer lifecycle" do
    test "starts and returns optimization status" do
      {:ok, pid} =
        PerformanceOptimizer.start_link(name: :"test_perf_opt_#{:rand.uniform(100_000)}")

      assert Process.alive?(pid)

      {:ok, status} = GenServer.call(pid, :get_optimization_status, 5_000)

      assert status.total_optimizations == 0
      assert status.active_optimizations == []
      assert %DateTime{} = status.last_optimization

      GenServer.stop(pid)
    end
  end
end
