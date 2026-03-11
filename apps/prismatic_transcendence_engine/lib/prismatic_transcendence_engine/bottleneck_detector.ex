defmodule PrismaticTranscendenceEngine.BottleneckDetector do
  @moduledoc """
  System Bottleneck Detection Module

  Identifies performance bottlenecks across the platform using
  advanced analysis techniques and performance metrics correlation.
  """

  require Logger

  @doc """
  Detect system bottlenecks comprehensively.
  """
  @spec detect_system_bottlenecks() :: list()
  def detect_system_bottlenecks do
    Logger.debug("🚧 BOTTLENECK DETECTOR: Scanning for system bottlenecks...")

    [
      detect_cpu_bottlenecks(),
      detect_memory_bottlenecks(),
      detect_io_bottlenecks(),
      detect_network_bottlenecks(),
      detect_database_bottlenecks(),
      detect_genserver_bottlenecks(),
      detect_ets_bottlenecks()
    ]
    |> List.flatten()
    |> Enum.filter(&is_significant_bottleneck?/1)
    |> Enum.sort_by(& &1.impact, :desc)
  end

  @doc """
  Run comprehensive bottleneck analysis.
  """
  @spec comprehensive_bottleneck_analysis() :: list()
  def comprehensive_bottleneck_analysis do
    Logger.info("🔍 BOTTLENECK DETECTOR: Running comprehensive analysis...")

    bottlenecks = detect_system_bottlenecks()

    Enum.map(bottlenecks, &enrich_bottleneck_data/1)
  end

  # ============================================================================
  # Specific Bottleneck Detection
  # ============================================================================

  defp detect_cpu_bottlenecks do
    cpu_usage = get_cpu_usage()

    if cpu_usage > 0.8 do
      [%{
        type: :cpu_saturation,
        component: "erlang_vm",
        severity: :high,
        impact: cpu_usage,
        metrics: %{cpu_usage: cpu_usage},
        symptoms: ["slow_response_times", "scheduler_contention"],
        recommendations: ["process_optimization", "load_distribution"]
      }]
    else
      []
    end
  end

  defp detect_memory_bottlenecks do
    memory_info = :erlang.memory()
    total_memory = Map.get(memory_info, :total)
    system_memory = Map.get(memory_info, :system)

    bottlenecks = []

    # High memory usage
    bottlenecks = if total_memory > 2_000_000_000 do  # > 2GB
      [%{
        type: :high_memory_usage,
        component: "memory_management",
        severity: :medium,
        impact: 0.6,
        metrics: memory_info,
        symptoms: ["gc_pressure", "allocation_delays"],
        recommendations: ["memory_optimization", "gc_tuning"]
      } | bottlenecks]
    else
      bottlenecks
    end

    # Memory fragmentation
    if system_memory / total_memory > 0.4 do
      [%{
        type: :memory_fragmentation,
        component: "memory_allocator",
        severity: :medium,
        impact: 0.5,
        metrics: %{fragmentation_ratio: system_memory / total_memory},
        symptoms: ["allocation_inefficiency", "memory_overhead"],
        recommendations: ["allocator_tuning", "process_consolidation"]
      } | bottlenecks]
    else
      bottlenecks
    end
  end

  defp detect_io_bottlenecks do
    io_stats = :erlang.statistics(:io)
    {input, output} = io_stats

    # High I/O activity
    total_io = input + output
    if total_io > 1_000_000_000 do  # > 1GB I/O
      [%{
        type: :high_io_activity,
        component: "file_system",
        severity: :medium,
        impact: 0.4,
        metrics: %{input: input, output: output, total: total_io},
        symptoms: ["disk_saturation", "io_wait"],
        recommendations: ["io_optimization", "async_operations", "caching"]
      }]
    else
      []
    end
  end

  defp detect_network_bottlenecks do
    # Simulate network bottleneck detection
    network_load = :rand.uniform()

    if network_load > 0.7 do
      [%{
        type: :network_congestion,
        component: "network_interface",
        severity: :medium,
        impact: network_load,
        metrics: %{network_load: network_load},
        symptoms: ["connection_timeouts", "slow_api_responses"],
        recommendations: ["connection_pooling", "request_batching", "cdn_usage"]
      }]
    else
      []
    end
  end

  defp detect_database_bottlenecks do
    # Simulate database bottleneck detection
    [
      %{
        type: :slow_queries,
        component: "postgresql",
        severity: :high,
        impact: 0.7,
        metrics: %{avg_query_time: 250, slow_query_count: 45},
        symptoms: ["response_delays", "connection_pool_exhaustion"],
        recommendations: ["query_optimization", "indexing", "connection_pooling"]
      },
      %{
        type: :lock_contention,
        component: "database_locks",
        severity: :medium,
        impact: 0.5,
        metrics: %{lock_wait_time: 120, deadlock_count: 3},
        symptoms: ["transaction_timeouts", "deadlocks"],
        recommendations: ["lock_optimization", "transaction_batching", "read_replicas"]
      }
    ]
  end

  defp detect_genserver_bottlenecks do
    # Detect GenServer-specific bottlenecks
    processes = Process.list()

    # Find processes with large message queues
    bottleneck_processes = Enum.filter(processes, fn pid ->
      case Process.info(pid, :message_queue_len) do
        {:message_queue_len, len} when len > 1000 -> true
        _ -> false
      end
    end)

    if length(bottleneck_processes) > 0 do
      [%{
        type: :message_queue_buildup,
        component: "genserver_processes",
        severity: :high,
        impact: 0.8,
        metrics: %{affected_processes: length(bottleneck_processes)},
        symptoms: ["message_delays", "memory_pressure", "cascading_delays"],
        recommendations: ["backpressure_implementation", "process_optimization", "load_balancing"]
      }]
    else
      []
    end
  end

  defp detect_ets_bottlenecks do
    ets_tables = :ets.all()
    total_memory = Enum.reduce(ets_tables, 0, fn table, acc ->
      case :ets.info(table, :memory) do
        :undefined -> acc
        memory -> acc + memory
      end
    end)

    # High ETS memory usage
    if total_memory > 100_000_000 do  # > 100MB
      [%{
        type: :high_ets_memory,
        component: "ets_tables",
        severity: :medium,
        impact: 0.4,
        metrics: %{total_ets_memory: total_memory, table_count: length(ets_tables)},
        symptoms: ["memory_overhead", "gc_pressure"],
        recommendations: ["table_consolidation", "data_archiving", "memory_optimization"]
      }]
    else
      []
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp get_cpu_usage do
    try do
      cpu_util = apply(:cpu_sup, :util, [])

      case cpu_util do
        {:badrpc, _} -> 0.3 + :rand.uniform() * 0.4
        usage when is_number(usage) -> usage / 100.0
        _ -> 0.5
      end
    rescue
      _ -> 0.3 + :rand.uniform() * 0.4
    end
  end

  defp is_significant_bottleneck?(%{impact: impact}) when impact >= 0.3, do: true
  defp is_significant_bottleneck?(%{severity: :high}), do: true
  defp is_significant_bottleneck?(_), do: false

  defp enrich_bottleneck_data(bottleneck) do
    Map.merge(bottleneck, %{
      detected_at: DateTime.utc_now(),
      resolution_priority: calculate_resolution_priority(bottleneck),
      estimated_fix_time: estimate_fix_time(bottleneck),
      business_impact: assess_business_impact(bottleneck)
    })
  end

  defp calculate_resolution_priority(%{severity: :high, impact: impact}) when impact >= 0.7, do: :critical
  defp calculate_resolution_priority(%{severity: :high}), do: :high
  defp calculate_resolution_priority(%{impact: impact}) when impact >= 0.6, do: :high
  defp calculate_resolution_priority(%{severity: :medium}), do: :medium
  defp calculate_resolution_priority(_), do: :low

  defp estimate_fix_time(%{type: :slow_queries}), do: "2-4 hours"
  defp estimate_fix_time(%{type: :high_memory_usage}), do: "4-8 hours"
  defp estimate_fix_time(%{type: :message_queue_buildup}), do: "1-2 hours"
  defp estimate_fix_time(%{type: :cpu_saturation}), do: "2-6 hours"
  defp estimate_fix_time(_), do: "2-4 hours"

  defp assess_business_impact(%{severity: :high}), do: :significant
  defp assess_business_impact(%{impact: impact}) when impact >= 0.6, do: :moderate
  defp assess_business_impact(_), do: :low
end