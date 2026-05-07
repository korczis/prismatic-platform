defmodule Prismatic.UniversalAi.PlatformHealthMonitorTest do
  use ExUnit.Case, async: false
  use Prismatic.DataCase

  alias Prismatic.UniversalAi.PlatformHealthMonitor

  @moduletag :universal_ai

  setup do
    # Start PlatformHealthMonitor for testing
    {:ok, _pid} = start_supervised({PlatformHealthMonitor, [health_check_interval: 100, performance_check_interval: 200]})
    :ok
  end

  describe "PlatformHealthMonitor lifecycle" do
    test "starts successfully with default configuration" do
      assert {:ok, status} = PlatformHealthMonitor.get_monitor_status()

      assert is_map(status.monitoring_config)
      assert status.monitoring_config.enabled == true
      assert is_map(status.alert_thresholds)
      assert status.platforms_monitored == 4
      assert is_integer(status.last_health_check)
      assert status.overall_system_health in [:excellent, :good, :fair, :poor]
    end

    test "monitors all required platforms" do
      {:ok, all_health} = PlatformHealthMonitor.get_all_platform_health()

      assert is_map(all_health.platforms)
      assert Map.has_key?(all_health.platforms, :claude_code)
      assert Map.has_key?(all_health.platforms, :gemini)
      assert Map.has_key?(all_health.platforms, :chatgpt)
      assert Map.has_key?(all_health.platforms, :local_llm)

      assert all_health.overall_health in [:excellent, :good, :fair, :poor]
      assert is_integer(all_health.last_check)
      assert all_health.monitoring_active == true
    end

    test "provides detailed platform health information" do
      {:ok, claude_health} = PlatformHealthMonitor.get_platform_health(:claude_code)

      assert claude_health.platform == :claude_code
      assert is_map(claude_health.status)
      assert claude_health.status.availability in [:available, :unavailable, :unknown]
      assert is_integer(claude_health.status.response_time)
      assert is_float(claude_health.status.success_rate)
      assert claude_health.status.status in [:healthy, :slow, :degraded, :unhealthy]

      assert is_map(claude_health.metrics)
      assert is_map(claude_health.baseline)
      assert is_list(claude_health.recommendations)
    end
  end

  describe "Health monitoring" do
    test "performs health checks for all platforms" do
      # Trigger manual health check
      PlatformHealthMonitor.trigger_health_check()

      # Wait for health check to complete
      Process.sleep(50)

      {:ok, all_health} = PlatformHealthMonitor.get_all_platform_health()

      # Check that all platforms have been checked
      Enum.each([:claude_code, :gemini, :chatgpt, :local_llm], fn platform ->
        platform_status = all_health.platforms[platform]
        assert is_map(platform_status)
        assert platform_status.availability in [:available, :unavailable, :unknown]
        assert is_integer(platform_status.response_time)
      end)
    end

    test "updates health metrics over time" do
      # Get initial health
      {:ok, initial_health} = PlatformHealthMonitor.get_platform_health(:gemini)

      # Trigger multiple health checks
      PlatformHealthMonitor.trigger_health_check()
      Process.sleep(50)
      PlatformHealthMonitor.trigger_health_check()
      Process.sleep(50)

      {:ok, updated_health} = PlatformHealthMonitor.get_platform_health(:gemini)

      # Health should be updated (timestamps should change)
      assert updated_health.status.last_check >= initial_health.status.last_check
    end

    test "calculates performance trends correctly" do
      # Trigger several health checks to generate trend data
      for _i <- 1..5 do
        PlatformHealthMonitor.trigger_health_check()
        Process.sleep(20)
      end

      {:ok, performance_comparison} = PlatformHealthMonitor.get_performance_comparison()

      Enum.each([:claude_code, :gemini, :chatgpt, :local_llm], fn platform ->
        platform_performance = performance_comparison[platform]
        assert is_map(platform_performance.metrics)
        assert is_map(platform_performance.baseline)
        assert is_number(platform_performance.performance_score)
        assert platform_performance.trend in [:insufficient_data, :stable, :improving, :degrading]
      end)
    end
  end

  describe "Alert system" do
    test "updates alert thresholds correctly" do
      new_thresholds = %{
        max_response_time: 5000,
        min_success_rate: 0.90
      }

      assert :ok = PlatformHealthMonitor.update_alert_thresholds(new_thresholds)

      {:ok, status} = PlatformHealthMonitor.get_monitor_status()
      assert status.alert_thresholds.max_response_time == 5000
      assert status.alert_thresholds.min_success_rate == 0.90
    end

    test "maintains existing thresholds when partially updated" do
      # Get original thresholds
      {:ok, original_status} = PlatformHealthMonitor.get_monitor_status()
      original_min_availability = original_status.alert_thresholds.min_availability

      # Update only one threshold
      new_thresholds = %{max_response_time: 8000}
      :ok = PlatformHealthMonitor.update_alert_thresholds(new_thresholds)

      {:ok, updated_status} = PlatformHealthMonitor.get_monitor_status()
      assert updated_status.alert_thresholds.max_response_time == 8000
      assert updated_status.alert_thresholds.min_availability == original_min_availability
    end
  end

  describe "Performance analysis" do
    test "generates platform recommendations" do
      {:ok, claude_health} = PlatformHealthMonitor.get_platform_health(:claude_code)

      assert is_list(claude_health.recommendations)
      assert not Enum.empty?(claude_health.recommendations)

      # Recommendations should be strings
      Enum.each(claude_health.recommendations, fn recommendation ->
        assert is_binary(recommendation)
        assert String.length(recommendation) > 0
      end)
    end

    test "calculates performance scores" do
      {:ok, performance_comparison} = PlatformHealthMonitor.get_performance_comparison()

      Enum.each([:claude_code, :gemini, :chatgpt, :local_llm], fn platform ->
        platform_performance = performance_comparison[platform]
        performance_score = platform_performance.performance_score

        assert is_number(performance_score)
        assert performance_score >= 0
        # Performance scores can be above 100 if platform performs better than baseline
      end)
    end

    test "tracks baseline performance correctly" do
      # Trigger several health checks to establish baselines
      for _i <- 1..10 do
        PlatformHealthMonitor.trigger_health_check()
        Process.sleep(10)
      end

      {:ok, performance_comparison} = PlatformHealthMonitor.get_performance_comparison()

      Enum.each([:claude_code, :gemini, :chatgpt, :local_llm], fn platform ->
        baseline = performance_comparison[platform].baseline
        assert is_map(baseline)
        assert is_number(baseline.baseline_response_time)
        assert is_number(baseline.baseline_success_rate)
        assert is_number(baseline.baseline_availability)
        assert is_integer(baseline.last_baseline_update)
      end)
    end
  end

  describe "Platform-specific monitoring" do
    test "handles platform-specific health characteristics" do
      # Each platform should have different simulated characteristics
      {:ok, all_health} = PlatformHealthMonitor.get_all_platform_health()

      # Claude Code - typically fast and reliable
      claude_status = all_health.platforms[:claude_code]
      assert is_map(claude_status)

      # Gemini - good for data processing
      gemini_status = all_health.platforms[:gemini]
      assert is_map(gemini_status)

      # ChatGPT - good for content generation
      chatgpt_status = all_health.platforms[:chatgpt]
      assert is_map(chatgpt_status)

      # Local LLM - slower but more private
      local_llm_status = all_health.platforms[:local_llm]
      assert is_map(local_llm_status)

      # All should have valid status structures
      [claude_status, gemini_status, chatgpt_status, local_llm_status]
      |> Enum.each(fn status ->
        assert status.availability in [:available, :unavailable, :unknown]
        assert is_integer(status.response_time)
        assert is_number(status.success_rate)
        assert is_integer(status.last_check)
        assert status.status in [:healthy, :slow, :degraded, :unhealthy]
      end)
    end

    test "simulates realistic platform behavior" do
      # Trigger multiple health checks to see platform behavior
      results = for _i <- 1..10 do
        PlatformHealthMonitor.trigger_health_check()
        Process.sleep(20)

        {:ok, health} = PlatformHealthMonitor.get_all_platform_health()
        health.platforms
      end

      # Check that platforms have varying response times (realistic simulation)
      claude_response_times = Enum.map(results, & &1[:claude_code].response_time)
      gemini_response_times = Enum.map(results, & &1[:gemini].response_time)

      # Response times should vary (not all identical)
      claude_unique = Enum.uniq(claude_response_times)
      gemini_unique = Enum.uniq(gemini_response_times)

      # Should have some variation in response times
      assert length(claude_unique) > 1 or length(gemini_unique) > 1
    end
  end

  describe "Error handling and edge cases" do
    test "handles monitor status requests during health checks" do
      # Start a health check and immediately request status
      PlatformHealthMonitor.trigger_health_check()
      {:ok, status} = PlatformHealthMonitor.get_monitor_status()

      # Should still be able to get status
      assert is_map(status)
      assert status.platforms_monitored == 4
    end

    test "maintains state consistency under concurrent operations" do
      # Perform multiple operations concurrently
      tasks = for _i <- 1..5 do
        Task.async(fn ->
          PlatformHealthMonitor.trigger_health_check()
          {:ok, _} = PlatformHealthMonitor.get_all_platform_health()
          {:ok, _} = PlatformHealthMonitor.get_platform_health(:claude_code)
          {:ok, _} = PlatformHealthMonitor.get_monitor_status()
        end)
      end

      # Wait for all tasks to complete
      Enum.each(tasks, &Task.await/1)

      # State should still be consistent
      {:ok, final_status} = PlatformHealthMonitor.get_monitor_status()
      assert final_status.platforms_monitored == 4
    end

    test "handles invalid platform requests" do
      # Test with invalid platform - this should be caught by guard
      assert_raise FunctionClauseError, fn ->
        PlatformHealthMonitor.get_platform_health(:invalid_platform)
      end
    end
  end

  describe "Integration with alert system" do
    test "processes alert thresholds correctly" do
      # Set very strict thresholds to trigger alerts
      strict_thresholds = %{
        max_response_time: 1,      # 1ms - very strict
        min_success_rate: 0.99,    # 99% - very strict
        max_error_rate: 0.001,     # 0.1% - very strict
        min_availability: 0.999    # 99.9% - very strict
      }

      :ok = PlatformHealthMonitor.update_alert_thresholds(strict_thresholds)

      # Trigger health check which should generate alerts with strict thresholds
      PlatformHealthMonitor.trigger_health_check()
      Process.sleep(50)

      # The system should handle alerts gracefully (logged but not causing crashes)
      {:ok, status} = PlatformHealthMonitor.get_monitor_status()
      assert status.alert_thresholds == Map.merge(
        %{max_response_time: 10_000, min_success_rate: 0.95, max_error_rate: 0.05, min_availability: 0.99},
        strict_thresholds
      )
    end
  end
end
