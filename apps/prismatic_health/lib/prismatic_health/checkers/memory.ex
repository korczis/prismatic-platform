defmodule PrismaticHealth.Checkers.Memory do
  @moduledoc """
  Memory usage health checker.

  Monitors Erlang VM memory usage and reports health status based on
  configurable thresholds. Tracks various memory types and provides
  detailed diagnostics for memory-related issues.

  ## Thresholds
  - Healthy: < warning_threshold (default 80%)
  - Degraded: warning_threshold <= usage < critical_threshold (default 95%)
  - Unhealthy: >= critical_threshold

  ## Metrics Collected
  - Total memory usage percentage
  - Process memory usage
  - Binary memory usage
  - Atom memory usage
  - ETS memory usage
  - System memory info
  - Garbage collection statistics

  ## Configuration

      checkers: %{
        memory: %{
          enabled: true,
          warning_threshold: 80.0,
          critical_threshold: 95.0,
          include_gc_stats: true,
          include_process_stats: true
        }
      }
  """

  @behaviour PrismaticHealth.Checker

  alias PrismaticHealth.{Checker, Telemetry}

  @default_warning_threshold 80.0
  @default_critical_threshold 95.0

  ## Public API

  @impl true
  def health_check(opts \\ []) do
    Telemetry.measure([:checker, :memory], %{checker: :memory}, fn ->
      try do
        config = build_config(opts)
        memory_info = collect_memory_info(config)
        status = determine_status(memory_info, config)

        Checker.success_result(status, memory_info)
        # ZERO:RESCUE_OK - top-level health-check boundary; must report
        # degraded/error status rather than crash the health supervisor,
        # regardless of which underlying VM/OS memory probe misbehaves.
      rescue
        error ->
          Telemetry.emit([:checker, :memory, :error], %{
            error: Exception.message(error),
            checker: :memory
          })

          Checker.error_result({:exception, Exception.message(error)})
      catch
        kind, error ->
          Telemetry.emit([:checker, :memory, :error], %{
            error: inspect(error),
            kind: kind,
            checker: :memory
          })

          Checker.error_result({kind, error})
      end
    end)
  end

  ## Private Implementation

  defp build_config(opts) do
    %{
      warning_threshold: Keyword.get(opts, :warning_threshold, @default_warning_threshold),
      critical_threshold: Keyword.get(opts, :critical_threshold, @default_critical_threshold),
      include_gc_stats: Keyword.get(opts, :include_gc_stats, true),
      include_process_stats: Keyword.get(opts, :include_process_stats, true),
      include_binary_stats: Keyword.get(opts, :include_binary_stats, true),
      include_ets_stats: Keyword.get(opts, :include_ets_stats, true)
    }
  end

  defp collect_memory_info(config) do
    base_memory = collect_base_memory()
    usage_percentage = calculate_usage_percentage(base_memory)

    info = %{
      usage_percentage: usage_percentage,
      total_memory: base_memory.total,
      process_memory: base_memory.processes,
      system_memory: base_memory.system,
      atom_memory: base_memory.atom || 0,
      binary_memory: base_memory.binary || 0,
      code_memory: base_memory.code || 0,
      ets_memory: base_memory.ets || 0
    }

    info
    |> maybe_add_gc_stats(config)
    |> maybe_add_process_stats(config)
    |> maybe_add_binary_stats(config)
    |> maybe_add_ets_stats(config)
    |> add_system_limits()
    |> add_recommendations(usage_percentage)
  end

  defp collect_base_memory do
    memory_info = :erlang.memory()

    %{
      total: Keyword.get(memory_info, :total, 0),
      processes: Keyword.get(memory_info, :processes, 0),
      processes_used: Keyword.get(memory_info, :processes_used, 0),
      system: Keyword.get(memory_info, :system, 0),
      atom: Keyword.get(memory_info, :atom, 0),
      atom_used: Keyword.get(memory_info, :atom_used, 0),
      binary: Keyword.get(memory_info, :binary, 0),
      code: Keyword.get(memory_info, :code, 0),
      ets: Keyword.get(memory_info, :ets, 0)
    }
  end

  defp calculate_usage_percentage(memory) do
    # Get system memory if available, otherwise estimate based on VM memory
    system_memory = get_system_memory()

    if system_memory > 0 do
      Float.round(memory.total / system_memory * 100, 2)
    else
      # Fallback: estimate based on VM behavior
      # Most VMs will start struggling around certain thresholds
      # 1GB baseline
      vm_threshold = 1_073_741_824
      # Conservative estimate
      Float.round(memory.total / vm_threshold * 50, 2)
    end
  end

  defp get_system_memory do
    # Try to get actual system memory
    case :memsup.get_system_memory_data() do
      data when is_list(data) ->
        case Keyword.get(data, :total_memory) do
          nil -> estimate_system_memory()
          total when is_integer(total) -> total
          _ -> estimate_system_memory()
        end

      _ ->
        estimate_system_memory()
    end

    # :memsup is part of the os_mon application; if os_mon isn't
    # included in the release, the module is absent and this raises
    # UndefinedFunctionError.
  rescue
    _ in [UndefinedFunctionError] ->
      estimate_system_memory()
  end

  defp estimate_system_memory do
    # Conservative estimate based on VM memory
    vm_memory = :erlang.memory(:total)
    # Assume VM is using at most 50% of system memory
    vm_memory * 2
  end

  defp maybe_add_gc_stats(info, %{include_gc_stats: true}) do
    gc_stats = collect_gc_statistics()
    Map.put(info, :gc_statistics, gc_stats)
  end

  defp maybe_add_gc_stats(info, _), do: info

  defp collect_gc_statistics do
    {gc_count, words_reclaimed, _reductions} = :erlang.statistics(:garbage_collection)

    %{
      gc_count: gc_count,
      words_reclaimed: words_reclaimed,
      recent_gc_info: get_recent_gc_info()
    }

    # ZERO:RESCUE_OK - :erlang.statistics/1 (fixed atom) and
    # get_recent_gc_info/0 (self-normalizing) don't raise normally;
    # defensive boundary, no specific raisable type confirmed.
  rescue
    _ ->
      %{
        gc_count: 0,
        words_reclaimed: 0,
        recent_gc_info: %{error: "gc_stats_unavailable"}
      }
  end

  defp get_recent_gc_info do
    processes = Process.list()
    total_processes = length(processes)

    # Sample up to 100 processes to avoid performance impact
    sample_size = min(100, total_processes)
    sampled_processes = Enum.take_random(processes, sample_size)

    gc_info =
      Enum.reduce(sampled_processes, %{total_heap_size: 0, total_stack_size: 0}, fn pid, acc ->
        case Process.info(pid, [:heap_size, :stack_size]) do
          [heap_size: heap_size, stack_size: stack_size] ->
            %{
              total_heap_size: acc.total_heap_size + heap_size,
              total_stack_size: acc.total_stack_size + stack_size
            }

          nil ->
            acc

          _ ->
            acc
        end
      end)

    Map.put(gc_info, :sampled_processes, sample_size)
    # ZERO:RESCUE_OK - Process.list/0 and Process.info/2 (nil-safe for
    # dead pids) don't raise normally; defensive boundary against
    # process races, no specific raisable type confirmed.
  rescue
    _ ->
      %{error: "process_sampling_failed"}
  end

  defp maybe_add_process_stats(info, %{include_process_stats: true}) do
    process_stats = collect_process_statistics()
    Map.put(info, :process_statistics, process_stats)
  end

  defp maybe_add_process_stats(info, _), do: info

  defp collect_process_statistics do
    process_count = :erlang.system_info(:process_count)
    process_limit = :erlang.system_info(:process_limit)

    %{
      process_count: process_count,
      process_limit: process_limit,
      process_usage_percentage: Float.round(process_count / process_limit * 100, 2),
      message_queue_analysis: analyze_message_queues()
    }

    # ZERO:RESCUE_OK - :erlang.system_info/1 (fixed keys) and
    # analyze_message_queues/0 (self-normalizing) don't raise
    # normally; defensive boundary, no specific raisable type confirmed.
  rescue
    _ ->
      %{
        error: "process_stats_unavailable",
        process_count: 0,
        process_limit: 0
      }
  end

  defp analyze_message_queues do
    processes = Process.list()
    # Sample processes to avoid performance impact
    sample_size = min(50, length(processes))
    sampled = Enum.take_random(processes, sample_size)

    queue_lengths =
      Enum.map(sampled, fn pid ->
        case Process.info(pid, :message_queue_len) do
          {:message_queue_len, len} -> len
          nil -> 0
        end
      end)

    %{
      max_queue_length: Enum.max(queue_lengths, fn -> 0 end),
      avg_queue_length: calculate_average(queue_lengths),
      processes_with_long_queues: Enum.count(queue_lengths, &(&1 > 100)),
      sampled_count: sample_size
    }

    # ZERO:RESCUE_OK - Process.list/0, Process.info/2 (nil-safe) and
    # Enum.max/2 with a default don't raise normally; defensive
    # boundary against process races, no raisable type confirmed.
  rescue
    _ ->
      %{error: "message_queue_analysis_failed"}
  end

  defp maybe_add_binary_stats(info, %{include_binary_stats: true}) do
    binary_stats = collect_binary_statistics()
    Map.put(info, :binary_statistics, binary_stats)
  end

  defp maybe_add_binary_stats(info, _), do: info

  defp collect_binary_statistics do
    memory_info = :erlang.memory()
    binary_memory = Keyword.get(memory_info, :binary, 0)

    # Try to get more detailed binary info
    binary_info =
      try do
        :erlang.system_info(:allocated_areas)
        |> Enum.find(fn {name, _} -> name == :binary_alloc end)
        |> case do
          {_, info} -> info
          nil -> []
        end

        # :allocated_areas is an implementation-specific system_info
        # key that may not be supported on all BEAM builds, raising
        # ArgumentError.
      rescue
        _ in [ArgumentError] -> []
      end

    %{
      total_binary_memory: binary_memory,
      binary_alloc_info: binary_info,
      # 64KB threshold
      large_binary_threshold: 64 * 1024
    }

    # :erlang.memory/0 raises with reason notsup (ErlangError) on
    # emulator builds without memory instrumentation support.
  rescue
    _ in [ErlangError] ->
      %{
        error: "binary_stats_unavailable",
        total_binary_memory: 0
      }
  end

  defp maybe_add_ets_stats(info, %{include_ets_stats: true}) do
    ets_stats = collect_ets_statistics()
    Map.put(info, :ets_statistics, ets_stats)
  end

  defp maybe_add_ets_stats(info, _), do: info

  defp collect_ets_statistics do
    all_tabs = :ets.all()
    total_tables = length(all_tabs)

    # Sample tables to avoid performance impact
    sample_size = min(20, total_tables)
    sampled_tables = Enum.take(all_tabs, sample_size)

    table_info =
      Enum.map(sampled_tables, fn tab ->
        try do
          info = :ets.info(tab)

          %{
            name: Keyword.get(info, :name),
            size: Keyword.get(info, :size, 0),
            memory: Keyword.get(info, :memory, 0),
            type: Keyword.get(info, :type)
          }

          # :ets.info/1 returns :undefined (not a keyword list) if the
          # table was deleted between :ets.all() and this lookup — a
          # real race condition — and Keyword.get/2 then raises
          # FunctionClauseError.
        rescue
          _ in [FunctionClauseError] ->
            %{name: tab, size: 0, memory: 0, type: :unknown}
        end
      end)

    total_ets_memory = Enum.sum(Enum.map(table_info, & &1.memory))

    %{
      total_tables: total_tables,
      sampled_tables: sample_size,
      table_info: table_info,
      total_ets_memory: total_ets_memory
    }

    # ZERO:RESCUE_OK - :ets.all/0, Enum.take/2 and the inner per-table
    # try/rescue (self-normalizing) don't raise normally; defensive
    # boundary, no specific raisable type confirmed.
  rescue
    _ ->
      %{
        error: "ets_stats_unavailable",
        total_tables: 0
      }
  end

  defp add_system_limits(info) do
    limits = %{
      atom_limit: :erlang.system_info(:atom_limit),
      atom_count: :erlang.system_info(:atom_count),
      process_limit: :erlang.system_info(:process_limit),
      process_count: :erlang.system_info(:process_count),
      port_limit: :erlang.system_info(:port_limit),
      port_count: :erlang.system_info(:port_count)
    }

    Map.put(info, :system_limits, limits)
    # ZERO:RESCUE_OK - all :erlang.system_info/1 keys here are
    # universally supported basic VM limits/counts; defensive
    # boundary, no specific raisable type confirmed.
  rescue
    _ ->
      Map.put(info, :system_limits, %{error: "system_limits_unavailable"})
  end

  defp add_recommendations(info, usage_percentage) do
    recommendations = generate_recommendations(info, usage_percentage)
    Map.put(info, :recommendations, recommendations)
  end

  defp generate_recommendations(info, usage_percentage) do
    recommendations = []

    recommendations =
      if usage_percentage > 90 do
        ["Consider increasing system memory or optimizing memory usage" | recommendations]
      else
        recommendations
      end

    recommendations =
      case Map.get(info, :process_statistics) do
        %{process_usage_percentage: proc_usage} when proc_usage > 80 ->
          ["Process limit approaching, consider increasing process_limit" | recommendations]

        _ ->
          recommendations
      end

    recommendations =
      case Map.get(info, :gc_statistics) do
        %{recent_gc_info: %{total_heap_size: heap_size}} when heap_size > 1_000_000 ->
          ["Large heap sizes detected, consider memory optimization" | recommendations]

        _ ->
          recommendations
      end

    case recommendations do
      [] -> ["Memory usage is within normal parameters"]
      _ -> Enum.reverse(recommendations)
    end
  end

  defp determine_status(memory_info, config) do
    usage = memory_info.usage_percentage

    cond do
      usage >= config.critical_threshold ->
        :unhealthy

      usage >= config.warning_threshold ->
        :degraded

      true ->
        :healthy
    end
  end

  defp calculate_average([]), do: 0.0

  defp calculate_average(list) do
    sum = Enum.sum(list)
    count = length(list)
    Float.round(sum / count, 2)
  end
end
