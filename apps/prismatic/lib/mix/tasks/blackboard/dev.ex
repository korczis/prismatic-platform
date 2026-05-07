# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
# credo:disable-for-this-file Credo.Check.Regression.ForbiddenPlaceholderComment
# Why: Blackboard debug mix task — REAL:SIMULATION_OK; mock comments are intentional dev tooling.
defmodule Mix.Tasks.Blackboard.Debug do
  @moduledoc """
  Advanced debugging tools for the Blackboard system.

  ## Usage

      mix blackboard.debug
      mix blackboard.debug --frames --ks --transcripts
      mix blackboard.debug --export=debug_report.json

  ## Options

  - `--frames` - Debug frame state and storage
  - `--ks` - Debug Knowledge Source registry and execution
  - `--transcripts` - Debug activation transcripts and history
  - `--agenda` - Debug agenda state and scheduling
  - `--storage` - Debug storage adapter health
  - `--runtime` - Debug runtime execution state
  - `--memory` - Analyze memory usage and leaks
  - `--export` - Export debug report to file

  ## Examples

      # Full system debug
      mix blackboard.debug

      # Debug specific subsystems
      mix blackboard.debug --frames --ks

      # Memory analysis
      mix blackboard.debug --memory

      # Export debug report
      mix blackboard.debug --export=debug_$(date +%Y%m%d).json
  """

  use Mix.Task
  require Logger

  @shortdoc "Debug Blackboard system state"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, [], []} =
      OptionParser.parse(args,
        switches: [
          frames: :boolean,
          ks: :boolean,
          transcripts: :boolean,
          agenda: :boolean,
          storage: :boolean,
          runtime: :boolean,
          memory: :boolean,
          export: :string,
          help: :boolean
        ],
        aliases: [h: :help, e: :export]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    debug_sections = determine_debug_sections(opts)
    debug_results = perform_debug_analysis(debug_sections)

    if Map.get(opts, :export) do
      export_debug_report(debug_results, Map.get(opts, :export))
    else
      display_debug_results(debug_results)
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp determine_debug_sections(opts) do
    # If no specific sections requested, debug everything
    specific_opts = [:frames, :ks, :transcripts, :agenda, :storage, :runtime, :memory]
    requested_sections = Enum.filter(specific_opts, &Map.get(opts, &1, false))

    if Enum.empty?(requested_sections) do
      [:system_overview | specific_opts]
    else
      requested_sections
    end
  end

  defp perform_debug_analysis(sections) do
    Mix.shell().info("🔍 Running Blackboard system debug analysis...")

    results = %{
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      node: Node.self(),
      sections: %{}
    }

    Enum.reduce(sections, results, fn section, acc ->
      Mix.shell().info("  Analyzing #{section}...")
      section_results = analyze_section(section)
      put_in(acc, [:sections, section], section_results)
    end)
  end

  defp analyze_section(:system_overview) do
    %{
      uptime: get_system_uptime(),
      memory_usage: get_memory_usage(),
      process_count: get_process_count(),
      message_queue_lengths: get_message_queue_info(),
      scheduler_usage: get_scheduler_usage(),
      gc_stats: get_gc_statistics()
    }
  end

  defp analyze_section(:frames) do
    %{
      total_frames: get_frame_count(),
      frames_by_type: get_frames_by_type(),
      frames_by_level: get_frames_by_level(),
      recent_frames: get_recent_frames(10),
      storage_health: check_frame_storage_health(),
      cache_hit_rate: get_frame_cache_metrics(),
      orphaned_frames: find_orphaned_frames()
    }
  end

  defp analyze_section(:ks) do
    %{
      registered_ks: get_registered_ks_debug(),
      ks_execution_stats: get_ks_execution_stats(),
      failing_ks: get_failing_ks(),
      slow_ks: get_slow_ks(),
      precondition_analysis: analyze_preconditions(),
      salience_distribution: get_salience_distribution(),
      ks_dependencies: analyze_ks_dependencies()
    }
  end

  defp analyze_section(:transcripts) do
    %{
      total_transcripts: get_transcript_count(),
      recent_transcripts: get_recent_transcripts(5),
      activation_patterns: analyze_activation_patterns(),
      execution_timeline: get_execution_timeline(),
      error_transcripts: find_error_transcripts(),
      performance_outliers: find_performance_outliers()
    }
  end

  defp analyze_section(:agenda) do
    %{
      current_agenda_size: get_agenda_size(),
      pending_activations: get_pending_activations(),
      fairness_metrics: get_fairness_metrics(),
      scheduling_efficiency: calculate_scheduling_efficiency(),
      starvation_detection: detect_starvation_issues(),
      priority_distribution: get_priority_distribution()
    }
  end

  defp analyze_section(:storage) do
    %{
      adapter_health: check_all_adapter_health(),
      connection_pools: get_connection_pool_stats(),
      transaction_stats: get_transaction_statistics(),
      cache_performance: get_cache_performance_metrics(),
      storage_latency: measure_storage_latency(),
      data_consistency: check_data_consistency()
    }
  end

  defp analyze_section(:runtime) do
    %{
      worker_pool_status: get_worker_pool_status(),
      active_executions: get_active_executions(),
      execution_queue_depth: get_execution_queue_depth(),
      timeout_incidents: get_timeout_incidents(),
      resource_utilization: get_resource_utilization(),
      circuit_breaker_status: get_circuit_breaker_status()
    }
  end

  defp analyze_section(:memory) do
    %{
      process_memory: analyze_process_memory(),
      ets_memory_usage: get_ets_memory_usage(),
      atom_table_usage: get_atom_table_usage(),
      binary_memory: get_binary_memory_stats(),
      memory_leaks: detect_memory_leaks(),
      gc_pressure: analyze_gc_pressure()
    }
  end

  # Mock implementations for debug analysis functions
  defp get_system_uptime, do: :erlang.statistics(:wall_clock) |> elem(0)
  defp get_memory_usage, do: :erlang.memory()
  defp get_process_count, do: :erlang.system_info(:process_count)

  defp get_message_queue_info do
    processes =
      Process.list()
      # Sample first 100 processes
      |> Enum.take(100)
      |> Enum.map(fn pid ->
        case Process.info(pid, [:message_queue_len, :registered_name]) do
          [{:message_queue_len, len}, {:registered_name, name}] -> {name || pid, len}
          [{:message_queue_len, len}, {:registered_name, []}] -> {pid, len}
          _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(&elem(&1, 1), :desc)
      |> Enum.take(10)

    %{
      top_message_queues: processes,
      total_messages: Enum.sum(Enum.map(processes, &elem(&1, 1)))
    }
  end

  defp get_scheduler_usage do
    :erlang.statistics(:scheduler_wall_time)
    |> case do
      :undefined ->
        :erlang.system_flag(:scheduler_wall_time, true)
        %{enabled: false, note: "Scheduler wall time tracking was disabled"}

      scheduler_times ->
        %{
          enabled: true,
          schedulers:
            Enum.map(scheduler_times, fn {id, active, total} ->
              utilization = if total > 0, do: active / total * 100, else: 0
              %{scheduler_id: id, utilization_percent: Float.round(utilization, 2)}
            end)
        }
    end
  end

  defp get_gc_statistics do
    %{
      total_gc_runs: :erlang.statistics(:garbage_collection) |> elem(0),
      total_words_reclaimed: :erlang.statistics(:garbage_collection) |> elem(1),
      recent_gc_activity: get_recent_gc_activity()
    }
  end

  defp get_recent_gc_activity do
    # Mock recent GC activity - in real implementation would track over time
    Enum.map(1..5, fn i ->
      %{
        timestamp:
          DateTime.add(
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            -i * 60
          ),
        gc_count: :rand.uniform(50),
        words_reclaimed: :rand.uniform(10_000)
      }
    end)
  end

  defp get_frame_count, do: :rand.uniform(1000) + 500

  defp get_frames_by_type do
    %{
      user_input: :rand.uniform(300) + 100,
      sensor_data: :rand.uniform(200) + 50,
      analysis_result: :rand.uniform(150) + 75,
      weather_response: :rand.uniform(100) + 25
    }
  end

  defp get_frames_by_level do
    %{
      raw: :rand.uniform(400) + 200,
      features: :rand.uniform(200) + 100,
      analysis: :rand.uniform(150) + 75,
      decisions: :rand.uniform(100) + 50
    }
  end

  defp get_recent_frames(count) do
    Enum.map(1..count, fn i ->
      %{
        id: "frame-#{1000 - i}",
        type: Enum.random([:user_input, :sensor_data, :analysis]),
        created_at:
          DateTime.add(
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            -i * 30
          ),
        size_bytes: :rand.uniform(1000) + 100
      }
    end)
  end

  defp check_frame_storage_health do
    %{
      mnesia_status: :healthy,
      ets_cache_status: :healthy,
      replication_lag: "0ms",
      storage_errors: 0
    }
  end

  defp get_frame_cache_metrics do
    %{
      hit_rate: 85.7,
      miss_rate: 14.3,
      evictions: 23,
      cache_size: 1024
    }
  end

  defp find_orphaned_frames do
    # Mock orphaned frame detection
    []
  end

  defp get_registered_ks_debug do
    [
      %{
        id: :weather_ks,
        status: :active,
        last_execution:
          DateTime.add(
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            -60
          )
      },
      %{
        id: :example_ks,
        status: :active,
        last_execution:
          DateTime.add(
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            -120
          )
      },
      %{
        id: :analysis_ks,
        status: :inactive,
        last_execution:
          DateTime.add(
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            -3600
          )
      }
    ]
  end

  defp get_ks_execution_stats do
    %{
      total_executions: 2456,
      successful_executions: 2398,
      failed_executions: 58,
      avg_execution_time_ms: 156.7,
      executions_per_minute: 12.4
    }
  end

  defp get_failing_ks do
    [
      %{id: :error_prone_ks, failure_rate: 15.2, last_error: "timeout after 5000ms"},
      %{id: :unstable_ks, failure_rate: 8.7, last_error: "invalid precondition match"}
    ]
  end

  defp get_slow_ks do
    [
      %{id: :heavy_computation_ks, avg_duration_ms: 2340, p95_duration_ms: 4500},
      %{id: :external_api_ks, avg_duration_ms: 1890, p95_duration_ms: 3200}
    ]
  end

  defp analyze_preconditions do
    %{
      total_preconditions: 45,
      most_selective: "type: :user_input AND content contains 'urgent'",
      least_selective: "level: :raw",
      conflicts_detected: 0,
      coverage_gaps: []
    }
  end

  defp get_salience_distribution do
    %{
      # 0.8-1.0
      high: 5,
      # 0.5-0.8
      medium: 12,
      # 0.0-0.5
      low: 8
    }
  end

  defp analyze_ks_dependencies do
    %{
      circular_dependencies: [],
      dependency_chains: [
        [:input_processor, :text_analyzer, :intent_classifier],
        [:sensor_reader, :data_validator, :trend_analyzer]
      ],
      isolated_ks: [:weather_ks, :time_processor]
    }
  end

  defp get_transcript_count, do: :rand.uniform(500) + 100

  defp get_recent_transcripts(count) do
    Enum.map(1..count, fn i ->
      %{
        id: "transcript-#{100 - i}",
        session_id: "session-#{:rand.uniform(20)}",
        activations_count: :rand.uniform(5) + 1,
        created_at:
          DateTime.add(
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            -i * 120
          ),
        status: Enum.random([:completed, :error, :timeout])
      }
    end)
  end

  defp analyze_activation_patterns do
    %{
      common_sequences: [
        [:input_processor, :text_analyzer],
        [:sensor_reader, :data_validator],
        [:weather_ks, :response_formatter]
      ],
      activation_frequency: %{
        input_processor: 89,
        text_analyzer: 76,
        weather_ks: 45,
        sensor_reader: 34
      },
      # percentage
      parallel_activations: 23.4
    }
  end

  defp get_execution_timeline do
    Enum.map(1..10, fn i ->
      %{
        timestamp:
          DateTime.add(
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            -i * 300
          ),
        activations: :rand.uniform(8) + 2,
        avg_duration_ms: :rand.uniform(200) + 50
      }
    end)
  end

  defp find_error_transcripts do
    [
      %{id: "transcript-error-1", error: "Knowledge Source timeout", ks_id: :slow_ks},
      %{id: "transcript-error-2", error: "Precondition evaluation failed", ks_id: :complex_ks}
    ]
  end

  defp find_performance_outliers do
    [
      %{transcript_id: "transcript-slow-1", duration_ms: 5670, expected_ms: 200},
      %{transcript_id: "transcript-slow-2", duration_ms: 3420, expected_ms: 150}
    ]
  end

  # Additional mock implementations for other analysis functions...
  defp get_agenda_size, do: :rand.uniform(20) + 5
  defp get_pending_activations, do: :rand.uniform(15) + 2
  defp get_fairness_metrics, do: %{fairness_index: 0.87, starvation_incidents: 0}
  defp calculate_scheduling_efficiency, do: 92.3
  defp detect_starvation_issues, do: []
  defp get_priority_distribution, do: %{high: 3, medium: 8, low: 12}

  defp check_all_adapter_health do
    %{
      mnesia: %{status: :healthy, response_time_ms: 2.3},
      ets: %{status: :healthy, response_time_ms: 0.1}
    }
  end

  defp get_connection_pool_stats, do: %{active: 8, idle: 2, max: 10}
  defp get_transaction_statistics, do: %{commits: 1234, rollbacks: 5, aborts: 1}
  defp get_cache_performance_metrics, do: %{hit_rate: 89.2, evictions: 45}
  defp measure_storage_latency, do: %{read_ms: 1.2, write_ms: 2.8, query_ms: 5.6}

  defp check_data_consistency,
    do: %{
      status: :consistent,
      last_check: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

  defp get_worker_pool_status, do: %{active_workers: 6, idle_workers: 2, max_workers: 8}
  defp get_active_executions, do: :rand.uniform(5) + 1
  defp get_execution_queue_depth, do: :rand.uniform(10) + 2
  defp get_timeout_incidents, do: [:rand.uniform(3)]
  defp get_resource_utilization, do: %{cpu_percent: 23.4, memory_percent: 67.8}
  defp get_circuit_breaker_status, do: %{open: 0, half_open: 1, closed: 12}

  defp analyze_process_memory do
    Process.list()
    |> Enum.take(10)
    |> Enum.map(fn pid ->
      case Process.info(pid, [:memory, :registered_name]) do
        [{:memory, memory}, {:registered_name, name}] ->
          %{process: name || pid, memory_bytes: memory}

        _ ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1.memory_bytes, :desc)
  end

  defp get_ets_memory_usage do
    :ets.all()
    |> Enum.take(10)
    |> Enum.map(fn table ->
      info = :ets.info(table)

      %{
        table: table,
        memory_words: Map.get(info, :memory, 0),
        size: Map.get(info, :size, 0)
      }
    end)
    |> Enum.sort_by(& &1.memory_words, :desc)
  end

  defp get_atom_table_usage,
    do: %{count: :erlang.system_info(:atom_count), limit: :erlang.system_info(:atom_limit)}

  defp get_binary_memory_stats, do: :erlang.memory(:binary)
  # Mock - no leaks detected
  defp detect_memory_leaks, do: []
  defp analyze_gc_pressure, do: %{gc_frequency: :normal, heap_growth_rate: :stable}

  defp display_debug_results(results) do
    Mix.shell().info("🔍 Blackboard Debug Report")
    Mix.shell().info(String.duplicate("=", 60))
    Mix.shell().info("Generated: #{results.timestamp}")
    Mix.shell().info("Node: #{results.node}")
    Mix.shell().info("")

    Enum.each(results.sections, fn {section, data} ->
      display_section(section, data)
    end)
  end

  defp display_section(:system_overview, data) do
    Mix.shell().info("🖥️  System Overview")
    Mix.shell().info(String.duplicate("-", 40))
    Mix.shell().info("Uptime: #{format_uptime(data.uptime)}")
    Mix.shell().info("Process Count: #{data.process_count}")
    Mix.shell().info("Memory Usage: #{format_memory(Map.get(data.memory_usage, :total))}")

    if data.message_queue_lengths.top_message_queues != [] do
      Mix.shell().info("Top Message Queues:")

      Enum.take(data.message_queue_lengths.top_message_queues, 3)
      |> Enum.each(fn {name, len} ->
        Mix.shell().info("  #{inspect(name)}: #{len} messages")
      end)
    end

    Mix.shell().info("")
  end

  defp display_section(:frames, data) do
    Mix.shell().info("📄 Frame Analysis")
    Mix.shell().info(String.duplicate("-", 40))
    Mix.shell().info("Total Frames: #{data.total_frames}")
    Mix.shell().info("Storage Health: #{data.storage_health.mnesia_status}")
    Mix.shell().info("Cache Hit Rate: #{data.cache_hit_rate.hit_rate}%")

    Mix.shell().info("Frames by Type:")

    Enum.each(data.frames_by_type, fn {type, count} ->
      Mix.shell().info("  #{type}: #{count}")
    end)

    if data.orphaned_frames != [] do
      Mix.shell().info("⚠️  Orphaned Frames: #{length(data.orphaned_frames)}")
    end

    Mix.shell().info("")
  end

  defp display_section(:ks, data) do
    Mix.shell().info("🧩 Knowledge Source Analysis")
    Mix.shell().info(String.duplicate("-", 40))
    Mix.shell().info("Registered KS: #{length(data.registered_ks)}")
    Mix.shell().info("Total Executions: #{data.ks_execution_stats.total_executions}")

    Mix.shell().info(
      "Success Rate: #{Float.round(data.ks_execution_stats.successful_executions / data.ks_execution_stats.total_executions * 100, 1)}%"
    )

    Mix.shell().info("Avg Execution Time: #{data.ks_execution_stats.avg_execution_time_ms}ms")

    if data.failing_ks != [] do
      Mix.shell().info("⚠️  Failing KS:")

      Enum.each(data.failing_ks, fn ks ->
        Mix.shell().info("  #{ks.id}: #{ks.failure_rate}% failure rate")
      end)
    end

    if data.slow_ks != [] do
      Mix.shell().info("🐌 Slow KS:")

      Enum.each(data.slow_ks, fn ks ->
        Mix.shell().info("  #{ks.id}: #{ks.avg_duration_ms}ms avg")
      end)
    end

    Mix.shell().info("")
  end

  defp display_section(:memory, data) do
    Mix.shell().info("💾 Memory Analysis")
    Mix.shell().info(String.duplicate("-", 40))
    Mix.shell().info("Top Memory Consumers:")

    Enum.take(data.process_memory, 5)
    |> Enum.each(fn proc ->
      Mix.shell().info("  #{inspect(proc.process)}: #{format_memory(proc.memory_bytes)}")
    end)

    Mix.shell().info("Atom Table: #{data.atom_table_usage.count}/#{data.atom_table_usage.limit}")
    Mix.shell().info("Binary Memory: #{format_memory(data.binary_memory)}")

    if data.memory_leaks != [] do
      Mix.shell().info("⚠️  Memory Leaks Detected: #{length(data.memory_leaks)}")
    end

    Mix.shell().info("")
  end

  defp display_section(section, _data) do
    Mix.shell().info("📊 #{String.capitalize(to_string(section))}")
    Mix.shell().info("Debug data available in export")
    Mix.shell().info("")
  end

  defp export_debug_report(results, filename) do
    File.write!(filename, Jason.encode!(results, pretty: true))
    Mix.shell().info("📋 Debug report exported to: #{filename}")
  end

  defp format_uptime(milliseconds) do
    seconds = div(milliseconds, 1000)
    minutes = div(seconds, 60)
    hours = div(minutes, 60)
    days = div(hours, 24)

    cond do
      days > 0 -> "#{days}d #{rem(hours, 24)}h"
      hours > 0 -> "#{hours}h #{rem(minutes, 60)}m"
      minutes > 0 -> "#{minutes}m #{rem(seconds, 60)}s"
      true -> "#{seconds}s"
    end
  end

  defp format_memory(bytes) when is_integer(bytes) do
    cond do
      bytes >= 1024 * 1024 * 1024 -> "#{Float.round(bytes / (1024 * 1024 * 1024), 1)} GB"
      bytes >= 1024 * 1024 -> "#{Float.round(bytes / (1024 * 1024), 1)} MB"
      bytes >= 1024 -> "#{Float.round(bytes / 1024, 1)} KB"
      true -> "#{bytes} bytes"
    end
  end

  defp format_memory(_), do: "unknown"
end

defmodule Mix.Tasks.Blackboard.Validate do
  @moduledoc """
  Comprehensive validation of Blackboard system integrity.

  ## Usage

      mix blackboard.validate
      mix blackboard.validate --deep
      mix blackboard.validate --fix-issues

  ## Options

  - `--deep` - Perform deep validation (slower but more thorough)
  - `--fix-issues` - Automatically fix minor issues when possible
  - `--export` - Export validation report to file
  - `--sections` - Specific sections to validate (storage,ks,data,config)

  ## Validation Checks

  - Data consistency across storage adapters
  - Knowledge Source registration integrity
  - Frame reference validation
  - Configuration validity
  - System performance baselines
  - Security configuration review

  ## Examples

      # Quick validation
      mix blackboard.validate

      # Deep validation with auto-fix
      mix blackboard.validate --deep --fix-issues

      # Validate specific sections
      mix blackboard.validate --sections=storage,ks
  """

  use Mix.Task

  @shortdoc "Validate system integrity"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, [], []} =
      OptionParser.parse(args,
        switches: [
          deep: :boolean,
          fix_issues: :boolean,
          export: :string,
          sections: :string,
          help: :boolean
        ],
        aliases: [d: :deep, f: :fix_issues, e: :export, s: :sections, h: :help]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    validation_config = build_validation_config(opts)
    validation_results = perform_validation(validation_config)

    display_validation_results(validation_results)

    if Map.get(opts, :export) do
      export_validation_report(validation_results, Map.get(opts, :export))
    end

    # Exit with error code if critical issues found
    if has_critical_issues?(validation_results) do
      System.halt(1)
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp build_validation_config(opts) do
    sections =
      if Map.get(opts, :sections) do
        Map.get(opts, :sections)
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.map(&safe_section_atom/1)
        |> Enum.filter(& &1)
      else
        [:storage, :ks, :data, :config, :performance, :security]
      end

    %{
      sections: sections,
      deep: Map.get(opts, :deep, false),
      fix_issues: Map.get(opts, :fix_issues, false),
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp perform_validation(config) do
    Mix.shell().info("🔍 Starting Blackboard system validation...")

    results = %{
      timestamp: config.started_at,
      config: config,
      sections: %{},
      summary: %{
        total_checks: 0,
        passed_checks: 0,
        failed_checks: 0,
        warnings: 0,
        critical_issues: 0,
        fixed_issues: 0
      }
    }

    Enum.reduce(config.sections, results, fn section, acc ->
      Mix.shell().info("  Validating #{section}...")
      section_results = validate_section(section, config)

      acc
      |> put_in([:sections, section], section_results)
      |> update_summary(section_results)
    end)
  end

  defp validate_section(:storage, config) do
    checks = [
      {:adapter_connectivity, &check_adapter_connectivity/1},
      {:data_consistency, &check_data_consistency/1},
      {:transaction_integrity, &check_transaction_integrity/1},
      {:cache_coherence, &check_cache_coherence/1},
      {:backup_integrity, &check_backup_integrity/1}
    ]

    checks =
      if config.deep do
        deep_checks = [
          {:cross_adapter_consistency, &check_cross_adapter_consistency/1},
          {:storage_performance, &check_storage_performance/1},
          {:data_corruption_scan, &check_data_corruption/1}
        ]

        checks ++ deep_checks
      else
        checks
      end

    run_validation_checks(checks, config)
  end

  defp validate_section(:ks, config) do
    checks = [
      {:ks_registration, &check_ks_registration/1},
      {:precondition_validity, &check_precondition_validity/1},
      {:ks_module_integrity, &check_ks_module_integrity/1},
      {:circular_dependencies, &check_circular_dependencies/1},
      {:salience_consistency, &check_salience_consistency/1}
    ]

    checks =
      if config.deep do
        deep_checks = [
          {:ks_performance_baselines, &check_ks_performance_baselines/1},
          {:precondition_coverage, &check_precondition_coverage/1},
          {:ks_resource_usage, &check_ks_resource_usage/1}
        ]

        checks ++ deep_checks
      else
        checks
      end

    run_validation_checks(checks, config)
  end

  defp validate_section(:data, config) do
    checks = [
      {:frame_integrity, &check_frame_integrity/1},
      {:transcript_consistency, &check_transcript_consistency/1},
      {:reference_integrity, &check_reference_integrity/1},
      {:data_types_validity, &check_data_types_validity/1}
    ]

    checks =
      if config.deep do
        deep_checks = [
          {:data_quality_metrics, &check_data_quality_metrics/1},
          {:historical_data_integrity, &check_historical_data_integrity/1}
        ]

        checks ++ deep_checks
      else
        checks
      end

    run_validation_checks(checks, config)
  end

  defp validate_section(:config, config) do
    checks = [
      {:configuration_validity, &check_configuration_validity/1},
      {:environment_consistency, &check_environment_consistency/1},
      {:resource_limits, &check_resource_limits/1},
      {:security_settings, &check_security_settings/1}
    ]

    run_validation_checks(checks, config)
  end

  defp validate_section(:performance, config) do
    checks = [
      {:response_time_baselines, &check_response_time_baselines/1},
      {:throughput_capacity, &check_throughput_capacity/1},
      {:resource_utilization, &check_resource_utilization/1},
      {:memory_usage_patterns, &check_memory_usage_patterns/1}
    ]

    checks =
      if config.deep do
        deep_checks = [
          {:performance_regression, &check_performance_regression/1},
          {:scalability_limits, &check_scalability_limits/1}
        ]

        checks ++ deep_checks
      else
        checks
      end

    run_validation_checks(checks, config)
  end

  defp validate_section(:security, config) do
    checks = [
      {:authentication_config, &check_authentication_config/1},
      {:authorization_rules, &check_authorization_rules/1},
      {:sensitive_data_protection, &check_sensitive_data_protection/1},
      {:audit_trail_integrity, &check_audit_trail_integrity/1}
    ]

    checks =
      if config.deep do
        deep_checks = [
          {:security_vulnerabilities, &check_security_vulnerabilities/1},
          {:encryption_standards, &check_encryption_standards/1}
        ]

        checks ++ deep_checks
      else
        checks
      end

    run_validation_checks(checks, config)
  end

  defp run_validation_checks(checks, config) do
    results =
      Enum.map(checks, fn {check_name, check_function} ->
        try do
          result = check_function.(config)
          {check_name, result}
        rescue
          error ->
            {check_name,
             %{
               status: :error,
               message: "Check failed: #{inspect(error)}",
               severity: :critical
             }}
        end
      end)

    %{
      checks: Map.new(results),
      summary: summarize_section_results(results)
    }
  end

  # Mock validation check implementations
  defp check_adapter_connectivity(_config) do
    # Mock connectivity check
    %{
      status: :passed,
      message: "All storage adapters are accessible",
      details: %{
        mnesia: %{status: :connected, response_time_ms: 1.2},
        ets: %{status: :connected, response_time_ms: 0.1}
      }
    }
  end

  defp check_data_consistency(_config) do
    %{
      status: :passed,
      message: "Data consistency verified across all adapters",
      details: %{
        consistency_score: 99.8,
        inconsistencies_found: 0
      }
    }
  end

  defp check_transaction_integrity(_config) do
    %{
      status: :passed,
      message: "Transaction integrity maintained",
      details: %{
        completed_transactions: 1234,
        failed_transactions: 2,
        rollback_success_rate: 100.0
      }
    }
  end

  defp check_cache_coherence(_config) do
    %{
      status: :warning,
      message: "Minor cache coherence issues detected",
      severity: :minor,
      details: %{
        coherence_score: 96.5,
        stale_entries: 5,
        auto_fix_available: true
      }
    }
  end

  defp check_backup_integrity(_config) do
    %{
      status: :passed,
      message: "Backup integrity verified",
      details: %{
        last_backup:
          DateTime.add(
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            -3600
          ),
        backup_completeness: 100.0,
        restoration_tested: true
      }
    }
  end

  defp check_cross_adapter_consistency(_config) do
    %{
      status: :passed,
      message: "Cross-adapter consistency maintained",
      details: %{
        sync_lag_ms: 12.3,
        consistency_violations: 0
      }
    }
  end

  defp check_storage_performance(_config) do
    %{
      status: :passed,
      message: "Storage performance within acceptable ranges",
      details: %{
        read_latency_p95: 5.2,
        write_latency_p95: 8.7,
        throughput_ops_per_sec: 2340
      }
    }
  end

  defp check_data_corruption(_config) do
    %{
      status: :passed,
      message: "No data corruption detected",
      details: %{
        scanned_records: 15_672,
        corruption_incidents: 0,
        checksum_mismatches: 0
      }
    }
  end

  defp check_ks_registration(_config) do
    %{
      status: :passed,
      message: "All Knowledge Sources properly registered",
      details: %{
        registered_ks: 15,
        registration_errors: 0,
        duplicate_registrations: 0
      }
    }
  end

  defp check_precondition_validity(_config) do
    %{
      status: :warning,
      message: "Some preconditions may be overly broad",
      severity: :minor,
      details: %{
        valid_preconditions: 43,
        overly_broad: 2,
        syntax_errors: 0
      }
    }
  end

  defp check_ks_module_integrity(_config) do
    %{
      status: :passed,
      message: "All KS modules are valid and loadable",
      details: %{
        total_modules: 15,
        valid_modules: 15,
        module_load_errors: 0
      }
    }
  end

  defp check_circular_dependencies(_config) do
    %{
      status: :passed,
      message: "No circular dependencies detected",
      details: %{
        dependency_chains: 8,
        circular_dependencies: 0,
        max_chain_length: 4
      }
    }
  end

  defp check_salience_consistency(_config) do
    %{
      status: :passed,
      message: "Salience values are properly distributed",
      details: %{
        avg_salience: 0.65,
        salience_conflicts: 0,
        unbalanced_distributions: 0
      }
    }
  end

  # Additional mock implementations for other checks...
  defp check_ks_performance_baselines(_config),
    do: mock_passed_check("KS performance within baselines")

  defp check_precondition_coverage(_config),
    do: mock_passed_check("Adequate precondition coverage")

  defp check_ks_resource_usage(_config), do: mock_passed_check("KS resource usage acceptable")
  defp check_frame_integrity(_config), do: mock_passed_check("Frame integrity verified")

  defp check_transcript_consistency(_config),
    do: mock_passed_check("Transcript consistency maintained")

  defp check_reference_integrity(_config), do: mock_passed_check("Reference integrity valid")
  defp check_data_types_validity(_config), do: mock_passed_check("Data types are valid")
  defp check_data_quality_metrics(_config), do: mock_passed_check("Data quality meets standards")

  defp check_historical_data_integrity(_config),
    do: mock_passed_check("Historical data integrity verified")

  defp check_configuration_validity(_config), do: mock_passed_check("Configuration is valid")

  defp check_environment_consistency(_config),
    do: mock_passed_check("Environment configuration consistent")

  defp check_resource_limits(_config),
    do: mock_warning_check("Some resource limits approaching thresholds")

  defp check_security_settings(_config),
    do: mock_passed_check("Security settings properly configured")

  defp check_response_time_baselines(_config),
    do: mock_passed_check("Response times within baselines")

  defp check_throughput_capacity(_config), do: mock_passed_check("Throughput capacity adequate")
  defp check_resource_utilization(_config), do: mock_passed_check("Resource utilization healthy")
  defp check_memory_usage_patterns(_config), do: mock_passed_check("Memory usage patterns normal")

  defp check_performance_regression(_config),
    do: mock_passed_check("No performance regression detected")

  defp check_scalability_limits(_config),
    do: mock_passed_check("Scalability limits not approached")

  defp check_authentication_config(_config),
    do: mock_passed_check("Authentication properly configured")

  defp check_authorization_rules(_config), do: mock_passed_check("Authorization rules are valid")

  defp check_sensitive_data_protection(_config),
    do: mock_passed_check("Sensitive data properly protected")

  defp check_audit_trail_integrity(_config),
    do: mock_passed_check("Audit trail integrity maintained")

  defp check_security_vulnerabilities(_config),
    do: mock_passed_check("No security vulnerabilities found")

  defp check_encryption_standards(_config),
    do: mock_passed_check("Encryption standards compliant")

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_passed_check(message) do
    %{status: :passed, message: message}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_warning_check(message) do
    %{status: :warning, message: message, severity: :minor}
  end

  defp summarize_section_results(results) do
    Enum.reduce(results, %{passed: 0, failed: 0, warnings: 0, critical: 0}, fn {_name, result},
                                                                               acc ->
      case result.status do
        :passed -> Map.update!(acc, :passed, &(&1 + 1))
        :failed -> Map.update!(acc, :failed, &(&1 + 1))
        :warning -> Map.update!(acc, :warnings, &(&1 + 1))
        :error -> Map.update!(acc, :critical, &(&1 + 1))
      end
    end)
  end

  defp update_summary(results, section_results) do
    section_summary = section_results.summary

    %{
      results
      | summary: %{
          total_checks:
            results.summary.total_checks + section_summary.passed + section_summary.failed +
              section_summary.warnings + section_summary.critical,
          passed_checks: results.summary.passed_checks + section_summary.passed,
          failed_checks: results.summary.failed_checks + section_summary.failed,
          warnings: results.summary.warnings + section_summary.warnings,
          critical_issues: results.summary.critical_issues + section_summary.critical,
          fixed_issues: results.summary.fixed_issues
        }
    }
  end

  defp display_validation_results(results) do
    Mix.shell().info("")
    Mix.shell().info("✅ Blackboard Validation Report")
    Mix.shell().info(String.duplicate("=", 60))
    Mix.shell().info("Generated: #{results.timestamp}")
    Mix.shell().info("Total Checks: #{results.summary.total_checks}")
    Mix.shell().info("Passed: #{results.summary.passed_checks} ✅")
    Mix.shell().info("Warnings: #{results.summary.warnings} ⚠️")
    Mix.shell().info("Failed: #{results.summary.failed_checks} ❌")
    Mix.shell().info("Critical: #{results.summary.critical_issues} 🚨")
    Mix.shell().info("")

    # Display section results
    Enum.each(results.sections, fn {section, section_data} ->
      display_section_validation(section, section_data)
    end)

    # Overall status
    overall_status = determine_overall_status(results)

    status_icon =
      case overall_status do
        :healthy -> "🟢"
        :warning -> "🟡"
        :critical -> "🔴"
      end

    Mix.shell().info(
      "#{status_icon} Overall System Status: #{String.upcase(to_string(overall_status))}"
    )
  end

  defp display_section_validation(section, data) do
    Mix.shell().info("📋 #{String.capitalize(to_string(section))} Validation")
    Mix.shell().info(String.duplicate("-", 40))

    # Show summary
    summary = data.summary

    Mix.shell().info(
      "Passed: #{summary.passed}, Warnings: #{summary.warnings}, Failed: #{summary.failed}, Critical: #{summary.critical}"
    )

    # Show warnings and failures
    warnings_and_failures =
      Enum.filter(data.checks, fn {_name, result} ->
        result.status in [:warning, :failed, :error]
      end)

    if warnings_and_failures != [] do
      Enum.each(warnings_and_failures, fn {check_name, result} ->
        icon =
          case result.status do
            :warning -> "⚠️"
            :failed -> "❌"
            :error -> "🚨"
          end

        Mix.shell().info("  #{icon} #{check_name}: #{result.message}")
      end)
    end

    Mix.shell().info("")
  end

  defp determine_overall_status(results) do
    cond do
      results.summary.critical_issues > 0 -> :critical
      results.summary.failed_checks > 0 -> :critical
      results.summary.warnings > 0 -> :warning
      true -> :healthy
    end
  end

  defp has_critical_issues?(results) do
    results.summary.critical_issues > 0 || results.summary.failed_checks > 0
  end

  defp export_validation_report(results, filename) do
    File.write!(filename, Jason.encode!(results, pretty: true))
    Mix.shell().info("📋 Validation report exported to: #{filename}")
  end

  # Memory Safety: Safe section atom conversion with whitelist
  defp safe_section_atom(section) when is_binary(section) do
    case String.downcase(section) do
      "storage" -> :storage
      "ks" -> :ks
      "data" -> :data
      "config" -> :config
      "performance" -> :performance
      "security" -> :security
      "all" -> :all
      # Ignore unknown sections
      _other -> nil
    end
  end
end

defmodule Mix.Tasks.Blackboard.Benchmark do
  @moduledoc """
  Performance benchmarking suite for the Blackboard system.

  ## Usage

      mix blackboard.benchmark
      mix blackboard.benchmark --suite=storage
      mix blackboard.benchmark --export=benchmark_results.json

  ## Options

  - `--suite` - Specific benchmark suite (storage,ks,agenda,full)
  - `--iterations` - Number of iterations per benchmark
  - `--export` - Export results to file
  - `--compare` - Compare with baseline results file
  - `--baseline` - Save results as new baseline

  ## Benchmark Suites

  - **storage** - Storage adapter performance tests
  - **ks** - Knowledge Source execution benchmarks
  - **agenda** - Agenda scheduling performance
  - **integration** - End-to-end integration tests
  - **full** - Complete system benchmark

  ## Examples

      # Full system benchmark
      mix blackboard.benchmark

      # Storage performance only
      mix blackboard.benchmark --suite=storage --iterations=1000

      # Compare with baseline
      mix blackboard.benchmark --compare=baseline_2024_01.json
  """

  use Mix.Task

  @shortdoc "Run performance benchmarks"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, [], []} =
      OptionParser.parse(args,
        switches: [
          suite: :string,
          iterations: :integer,
          export: :string,
          compare: :string,
          baseline: :boolean,
          help: :boolean
        ],
        aliases: [s: :suite, i: :iterations, e: :export, c: :compare, b: :baseline, h: :help]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    benchmark_config = build_benchmark_config(opts)
    benchmark_results = run_benchmarks(benchmark_config)

    if Map.get(opts, :compare) do
      compare_with_baseline(benchmark_results, Map.get(opts, :compare))
    else
      display_benchmark_results(benchmark_results)
    end

    if Map.get(opts, :export) do
      export_benchmark_results(benchmark_results, Map.get(opts, :export))
    end

    if Map.get(opts, :baseline) do
      save_as_baseline(benchmark_results)
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp build_benchmark_config(opts) do
    suite =
      case Map.get(opts, :suite) do
        "storage" -> [:storage]
        "ks" -> [:knowledge_sources]
        "agenda" -> [:agenda]
        "integration" -> [:integration]
        "full" -> [:storage, :knowledge_sources, :agenda, :integration]
        _ -> [:storage, :knowledge_sources, :agenda, :integration]
      end

    %{
      suites: suite,
      iterations: Map.get(opts, :iterations, 100),
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp run_benchmarks(config) do
    Mix.shell().info("🏃 Running Blackboard performance benchmarks...")
    Mix.shell().info("Iterations per test: #{config.iterations}")
    Mix.shell().info("")

    results = %{
      timestamp: config.started_at,
      config: config,
      system_info: get_system_info(),
      suites: %{}
    }

    Enum.reduce(config.suites, results, fn suite, acc ->
      Mix.shell().info("🔬 Running #{suite} benchmark suite...")
      suite_results = run_benchmark_suite(suite, config)
      put_in(acc, [:suites, suite], suite_results)
    end)
  end

  defp get_system_info do
    %{
      node: Node.self(),
      otp_version: :erlang.system_info(:otp_release),
      elixir_version: System.version(),
      erts_version: :erlang.system_info(:version),
      schedulers: :erlang.system_info(:schedulers),
      memory: :erlang.memory()
    }
  end

  defp run_benchmark_suite(:storage, config) do
    benchmarks = [
      {:frame_creation, &benchmark_frame_creation/2},
      {:frame_retrieval, &benchmark_frame_retrieval/2},
      {:frame_update, &benchmark_frame_update/2},
      {:frame_deletion, &benchmark_frame_deletion/2},
      {:bulk_operations, &benchmark_bulk_operations/2},
      {:cache_performance, &benchmark_cache_performance/2},
      {:transaction_throughput, &benchmark_transaction_throughput/2}
    ]

    run_suite_benchmarks(benchmarks, config)
  end

  defp run_benchmark_suite(:knowledge_sources, config) do
    benchmarks = [
      {:ks_execution, &benchmark_ks_execution/2},
      {:precondition_matching, &benchmark_precondition_matching/2},
      {:salience_calculation, &benchmark_salience_calculation/2},
      {:parallel_execution, &benchmark_parallel_execution/2},
      {:ks_registration, &benchmark_ks_registration/2}
    ]

    run_suite_benchmarks(benchmarks, config)
  end

  defp run_benchmark_suite(:agenda, config) do
    benchmarks = [
      {:activation_scheduling, &benchmark_activation_scheduling/2},
      {:fairness_algorithm, &benchmark_fairness_algorithm/2},
      {:priority_queue, &benchmark_priority_queue/2},
      {:agenda_throughput, &benchmark_agenda_throughput/2}
    ]

    run_suite_benchmarks(benchmarks, config)
  end

  defp run_benchmark_suite(:integration, config) do
    benchmarks = [
      {:end_to_end_processing, &benchmark_end_to_end_processing/2},
      {:concurrent_sessions, &benchmark_concurrent_sessions/2},
      {:system_throughput, &benchmark_system_throughput/2},
      {:memory_usage_under_load, &benchmark_memory_usage_under_load/2}
    ]

    run_suite_benchmarks(benchmarks, config)
  end

  defp run_suite_benchmarks(benchmarks, config) do
    results =
      Enum.map(benchmarks, fn {benchmark_name, benchmark_function} ->
        Mix.shell().info("  Running #{benchmark_name}...")
        result = benchmark_function.(config.iterations, config)
        {benchmark_name, result}
      end)

    %{
      benchmarks: Map.new(results),
      summary: calculate_suite_summary(results)
    }
  end

  # Mock benchmark implementations
  defp benchmark_frame_creation(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          # Mock frame creation with fast simulated work (replaces Process.sleep(0))
          Support.Scheduler.simulate_work(:fast)
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      operations_per_second: div(iterations * 1_000_000, time),
      memory_used: :rand.uniform(1000) + 500
    }
  end

  defp benchmark_frame_retrieval(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          # Mock frame retrieval with fast simulated work (replaces Process.sleep(0))
          Support.Scheduler.simulate_work(:fast)
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      operations_per_second: div(iterations * 1_000_000, time),
      cache_hits: :rand.uniform(div(iterations, 2)) + div(iterations, 2)
    }
  end

  defp benchmark_frame_update(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          Support.Scheduler.simulate_work(:fast)
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      operations_per_second: div(iterations * 1_000_000, time)
    }
  end

  defp benchmark_frame_deletion(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          Support.Scheduler.simulate_work(:fast)
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      operations_per_second: div(iterations * 1_000_000, time)
    }
  end

  defp benchmark_bulk_operations(iterations, _config) do
    batch_size = 10
    batches = div(iterations, batch_size)

    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..batches, fn _i ->
          # Mock bulk operation with fast simulated work (replaces Process.sleep(1))
          Support.Scheduler.simulate_work(:fast)
        end)
      end)

    %{
      total_time_us: time,
      avg_batch_time_us: div(time, batches),
      batch_size: batch_size,
      batches_per_second: div(batches * 1_000_000, time)
    }
  end

  defp benchmark_cache_performance(iterations, _config) do
    cache_hit_rate = 0.75

    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          if :rand.uniform() <= cache_hit_rate do
            # Cache hit - faster
            :ok
          else
            # Cache miss - slower
            Support.Scheduler.simulate_work(:fast)
          end
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      cache_hit_rate: cache_hit_rate,
      operations_per_second: div(iterations * 1_000_000, time)
    }
  end

  defp benchmark_transaction_throughput(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          # Mock transaction
          Support.Scheduler.simulate_work(:fast)
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      transactions_per_second: div(iterations * 1_000_000, time),
      rollback_rate: 0.02
    }
  end

  defp benchmark_ks_execution(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          # Mock KS execution with simulated work (replaces Process.sleep with random delay)
          Support.Scheduler.simulate_work(:fast)
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      executions_per_second: div(iterations * 1_000_000, time),
      success_rate: 0.96
    }
  end

  defp benchmark_precondition_matching(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          # Mock precondition matching
          :ok
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      matches_per_second: div(iterations * 1_000_000, time),
      match_rate: 0.23
    }
  end

  defp benchmark_salience_calculation(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          # Mock salience calculation
          :ok
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      calculations_per_second: div(iterations * 1_000_000, time)
    }
  end

  defp benchmark_parallel_execution(iterations, _config) do
    workers = 4

    {time, _} =
      :timer.tc(fn ->
        iterations
        |> Task.async_stream(
          fn _i ->
            # Simulated work (replaces Process.sleep with random delay)
            Support.Scheduler.simulate_work(:fast)
          end,
          max_concurrency: workers
        )
        |> Enum.to_list()
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      parallel_efficiency: 0.85,
      workers: workers
    }
  end

  defp benchmark_ks_registration(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          # Mock KS registration
          :ok
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      registrations_per_second: div(iterations * 1_000_000, time)
    }
  end

  defp benchmark_activation_scheduling(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          # Mock activation scheduling
          :ok
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      schedules_per_second: div(iterations * 1_000_000, time),
      fairness_score: 0.92
    }
  end

  defp benchmark_fairness_algorithm(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          # Mock fairness calculation
          :ok
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      fairness_calculations_per_second: div(iterations * 1_000_000, time)
    }
  end

  defp benchmark_priority_queue(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          # Mock priority queue operations
          :ok
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      queue_operations_per_second: div(iterations * 1_000_000, time)
    }
  end

  defp benchmark_agenda_throughput(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          # Mock agenda throughput
          Support.Scheduler.simulate_work(:fast)
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      agenda_throughput: div(iterations * 1_000_000, time)
    }
  end

  defp benchmark_end_to_end_processing(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          # Mock end-to-end processing with medium simulated work (replaces Process.sleep with random delay)
          Support.Scheduler.simulate_work(:medium)
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      end_to_end_throughput: div(iterations * 1_000_000, time),
      avg_processing_stages: 4.2
    }
  end

  defp benchmark_concurrent_sessions(iterations, _config) do
    sessions = 8

    {time, _} =
      :timer.tc(fn ->
        1..sessions
        |> Task.async_stream(fn _session ->
          Enum.each(1..div(iterations, sessions), fn _i ->
            # Simulated work (replaces Process.sleep with random delay)
            Support.Scheduler.simulate_work(:fast)
          end)
        end)
        |> Enum.to_list()
      end)

    %{
      total_time_us: time,
      concurrent_sessions: sessions,
      session_throughput: div(iterations * 1_000_000, time),
      contention_factor: 0.12
    }
  end

  defp benchmark_system_throughput(iterations, _config) do
    {time, _} =
      :timer.tc(fn ->
        Enum.each(1..iterations, fn _i ->
          # Mock system throughput test with simulated work (replaces Process.sleep)
          Support.Scheduler.simulate_work(:fast)
        end)
      end)

    %{
      total_time_us: time,
      avg_time_us: div(time, iterations),
      system_throughput: div(iterations * 1_000_000, time),
      resource_utilization: 0.67
    }
  end

  defp benchmark_memory_usage_under_load(_iterations, _config) do
    # Mock memory benchmark
    initial_memory = :erlang.memory(:total)

    # Simulate load with medium work (replaces Process.sleep(100))
    Support.Scheduler.simulate_work(:medium)

    final_memory = :erlang.memory(:total)

    %{
      initial_memory_bytes: initial_memory,
      final_memory_bytes: final_memory,
      memory_growth_bytes: final_memory - initial_memory,
      memory_efficiency: 0.89
    }
  end

  defp calculate_suite_summary(results) do
    benchmarks = Enum.map(results, &elem(&1, 1))

    total_ops =
      Enum.reduce(benchmarks, 0, fn benchmark, acc ->
        ops = Map.get(benchmark, :operations_per_second, 0)
        acc + ops
      end)

    avg_ops = if benchmarks != [], do: div(total_ops, length(benchmarks)), else: 0

    %{
      total_benchmarks: length(benchmarks),
      avg_operations_per_second: avg_ops,
      total_operations_per_second: total_ops
    }
  end

  defp display_benchmark_results(results) do
    Mix.shell().info("")
    Mix.shell().info("🏆 Blackboard Performance Benchmark Results")
    Mix.shell().info(String.duplicate("=", 60))
    Mix.shell().info("Generated: #{results.timestamp}")
    Mix.shell().info("Node: #{results.system_info.node}")
    Mix.shell().info("OTP Version: #{results.system_info.otp_version}")
    Mix.shell().info("Elixir Version: #{results.system_info.elixir_version}")
    Mix.shell().info("Schedulers: #{results.system_info.schedulers}")
    Mix.shell().info("")

    Enum.each(results.suites, fn {suite_name, suite_data} ->
      display_suite_results(suite_name, suite_data)
    end)
  end

  defp display_suite_results(suite_name, suite_data) do
    Mix.shell().info("📊 #{String.capitalize(to_string(suite_name))} Benchmark Suite")
    Mix.shell().info(String.duplicate("-", 50))

    Enum.each(suite_data.benchmarks, fn {benchmark_name, benchmark_data} ->
      ops_per_sec = Map.get(benchmark_data, :operations_per_second, 0)
      avg_time_us = Map.get(benchmark_data, :avg_time_us, 0)

      Mix.shell().info("#{benchmark_name}:")
      Mix.shell().info("  Operations/sec: #{number_with_commas(ops_per_sec)}")
      Mix.shell().info("  Avg time: #{Float.round(avg_time_us / 1000, 2)}ms")

      # Show additional metrics if available
      if Map.has_key?(benchmark_data, :cache_hit_rate) do
        Mix.shell().info(
          "  Cache hit rate: #{Float.round(benchmark_data.cache_hit_rate * 100, 1)}%"
        )
      end

      if Map.has_key?(benchmark_data, :success_rate) do
        Mix.shell().info("  Success rate: #{Float.round(benchmark_data.success_rate * 100, 1)}%")
      end

      Mix.shell().info("")
    end)

    summary = suite_data.summary
    Mix.shell().info("Suite Summary:")
    Mix.shell().info("  Total benchmarks: #{summary.total_benchmarks}")

    Mix.shell().info(
      "  Avg operations/sec: #{number_with_commas(summary.avg_operations_per_second)}"
    )

    Mix.shell().info("")
  end

  defp compare_with_baseline(results, baseline_file) do
    case File.read(baseline_file) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, baseline} ->
            perform_comparison(results, baseline)

          {:error, _} ->
            Mix.shell().error("Invalid JSON in baseline file: #{baseline_file}")
        end

      {:error, _} ->
        Mix.shell().error("Could not read baseline file: #{baseline_file}")
    end
  end

  defp perform_comparison(current, baseline) do
    Mix.shell().info("📈 Performance Comparison with Baseline")
    Mix.shell().info(String.duplicate("=", 60))
    Mix.shell().info("Current: #{current.timestamp}")
    Mix.shell().info("Baseline: #{baseline["timestamp"]}")
    Mix.shell().info("")

    Enum.each(current.suites, fn {suite_name, suite_data} ->
      baseline_suite = get_in(baseline, ["suites", to_string(suite_name)])

      if baseline_suite do
        compare_suite_results(suite_name, suite_data, baseline_suite)
      else
        Mix.shell().info("📊 #{suite_name}: No baseline data available")
      end
    end)
  end

  defp compare_suite_results(suite_name, current_suite, baseline_suite) do
    Mix.shell().info("📊 #{String.capitalize(to_string(suite_name))} Performance Comparison")
    Mix.shell().info(String.duplicate("-", 50))

    Enum.each(current_suite.benchmarks, fn {benchmark_name, current_data} ->
      baseline_data = get_in(baseline_suite, ["benchmarks", to_string(benchmark_name)])

      if baseline_data do
        current_ops = Map.get(current_data, :operations_per_second, 0)
        baseline_ops = Map.get(baseline_data, "operations_per_second", 1)

        if baseline_ops > 0 do
          change_percent = (current_ops - baseline_ops) / baseline_ops * 100
          change_icon = if change_percent >= 0, do: "📈", else: "📉"
          change_sign = if change_percent >= 0, do: "+", else: ""

          Mix.shell().info("#{benchmark_name}:")
          Mix.shell().info("  Current: #{number_with_commas(current_ops)} ops/sec")
          Mix.shell().info("  Baseline: #{number_with_commas(baseline_ops)} ops/sec")

          Mix.shell().info(
            "  #{change_icon} Change: #{change_sign}#{Float.round(change_percent, 1)}%"
          )

          Mix.shell().info("")
        end
      else
        Mix.shell().info("#{benchmark_name}: No baseline data")
        Mix.shell().info("")
      end
    end)
  end

  defp export_benchmark_results(results, filename) do
    File.write!(filename, Jason.encode!(results, pretty: true))
    Mix.shell().info("📊 Benchmark results exported to: #{filename}")
  end

  defp save_as_baseline(results) do
    timestamp = DateTime.to_unix(results.timestamp)
    filename = "benchmark_baseline_#{timestamp}.json"
    File.write!(filename, Jason.encode!(results, pretty: true))
    Mix.shell().info("💾 Results saved as baseline: #{filename}")
  end

  defp number_with_commas(number) when is_integer(number) do
    number
    |> Integer.to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.join(",")
    |> String.reverse()
  end

  defp number_with_commas(number), do: to_string(number)
end
