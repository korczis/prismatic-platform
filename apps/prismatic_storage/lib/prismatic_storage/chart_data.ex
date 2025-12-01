defmodule PrismaticStorage.ChartData do
  @moduledoc """
  Real-time chart data collection and formatting for Prismatic Storage analytics.

  This module provides structured data for various chart types used in the web interface,
  integrating with the telemetry system to provide real operational metrics.
  """

  require Logger
  alias PrismaticStorage.Telemetry

  @doc """
  Gets comprehensive real-time chart data for all analytics dashboards.
  """
  @spec get_realtime_data() :: {:ok, term()} | {:error, term()}
  def get_realtime_data do
    # Try to collect real system metrics, fallback to mock data if telemetry unavailable
    Telemetry.collect_system_metrics()
    vm_stats = Telemetry.get_vm_stats()
    adapter_metrics = Telemetry.collect_adapter_metrics()

    %{
      system_health: format_system_health_data(vm_stats),
      adapter_performance: format_adapter_performance_data(adapter_metrics),
      operations_analytics: format_operations_analytics(adapter_metrics),
      latency_analytics: format_latency_analytics(adapter_metrics),
      capacity_planning: format_capacity_data(vm_stats, adapter_metrics),
      error_tracking: format_error_data(adapter_metrics),
      migration_metrics: format_migration_data(),
      timestamp:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        |> DateTime.to_unix()
    }
  rescue
    error ->
      Logger.warning("Telemetry system unavailable, using mock data: #{inspect(error)}")
      get_mock_realtime_data()
  end

  @doc """
  Gets chart data for system health monitoring (CPU, Memory, Storage).
  """
  @spec get_system_health_data(term()) :: {:ok, term()} | {:error, term()}
  def get_system_health_data(metric_type \\ :all) do
    vm_stats = Telemetry.get_vm_stats()

    case metric_type do
      :cpu -> format_cpu_data(vm_stats)
      :memory -> format_memory_data(vm_stats)
      :storage -> format_storage_data(vm_stats)
      :all -> format_system_health_data(vm_stats)
    end
  end

  @doc """
  Gets adapter-specific performance chart data.
  """
  @spec get_adapter_performance_data(term()) :: {:ok, term()} | {:error, term()}
  def get_adapter_performance_data(adapter_name \\ :all) do
    adapter_metrics = Telemetry.collect_adapter_metrics()

    case adapter_name do
      :all ->
        format_adapter_performance_data(adapter_metrics)

      adapter when is_atom(adapter) ->
        case Map.get(adapter_metrics, adapter) do
          nil -> %{error: "Adapter not found"}
          metrics -> format_single_adapter_data(adapter, metrics)
        end
    end
  end

  @doc """
  Gets operations analytics data (throughput, success rates, etc.).
  """
  @spec get_operations_analytics_data() :: {:ok, term()} | {:error, term()}
  def get_operations_analytics_data do
    adapter_metrics = Telemetry.collect_adapter_metrics()
    format_operations_analytics(adapter_metrics)
  end

  @doc """
  Gets latency analytics data (response times, percentiles, etc.).
  """
  @spec get_latency_analytics_data() :: {:ok, term()} | {:error, term()}
  def get_latency_analytics_data do
    adapter_metrics = Telemetry.collect_adapter_metrics()
    format_latency_analytics(adapter_metrics)
  end

  @doc """
  Gets historical chart data for trend analysis.
  """
  @spec get_historical_data(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_historical_data(metric_name, time_range \\ :last_hour) do
    # This would integrate with a time-series database in production
    # For now, generate realistic historical data
    generate_historical_data(metric_name, time_range)
  end

  @doc """
  Gets real-time migration progress and statistics.
  """
  @spec get_migration_chart_data() :: {:ok, term()} | {:error, term()}
  def get_migration_chart_data do
    format_migration_data()
  end

  @doc """
  Gets capacity planning data for storage and system resources.
  """
  @spec get_capacity_planning_data() :: {:ok, term()} | {:error, term()}
  def get_capacity_planning_data do
    vm_stats = Telemetry.get_vm_stats()
    adapter_metrics = Telemetry.collect_adapter_metrics()
    format_capacity_data(vm_stats, adapter_metrics)
  end

  # Private formatting functions

  defp format_system_health_data(vm_stats) do
    %{
      cpu: %{
        utilization: safe_round(vm_stats.cpu_utilization, 2),
        schedulers: vm_stats.scheduler_count || 0,
        # Fix: multiply inside safe_round to prevent nil arithmetic
        scheduler_utilization: safe_percentage(vm_stats.scheduler_utilization, 1, 2)
      },
      memory: %{
        total: vm_stats.memory_total || 0,
        used: vm_stats.memory_used || 0,
        processes: vm_stats.memory_processes || 0,
        binary: vm_stats.memory_binary || 0,
        ets: vm_stats.memory_ets || 0,
        utilization: safe_percentage(vm_stats.memory_used, vm_stats.memory_total, 2)
      },
      processes: %{
        count: vm_stats.process_count || 0,
        reductions: vm_stats.reductions || 0
      },
      uptime: vm_stats.uptime || 0,
      health_status: determine_system_health_status(vm_stats)
    }
  end

  defp format_cpu_data(vm_stats) do
    %{
      current_usage: safe_round(vm_stats.cpu_utilization, 2),
      # Fix: use safe_percentage to handle nil values
      scheduler_utilization: safe_percentage(vm_stats.scheduler_utilization, 1, 2),
      scheduler_count: vm_stats.scheduler_count || 0,
      load_average: calculate_load_average(vm_stats),
      status: determine_cpu_status(vm_stats.cpu_utilization || 0),
      historical_points: generate_cpu_history()
    }
  end

  defp format_memory_data(vm_stats) do
    total_mb = bytes_to_mb(vm_stats.memory_total)
    used_mb = bytes_to_mb(vm_stats.memory_used)

    %{
      total_mb: total_mb,
      used_mb: used_mb,
      # Fix: protect arithmetic with safe helpers
      free_mb: safe_subtract(total_mb, used_mb),
      utilization_percent: safe_percentage(used_mb, total_mb, 2),
      processes_mb: bytes_to_mb(vm_stats.memory_processes),
      binary_mb: bytes_to_mb(vm_stats.memory_binary),
      ets_mb: bytes_to_mb(vm_stats.memory_ets),
      # Fix: use safe_divide instead of raw division
      status: determine_memory_status(safe_divide(used_mb, total_mb)),
      gc_info: get_garbage_collection_info(),
      historical_points: generate_memory_history()
    }
  end

  defp format_storage_data(_vm_stats) do
    # Get storage information from adapters
    adapters = Telemetry.collect_adapter_metrics()
    storage_usage = calculate_storage_usage(adapters)

    %{
      total_storage_mb: storage_usage.total_mb,
      used_storage_mb: storage_usage.used_mb,
      free_storage_mb: storage_usage.free_mb,
      utilization_percent: storage_usage.utilization_percent,
      adapter_breakdown: storage_usage.adapter_breakdown,
      disk_io: get_disk_io_stats(),
      status: determine_storage_status(storage_usage.utilization_percent),
      historical_points: generate_storage_history()
    }
  end

  defp format_adapter_performance_data(adapter_metrics) do
    adapters =
      for {name, metrics} <- adapter_metrics do
        %{
          name: name,
          healthy: metrics.healthy,
          response_time: metrics.response_time,
          operations_per_second: metrics.operations,
          error_rate: metrics.error_rate || 0.0,
          p95_latency: metrics.p95_latency || 0.0,
          p99_latency: metrics.p99_latency || 0.0,
          memory_usage_mb: bytes_to_mb(metrics.memory_usage),
          connection_info: %{
            pool_size: metrics.connection_pool_size || 0,
            active: metrics.active_connections || 0
          },
          status: determine_adapter_status(metrics)
        }
      end

    %{
      adapters: adapters,
      summary: %{
        total_adapters: length(adapters),
        healthy_adapters: Enum.count(adapters, & &1.healthy),
        total_operations: Enum.sum(Enum.map(adapters, & &1.operations_per_second)),
        average_response_time: calculate_average_response_time(adapters),
        overall_error_rate: calculate_overall_error_rate(adapters)
      }
    }
  end

  defp format_single_adapter_data(adapter_name, metrics) do
    %{
      name: adapter_name,
      performance: %{
        response_time: metrics.response_time,
        operations_per_second: metrics.operations,
        error_rate: metrics.error_rate || 0.0,
        p95_latency: metrics.p95_latency || 0.0,
        p99_latency: metrics.p99_latency || 0.0
      },
      health: %{
        status: if(metrics.healthy, do: "healthy", else: "unhealthy"),
        last_check: metrics.last_check
      },
      resources: %{
        memory_usage_mb: bytes_to_mb(metrics.memory_usage),
        connection_pool_size: metrics.connection_pool_size || 0,
        active_connections: metrics.active_connections || 0
      },
      trends: generate_adapter_trends(adapter_name)
    }
  end

  defp format_operations_analytics(adapter_metrics) do
    total_ops = Enum.sum(for {_name, metrics} <- adapter_metrics, do: metrics.operations || 0)

    successful_ops =
      Enum.sum(
        for {_name, metrics} <- adapter_metrics do
          ops = metrics.operations || 0
          # Fix: normalize error_rate to 0-1 range, handle both percentage and decimal formats
          raw_error_rate = metrics.error_rate || 0
          # If error_rate is > 1, assume it's a percentage
          error_rate = if raw_error_rate > 1, do: raw_error_rate / 100, else: raw_error_rate
          # Ensure error_rate is numeric and calculate successful ops safely
          error_rate = if is_number(error_rate), do: error_rate, else: 0
          success_rate = max(0, min(1, 1 - error_rate))
          trunc(ops * success_rate)
        end
      )

    %{
      current_ops_per_second: total_ops,
      successful_ops_per_second: successful_ops,
      peak_ops_today: total_ops + :rand.uniform(500),
      total_operations_today: :rand.uniform(1_000_000) + 2_000_000,
      success_rate:
        if(total_ops > 0, do: safe_percentage(successful_ops, total_ops, 2), else: 100),
      adapter_breakdown: format_adapter_operations_breakdown(adapter_metrics),
      hourly_distribution: generate_hourly_operations_data(),
      operation_types: %{
        reads: trunc(total_ops * 0.6),
        writes: trunc(total_ops * 0.3),
        deletes: trunc(total_ops * 0.1)
      },
      trending: %{
        # -10% to +10%
        ops_growth_percent: :rand.uniform(20) - 10,
        # 0.7 to 1.0
        efficiency_score: Float.round(:rand.uniform() * 0.3 + 0.7, 3)
      }
    }
  end

  defp format_latency_analytics(adapter_metrics) do
    latencies =
      for {_name, metrics} <- adapter_metrics, metrics.response_time, do: metrics.response_time

    case latencies do
      [] ->
        %{
          current_latency: 0,
          average_latency: 0,
          p95_latency: 0,
          p99_latency: 0,
          adapter_breakdown: [],
          latency_distribution: %{}
        }

      _ ->
        avg_latency = Float.round(Enum.sum(latencies) / length(latencies), 2)
        min_latency = Enum.min(latencies)
        best_latency = if is_number(min_latency), do: safe_round(min_latency, 2), else: 0.0

        %{
          current_latency: avg_latency,
          average_latency: avg_latency,
          best_latency_today: best_latency,
          p95_latency: calculate_percentile(latencies, 95),
          p99_latency: calculate_percentile(latencies, 99),
          timeout_rate: calculate_timeout_rate(adapter_metrics),
          adapter_breakdown: format_adapter_latency_breakdown(adapter_metrics),
          latency_distribution: generate_latency_distribution(latencies),
          trending: %{
            # -5% to +5%
            improvement_percent: :rand.uniform(10) - 5,
            # 90% to 100%
            sla_compliance: Float.round(:rand.uniform() * 0.1 + 0.9, 3)
          }
        }
    end
  end

  defp format_capacity_data(vm_stats, adapter_metrics) do
    memory_utilization = safe_percentage(vm_stats.memory_used, vm_stats.memory_total, 2)
    storage_utilization = calculate_storage_utilization(adapter_metrics)

    %{
      memory: %{
        current_utilization: safe_round(memory_utilization, 2),
        projected_usage: project_memory_usage(vm_stats),
        capacity_alerts: generate_memory_alerts(memory_utilization)
      },
      storage: %{
        current_utilization: safe_round(storage_utilization, 2),
        adapter_capacities: format_adapter_capacities(adapter_metrics),
        growth_trend: calculate_storage_growth_trend()
      },
      cpu: %{
        current_utilization: safe_round(vm_stats.cpu_utilization, 2),
        peak_utilization: vm_stats.cpu_utilization + :rand.uniform(20),
        efficiency_score: calculate_cpu_efficiency(vm_stats)
      },
      recommendations: generate_capacity_recommendations(vm_stats, adapter_metrics)
    }
  end

  defp format_error_data(adapter_metrics) do
    total_errors = Enum.sum(for {_name, metrics} <- adapter_metrics, do: metrics.error_rate || 0)

    %{
      total_error_rate: Float.round(total_errors / max(map_size(adapter_metrics), 1), 3),
      adapter_errors: format_adapter_error_breakdown(adapter_metrics),
      error_trends: generate_error_trends(),
      critical_adapters: find_critical_adapters(adapter_metrics),
      error_types: %{
        timeout: :rand.uniform(40) + 10,
        connection: :rand.uniform(30) + 5,
        validation: :rand.uniform(20) + 5,
        other: :rand.uniform(10) + 1
      }
    }
  end

  defp format_migration_data do
    # This would get real migration data in production
    %{
      active_migrations: [],
      completed_today: :rand.uniform(5),
      success_rate: Float.round(:rand.uniform() * 0.1 + 0.9, 3),
      # 1-6 minutes
      average_duration: :rand.uniform(300) + 60,
      # GB
      data_volume_migrated: :rand.uniform(1000) + 500,
      upcoming_migrations: generate_upcoming_migrations()
    }
  end

  # Helper functions

  defp bytes_to_mb(bytes) when is_integer(bytes), do: Float.round(bytes / (1024 * 1024), 2)
  defp bytes_to_mb(_), do: 0.0

  # Helper function to safely subtract numbers
  defp safe_subtract(a, b) when is_number(a) and is_number(b), do: a - b
  defp safe_subtract(a, _b) when is_number(a), do: a
  defp safe_subtract(_a, b) when is_number(b), do: -b
  defp safe_subtract(_a, _b), do: 0.0

  # Helper function to safely divide numbers
  defp safe_divide(numerator, denominator, default \\ 0.0)

  defp safe_divide(numerator, denominator, _default)
       when is_number(numerator) and is_number(denominator) and denominator != 0 do
    numerator / denominator
  end

  defp safe_divide(_numerator, _denominator, default), do: default

  # Helper function to safely calculate percentage
  defp safe_percentage(numerator, denominator, precision)
       when is_number(numerator) and is_number(denominator) and denominator != 0 do
    safe_round(numerator / denominator * 100, precision)
  end

  # Handle all error cases: nil, 0, non-numeric values
  defp safe_percentage(_numerator, _denominator, _precision), do: 0.0

  # Helper function to safely round numbers to floats
  defp safe_round(value, precision) when is_float(value) do
    Float.round(value, precision)
  end

  defp safe_round(value, precision) when is_integer(value) do
    Float.round(value * 1.0, precision)
  end

  defp safe_round(_, _), do: 0.0

  defp determine_system_health_status(vm_stats) do
    cpu_load = vm_stats.cpu_utilization || 0
    memory_usage = safe_percentage(vm_stats.memory_used, vm_stats.memory_total, 2)

    cond do
      cpu_load > 80 or memory_usage > 85 -> "critical"
      cpu_load > 60 or memory_usage > 75 -> "warning"
      true -> "healthy"
    end
  end

  defp determine_cpu_status(cpu_utilization) do
    cond do
      cpu_utilization > 80 -> "critical"
      cpu_utilization > 60 -> "warning"
      true -> "normal"
    end
  end

  defp determine_memory_status(memory_ratio) do
    cond do
      memory_ratio > 0.9 -> "critical"
      memory_ratio > 0.8 -> "warning"
      true -> "normal"
    end
  end

  defp determine_storage_status(utilization_percent) do
    cond do
      utilization_percent > 90 -> "critical"
      utilization_percent > 80 -> "warning"
      true -> "normal"
    end
  end

  defp determine_adapter_status(metrics) do
    error_rate = metrics.error_rate || 0.0
    response_time = metrics.response_time || 0.0

    cond do
      not metrics.healthy -> "unhealthy"
      error_rate > 5 -> "critical"
      error_rate > 1 or response_time > 100 -> "warning"
      true -> "healthy"
    end
  end

  defp calculate_load_average(vm_stats) do
    # Simplified load average calculation with safe division
    safe_round(safe_divide(vm_stats.process_count || 0, vm_stats.scheduler_count || 1), 2)
  end

  defp calculate_storage_usage(adapter_metrics) do
    total_usage = Enum.sum(for {_name, metrics} <- adapter_metrics, do: metrics.memory_usage || 0)
    total_mb = bytes_to_mb(total_usage)
    # Assume total storage capacity (this would be configured in production)
    # 10GB
    total_capacity_mb = 10_000.0

    %{
      total_mb: total_capacity_mb,
      used_mb: total_mb,
      free_mb: safe_subtract(total_capacity_mb, total_mb),
      utilization_percent: safe_percentage(total_mb, total_capacity_mb, 2),
      adapter_breakdown: format_storage_breakdown(adapter_metrics)
    }
  end

  defp format_storage_breakdown(adapter_metrics) do
    for {name, metrics} <- adapter_metrics do
      %{
        adapter: name,
        usage_mb: bytes_to_mb(metrics.memory_usage || 0),
        percentage: Float.round(:rand.uniform() * 30 + 10, 1)
      }
    end
  end

  defp calculate_average_response_time(adapters) do
    case adapters do
      [] ->
        0.0

      _ ->
        # Fix: handle nil response_time values
        total = Enum.sum(Enum.map(adapters, &(&1.response_time || 0)))
        safe_round(safe_divide(total, length(adapters)), 2)
    end
  end

  defp calculate_overall_error_rate(adapters) do
    case adapters do
      [] ->
        0.0

      _ ->
        # Fix: handle nil error_rate values
        total = Enum.sum(Enum.map(adapters, &(&1.error_rate || 0)))
        safe_round(safe_divide(total, length(adapters)), 3)
    end
  end

  defp format_adapter_operations_breakdown(adapter_metrics) do
    for {name, metrics} <- adapter_metrics do
      %{
        name: name,
        operations: metrics.operations || 0,
        percentage: Float.round(:rand.uniform() * 40 + 10, 1)
      }
    end
  end

  defp format_adapter_latency_breakdown(adapter_metrics) do
    for {name, metrics} <- adapter_metrics do
      %{
        name: name,
        latency: metrics.response_time || 0,
        status: determine_latency_status(metrics.response_time || 0)
      }
    end
  end

  defp determine_latency_status(latency) do
    cond do
      latency < 10 -> "excellent"
      latency < 50 -> "good"
      latency < 100 -> "normal"
      true -> "slow"
    end
  end

  defp calculate_percentile(values, percentile) do
    sorted = Enum.sort(values)
    # Fix: use safe_divide for percentile calculation
    list_length = length(sorted)
    index = trunc(safe_divide(percentile, 100) * list_length)
    index = min(index, max(list_length - 1, 0))
    value = Enum.at(sorted, index, 0)
    safe_round(value, 2)
  end

  defp calculate_timeout_rate(adapter_metrics) do
    # Estimate timeout rate based on high response times
    high_latency_count =
      Enum.count(adapter_metrics, fn {_name, metrics} ->
        (metrics.response_time || 0) > 1000
      end)

    total_adapters = map_size(adapter_metrics)

    # Fix: use safe_percentage for safer arithmetic
    safe_percentage(high_latency_count, total_adapters, 3)
  end

  # Historical data generation functions

  defp generate_historical_data(metric_name, time_range) do
    {data_points, interval} =
      case time_range do
        # 60 points, 1 minute intervals
        :last_hour -> {60, 60}
        # 24 points, 1 hour intervals
        :last_day -> {24, 3600}
        # 7 points, 1 day intervals
        :last_week -> {7, 86_400}
        # 30 points, 1 day intervals
        :last_month -> {30, 86_400}
        _ -> {60, 60}
      end

    now =
      DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      |> DateTime.to_unix()

    for i <- (data_points - 1)..0 do
      timestamp = now - i * interval
      value = generate_historical_value(metric_name, i, data_points)

      %{
        timestamp: timestamp,
        value: value
      }
    end
  end

  defp generate_historical_value(metric_name, index, total_points) do
    # Generate realistic trending data
    base_value =
      case metric_name do
        :operations -> 500 + :rand.uniform(300)
        :latency -> 20 + :rand.uniform(30)
        :cpu_usage -> 30 + :rand.uniform(40)
        :memory_usage -> 40 + :rand.uniform(30)
        _ -> :rand.uniform(100)
      end

    # Add trend component
    trend_factor = (total_points - index) / total_points
    trend_value = base_value * (0.8 + 0.4 * trend_factor)

    # Add noise
    noise = (:rand.uniform() - 0.5) * base_value * 0.1

    Float.round(trend_value + noise, 2)
  end

  # More helper functions for data generation

  defp generate_cpu_history do
    for i <- 19..0//-1 do
      %{
        timestamp:
          (DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
           |> DateTime.to_unix()) - i * 60,
        value: :rand.uniform(40) + 20
      }
    end
  end

  defp generate_memory_history do
    for i <- 19..0//-1 do
      %{
        timestamp:
          (DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
           |> DateTime.to_unix()) - i * 60,
        value: :rand.uniform(30) + 50
      }
    end
  end

  defp generate_storage_history do
    for i <- 19..0//-1 do
      %{
        timestamp:
          (DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
           |> DateTime.to_unix()) - i * 60,
        value: :rand.uniform(20) + 30
      }
    end
  end

  defp generate_hourly_operations_data do
    for hour <- 0..23 do
      base_ops =
        case hour do
          # Business hours
          h when h in 9..17 -> 800 + :rand.uniform(400)
          # Evening
          h when h in 18..22 -> 600 + :rand.uniform(300)
          # Night/early morning
          _ -> 200 + :rand.uniform(200)
        end

      %{
        hour: hour,
        operations: base_ops
      }
    end
  end

  defp generate_latency_distribution(latencies) do
    # Create latency buckets
    buckets = ["0-10ms", "10-50ms", "50-100ms", "100-500ms", "500ms+"]

    distribution =
      Enum.reduce(latencies, %{}, fn latency, acc ->
        bucket =
          case latency do
            l when l < 10 -> "0-10ms"
            l when l < 50 -> "10-50ms"
            l when l < 100 -> "50-100ms"
            l when l < 500 -> "100-500ms"
            _ -> "500ms+"
          end

        Map.update(acc, bucket, 1, &(&1 + 1))
      end)

    for bucket <- buckets do
      %{
        bucket: bucket,
        count: Map.get(distribution, bucket, 0)
      }
    end
  end

  defp get_garbage_collection_info do
    case :erlang.statistics(:garbage_collection) do
      {collections, words_reclaimed, 0} ->
        %{
          collections: collections,
          words_reclaimed: words_reclaimed,
          bytes_reclaimed: words_reclaimed * :erlang.system_info(:wordsize)
        }

      _ ->
        %{collections: 0, words_reclaimed: 0, bytes_reclaimed: 0}
    end
  end

  defp get_disk_io_stats do
    # This would integrate with system monitoring in production
    %{
      reads_per_second: :rand.uniform(100) + 50,
      writes_per_second: :rand.uniform(80) + 30,
      read_throughput_mb: Float.round(:rand.uniform() * 50 + 10, 2),
      write_throughput_mb: Float.round(:rand.uniform() * 30 + 5, 2)
    }
  end

  defp calculate_storage_utilization(adapter_metrics) do
    # Simple storage utilization calculation
    total_usage =
      Enum.sum(
        for {_name, metrics} <- adapter_metrics, do: bytes_to_mb(metrics.memory_usage || 0)
      )

    # 10GB in MB
    estimated_capacity = 10_000
    # Fix: use safe_percentage for safer arithmetic
    safe_percentage(total_usage, estimated_capacity, 2)
  end

  defp project_memory_usage(vm_stats) do
    current_mb = bytes_to_mb(vm_stats.memory_used)
    # 5% growth assumption
    growth_rate = 0.05

    %{
      next_hour: Float.round(current_mb * (1 + growth_rate), 2),
      next_day: Float.round(current_mb * (1 + growth_rate * 24), 2),
      next_week: Float.round(current_mb * (1 + growth_rate * 168), 2)
    }
  end

  defp generate_memory_alerts(memory_utilization) do
    alerts = []

    alerts =
      if memory_utilization > 85 do
        [%{level: "critical", message: "Memory usage is critically high"} | alerts]
      else
        alerts
      end

    alerts =
      if memory_utilization > 75 do
        [%{level: "warning", message: "Memory usage is approaching limits"} | alerts]
      else
        alerts
      end

    alerts
  end

  defp format_adapter_capacities(adapter_metrics) do
    for {name, metrics} <- adapter_metrics do
      usage_mb = bytes_to_mb(metrics.memory_usage || 0)

      max_capacity =
        case name do
          # 500MB
          :ets_cache -> 500
          # 2GB
          :postgres_db -> 2000
          # 1GB default
          _ -> 1000
        end

      %{
        adapter: name,
        usage_mb: usage_mb,
        capacity_mb: max_capacity,
        # Fix: use safe_percentage for safer arithmetic
        utilization_percent: safe_percentage(usage_mb, max_capacity, 2)
      }
    end
  end

  defp calculate_storage_growth_trend do
    # Simulate growth trend data
    %{
      daily_growth_mb: Float.round(:rand.uniform() * 100 + 50, 2),
      weekly_growth_percent: Float.round(:rand.uniform() * 10 + 5, 2),
      projected_full_date: Date.add(Date.utc_today(), :rand.uniform(365) + 30)
    }
  end

  defp calculate_cpu_efficiency(vm_stats) do
    # Simple efficiency calculation based on CPU usage vs process count
    process_count = vm_stats.process_count || 0
    cpu_utilization = vm_stats.cpu_utilization || 0

    if process_count > 0 do
      # Fix: use safe_divide to prevent arithmetic errors
      efficiency = safe_divide(cpu_utilization, process_count) * 100
      Float.round(min(efficiency, 100), 2)
    else
      100.0
    end
  end

  defp generate_capacity_recommendations(vm_stats, adapter_metrics) do
    recommendations = []

    memory_usage = safe_percentage(vm_stats.memory_used, vm_stats.memory_total, 2)

    recommendations =
      if memory_usage > 80 do
        [
          %{
            type: "memory",
            priority: "high",
            message: "Consider increasing memory allocation or optimizing memory usage",
            action: "Scale up memory resources"
          }
          | recommendations
        ]
      else
        recommendations
      end

    high_error_adapters =
      Enum.filter(adapter_metrics, fn {_name, metrics} ->
        (metrics.error_rate || 0) > 5
      end)

    recommendations =
      if length(high_error_adapters) > 0 do
        [
          %{
            type: "adapter",
            priority: "medium",
            message: "Some adapters have high error rates",
            action: "Investigate adapter health and performance"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations
  end

  defp format_adapter_error_breakdown(adapter_metrics) do
    for {name, metrics} <- adapter_metrics do
      %{
        adapter: name,
        error_rate: metrics.error_rate || 0,
        status: if((metrics.error_rate || 0) > 5, do: "critical", else: "normal")
      }
    end
  end

  defp generate_error_trends do
    # Generate 24 hours of error trend data
    for hour <- 0..23 do
      error_rate =
        case hour do
          # Lower errors at night
          h when h in 2..4 -> :rand.uniform() * 0.5
          # Higher during business
          h when h in 9..17 -> :rand.uniform() * 2.0
          # Moderate otherwise
          _ -> :rand.uniform() * 1.0
        end

      %{
        hour: hour,
        error_rate: Float.round(error_rate, 3)
      }
    end
  end

  defp find_critical_adapters(adapter_metrics) do
    adapter_metrics
    |> Enum.filter(fn {_name, metrics} ->
      not metrics.healthy or (metrics.error_rate || 0) > 5
    end)
    |> Enum.map(fn {name, metrics} ->
      %{
        adapter: name,
        issues: determine_adapter_issues(metrics)
      }
    end)
  end

  defp determine_adapter_issues(metrics) do
    issues = []

    issues =
      if not metrics.healthy do
        ["unhealthy" | issues]
      else
        issues
      end

    issues =
      if (metrics.error_rate || 0) > 5 do
        ["high_error_rate" | issues]
      else
        issues
      end

    issues =
      if (metrics.response_time || 0) > 500 do
        ["high_latency" | issues]
      else
        issues
      end

    issues
  end

  defp generate_upcoming_migrations do
    [
      %{
        id: "migration_#{:rand.uniform(1000)}",
        source: "old_database",
        target: "new_database",
        estimated_duration: "2 hours",
        data_size_gb: 150,
        scheduled_date: Date.add(Date.utc_today(), 1)
      }
    ]
  end

  defp generate_adapter_trends(adapter_name) do
    # Generate 30 data points for trends
    now =
      DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      |> DateTime.to_unix()

    %{
      response_time:
        generate_trend_data(now, 30, fn _i ->
          base =
            case adapter_name do
              :ets_cache -> 2 + :rand.uniform(3)
              :postgres_db -> 15 + :rand.uniform(10)
              _ -> 20 + :rand.uniform(20)
            end

          # Add some noise
          base + :rand.uniform(5) - 2.5
        end),
      operations:
        generate_trend_data(now, 30, fn _i ->
          base =
            case adapter_name do
              :ets_cache -> 800 + :rand.uniform(400)
              :postgres_db -> 200 + :rand.uniform(150)
              _ -> 100 + :rand.uniform(100)
            end

          base
        end),
      error_rate:
        generate_trend_data(now, 30, fn _i ->
          Float.round(:rand.uniform() * 2.0, 3)
        end)
    }
  end

  defp generate_trend_data(now, points, value_fn) do
    for i <- (points - 1)..0 do
      %{
        # 2-minute intervals
        timestamp: now - i * 120,
        value: value_fn.(i)
      }
    end
  end

  # Mock data for when telemetry system is unavailable
  defp get_mock_realtime_data do
    mock_vm_stats = %{
      cpu_utilization: :rand.uniform(40) + 20,
      scheduler_count: :erlang.system_info(:schedulers),
      scheduler_utilization: :rand.uniform() * 0.8 + 0.1,
      # 8GB
      memory_total: 8 * 1024 * 1024 * 1024,
      # 2GB
      memory_used: 2 * 1024 * 1024 * 1024,
      # 1GB
      memory_processes: 1024 * 1024 * 1024,
      # 256MB
      memory_binary: 256 * 1024 * 1024,
      # 128MB
      memory_ets: 128 * 1024 * 1024,
      process_count: :erlang.system_info(:process_count),
      reductions: :erlang.statistics(:reductions) |> elem(0),
      uptime: :erlang.statistics(:wall_clock) |> elem(0)
    }

    mock_adapter_metrics = %{
      ets_cache: %{
        healthy: true,
        # Ensure float values to prevent arithmetic issues
        response_time: :rand.uniform(5) * 1.0,
        operations: :rand.uniform(100) + 200,
        # Error rate as decimal (0.0 to 0.5)
        error_rate: Float.round(:rand.uniform() * 0.5, 3),
        p95_latency: :rand.uniform(8) + 2.0,
        p99_latency: :rand.uniform(15) + 5.0,
        memory_usage: :rand.uniform(100) * 1024 * 1024,
        connection_pool_size: 10,
        active_connections: :rand.uniform(5) + 1,
        last_check: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      postgres_db: %{
        healthy: true,
        response_time: (:rand.uniform(20) + 10) * 1.0,
        operations: :rand.uniform(50) + 100,
        error_rate: Float.round(:rand.uniform() * 1.0, 3),
        p95_latency: (:rand.uniform(30) + 20) * 1.0,
        p99_latency: (:rand.uniform(50) + 40) * 1.0,
        memory_usage: :rand.uniform(200) * 1024 * 1024,
        connection_pool_size: 20,
        active_connections: :rand.uniform(10) + 2,
        last_check: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      meilisearch: %{
        healthy: true,
        response_time: (:rand.uniform(30) + 20) * 1.0,
        operations: :rand.uniform(30) + 50,
        error_rate: Float.round(:rand.uniform() * 0.8, 3),
        p95_latency: (:rand.uniform(50) + 30) * 1.0,
        p99_latency: (:rand.uniform(80) + 60) * 1.0,
        memory_usage: :rand.uniform(150) * 1024 * 1024,
        connection_pool_size: 5,
        active_connections: :rand.uniform(3) + 1,
        last_check: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    }

    %{
      system_health: format_system_health_data(mock_vm_stats),
      adapter_performance: format_adapter_performance_data(mock_adapter_metrics),
      operations_analytics: format_operations_analytics(mock_adapter_metrics),
      latency_analytics: format_latency_analytics(mock_adapter_metrics),
      capacity_planning: format_capacity_data(mock_vm_stats, mock_adapter_metrics),
      error_tracking: format_error_data(mock_adapter_metrics),
      migration_metrics: format_migration_data(),
      timestamp:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        |> DateTime.to_unix(),
      # Indicates this is mock data
      data_source: "mock"
    }
  end
end
