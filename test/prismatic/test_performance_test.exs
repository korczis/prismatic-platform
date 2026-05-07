defmodule Prismatic.TestPerformanceTest do
  use ExUnit.Case, async: true

  alias Prismatic.TestPerformance

  @moduletag :unit

  describe "TestPerformance GenServer" do
    setup do
      # Start the performance monitoring GenServer
      {:ok, pid} = TestPerformance.start_link()
      %{performance_pid: pid}
    end

    test "starts and maintains state correctly", %{performance_pid: pid} do
      assert Process.alive?(pid)

      metrics = TestPerformance.get_performance_metrics()
      assert is_map(metrics)
      assert Map.has_key?(metrics, :performance_targets)
      assert Map.has_key?(metrics, :test_categories)
    end

    test "optimizes test categories correctly" do
      # Test unit category optimization
      assert {:ok, optimizations} = TestPerformance.optimize_test_suite(:unit)
      assert is_list(optimizations)

      # Verify optimization structure
      assert Enum.any?(optimizations, fn
        {category, %{optimization: :exunit_config}} when category == :unit -> true
        _ -> false
      end)
    end

    test "configures ExUnit for different categories" do
      # Test each category configuration
      categories = [:unit, :integration, :property, :e2e]

      for category <- categories do
        assert {:ok, config} = TestPerformance.configure_exunit_for_category(category)
        assert is_map(config)
        assert Map.has_key?(config, :max_cases)
        assert Map.has_key?(config, :timeout)
        assert config.max_cases > 0
        assert config.timeout > 0
      end
    end

    test "handles unknown categories gracefully" do
      assert {:error, :unknown_category} = TestPerformance.configure_exunit_for_category(:unknown)
    end

    test "generates performance reports" do
      report = TestPerformance.generate_performance_report()

      assert is_map(report)
      assert Map.has_key?(report, :timestamp)
      assert Map.has_key?(report, :m5m_compliance)
      assert Map.has_key?(report, :current_performance)

      # Verify M5M compliance structure
      compliance = report.m5m_compliance
      assert Map.has_key?(compliance, :target_suite_time_ms)
      assert compliance.target_suite_time_ms == 180_000  # 3 minutes
    end

    test "optimizes all categories successfully" do
      assert {:ok, optimizations} = TestPerformance.optimize_test_suite(:all)
      assert is_list(optimizations)

      # Verify all categories are included
      categories = Enum.map(optimizations, fn {category, _} -> category end)
      assert :unit in categories
      assert :integration in categories
      assert :property in categories
      assert :e2e in categories
    end
  end

  describe "Test Suite Optimization" do
    test "validates M5M performance targets" do
      metrics = TestPerformance.get_performance_metrics()
      targets = metrics.performance_targets

      # Verify M5M targets are correctly set
      assert targets.target_suite_time == 180_000    # 3 minutes
      assert targets.target_category_time == 300_000 # 5 minutes
      assert targets.memory_limit == 2_000_000_000   # 2GB
      assert targets.cpu_efficiency_target == 0.80   # 80%
    end

    test "test categories have appropriate configurations" do
      metrics = TestPerformance.get_performance_metrics()
      categories = metrics.test_categories

      # Verify unit tests have highest concurrency
      unit_config = categories.unit
      integration_config = categories.integration

      assert unit_config.max_concurrency > integration_config.max_concurrency
      assert unit_config.timeout < integration_config.timeout
      assert unit_config.pool_size < integration_config.pool_size
    end
  end

  describe "Performance Monitoring" do
    test "measures performance metrics correctly" do
      # This would be a more complex test in a real scenario
      # For now, verify the structure exists
      metrics = TestPerformance.get_performance_metrics()

      assert Map.has_key?(metrics, :uptime_ms)
      assert is_integer(metrics.uptime_ms)
      assert metrics.uptime_ms >= 0
    end

    test "tracks optimization applications" do
      # Apply some optimizations
      {:ok, _optimizations} = TestPerformance.optimize_test_suite(:unit)

      # Check they're tracked
      metrics = TestPerformance.get_performance_metrics()
      assert is_list(metrics.optimizations_applied)
    end
  end

  describe "Configuration Validation" do
    test "database pool optimization generates correct values" do
      {:ok, optimizations} = TestPerformance.optimize_test_suite(:integration)

      db_optimization = Enum.find(optimizations, fn
        {:integration, %{optimization: :database_pools}} -> true
        _ -> false
      end)

      assert db_optimization
      {_category, config} = db_optimization
      assert config.pool_size > 0
      assert config.ownership_timeout > 0
    end

    test "memory management optimization is appropriate per category" do
      {:ok, unit_opts} = TestPerformance.optimize_test_suite(:unit)
      {:ok, e2e_opts} = TestPerformance.optimize_test_suite(:e2e)

      # Find memory optimizations
      unit_memory = find_optimization(unit_opts, :unit, :memory_management)
      e2e_memory = find_optimization(e2e_opts, :e2e, :memory_management)

      assert unit_memory.gc_strategy == :aggressive_minor
      assert e2e_memory.gc_strategy == :minimal
    end
  end

  describe "Error Handling" do
    test "handles GenServer errors gracefully" do
      # Test with invalid input
      result = GenServer.call(TestPerformance, {:invalid_message, :invalid}, 5_000)

      # GenServer should still be alive and return appropriate error
      assert Process.alive?(Process.whereis(TestPerformance))
    end
  end

  describe "Performance Integration" do
    @tag :slow
    test "run_optimized_suite provides comprehensive results" do
      # This is a slower integration test
      {:ok, results} = TestPerformance.run_optimized_suite(
        category_order: [:unit],  # Just test unit for speed
        parallel_categories: false
      )

      assert is_map(results)
      assert Map.has_key?(results, :total_duration_ms)
      assert Map.has_key?(results, :m5m_compliant)
      assert Map.has_key?(results, :category_results)

      # Verify structure
      assert is_integer(results.total_duration_ms)
      assert is_boolean(results.m5m_compliant)
      assert is_map(results.category_results)
    end
  end

  # Helper functions
  defp find_optimization(optimizations, category, type) do
    case Enum.find(optimizations, fn
      {^category, %{optimization: ^type} = config} -> config
      _ -> nil
    end) do
      {_cat, config} -> config
      nil -> nil
    end
  end
end
