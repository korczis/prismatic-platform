defmodule PrismaticTrinityNexus.AgentOrchestrator.MetricsCollector do
  @moduledoc """
  Comprehensive metrics collection for multi-agent orchestration.

  Collects and analyzes:
  - Agent performance metrics
  - Task execution statistics
  - Domain utilization patterns
  - Cross-domain communication efficiency
  - System resource utilization
  - Investigation success rates
  """

  use GenServer
  require Logger

  @metrics_retention_period 24 * 60 * 60 * 1000  # 24 hours in milliseconds
  @collection_interval 30_000  # 30 seconds
  @aggregation_intervals [
    {:minute, 60_000},
    {:hour, 3_600_000},
    {:day, 86_400_000}
  ]

  defstruct [
    :raw_metrics,
    :aggregated_metrics,
    :performance_trends,
    :health_indicators,
    :alert_thresholds
  ]

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records a metric event.
  """
  @spec record_metric(atom(), String.t(), number(), map()) :: :ok
  def record_metric(metric_type, metric_name, value, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_metric, metric_type, metric_name, value, metadata})
  end

  @doc """
  Gets current system metrics.
  """
  @spec get_system_metrics() :: map()
  def get_system_metrics do
    GenServer.call(__MODULE__, :get_system_metrics)
  end

  @doc """
  Gets performance trends for specific time period.
  """
  @spec get_performance_trends(atom(), DateTime.t(), DateTime.t()) :: map()
  def get_performance_trends(interval, from_time, to_time) do
    GenServer.call(__MODULE__, {:get_trends, interval, from_time, to_time})
  end

  @doc """
  Gets agent performance metrics.
  """
  @spec get_agent_metrics(String.t()) :: map()
  def get_agent_metrics(agent_id) do
    GenServer.call(__MODULE__, {:get_agent_metrics, agent_id})
  end

  @doc """
  Gets domain utilization statistics.
  """
  @spec get_domain_utilization() :: map()
  def get_domain_utilization do
    GenServer.call(__MODULE__, :get_domain_utilization)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      raw_metrics: %{},
      aggregated_metrics: initialize_aggregated_metrics(),
      performance_trends: %{},
      health_indicators: %{},
      alert_thresholds: initialize_alert_thresholds()
    }

    # Start periodic collection
    schedule_collection()

    # Start cleanup process
    schedule_cleanup()

    Logger.info("Metrics Collector initialized")
    {:ok, state}
  end

  @impl true
  def handle_cast({:record_metric, metric_type, metric_name, value, metadata}, state) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    metric_entry = %{
      type: metric_type,
      name: metric_name,
      value: value,
      metadata: metadata,
      timestamp: timestamp,
      id: generate_metric_id()
    }

    new_raw_metrics = add_metric_to_raw_storage(metric_entry, state.raw_metrics)
    new_state = %{state | raw_metrics: new_raw_metrics}

    # Check for alerts
    check_alert_thresholds(metric_entry, state.alert_thresholds)

    {:noreply, new_state}
  end

  @impl true
  def handle_call(:get_system_metrics, _from, state) do
    system_metrics = build_system_metrics_report(state)
    {:reply, system_metrics, state}
  end

  @impl true
  def handle_call({:get_trends, interval, from_time, to_time}, _from, state) do
    trends = extract_performance_trends(interval, from_time, to_time, state)
    {:reply, trends, state}
  end

  @impl true
  def handle_call({:get_agent_metrics, agent_id}, _from, state) do
    metrics = extract_agent_specific_metrics(agent_id, state)
    {:reply, metrics, state}
  end

  @impl true
  def handle_call(:get_domain_utilization, _from, state) do
    utilization = calculate_domain_utilization(state)
    {:reply, utilization, state}
  end

  @impl true
  def handle_info(:collect_metrics, state) do
    new_state = perform_metrics_collection(state)
    schedule_collection()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:cleanup_metrics, state) do
    new_state = cleanup_old_metrics(state)
    schedule_cleanup()
    {:noreply, new_state}
  end

  # Private Implementation

  defp perform_metrics_collection(state) do
    # Collect current system metrics
    system_metrics = collect_current_system_metrics()

    # Aggregate recent metrics
    new_aggregated = update_aggregated_metrics(system_metrics, state.aggregated_metrics)

    # Update performance trends
    new_trends = update_performance_trends(system_metrics, state.performance_trends)

    # Update health indicators
    new_health = update_health_indicators(system_metrics, state.health_indicators)

    %{
      state |
      aggregated_metrics: new_aggregated,
      performance_trends: new_trends,
      health_indicators: new_health
    }
  end

  defp collect_current_system_metrics do
    # Collect metrics from various system components
    %{
      orchestrator: collect_orchestrator_metrics(),
      task_distributor: collect_task_distributor_metrics(),
      health_monitor: collect_health_monitor_metrics(),
      domain_bridge: collect_domain_bridge_metrics(),
      system_resources: collect_system_resource_metrics()
    }
  end

  defp collect_orchestrator_metrics do
    case PrismaticTrinityNexus.AgentOrchestrator.get_deployment_status() do
      deployment_status ->
        %{
          total_investigations: deployment_status.total_investigations,
          total_deployed_agents: deployment_status.total_deployed_agents,
          system_health_score: deployment_status.system_health.score,
          utilization_percentage: deployment_status.system_health.utilization_percentage
        }
    end
  catch
    _, _ ->
      %{
        total_investigations: 0,
        total_deployed_agents: 0,
        system_health_score: 0.5,
        utilization_percentage: 0
      }
  end

  defp collect_task_distributor_metrics do
    case PrismaticTrinityNexus.AgentOrchestrator.TaskDistributor.get_workload_distribution() do
      workload ->
        %{
          active_tasks: workload.active_tasks,
          queued_tasks: workload.queued_tasks,
          total_completed: workload.total_completed,
          system_utilization_percentage: workload.system_utilization.utilization_percentage
        }
    end
  catch
    _, _ ->
      %{
        active_tasks: 0,
        queued_tasks: 0,
        total_completed: 0,
        system_utilization_percentage: 0
      }
  end

  defp collect_health_monitor_metrics do
    case PrismaticTrinityNexus.AgentOrchestrator.HealthMonitor.get_health_status() do
      health_status ->
        %{
          total_agents: health_status.overview.total_agents,
          healthy_agents: health_status.overview.healthy,
          degraded_agents: health_status.overview.degraded,
          failed_agents: health_status.overview.failed,
          health_percentage: health_status.overview.health_percentage,
          circuit_breakers: health_status.circuit_breakers
        }
    end
  catch
    _, _ ->
      %{
        total_agents: 0,
        healthy_agents: 0,
        degraded_agents: 0,
        failed_agents: 0,
        health_percentage: 100,
        circuit_breakers: 0
      }
  end

  defp collect_domain_bridge_metrics do
    case PrismaticTrinityNexus.AgentOrchestrator.DomainBridge.get_bridge_status() do
      bridge_status ->
        %{
          active_bridges: bridge_status.active_bridges,
          message_queue_size: bridge_status.message_queue_size,
          correlation_cache_size: bridge_status.correlation_cache_size
        }
    end
  catch
    _, _ ->
      %{
        active_bridges: 0,
        message_queue_size: 0,
        correlation_cache_size: 0
      }
  end

  defp collect_system_resource_metrics do
    # Collect system resource metrics
    memory_usage = :erlang.memory()

    %{
      total_memory_bytes: Keyword.get(memory_usage, :total),
      process_memory_bytes: Keyword.get(memory_usage, :processes),
      system_memory_bytes: Keyword.get(memory_usage, :system),
      atom_memory_bytes: Keyword.get(memory_usage, :atom),
      process_count: :erlang.system_info(:process_count),
      port_count: :erlang.system_info(:port_count)
    }
  end

  defp update_aggregated_metrics(current_metrics, aggregated_metrics) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    Enum.reduce(@aggregation_intervals, aggregated_metrics, fn {interval, _duration}, acc ->
      interval_key = get_interval_key(timestamp, interval)
      current_interval_metrics = Map.get(acc, interval, %{})
      updated_interval = Map.put(current_interval_metrics, interval_key, current_metrics)

      # Keep only recent intervals
      pruned_interval = prune_old_intervals(updated_interval, interval)

      Map.put(acc, interval, pruned_interval)
    end)
  end

  defp update_performance_trends(current_metrics, performance_trends) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()

    # Calculate trends for key performance indicators
    kpis = [
      :system_health_score,
      :utilization_percentage,
      :health_percentage,
      :total_deployed_agents
    ]

    Enum.reduce(kpis, performance_trends, fn kpi, acc ->
      current_value = extract_kpi_value(kpi, current_metrics)
      trend_data = Map.get(acc, kpi, [])

      # Add current data point
      new_point = %{timestamp: timestamp, value: current_value}
      updated_trend = [new_point | trend_data] |> Enum.take(100) # Keep last 100 points

      # Calculate trend direction
      trend_direction = calculate_trend_direction(updated_trend)

      Map.put(acc, kpi, %{
        data_points: updated_trend,
        trend_direction: trend_direction,
        current_value: current_value,
        last_updated: timestamp
      })
    end)
  end

  defp update_health_indicators(current_metrics, health_indicators) do
    indicators = %{
      overall_system_health: calculate_overall_health(current_metrics),
      agent_performance: calculate_agent_performance(current_metrics),
      resource_utilization: calculate_resource_utilization(current_metrics),
      communication_efficiency: calculate_communication_efficiency(current_metrics)
    }

    Map.merge(health_indicators, indicators)
  end

  defp build_system_metrics_report(state) do
    current_time = DateTime.utc_now() |> DateTime.truncate(:second)

    %{
      timestamp: current_time,
      system_overview: build_system_overview(state),
      performance_trends: build_performance_trends_summary(state.performance_trends),
      health_indicators: state.health_indicators,
      domain_utilization: calculate_domain_utilization(state),
      recent_metrics: get_recent_metrics(state.raw_metrics, 300_000), # Last 5 minutes
      alerts: check_all_alert_conditions(state)
    }
  end

  defp build_system_overview(state) do
    latest_metrics = get_latest_aggregated_metrics(state.aggregated_metrics)

    %{
      investigations: Map.get(latest_metrics, :total_investigations, 0),
      deployed_agents: Map.get(latest_metrics, :total_deployed_agents, 0),
      active_tasks: Map.get(latest_metrics, :active_tasks, 0),
      system_health: Map.get(latest_metrics, :system_health_score, 0.5),
      resource_utilization: Map.get(latest_metrics, :utilization_percentage, 0),
      agent_health: Map.get(latest_metrics, :health_percentage, 100)
    }
  end

  defp build_performance_trends_summary(performance_trends) do
    Enum.into(performance_trends, %{}, fn {kpi, trend_data} ->
      summary = %{
        current_value: trend_data.current_value,
        trend_direction: trend_data.trend_direction,
        data_points_count: length(trend_data.data_points),
        last_updated: trend_data.last_updated
      }

      {kpi, summary}
    end)
  end

  defp extract_performance_trends(interval, from_time, to_time, state) do
    from_unix = DateTime.to_unix(from_time)
    to_unix = DateTime.to_unix(to_time)

    case Map.get(state.performance_trends, interval) do
      nil ->
        %{error: :interval_not_found}

      trend_data ->
        filtered_points = Enum.filter(trend_data.data_points, fn point ->
          point.timestamp >= from_unix and point.timestamp <= to_unix
        end)

        %{
          interval: interval,
          from_time: from_time,
          to_time: to_time,
          data_points: filtered_points,
          trend_direction: calculate_trend_direction(filtered_points),
          summary_stats: calculate_summary_stats(filtered_points)
        }
    end
  end

  defp extract_agent_specific_metrics(agent_id, state) do
    # Extract metrics specific to an agent
    agent_metrics = get_raw_metrics_for_agent(agent_id, state.raw_metrics)

    %{
      agent_id: agent_id,
      total_tasks: count_agent_tasks(agent_metrics),
      success_rate: calculate_agent_success_rate(agent_metrics),
      average_processing_time: calculate_average_processing_time(agent_metrics),
      performance_trend: calculate_agent_performance_trend(agent_metrics),
      last_activity: get_last_agent_activity(agent_metrics)
    }
  end

  defp calculate_domain_utilization(state) do
    latest_metrics = get_latest_aggregated_metrics(state.aggregated_metrics)

    # Calculate utilization for each domain
    domains = [
      :supreme_command, :tactical_command, :domain_expertise,
      :tactical_execution, :intelligence_ops, :security_ops
    ]

    domain_stats = Enum.into(domains, %{}, fn domain ->
      utilization = calculate_domain_specific_utilization(domain, latest_metrics, state)
      {domain, utilization}
    end)

    %{
      domains: domain_stats,
      overall_utilization: calculate_overall_utilization(domain_stats),
      peak_utilization_domain: find_peak_utilization_domain(domain_stats),
      utilization_balance: calculate_utilization_balance(domain_stats)
    }
  end

  # Helper functions

  defp initialize_aggregated_metrics do
    Enum.into(@aggregation_intervals, %{}, fn {interval, _} ->
      {interval, %{}}
    end)
  end

  defp initialize_alert_thresholds do
    %{
      system_health_score: %{min: 0.7, max: 1.0},
      utilization_percentage: %{min: 0, max: 85},
      health_percentage: %{min: 80, max: 100},
      memory_usage_mb: %{min: 0, max: 1024}
    }
  end

  defp add_metric_to_raw_storage(metric_entry, raw_metrics) do
    timestamp_key = DateTime.to_unix(metric_entry.timestamp)
    current_batch = Map.get(raw_metrics, timestamp_key, [])
    updated_batch = [metric_entry | current_batch]

    Map.put(raw_metrics, timestamp_key, updated_batch)
  end

  defp check_alert_thresholds(metric_entry, alert_thresholds) do
    case Map.get(alert_thresholds, metric_entry.name) do
      nil ->
        :ok

      threshold ->
        if metric_entry.value < threshold.min or metric_entry.value > threshold.max do
          Logger.warning("Metric alert: #{metric_entry.name} = #{metric_entry.value} (threshold: #{threshold.min}-#{threshold.max})")
        end
    end
  end

  defp get_interval_key(timestamp, interval) do
    truncated =
      case interval do
        :minute ->
          %{timestamp | second: 0, microsecond: {0, 0}}

        :hour ->
          %{timestamp | minute: 0, second: 0, microsecond: {0, 0}}

        :day ->
          %{timestamp | hour: 0, minute: 0, second: 0, microsecond: {0, 0}}
      end

    DateTime.to_unix(truncated)
  end

  defp prune_old_intervals(interval_metrics, interval) do
    current_time = DateTime.utc_now() |> DateTime.to_unix()

    retention_period = case interval do
      :minute -> 24 * 60      # 24 hours of minutes
      :hour -> 7 * 24         # 7 days of hours
      :day -> 30              # 30 days
    end

    cutoff_time = current_time - retention_period

    interval_metrics
    |> Enum.filter(fn {interval_key, _} -> interval_key >= cutoff_time end)
    |> Enum.into(%{})
  end

  defp extract_kpi_value(kpi, metrics) do
    case kpi do
      :system_health_score ->
        get_in(metrics, [:orchestrator, :system_health_score]) || 0.5
      :utilization_percentage ->
        get_in(metrics, [:orchestrator, :utilization_percentage]) || 0
      :health_percentage ->
        get_in(metrics, [:health_monitor, :health_percentage]) || 100
      :total_deployed_agents ->
        get_in(metrics, [:orchestrator, :total_deployed_agents]) || 0
      _ ->
        0
    end
  end

  defp calculate_trend_direction(data_points) when length(data_points) < 2, do: :stable

  defp calculate_trend_direction(data_points) do
    sorted_points = Enum.sort_by(data_points, & &1.timestamp)
    recent_points = Enum.take(sorted_points, -10) # Last 10 points

    if length(recent_points) < 2 do
      :stable
    else
      first_value = List.first(recent_points).value
      last_value = List.last(recent_points).value

      cond do
        last_value > first_value * 1.05 -> :increasing
        last_value < first_value * 0.95 -> :decreasing
        true -> :stable
      end
    end
  end

  defp calculate_overall_health(current_metrics) do
    health_score = extract_kpi_value(:system_health_score, current_metrics)
    utilization = extract_kpi_value(:utilization_percentage, current_metrics)
    agent_health = extract_kpi_value(:health_percentage, current_metrics)

    # Weighted health calculation
    overall = (health_score * 0.4) + ((100 - utilization) / 100 * 0.3) + (agent_health / 100 * 0.3)

    %{
      score: overall,
      status: health_status(overall),
      components: %{
        system_health: health_score,
        utilization_health: (100 - utilization) / 100,
        agent_health: agent_health / 100
      }
    }
  end

  defp calculate_agent_performance(current_metrics) do
    total_agents = get_in(current_metrics, [:health_monitor, :total_agents]) || 1
    healthy_agents = get_in(current_metrics, [:health_monitor, :healthy_agents]) || 0

    performance_ratio = if total_agents > 0, do: healthy_agents / total_agents, else: 1.0

    %{
      performance_ratio: performance_ratio,
      total_agents: total_agents,
      healthy_agents: healthy_agents,
      status: performance_status(performance_ratio)
    }
  end

  defp calculate_resource_utilization(current_metrics) do
    memory_total = get_in(current_metrics, [:system_resources, :total_memory_bytes]) || 1
    memory_processes = get_in(current_metrics, [:system_resources, :process_memory_bytes]) || 0
    process_count = get_in(current_metrics, [:system_resources, :process_count]) || 0

    memory_utilization = memory_processes / memory_total

    %{
      memory_utilization: memory_utilization,
      process_count: process_count,
      status: utilization_status(memory_utilization)
    }
  end

  defp calculate_communication_efficiency(current_metrics) do
    active_bridges = get_in(current_metrics, [:domain_bridge, :active_bridges]) || 0
    queue_size = get_in(current_metrics, [:domain_bridge, :message_queue_size]) || 0

    efficiency = if active_bridges > 0, do: max(0, 1 - (queue_size / (active_bridges * 10))), else: 1.0

    %{
      efficiency_ratio: efficiency,
      active_bridges: active_bridges,
      queue_backlog: queue_size,
      status: efficiency_status(efficiency)
    }
  end

  defp get_latest_aggregated_metrics(aggregated_metrics) do
    case Map.get(aggregated_metrics, :minute) do
      nil -> %{}
      minute_metrics ->
        case Enum.max_by(minute_metrics, fn {timestamp, _} -> timestamp end, &>=/2, fn -> nil end) do
          nil -> %{}
          {_, metrics} -> metrics
        end
    end
  end

  defp get_recent_metrics(raw_metrics, duration_ms) do
    current_time = DateTime.utc_now() |> DateTime.to_unix()
    cutoff_time = current_time - div(duration_ms, 1000)

    raw_metrics
    |> Enum.filter(fn {timestamp, _} -> timestamp >= cutoff_time end)
    |> Enum.flat_map(fn {_, metrics_batch} -> metrics_batch end)
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
  end

  defp check_all_alert_conditions(state) do
    latest_metrics = get_latest_aggregated_metrics(state.aggregated_metrics)
    alerts = []

    # Check system health
    alerts = if extract_kpi_value(:system_health_score, latest_metrics) < 0.7 do
      [%{type: :system_health, severity: :warning, message: "System health below threshold"} | alerts]
    else
      alerts
    end

    # Check utilization
    alerts = if extract_kpi_value(:utilization_percentage, latest_metrics) > 85 do
      [%{type: :utilization, severity: :critical, message: "System utilization critically high"} | alerts]
    else
      alerts
    end

    alerts
  end

  defp calculate_domain_specific_utilization(_domain, _latest_metrics, _state) do
    # Mock domain-specific utilization calculation
    base_utilization = :rand.uniform(80)

    %{
      utilization_percentage: base_utilization,
      active_agents: :rand.uniform(5),
      completed_tasks: :rand.uniform(50),
      average_response_time: :rand.uniform(2000) + 500
    }
  end

  defp calculate_overall_utilization(domain_stats) do
    if map_size(domain_stats) > 0 do
      total_utilization = Enum.reduce(domain_stats, 0, fn {_, stats}, acc ->
        acc + stats.utilization_percentage
      end)
      total_utilization / map_size(domain_stats)
    else
      0
    end
  end

  defp find_peak_utilization_domain(domain_stats) do
    case Enum.max_by(domain_stats, fn {_, stats} -> stats.utilization_percentage end, &>=/2, fn -> nil end) do
      nil -> :none
      {domain, _} -> domain
    end
  end

  defp calculate_utilization_balance(domain_stats) do
    utilizations = Enum.map(domain_stats, fn {_, stats} -> stats.utilization_percentage end)

    if length(utilizations) > 0 do
      avg = Enum.sum(utilizations) / length(utilizations)
      variance = Enum.reduce(utilizations, 0, fn util, acc ->
        acc + :math.pow(util - avg, 2)
      end) / length(utilizations)

      standard_deviation = :math.sqrt(variance)

      balance_score = max(0, 1 - (standard_deviation / 100))

      %{
        balance_score: balance_score,
        standard_deviation: standard_deviation,
        status: balance_status(balance_score)
      }
    else
      %{balance_score: 1.0, standard_deviation: 0, status: :perfect}
    end
  end

  defp get_raw_metrics_for_agent(agent_id, raw_metrics) do
    raw_metrics
    |> Enum.flat_map(fn {_, metrics_batch} -> metrics_batch end)
    |> Enum.filter(fn metric ->
      case metric.metadata do
        %{agent_id: ^agent_id} -> true
        _ -> false
      end
    end)
  end

  defp count_agent_tasks(agent_metrics) do
    length(agent_metrics)
  end

  defp calculate_agent_success_rate(agent_metrics) do
    if length(agent_metrics) > 0 do
      successful = Enum.count(agent_metrics, fn metric ->
        Map.get(metric.metadata, :status) == :success
      end)
      successful / length(agent_metrics)
    else
      1.0
    end
  end

  defp calculate_average_processing_time(agent_metrics) do
    processing_times = Enum.map(agent_metrics, fn metric ->
      Map.get(metric.metadata, :processing_time_ms, 1000)
    end)

    if length(processing_times) > 0 do
      Enum.sum(processing_times) / length(processing_times)
    else
      0
    end
  end

  defp calculate_agent_performance_trend(agent_metrics) do
    if length(agent_metrics) >= 5 do
      recent_metrics = Enum.take(agent_metrics, -10)
      success_rate = calculate_agent_success_rate(recent_metrics)

      cond do
        success_rate >= 0.9 -> :excellent
        success_rate >= 0.7 -> :good
        success_rate >= 0.5 -> :declining
        true -> :poor
      end
    else
      :insufficient_data
    end
  end

  defp get_last_agent_activity(agent_metrics) do
    case Enum.max_by(agent_metrics, & &1.timestamp, DateTime, fn -> nil end) do
      nil -> nil
      metric -> metric.timestamp
    end
  end

  defp calculate_summary_stats(data_points) do
    if length(data_points) > 0 do
      values = Enum.map(data_points, & &1.value)
      %{
        count: length(values),
        min: Enum.min(values),
        max: Enum.max(values),
        average: Enum.sum(values) / length(values),
        median: calculate_median(values)
      }
    else
      %{count: 0, min: 0, max: 0, average: 0, median: 0}
    end
  end

  defp calculate_median(values) do
    sorted = Enum.sort(values)
    length = length(sorted)

    if rem(length, 2) == 0 do
      (Enum.at(sorted, div(length, 2) - 1) + Enum.at(sorted, div(length, 2))) / 2
    else
      Enum.at(sorted, div(length, 2))
    end
  end

  # Status helper functions

  defp health_status(score) when score >= 0.9, do: :excellent
  defp health_status(score) when score >= 0.7, do: :good
  defp health_status(score) when score >= 0.5, do: :degraded
  defp health_status(_), do: :critical

  defp performance_status(ratio) when ratio >= 0.9, do: :excellent
  defp performance_status(ratio) when ratio >= 0.7, do: :good
  defp performance_status(ratio) when ratio >= 0.5, do: :degraded
  defp performance_status(_), do: :poor

  defp utilization_status(ratio) when ratio < 0.5, do: :low
  defp utilization_status(ratio) when ratio < 0.8, do: :normal
  defp utilization_status(ratio) when ratio < 0.95, do: :high
  defp utilization_status(_), do: :critical

  defp efficiency_status(ratio) when ratio >= 0.9, do: :excellent
  defp efficiency_status(ratio) when ratio >= 0.7, do: :good
  defp efficiency_status(ratio) when ratio >= 0.5, do: :acceptable
  defp efficiency_status(_), do: :poor

  defp balance_status(score) when score >= 0.9, do: :excellent
  defp balance_status(score) when score >= 0.7, do: :good
  defp balance_status(score) when score >= 0.5, do: :unbalanced
  defp balance_status(_), do: :severely_unbalanced

  defp cleanup_old_metrics(state) do
    current_time = DateTime.utc_now() |> DateTime.to_unix()
    cutoff_time = current_time - div(@metrics_retention_period, 1000)

    cleaned_raw_metrics = state.raw_metrics
    |> Enum.filter(fn {timestamp, _} -> timestamp >= cutoff_time end)
    |> Enum.into(%{})

    %{state | raw_metrics: cleaned_raw_metrics}
  end

  defp generate_metric_id do
    :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
  end

  defp schedule_collection do
    Process.send_after(__MODULE__, :collect_metrics, @collection_interval)
  end

  defp schedule_cleanup do
    Process.send_after(__MODULE__, :cleanup_metrics, @metrics_retention_period)
  end
end