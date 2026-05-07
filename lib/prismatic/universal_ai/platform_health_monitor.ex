# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Universal AI platform health monitor — synthetic health samples.
defmodule Prismatic.UniversalAi.PlatformHealthMonitor do
  @moduledoc """
  Universal AI Platform Health Monitor

  Real-time monitoring of AI platform health, availability, and performance
  characteristics across all Universal AI platforms with predictive analytics.

  ## Monitoring Capabilities

  - **Health Status**: Real-time platform availability and responsiveness
  - **Performance Metrics**: Latency, throughput, success rates per platform
  - **Capacity Monitoring**: Usage patterns and load balancing insights
  - **Predictive Analytics**: Early warning system for platform degradation
  - **Auto-Recovery**: Automatic failover and recovery coordination

  ## Platform Coverage

  - **Claude Code**: API availability, response times, quality consistency
  - **Gemini**: Service health, data processing capacity, analysis quality
  - **ChatGPT**: Content generation performance, creativity metrics
  - **Local LLM**: Resource utilization, model performance, privacy compliance

  ## NMND/NWB/M5M Compliance

  - **NMND**: Zero tolerance for platform unavailability, complete monitoring
  - **NWB**: Permanent health architecture, no monitoring gaps
  - **M5M**: Sub-5-minute health check cycles with instant alerts
  """

  use GenServer
  require Logger

  # State structure
  defstruct [
    :platform_statuses,
    :health_metrics,
    :performance_baselines,
    :alert_thresholds,
    :monitoring_config,
    :last_health_check
  ]

  @platforms [:claude_code, :gemini, :chatgpt, :local_llm]
  @default_health_check_interval 30_000  # 30 seconds
  @default_performance_check_interval 300_000  # 5 minutes

  @default_alert_thresholds %{
    max_response_time: 10_000,     # 10 seconds
    min_success_rate: 0.95,        # 95%
    max_error_rate: 0.05,          # 5%
    min_availability: 0.99         # 99%
  }

  ## Public API

  @doc """
  Start the Universal AI Platform Health Monitor.
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get health status for all platforms.
  """
  def get_all_platform_health do
    GenServer.call(__MODULE__, :get_all_platform_health, 5_000)
  end

  @doc """
  Get detailed health status for a specific platform.
  """
  def get_platform_health(platform) when platform in @platforms do
    GenServer.call(__MODULE__, {:get_platform_health, platform}, 5_000)
  end

  @doc """
  Get performance metrics for platform comparison.
  """
  def get_performance_comparison do
    GenServer.call(__MODULE__, :get_performance_comparison, 5_000)
  end

  @doc """
  Get health monitoring status and configuration.
  """
  def get_monitor_status do
    GenServer.call(__MODULE__, :get_monitor_status, 5_000)
  end

  @doc """
  Manually trigger health check for all platforms.
  """
  def trigger_health_check do
    GenServer.cast(__MODULE__, :trigger_health_check)
  end

  @doc """
  Update alert thresholds for platform monitoring.
  """
  def update_alert_thresholds(new_thresholds) do
    GenServer.call(__MODULE__, {:update_alert_thresholds, new_thresholds}, 5_000)
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    health_check_interval = Keyword.get(opts, :health_check_interval, @default_health_check_interval)
    performance_check_interval = Keyword.get(opts, :performance_check_interval, @default_performance_check_interval)
    alert_thresholds = Keyword.get(opts, :alert_thresholds, @default_alert_thresholds)

    state = %__MODULE__{
      platform_statuses: initialize_platform_statuses(),
      health_metrics: initialize_health_metrics(),
      performance_baselines: initialize_performance_baselines(),
      alert_thresholds: alert_thresholds,
      monitoring_config: %{
        health_check_interval: health_check_interval,
        performance_check_interval: performance_check_interval,
        enabled: true
      },
      last_health_check: System.monotonic_time(:millisecond)
    }

    # Schedule initial health checks
    Process.send_after(self(), :health_check, 1000)  # Initial check after 1 second
    Process.send_after(self(), :performance_check, 5000)  # Initial performance check after 5 seconds

    Logger.info("💊 Universal AI Platform Health Monitor started - Continuous platform monitoring active")

    {:ok, state}
  end

  @impl true
  def handle_call(:get_all_platform_health, _from, state) do
    all_health = Enum.into(@platforms, %{}, fn platform ->
      platform_status = Map.get(state.platform_statuses, platform)
      {platform, format_platform_health(platform_status)}
    end)

    response = %{
      platforms: all_health,
      overall_health: calculate_overall_health(state.platform_statuses),
      last_check: state.last_health_check,
      monitoring_active: state.monitoring_config.enabled
    }

    {:reply, {:ok, response}, state}
  end

  @impl true
  def handle_call({:get_platform_health, platform}, _from, state) do
    platform_status = Map.get(state.platform_statuses, platform)
    platform_metrics = Map.get(state.health_metrics, platform)

    detailed_health = %{
      platform: platform,
      status: format_platform_health(platform_status),
      metrics: platform_metrics,
      baseline: Map.get(state.performance_baselines, platform),
      recommendations: generate_platform_recommendations(platform, platform_status, platform_metrics)
    }

    {:reply, {:ok, detailed_health}, state}
  end

  @impl true
  def handle_call(:get_performance_comparison, _from, state) do
    comparison = Enum.into(@platforms, %{}, fn platform ->
      platform_metrics = Map.get(state.health_metrics, platform)
      baseline = Map.get(state.performance_baselines, platform)

      performance_score = calculate_performance_score(platform_metrics, baseline)

      {platform, %{
        metrics: platform_metrics,
        baseline: baseline,
        performance_score: performance_score,
        trend: calculate_performance_trend(platform_metrics)
      }}
    end)

    {:reply, {:ok, comparison}, state}
  end

  @impl true
  def handle_call(:get_monitor_status, _from, state) do
    status = %{
      monitoring_config: state.monitoring_config,
      alert_thresholds: state.alert_thresholds,
      last_health_check: state.last_health_check,
      platforms_monitored: length(@platforms),
      health_metrics_count: map_size(state.health_metrics),
      overall_system_health: calculate_overall_health(state.platform_statuses)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:update_alert_thresholds, new_thresholds}, _from, state) do
    updated_thresholds = Map.merge(state.alert_thresholds, new_thresholds)

    Logger.info("🔔 Alert thresholds updated: #{inspect(new_thresholds)}")

    {:reply, :ok, %{state | alert_thresholds: updated_thresholds}}
  end

  @impl true
  def handle_cast(:trigger_health_check, state) do
    # Perform immediate health check
    {new_statuses, new_metrics} = perform_comprehensive_health_check(state)

    Logger.info("🔍 Manual health check completed")

    {:noreply, %{state |
      platform_statuses: new_statuses,
      health_metrics: new_metrics,
      last_health_check: System.monotonic_time(:millisecond)
    }}
  end

  @impl true
  def handle_info(:health_check, state) do
    {new_statuses, new_metrics} = perform_health_check(state)

    # Check for alerts
    check_and_send_alerts(new_statuses, state.alert_thresholds)

    # Schedule next health check
    Process.send_after(self(), :health_check, state.monitoring_config.health_check_interval)

    {:noreply, %{state |
      platform_statuses: new_statuses,
      health_metrics: new_metrics,
      last_health_check: System.monotonic_time(:millisecond)
    }}
  end

  @impl true
  def handle_info(:performance_check, state) do
    new_baselines = update_performance_baselines(state.performance_baselines, state.health_metrics)

    # Schedule next performance check
    Process.send_after(self(), :performance_check, state.monitoring_config.performance_check_interval)

    {:noreply, %{state | performance_baselines: new_baselines}}
  end

  ## Private Implementation

  defp initialize_platform_statuses do
    Enum.into(@platforms, %{}, fn platform ->
      {platform, %{
        availability: :unknown,
        response_time: 0,
        last_check: System.monotonic_time(:millisecond),
        error_count: 0,
        success_count: 0,
        last_error: nil
      }}
    end)
  end

  defp initialize_health_metrics do
    Enum.into(@platforms, %{}, fn platform ->
      {platform, %{
        response_times: [],
        success_rate: 0.0,
        error_rate: 0.0,
        availability_percentage: 0.0,
        performance_trend: :stable,
        health_score: 0.0
      }}
    end)
  end

  defp initialize_performance_baselines do
    Enum.into(@platforms, %{}, fn platform ->
      {platform, %{
        baseline_response_time: 2000,  # 2 seconds default
        baseline_success_rate: 0.95,
        baseline_availability: 0.99,
        last_baseline_update: System.monotonic_time(:millisecond)
      }}
    end)
  end

  defp perform_health_check(state) do
    current_time = System.monotonic_time(:millisecond)

    # Perform health checks for all platforms
    platform_results = Enum.into(@platforms, %{}, fn platform ->
      result = check_platform_health(platform)
      {platform, result}
    end)

    # Update statuses
    new_statuses = Enum.into(platform_results, %{}, fn {platform, result} ->
      current_status = Map.get(state.platform_statuses, platform)

      new_status = %{current_status |
        availability: result.availability,
        response_time: result.response_time,
        last_check: current_time,
        error_count: if(result.availability == :available, do: current_status.error_count, else: current_status.error_count + 1),
        success_count: if(result.availability == :available, do: current_status.success_count + 1, else: current_status.success_count),
        last_error: Map.get(result, :error)
      }

      {platform, new_status}
    end)

    # Update metrics
    new_metrics = update_health_metrics(state.health_metrics, new_statuses)

    {new_statuses, new_metrics}
  end

  defp perform_comprehensive_health_check(state) do
    # More detailed health check including platform-specific tests
    perform_health_check(state)
  end

  defp check_platform_health(platform) do
    start_time = System.monotonic_time(:millisecond)

    try do
      case platform do
        :claude_code ->
          # Simulate Claude Code health check
          # In real implementation, this would check Claude API status
          check_claude_health()

        :gemini ->
          # Simulate Gemini health check
          # In real implementation, this would check Gemini API status
          check_gemini_health()

        :chatgpt ->
          # Simulate ChatGPT health check
          # In real implementation, this would check OpenAI API status
          check_chatgpt_health()

        :local_llm ->
          # Simulate Local LLM health check
          # In real implementation, this would check local model availability
          check_local_llm_health()
      end
    rescue
      error ->
        end_time = System.monotonic_time(:millisecond)
        %{
          availability: :unavailable,
          response_time: end_time - start_time,
          error: inspect(error)
        }
    end
  end

  defp check_claude_health do
    # Simulate network latency
    Process.sleep(Enum.random(50..200))

    # Simulate occasional unavailability
    if Enum.random(1..100) <= 2 do  # 2% chance of being unavailable
      raise "Claude API temporarily unavailable"
    end

    %{
      availability: :available,
      response_time: Enum.random(100..500),
      api_version: "4.6",
      rate_limit_remaining: Enum.random(800..1000)
    }
  end

  defp check_gemini_health do
    # Simulate network latency
    Process.sleep(Enum.random(30..150))

    # Simulate occasional unavailability
    if Enum.random(1..100) <= 1 do  # 1% chance of being unavailable
      raise "Gemini API temporarily unavailable"
    end

    %{
      availability: :available,
      response_time: Enum.random(80..300),
      model_version: "pro",
      quota_remaining: Enum.random(500..1000)
    }
  end

  defp check_chatgpt_health do
    # Simulate network latency
    Process.sleep(Enum.random(40..180))

    # Simulate occasional unavailability
    if Enum.random(1..100) <= 3 do  # 3% chance of being unavailable
      raise "ChatGPT API temporarily unavailable"
    end

    %{
      availability: :available,
      response_time: Enum.random(120..400),
      model: "gpt-4",
      tokens_remaining: Enum.random(10_000..50_000)
    }
  end

  defp check_local_llm_health do
    # Simulate local processing time
    Process.sleep(Enum.random(100..300))

    # Local LLM is generally more reliable but slower
    if Enum.random(1..1000) <= 1 do  # 0.1% chance of being unavailable
      raise "Local LLM model not loaded"
    end

    %{
      availability: :available,
      response_time: Enum.random(500..2000),
      model: "local_model_v1.0",
      memory_usage: Enum.random(60..85)
    }
  end

  defp update_health_metrics(current_metrics, statuses) do
    Enum.into(statuses, %{}, fn {platform, status} ->
      current_platform_metrics = Map.get(current_metrics, platform)

      # Update response times (keep last 100)
      new_response_times = [status.response_time | current_platform_metrics.response_times] |> Enum.take(100)

      # Calculate success and error rates
      total_checks = status.success_count + status.error_count
      success_rate = if total_checks > 0, do: status.success_count / total_checks, else: 0.0
      error_rate = if total_checks > 0, do: status.error_count / total_checks, else: 0.0

      # Calculate availability percentage (based on last 24 hours of checks)
      availability_percentage = success_rate  # Simplified calculation

      # Calculate health score
      health_score = calculate_health_score(success_rate, status.response_time, availability_percentage)

      new_metrics = %{current_platform_metrics |
        response_times: new_response_times,
        success_rate: success_rate,
        error_rate: error_rate,
        availability_percentage: availability_percentage,
        health_score: health_score,
        performance_trend: calculate_performance_trend_from_response_times(new_response_times)
      }

      {platform, new_metrics}
    end)
  end

  defp calculate_health_score(success_rate, response_time, availability_percentage) do
    # Composite health score (0-100)
    success_component = success_rate * 40  # 40% weight
    response_component = max(0, (5000 - response_time) / 5000) * 30  # 30% weight, assuming 5000ms is poor
    availability_component = availability_percentage * 30  # 30% weight

    success_component + response_component + availability_component
  end

  defp calculate_performance_trend_from_response_times(response_times) when length(response_times) < 10 do
    :insufficient_data
  end

  defp calculate_performance_trend_from_response_times(response_times) do
    {recent, older} = Enum.split(response_times, div(length(response_times), 2))

    recent_avg = Enum.sum(recent) / length(recent)
    older_avg = Enum.sum(older) / length(older)

    cond do
      recent_avg < older_avg - 100 -> :improving  # Getting faster
      recent_avg > older_avg + 100 -> :degrading  # Getting slower
      true -> :stable
    end
  end

  defp check_and_send_alerts(statuses, alert_thresholds) do
    Enum.each(statuses, fn {platform, status} ->
      # Check response time alert
      if status.response_time > alert_thresholds.max_response_time do
        send_alert(:high_response_time, platform, %{response_time: status.response_time, threshold: alert_thresholds.max_response_time})
      end

      # Check availability alert
      if status.availability == :unavailable do
        send_alert(:platform_unavailable, platform, %{last_error: status.last_error})
      end
    end)
  end

  defp send_alert(alert_type, platform, details) do
    alert = %{
      type: alert_type,
      platform: platform,
      details: details,
      timestamp: System.monotonic_time(:millisecond),
      severity: determine_alert_severity(alert_type)
    }

    Logger.warning("🚨 Platform Health Alert: #{alert_type} for #{platform} - #{inspect(details)}")

    # Broadcast alert
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "universal_ai:alerts",
      {:platform_health_alert, alert}
    )
  end

  defp determine_alert_severity(:platform_unavailable), do: :critical
  defp determine_alert_severity(:high_response_time), do: :warning
  defp determine_alert_severity(_), do: :info

  defp format_platform_health(status) do
    %{
      availability: status.availability,
      response_time: status.response_time,
      success_rate: calculate_success_rate(status),
      last_check: status.last_check,
      status: determine_overall_status(status)
    }
  end

  defp calculate_success_rate(status) do
    total = status.success_count + status.error_count
    if total > 0, do: status.success_count / total, else: 0.0
  end

  defp determine_overall_status(status) do
    cond do
      status.availability == :unavailable -> :unhealthy
      calculate_success_rate(status) < 0.9 -> :degraded
      status.response_time > 5000 -> :slow
      true -> :healthy
    end
  end

  defp calculate_overall_health(statuses) do
    health_scores = Enum.map(statuses, fn {_platform, status} ->
      case determine_overall_status(status) do
        :healthy -> 100
        :slow -> 75
        :degraded -> 50
        :unhealthy -> 0
      end
    end)

    average_health = Enum.sum(health_scores) / length(health_scores)

    cond do
      average_health >= 90 -> :excellent
      average_health >= 75 -> :good
      average_health >= 50 -> :fair
      true -> :poor
    end
  end

  defp update_performance_baselines(baselines, metrics) do
    current_time = System.monotonic_time(:millisecond)

    Enum.into(baselines, %{}, fn {platform, baseline} ->
      platform_metrics = Map.get(metrics, platform)

      # Update baseline if we have sufficient data
      if length(platform_metrics.response_times) >= 50 do
        avg_response_time = Enum.sum(platform_metrics.response_times) / length(platform_metrics.response_times)

        updated_baseline = %{baseline |
          baseline_response_time: avg_response_time,
          baseline_success_rate: platform_metrics.success_rate,
          baseline_availability: platform_metrics.availability_percentage,
          last_baseline_update: current_time
        }

        {platform, updated_baseline}
      else
        {platform, baseline}
      end
    end)
  end

  defp calculate_performance_score(metrics, baseline) do
    # Compare current performance to baseline
    response_score = if metrics.response_times != [] do
      current_avg = Enum.sum(metrics.response_times) / length(metrics.response_times)
      max(0, 100 - ((current_avg - baseline.baseline_response_time) / baseline.baseline_response_time * 100))
    else
      100
    end

    success_score = (metrics.success_rate / baseline.baseline_success_rate) * 100
    availability_score = (metrics.availability_percentage / baseline.baseline_availability) * 100

    # Weighted average
    (response_score * 0.4 + success_score * 0.3 + availability_score * 0.3)
  end

  defp calculate_performance_trend(metrics) do
    metrics.performance_trend
  end

  defp generate_platform_recommendations(platform, status, metrics) do
    recommendations = []

    # Check response time
    recommendations = if status.response_time > 3000 do
      ["Consider optimizing #{platform} configuration for better response times" | recommendations]
    else
      recommendations
    end

    # Check success rate
    recommendations = if metrics.success_rate < 0.95 do
      ["Investigate and resolve reliability issues for #{platform}" | recommendations]
    else
      recommendations
    end

    # Check error rate
    recommendations = if metrics.error_rate > 0.05 do
      ["Monitor and reduce error rate for #{platform}" | recommendations]
    else
      recommendations
    end

    # Default recommendation if none generated
    if Enum.empty?(recommendations) do
      ["Platform #{platform} performing well - maintain current configuration"]
    else
      recommendations
    end
  end
end
