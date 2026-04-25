defmodule PrismaticOllama.PerformanceOptimizerTest do
  use ExUnit.Case, async: true

  alias PrismaticOllama.PerformanceOptimizer

  describe "optimized_chat/2" do
    test "returns response under 3s performance target" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, response} = PerformanceOptimizer.optimized_chat("Hello, test message")

      end_time = System.monotonic_time(:millisecond)
      latency = end_time - start_time

      assert latency < 3000, "Response took #{latency}ms, exceeds 3s target"
      assert is_binary(response.content)
      assert is_integer(response.latency_ms)
    end

    test "includes performance metadata" do
      {:ok, response} = PerformanceOptimizer.optimized_chat("Test prompt")

      assert Map.has_key?(response, :cache_hit)
      assert is_boolean(response.cache_hit)
      assert Map.has_key?(response, :gpu_accelerated)
      assert is_boolean(response.gpu_accelerated)
    end
  end

  describe "warm_up_model/1" do
    test "successfully warms up available model" do
      assert :ok == PerformanceOptimizer.warm_up_model("qwen2.5-coder:7b")
    end
  end

  describe "get_performance_status/0" do
    test "returns comprehensive performance status" do
      status = PerformanceOptimizer.get_performance_status()

      assert is_boolean(status.gpu_enabled)
      assert is_list(status.warm_models)
      assert status.circuit_breaker_state in [:closed, :open, :half_open]
      assert is_integer(status.cache_size)
      assert is_map(status.metrics)
    end
  end

  describe "configure_gpu_acceleration/1" do
    test "enables and disables GPU acceleration" do
      :ok = PerformanceOptimizer.configure_gpu_acceleration(true)
      status = PerformanceOptimizer.get_performance_status()
      assert status.gpu_enabled == true

      :ok = PerformanceOptimizer.configure_gpu_acceleration(false)
      status = PerformanceOptimizer.get_performance_status()
      assert status.gpu_enabled == false
    end
  end
end
