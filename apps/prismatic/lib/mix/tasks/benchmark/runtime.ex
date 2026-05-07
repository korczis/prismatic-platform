# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Mix benchmark runtime task — synthetic BEAM load data.
# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Benchmark task — runtime performance measurement output required.
defmodule Mix.Tasks.Benchmark.Runtime do
  @moduledoc """
  Comprehensive runtime performance analysis for the BEAM VM.

  Samples scheduler utilization, memory trends, GC pressure, message queues,
  process resource usage, IO throughput, and ETS table statistics over a
  configurable duration. Generates actionable recommendations based on findings.

  ## Usage

      mix benchmark.runtime                    # Full runtime analysis (5s sample)
      mix benchmark.runtime --duration 30      # 30 second sample
      mix benchmark.runtime --interval 1000    # Sample every 1000ms
      mix benchmark.runtime --format json      # JSON output
      mix benchmark.runtime --memory           # Memory-focused analysis
      mix benchmark.runtime --schedulers       # Scheduler-focused analysis
      mix benchmark.runtime --gc               # GC-focused analysis
      mix benchmark.runtime --processes        # Process-focused analysis

  ## Options

    * `--duration` - Sampling duration in seconds (default: 5)
    * `--interval` - Sampling interval in milliseconds (default: 500)
    * `--format` - Output format: `console` or `json` (default: console)
    * `--memory` - Memory-focused analysis only
    * `--schedulers` - Scheduler-focused analysis only
    * `--gc` - GC-focused analysis only
    * `--processes` - Process-focused analysis only
    * `--top` - Number of top processes to show (default: 10)
    * `--save` - Save report to `.claude/reports/performance/`

  ## Report

  Reports are saved to `.claude/reports/performance/runtime_TIMESTAMP.json`
  when the `--save` flag is provided.

  ## Doctrine

  **NO MERCY, NO DOUBTS** - Evidence-based performance analysis with actionable
  recommendations. Every finding backed by sampled data.
  """

  use Mix.Task

  require Logger

  @shortdoc "Benchmark runtime performance and resource usage"

  @switches [
    duration: :integer,
    interval: :integer,
    format: :string,
    memory: :boolean,
    schedulers: :boolean,
    gc: :boolean,
    processes: :boolean,
    top: :integer,
    save: :boolean
  ]

  @default_duration_s 5
  @default_interval_ms 500
  @default_top 10

  @scheduler_warning_threshold 0.80
  @scheduler_critical_threshold 0.95
  @memory_growth_warning_pct 10.0
  @message_queue_warning 1_000
  @message_queue_critical 10_000
  @gc_frequency_warning_per_s 100.0
  @ets_table_size_warning 1_000_000
  @ets_memory_warning_bytes 100 * 1024 * 1024

  @type sample :: %{
          timestamp_ms: integer(),
          memory: map(),
          gc: map(),
          io: map(),
          scheduler_wall_time: list() | nil,
          process_count: non_neg_integer(),
          port_count: non_neg_integer(),
          atom_count: non_neg_integer(),
          run_queue: non_neg_integer()
        }

  @type analysis :: %{
          scheduler: map(),
          memory: map(),
          gc: map(),
          io: map(),
          processes: map(),
          ets: map(),
          recommendations: list(map()),
          metadata: map()
        }

  @impl Mix.Task
  @spec run(list(String.t())) :: :ok
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    opts = apply_defaults(opts)

    Mix.Task.run("app.start")

    focus = determine_focus(opts)
    format = Keyword.get(opts, :format, "console")

    analysis = execute_analysis(opts, focus)

    case format do
      "json" ->
        IO.puts(Jason.encode!(analysis, pretty: true))

      _ ->
        print_console_report(analysis, focus, opts)
    end

    if Map.get(opts, :save) do
      save_report(analysis)
    end

    :ok
  end

  @spec apply_defaults(keyword()) :: keyword()
  defp apply_defaults(opts) do
    Keyword.merge(
      [
        duration: @default_duration_s,
        interval: @default_interval_ms,
        format: "console",
        top: @default_top
      ],
      opts
    )
  end

  @spec determine_focus(keyword()) :: list(atom())
  defp determine_focus(opts) do
    explicit =
      [:memory, :schedulers, :gc, :processes]
      |> Enum.filter(fn key -> Keyword.get(opts, key, false) end)

    if Enum.empty?(explicit) do
      [:schedulers, :memory, :gc, :processes, :io, :ets]
    else
      explicit
    end
  end

  @spec execute_analysis(keyword(), list(atom())) :: analysis()
  defp execute_analysis(opts, focus) do
    duration_s = Keyword.get(opts, :duration, @default_duration_s)
    interval_ms = Keyword.get(opts, :interval, @default_interval_ms)
    top_n = Keyword.get(opts, :top, @default_top)

    # Enable scheduler wall time if needed
    scheduler_enabled = :schedulers in focus
    prev_scheduler_state = maybe_enable_scheduler_wall_time(scheduler_enabled)

    # Collect initial scheduler snapshot for delta calculation
    initial_swt = if scheduler_enabled, do: :erlang.statistics(:scheduler_wall_time), else: nil

    samples = collect_samples(duration_s, interval_ms)

    # Collect final scheduler snapshot
    final_swt = if scheduler_enabled, do: :erlang.statistics(:scheduler_wall_time), else: nil

    # Restore previous scheduler wall time state
    maybe_restore_scheduler_wall_time(scheduler_enabled, prev_scheduler_state)

    # Analyze collected data
    scheduler_analysis =
      if :schedulers in focus do
        analyze_schedulers(initial_swt, final_swt)
      else
        %{skipped: true}
      end

    memory_analysis =
      if :memory in focus do
        analyze_memory(samples)
      else
        %{skipped: true}
      end

    gc_analysis =
      if :gc in focus do
        analyze_gc(samples, duration_s)
      else
        %{skipped: true}
      end

    io_analysis =
      if :io in focus do
        analyze_io(samples, duration_s)
      else
        %{skipped: true}
      end

    process_analysis =
      if :processes in focus do
        analyze_processes(top_n)
      else
        %{skipped: true}
      end

    ets_analysis =
      if :ets in focus do
        analyze_ets()
      else
        %{skipped: true}
      end

    recon_analysis = collect_recon_data(top_n)

    recommendations =
      build_recommendations(
        scheduler_analysis,
        memory_analysis,
        gc_analysis,
        io_analysis,
        process_analysis,
        ets_analysis,
        recon_analysis
      )

    %{
      scheduler: scheduler_analysis,
      memory: memory_analysis,
      gc: gc_analysis,
      io: io_analysis,
      processes: process_analysis,
      ets: ets_analysis,
      recon: recon_analysis,
      recommendations: recommendations,
      metadata: %{
        duration_s: duration_s,
        interval_ms: interval_ms,
        sample_count: length(samples),
        focus: focus,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        otp_release: to_string(:erlang.system_info(:otp_release)),
        schedulers_online: :erlang.system_info(:schedulers_online),
        logical_processors: :erlang.system_info(:logical_processors_available),
        word_size_bytes: :erlang.system_info(:wordsize)
      }
    }
  end

  # ---------------------------------------------------------------------------
  # Sampling
  # ---------------------------------------------------------------------------

  @spec collect_samples(pos_integer(), pos_integer()) :: list(sample())
  defp collect_samples(duration_s, interval_ms) do
    total_ms = duration_s * 1000
    sample_count = max(div(total_ms, interval_ms), 1)

    Enum.map(1..sample_count, fn _i ->
      take_sample()
    end)
  end

  @spec take_sample() :: sample()
  defp take_sample do
    %{
      timestamp_ms: System.monotonic_time(:millisecond),
      memory: :erlang.memory() |> Map.new(),
      gc: collect_gc_stats(),
      io: collect_io_stats(),
      scheduler_wall_time: safe_scheduler_wall_time(),
      process_count: :erlang.system_info(:process_count),
      port_count: :erlang.system_info(:port_count),
      atom_count: :erlang.system_info(:atom_count),
      run_queue: :erlang.statistics(:total_run_queue_lengths)
    }
  end

  @spec collect_gc_stats() :: map()
  defp collect_gc_stats do
    {gc_count, gc_words_reclaimed, _} = :erlang.statistics(:garbage_collection)

    %{
      count: gc_count,
      words_reclaimed: gc_words_reclaimed
    }
  end

  @spec collect_io_stats() :: map()
  defp collect_io_stats do
    {{:input, input_bytes}, {:output, output_bytes}} = :erlang.statistics(:io)

    %{
      input_bytes: input_bytes,
      output_bytes: output_bytes
    }
  end

  @spec safe_scheduler_wall_time() :: list() | nil
  defp safe_scheduler_wall_time do
    :erlang.statistics(:scheduler_wall_time)
  rescue
    _ -> nil
  catch
    _, _ -> nil
  end

  # ---------------------------------------------------------------------------
  # Scheduler analysis
  # ---------------------------------------------------------------------------

  @spec maybe_enable_scheduler_wall_time(boolean()) :: boolean()
  defp maybe_enable_scheduler_wall_time(true) do
    prev = :erlang.system_flag(:scheduler_wall_time, true)
    # Scheduler wall time collection starts immediately after system_flag
    prev
  end

  defp maybe_enable_scheduler_wall_time(false), do: false

  @spec maybe_restore_scheduler_wall_time(boolean(), boolean()) :: :ok
  defp maybe_restore_scheduler_wall_time(true, prev) do
    :erlang.system_flag(:scheduler_wall_time, prev)
    :ok
  end

  defp maybe_restore_scheduler_wall_time(false, _prev), do: :ok

  @spec analyze_schedulers(list() | nil, list() | nil) :: map()
  defp analyze_schedulers(nil, _final), do: %{error: "scheduler_wall_time not available"}
  defp analyze_schedulers(_initial, nil), do: %{error: "scheduler_wall_time not available"}

  defp analyze_schedulers(initial, final) do
    initial_map = Map.new(initial, fn {id, active, total} -> {id, {active, total}} end)

    per_scheduler =
      Enum.map(final, fn {id, final_active, final_total} ->
        {init_active, init_total} = Map.get(initial_map, id, {0, 0})
        delta_active = final_active - init_active
        delta_total = final_total - init_total

        utilization =
          if delta_total > 0 do
            Float.round(delta_active / delta_total, 4)
          else
            0.0
          end

        %{
          id: id,
          utilization: utilization,
          active_us: delta_active,
          total_us: delta_total
        }
      end)
      |> Enum.sort_by(& &1.id)

    utilizations = Enum.map(per_scheduler, & &1.utilization)

    avg_utilization =
      if utilizations != [] do
        Float.round(Enum.sum(utilizations) / length(utilizations), 4)
      else
        0.0
      end

    max_utilization =
      if utilizations != [] do
        Enum.max(utilizations)
      else
        0.0
      end

    min_utilization =
      if utilizations != [] do
        Enum.min(utilizations)
      else
        0.0
      end

    %{
      per_scheduler: per_scheduler,
      average_utilization: avg_utilization,
      max_utilization: max_utilization,
      min_utilization: min_utilization,
      scheduler_count: length(per_scheduler),
      imbalance: Float.round(max_utilization - min_utilization, 4)
    }
  end

  # ---------------------------------------------------------------------------
  # Memory analysis
  # ---------------------------------------------------------------------------

  @spec analyze_memory(list(sample())) :: map()
  defp analyze_memory([]), do: %{error: "no samples collected"}

  defp analyze_memory(samples) do
    first_sample = List.first(samples)
    last_sample = List.last(samples)

    first_total = first_sample.memory[:total] || 0
    last_total = last_sample.memory[:total] || 0

    growth_bytes = last_total - first_total

    growth_pct =
      if first_total > 0 do
        Float.round(growth_bytes / first_total * 100.0, 2)
      else
        0.0
      end

    # Extract total memory per sample for trend analysis
    totals = Enum.map(samples, fn s -> s.memory[:total] || 0 end)

    # Current breakdown
    current = last_sample.memory

    # Process memory trend
    process_totals = Enum.map(samples, fn s -> s.memory[:processes] || 0 end)
    binary_totals = Enum.map(samples, fn s -> s.memory[:binary] || 0 end)
    ets_totals = Enum.map(samples, fn s -> s.memory[:ets] || 0 end)
    atom_totals = Enum.map(samples, fn s -> s.memory[:atom] || 0 end)

    %{
      current: format_memory_map(current),
      total_bytes: last_total,
      growth_bytes: growth_bytes,
      growth_pct: growth_pct,
      trend: %{
        total: compute_trend(totals),
        processes: compute_trend(process_totals),
        binary: compute_trend(binary_totals),
        ets: compute_trend(ets_totals),
        atom: compute_trend(atom_totals)
      },
      process_count: %{
        first: first_sample.process_count,
        last: last_sample.process_count,
        delta: last_sample.process_count - first_sample.process_count
      },
      atom_count: %{
        first: first_sample.atom_count,
        last: last_sample.atom_count,
        delta: last_sample.atom_count - first_sample.atom_count
      }
    }
  end

  @spec format_memory_map(map()) :: map()
  defp format_memory_map(mem) do
    Map.new(mem, fn {key, bytes} ->
      {key, %{bytes: bytes, human: format_bytes(bytes)}}
    end)
  end

  @spec compute_trend(list(number())) :: map()
  defp compute_trend([]), do: %{direction: :stable, samples: 0}

  defp compute_trend(values) when length(values) < 2 do
    %{
      direction: :stable,
      samples: length(values),
      min: List.first(values),
      max: List.first(values)
    }
  end

  defp compute_trend(values) do
    min_val = Enum.min(values)
    max_val = Enum.max(values)
    first_val = List.first(values)
    last_val = List.last(values)

    direction =
      cond do
        last_val > first_val * 1.05 -> :increasing
        last_val < first_val * 0.95 -> :decreasing
        true -> :stable
      end

    %{
      direction: direction,
      samples: length(values),
      min: min_val,
      max: max_val,
      first: first_val,
      last: last_val,
      delta: last_val - first_val
    }
  end

  # ---------------------------------------------------------------------------
  # GC analysis
  # ---------------------------------------------------------------------------

  @spec analyze_gc(list(sample()), pos_integer()) :: map()
  defp analyze_gc([], _duration_s), do: %{error: "no samples collected"}

  defp analyze_gc(samples, duration_s) do
    first_gc = List.first(samples).gc
    last_gc = List.last(samples).gc

    gc_count_delta = last_gc.count - first_gc.count
    gc_words_delta = last_gc.words_reclaimed - first_gc.words_reclaimed

    gc_per_second =
      if duration_s > 0 do
        Float.round(gc_count_delta / duration_s, 2)
      else
        0.0
      end

    words_per_second =
      if duration_s > 0 do
        Float.round(gc_words_delta / duration_s, 2)
      else
        0.0
      end

    word_size = :erlang.system_info(:wordsize)
    bytes_reclaimed = gc_words_delta * word_size

    %{
      total_collections: gc_count_delta,
      collections_per_second: gc_per_second,
      total_words_reclaimed: gc_words_delta,
      words_per_second: words_per_second,
      bytes_reclaimed: bytes_reclaimed,
      bytes_reclaimed_human: format_bytes(bytes_reclaimed)
    }
  end

  # ---------------------------------------------------------------------------
  # IO analysis
  # ---------------------------------------------------------------------------

  @spec analyze_io(list(sample()), pos_integer()) :: map()
  defp analyze_io([], _duration_s), do: %{error: "no samples collected"}

  defp analyze_io(samples, duration_s) do
    first_io = List.first(samples).io
    last_io = List.last(samples).io

    input_delta = last_io.input_bytes - first_io.input_bytes
    output_delta = last_io.output_bytes - first_io.output_bytes

    input_per_s =
      if duration_s > 0 do
        Float.round(input_delta / duration_s, 2)
      else
        0.0
      end

    output_per_s =
      if duration_s > 0 do
        Float.round(output_delta / duration_s, 2)
      else
        0.0
      end

    %{
      input_bytes: input_delta,
      input_bytes_human: format_bytes(input_delta),
      output_bytes: output_delta,
      output_bytes_human: format_bytes(output_delta),
      input_per_second: input_per_s,
      input_per_second_human: format_bytes(round(input_per_s)) <> "/s",
      output_per_second: output_per_s,
      output_per_second_human: format_bytes(round(output_per_s)) <> "/s",
      total_throughput: input_delta + output_delta,
      total_throughput_human: format_bytes(input_delta + output_delta)
    }
  end

  # ---------------------------------------------------------------------------
  # Process analysis
  # ---------------------------------------------------------------------------

  @spec analyze_processes(pos_integer()) :: map()
  defp analyze_processes(top_n) do
    all_pids = Process.list()

    # Top by memory
    top_memory = top_processes_by(:memory, all_pids, top_n)

    # Top by reductions
    top_reductions = top_processes_by(:reductions, all_pids, top_n)

    # Top by message queue length
    top_message_queue = top_processes_by(:message_queue_len, all_pids, top_n)

    # Processes with large message queues (potential bottlenecks)
    large_queues =
      all_pids
      |> Enum.map(fn pid ->
        case Process.info(pid, [:message_queue_len, :registered_name, :current_function]) do
          nil ->
            nil

          info ->
            %{
              pid: inspect(pid),
              name: format_process_name(Map.get(info, :registered_name)),
              message_queue_len: Map.get(info, :message_queue_len),
              current_function: format_mfa(Map.get(info, :current_function))
            }
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.filter(fn p -> p.message_queue_len > 0 end)
      |> Enum.sort_by(& &1.message_queue_len, :desc)
      |> Enum.take(top_n)

    # Run queue lengths
    run_queue = :erlang.statistics(:total_run_queue_lengths)

    %{
      total_processes: length(all_pids),
      total_ports: :erlang.system_info(:port_count),
      run_queue_length: run_queue,
      top_by_memory: top_memory,
      top_by_reductions: top_reductions,
      top_by_message_queue: top_message_queue,
      large_message_queues: large_queues
    }
  end

  @spec top_processes_by(atom(), list(pid()), pos_integer()) :: list(map())
  defp top_processes_by(metric, pids, top_n) do
    pids
    |> Enum.map(fn pid ->
      case Process.info(pid, [metric, :registered_name, :current_function, :initial_call]) do
        nil ->
          nil

        info ->
          %{
            pid: inspect(pid),
            name: format_process_name(Map.get(info, :registered_name)),
            value: info[metric],
            current_function: format_mfa(Map.get(info, :current_function)),
            initial_call: format_mfa(Map.get(info, :initial_call))
          }
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1.value, :desc)
    |> Enum.take(top_n)
    |> Enum.map(fn entry ->
      if metric == :memory do
        Map.put(entry, :value_human, format_bytes(entry.value))
      else
        entry
      end
    end)
  end

  # ---------------------------------------------------------------------------
  # ETS analysis
  # ---------------------------------------------------------------------------

  @spec analyze_ets() :: map()
  defp analyze_ets do
    tables = :ets.all()

    table_details =
      Enum.map(tables, fn table ->
        try do
          info = :ets.info(table)

          if info do
            %{
              name: format_ets_name(Map.get(info, :name)),
              id: inspect(table),
              type: Map.get(info, :type),
              size: Map.get(info, :size),
              memory_words: Map.get(info, :memory),
              memory_bytes: Map.get(info, :memory) * :erlang.system_info(:wordsize),
              memory_human: format_bytes(Map.get(info, :memory) * :erlang.system_info(:wordsize)),
              owner: inspect(Map.get(info, :owner)),
              protection: Map.get(info, :protection),
              compressed: Map.get(info, :compressed),
              read_concurrency: Map.get(info, :read_concurrency),
              write_concurrency: Map.get(info, :write_concurrency)
            }
          else
            nil
          end
        rescue
          _ -> nil
        catch
          _, _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    total_memory =
      Enum.sum(Enum.map(table_details, & &1.memory_bytes))

    total_entries =
      Enum.sum(Enum.map(table_details, & &1.size))

    top_by_memory =
      table_details
      |> Enum.sort_by(& &1.memory_bytes, :desc)
      |> Enum.take(10)

    top_by_size =
      table_details
      |> Enum.sort_by(& &1.size, :desc)
      |> Enum.take(10)

    %{
      table_count: length(table_details),
      total_memory_bytes: total_memory,
      total_memory_human: format_bytes(total_memory),
      total_entries: total_entries,
      top_by_memory: top_by_memory,
      top_by_size: top_by_size
    }
  end

  # ---------------------------------------------------------------------------
  # Recon integration (optional)
  # ---------------------------------------------------------------------------

  @spec collect_recon_data(pos_integer()) :: map()
  defp collect_recon_data(top_n) do
    if recon_available?() do
      collect_recon_data_impl(top_n)
    else
      %{available: false, reason: "recon library not loaded"}
    end
  end

  @spec recon_available?() :: boolean()
  defp recon_available? do
    Code.ensure_loaded?(:recon)
  end

  @spec collect_recon_data_impl(pos_integer()) :: map()
  defp collect_recon_data_impl(top_n) do
    # Use apply/3 to avoid compile-time warnings when :recon is not a direct dep
    recon_mod = :recon

    # Top processes by memory via recon
    top_memory =
      try do
        apply(recon_mod, :proc_count, [:memory, top_n])
        |> Enum.map(fn {pid, value, info} ->
          %{
            pid: inspect(pid),
            memory_bytes: value,
            memory_human: format_bytes(value),
            info: format_recon_info(info)
          }
        end)
      rescue
        _ -> []
      catch
        _, _ -> []
      end

    # Top processes by reductions via recon
    top_reductions =
      try do
        apply(recon_mod, :proc_count, [:reductions, top_n])
        |> Enum.map(fn {pid, value, info} ->
          %{
            pid: inspect(pid),
            reductions: value,
            info: format_recon_info(info)
          }
        end)
      rescue
        _ -> []
      catch
        _, _ -> []
      end

    # Top processes by message queue via recon
    top_msg_queue =
      try do
        apply(recon_mod, :proc_count, [:message_queue_len, top_n])
        |> Enum.map(fn {pid, value, info} ->
          %{
            pid: inspect(pid),
            message_queue_len: value,
            info: format_recon_info(info)
          }
        end)
      rescue
        _ -> []
      catch
        _, _ -> []
      end

    # Binary leak detection
    bin_leak =
      try do
        apply(recon_mod, :bin_leak, [top_n])
        |> Enum.map(fn {pid, delta, info} ->
          %{
            pid: inspect(pid),
            binary_delta: delta,
            info: format_recon_info(info)
          }
        end)
      rescue
        _ -> []
      catch
        _, _ -> []
      end

    %{
      available: true,
      top_memory: top_memory,
      top_reductions: top_reductions,
      top_message_queue: top_msg_queue,
      binary_leak_suspects: bin_leak
    }
  end

  @spec format_recon_info(list()) :: map()
  defp format_recon_info(info) when is_list(info) do
    %{
      registered_name: format_process_name(Keyword.get(info, :registered_name)),
      current_function: format_mfa(Keyword.get(info, :current_function)),
      initial_call: format_mfa(Keyword.get(info, :initial_call))
    }
  end

  defp format_recon_info(_info), do: %{}

  # ---------------------------------------------------------------------------
  # Recommendations engine
  # ---------------------------------------------------------------------------

  @spec build_recommendations(map(), map(), map(), map(), map(), map(), map()) :: list(map())
  defp build_recommendations(scheduler, memory, gc, io, processes, ets, recon) do
    recommendations = []

    recommendations = recommendations ++ scheduler_recommendations(scheduler)
    recommendations = recommendations ++ memory_recommendations(memory)
    recommendations = recommendations ++ gc_recommendations(gc)
    recommendations = recommendations ++ io_recommendations(io)
    recommendations = recommendations ++ process_recommendations(processes)
    recommendations = recommendations ++ ets_recommendations(ets)
    recommendations = recommendations ++ recon_recommendations(recon)

    Enum.sort_by(recommendations, fn r ->
      severity_order(r.severity)
    end)
  end

  @spec severity_order(atom()) :: integer()
  defp severity_order(:critical), do: 0
  defp severity_order(:warning), do: 1
  defp severity_order(:info), do: 2
  defp severity_order(_), do: 3

  @spec scheduler_recommendations(map()) :: list(map())
  defp scheduler_recommendations(%{skipped: true}), do: []
  defp scheduler_recommendations(%{error: _}), do: []

  defp scheduler_recommendations(scheduler) do
    recs = []

    avg = scheduler.average_utilization

    recs =
      cond do
        avg >= @scheduler_critical_threshold ->
          [
            %{
              severity: :critical,
              category: :scheduler,
              message:
                "Scheduler utilization is critically high at #{pct(avg)}. " <>
                  "System is near saturation. Consider adding schedulers " <>
                  "(+S flag), reducing work, or offloading to dirty schedulers.",
              value: avg
            }
            | recs
          ]

        avg >= @scheduler_warning_threshold ->
          [
            %{
              severity: :warning,
              category: :scheduler,
              message:
                "Scheduler utilization is high at #{pct(avg)}. " <>
                  "Monitor for further increases. Consider profiling hot paths.",
              value: avg
            }
            | recs
          ]

        true ->
          recs
      end

    # Check for imbalance
    if scheduler.imbalance > 0.30 do
      [
        %{
          severity: :warning,
          category: :scheduler,
          message:
            "Scheduler imbalance detected: #{pct(scheduler.imbalance)} spread " <>
              "(min: #{pct(scheduler.min_utilization)}, max: #{pct(scheduler.max_utilization)}). " <>
              "Consider checking for scheduler-bound work.",
          value: scheduler.imbalance
        }
        | recs
      ]
    else
      recs
    end
  end

  @spec memory_recommendations(map()) :: list(map())
  defp memory_recommendations(%{skipped: true}), do: []
  defp memory_recommendations(%{error: _}), do: []

  defp memory_recommendations(memory) do
    recs = []

    # Check growth
    recs =
      if memory.growth_pct > @memory_growth_warning_pct do
        [
          %{
            severity: :warning,
            category: :memory,
            message:
              "Memory grew by #{memory.growth_pct}% during the sample period " <>
                "(#{format_bytes(memory.growth_bytes)}). " <>
                "Possible memory leak. Check binary references, ETS tables, and process state.",
            value: memory.growth_pct
          }
          | recs
        ]
      else
        recs
      end

    # Check process count growth
    if memory.process_count.delta > 100 do
      [
        %{
          severity: :warning,
          category: :memory,
          message:
            "Process count grew by #{memory.process_count.delta} during sample " <>
              "(#{memory.process_count.first} -> #{memory.process_count.last}). " <>
              "Check for process leaks in DynamicSupervisors or spawned tasks.",
          value: memory.process_count.delta
        }
        | recs
      ]
    else
      recs
    end
  end

  @spec gc_recommendations(map()) :: list(map())
  defp gc_recommendations(%{skipped: true}), do: []
  defp gc_recommendations(%{error: _}), do: []

  defp gc_recommendations(gc) do
    if gc.collections_per_second > @gc_frequency_warning_per_s do
      [
        %{
          severity: :warning,
          category: :gc,
          message:
            "High GC pressure: #{gc.collections_per_second} collections/s, " <>
              "reclaiming #{gc.bytes_reclaimed_human}. " <>
              "Consider reducing allocations, using binaries for large data, " <>
              "or tuning process heap sizes.",
          value: gc.collections_per_second
        }
      ]
    else
      []
    end
  end

  @spec io_recommendations(map()) :: list(map())
  defp io_recommendations(%{skipped: true}), do: []
  defp io_recommendations(%{error: _}), do: []
  defp io_recommendations(_io), do: []

  @spec process_recommendations(map()) :: list(map())
  defp process_recommendations(%{skipped: true}), do: []

  defp process_recommendations(processes) do
    recs = []

    # Check for large message queues
    recs =
      Enum.reduce(processes.large_message_queues, recs, fn proc, acc ->
        cond do
          proc.message_queue_len >= @message_queue_critical ->
            [
              %{
                severity: :critical,
                category: :processes,
                message:
                  "Process #{proc.name || proc.pid} has critical message queue " <>
                    "backlog of #{proc.message_queue_len} messages. " <>
                    "This process is likely overloaded and may cause system instability.",
                value: proc.message_queue_len
              }
              | acc
            ]

          proc.message_queue_len >= @message_queue_warning ->
            [
              %{
                severity: :warning,
                category: :processes,
                message:
                  "Process #{proc.name || proc.pid} has message queue " <>
                    "backlog of #{proc.message_queue_len} messages. " <>
                    "Consider adding backpressure or scaling the process.",
                value: proc.message_queue_len
              }
              | acc
            ]

          true ->
            acc
        end
      end)

    # Check run queue
    if processes.run_queue_length > processes.total_processes * 0.1 and
         processes.run_queue_length > 100 do
      [
        %{
          severity: :warning,
          category: :processes,
          message:
            "Run queue length is #{processes.run_queue_length}. " <>
              "Processes are waiting for scheduler time. " <>
              "Consider increasing schedulers or reducing CPU-bound work.",
          value: processes.run_queue_length
        }
        | recs
      ]
    else
      recs
    end
  end

  @spec ets_recommendations(map()) :: list(map())
  defp ets_recommendations(%{skipped: true}), do: []

  defp ets_recommendations(ets) do
    recs = []

    # Check for large tables
    recs =
      Enum.reduce(ets.top_by_size, recs, fn table, acc ->
        if table.size >= @ets_table_size_warning do
          [
            %{
              severity: :warning,
              category: :ets,
              message:
                "ETS table '#{table.name}' has #{table.size} entries " <>
                  "(#{table.memory_human}). Consider if all entries are needed " <>
                  "or if a TTL eviction strategy should be applied.",
              value: table.size
            }
            | acc
          ]
        else
          acc
        end
      end)

    # Check for memory-heavy tables
    Enum.reduce(ets.top_by_memory, recs, fn table, acc ->
      if table.memory_bytes >= @ets_memory_warning_bytes do
        [
          %{
            severity: :warning,
            category: :ets,
            message:
              "ETS table '#{table.name}' uses #{table.memory_human} of memory. " <>
                "Consider compression (compressed: true) or archival of old data.",
            value: table.memory_bytes
          }
          | acc
        ]
      else
        acc
      end
    end)
  end

  @spec recon_recommendations(map()) :: list(map())
  defp recon_recommendations(%{available: false}), do: []

  defp recon_recommendations(recon) do
    recs = []

    # Check binary leak suspects
    if is_list(recon.binary_leak_suspects) and recon.binary_leak_suspects != [] do
      top_suspect = List.first(recon.binary_leak_suspects)

      if top_suspect && top_suspect.binary_delta > 1_000_000 do
        [
          %{
            severity: :warning,
            category: :binary,
            message:
              "Binary leak suspect detected: #{top_suspect.pid} " <>
                "(delta: #{format_bytes(top_suspect.binary_delta)}). " <>
                "This process may be holding references to large binaries. " <>
                "Consider calling :erlang.garbage_collect/1 or restructuring binary handling.",
            value: top_suspect.binary_delta
          }
          | recs
        ]
      else
        recs
      end
    else
      recs
    end
  end

  # ---------------------------------------------------------------------------
  # Console output
  # ---------------------------------------------------------------------------

  @spec print_console_report(analysis(), list(atom()), keyword()) :: :ok
  defp print_console_report(analysis, focus, opts) do
    IO.puts("")
    IO.puts("\e[1;35mRUNTIME PERFORMANCE ANALYSIS\e[0m")
    IO.puts("\e[90m" <> String.duplicate("=", 70) <> "\e[0m")
    print_metadata(analysis.metadata)

    if :schedulers in focus, do: print_scheduler_section(analysis.scheduler)
    if :memory in focus, do: print_memory_section(analysis.memory)
    if :gc in focus, do: print_gc_section(analysis.gc)
    if :io in focus, do: print_io_section(analysis.io)
    if :processes in focus, do: print_processes_section(analysis.processes, opts)
    if :ets in focus, do: print_ets_section(analysis.ets)

    if analysis.recon.available == true do
      print_recon_section(analysis.recon, opts)
    end

    print_recommendations(analysis.recommendations)
    IO.puts("")
    :ok
  end

  @spec print_metadata(map()) :: :ok
  defp print_metadata(meta) do
    IO.puts("")

    IO.puts(
      "  OTP #{meta.otp_release} | " <>
        "#{meta.schedulers_online} schedulers | " <>
        "#{meta.logical_processors} logical CPUs | " <>
        "#{meta.word_size_bytes * 8}-bit"
    )

    IO.puts(
      "  Duration: #{meta.duration_s}s | " <>
        "Interval: #{meta.interval_ms}ms | " <>
        "Samples: #{meta.sample_count}"
    )

    :ok
  end

  @spec print_scheduler_section(map()) :: :ok
  defp print_scheduler_section(%{error: reason}) do
    IO.puts("")
    IO.puts("\e[1m  SCHEDULERS\e[0m")
    IO.puts("\e[90m  " <> String.duplicate("-", 66) <> "\e[0m")
    IO.puts("  Error: #{reason}")
    :ok
  end

  defp print_scheduler_section(scheduler) do
    IO.puts("")
    IO.puts("\e[1m  SCHEDULERS\e[0m")
    IO.puts("\e[90m  " <> String.duplicate("-", 66) <> "\e[0m")

    avg_color = utilization_color(scheduler.average_utilization)
    max_color = utilization_color(scheduler.max_utilization)

    IO.puts(
      "  Average utilization: #{avg_color}#{pct(scheduler.average_utilization)}\e[0m | " <>
        "Max: #{max_color}#{pct(scheduler.max_utilization)}\e[0m | " <>
        "Min: #{pct(scheduler.min_utilization)} | " <>
        "Imbalance: #{pct(scheduler.imbalance)}"
    )

    IO.puts("")

    # Print per-scheduler bar chart
    Enum.each(scheduler.per_scheduler, fn sched ->
      bar = render_bar(sched.utilization, 40)
      color = utilization_color(sched.utilization)
      label = String.pad_leading("S#{sched.id}", 4)
      IO.puts("  #{label} #{color}#{bar}\e[0m #{pct(sched.utilization)}")
    end)

    :ok
  end

  @spec print_memory_section(map()) :: :ok
  defp print_memory_section(%{error: reason}) do
    IO.puts("")
    IO.puts("\e[1m  MEMORY\e[0m")
    IO.puts("\e[90m  " <> String.duplicate("-", 66) <> "\e[0m")
    IO.puts("  Error: #{reason}")
    :ok
  end

  defp print_memory_section(memory) do
    IO.puts("")
    IO.puts("\e[1m  MEMORY\e[0m")
    IO.puts("\e[90m  " <> String.duplicate("-", 66) <> "\e[0m")

    growth_color =
      if memory.growth_pct > @memory_growth_warning_pct, do: "\e[33m", else: "\e[32m"

    IO.puts(
      "  Total: #{format_bytes(memory.total_bytes)} | " <>
        "Growth: #{growth_color}#{memory.growth_pct}% (#{format_bytes(memory.growth_bytes)})\e[0m"
    )

    IO.puts(
      "  Processes: #{memory.process_count.last} " <>
        "(delta: #{sign(memory.process_count.delta)}#{memory.process_count.delta}) | " <>
        "Atoms: #{memory.atom_count.last} " <>
        "(delta: #{sign(memory.atom_count.delta)}#{memory.atom_count.delta})"
    )

    IO.puts("")
    IO.puts("  \e[1mBreakdown:\e[0m")

    current = memory.current

    # Sort by bytes descending
    sorted_entries =
      Enum.sort_by(current, fn {_key, v} -> v.bytes end, :desc)

    Enum.each(sorted_entries, fn {key, v} ->
      pct_of_total =
        if memory.total_bytes > 0 do
          Float.round(v.bytes / memory.total_bytes * 100.0, 1)
        else
          0.0
        end

      trend_info =
        case Map.get(memory.trend, key) do
          %{direction: :increasing} -> " \e[33m[INCREASING]\e[0m"
          %{direction: :decreasing} -> " \e[36m[decreasing]\e[0m"
          _ -> ""
        end

      IO.puts(
        "    #{String.pad_trailing(to_string(key), 20)} #{String.pad_leading(v.human, 12)} " <>
          "(#{pct_of_total}%)#{trend_info}"
      )
    end)

    :ok
  end

  @spec print_gc_section(map()) :: :ok
  defp print_gc_section(%{error: reason}) do
    IO.puts("")
    IO.puts("\e[1m  GARBAGE COLLECTION\e[0m")
    IO.puts("\e[90m  " <> String.duplicate("-", 66) <> "\e[0m")
    IO.puts("  Error: #{reason}")
    :ok
  end

  defp print_gc_section(gc) do
    IO.puts("")
    IO.puts("\e[1m  GARBAGE COLLECTION\e[0m")
    IO.puts("\e[90m  " <> String.duplicate("-", 66) <> "\e[0m")

    freq_color =
      if gc.collections_per_second > @gc_frequency_warning_per_s, do: "\e[33m", else: "\e[32m"

    IO.puts(
      "  Collections: #{gc.total_collections} " <>
        "(#{freq_color}#{gc.collections_per_second}/s\e[0m)"
    )

    IO.puts(
      "  Reclaimed: #{gc.bytes_reclaimed_human} " <>
        "(#{format_bytes(round(gc.words_per_second * :erlang.system_info(:wordsize)))}/s)"
    )

    :ok
  end

  @spec print_io_section(map()) :: :ok
  defp print_io_section(%{error: reason}) do
    IO.puts("")
    IO.puts("\e[1m  IO THROUGHPUT\e[0m")
    IO.puts("\e[90m  " <> String.duplicate("-", 66) <> "\e[0m")
    IO.puts("  Error: #{reason}")
    :ok
  end

  defp print_io_section(io) do
    IO.puts("")
    IO.puts("\e[1m  IO THROUGHPUT\e[0m")
    IO.puts("\e[90m  " <> String.duplicate("-", 66) <> "\e[0m")

    IO.puts("  Input:  #{io.input_bytes_human} total (#{io.input_per_second_human})")

    IO.puts("  Output: #{io.output_bytes_human} total (#{io.output_per_second_human})")

    IO.puts("  Total:  #{io.total_throughput_human}")

    :ok
  end

  @spec print_processes_section(map(), keyword()) :: :ok
  defp print_processes_section(processes, opts) do
    top_n = Keyword.get(opts, :top, @default_top)

    IO.puts("")
    IO.puts("\e[1m  PROCESSES\e[0m")
    IO.puts("\e[90m  " <> String.duplicate("-", 66) <> "\e[0m")

    IO.puts(
      "  Total: #{processes.total_processes} | " <>
        "Ports: #{processes.total_ports} | " <>
        "Run queue: #{processes.run_queue_length}"
    )

    IO.puts("")
    IO.puts("  \e[1mTop #{top_n} by memory:\e[0m")

    Enum.each(processes.top_by_memory, fn proc ->
      name = proc.name || proc.current_function || proc.pid
      IO.puts("    #{String.pad_trailing(truncate(name, 40), 42)} #{proc.value_human}")
    end)

    IO.puts("")
    IO.puts("  \e[1mTop #{top_n} by reductions:\e[0m")

    Enum.each(processes.top_by_reductions, fn proc ->
      name = proc.name || proc.current_function || proc.pid
      IO.puts("    #{String.pad_trailing(truncate(name, 40), 42)} #{format_number(proc.value)}")
    end)

    if processes.large_message_queues != [] do
      IO.puts("")
      IO.puts("  \e[1;33mProcesses with message queues:\e[0m")

      Enum.each(processes.large_message_queues, fn proc ->
        name = proc.name || proc.pid
        color = if proc.message_queue_len >= @message_queue_warning, do: "\e[31m", else: "\e[33m"

        IO.puts(
          "    #{String.pad_trailing(truncate(name, 40), 42)} " <>
            "#{color}#{proc.message_queue_len}\e[0m msgs"
        )
      end)
    end

    :ok
  end

  @spec print_ets_section(map()) :: :ok
  defp print_ets_section(ets) do
    IO.puts("")
    IO.puts("\e[1m  ETS TABLES\e[0m")
    IO.puts("\e[90m  " <> String.duplicate("-", 66) <> "\e[0m")

    IO.puts(
      "  Tables: #{ets.table_count} | " <>
        "Total memory: #{ets.total_memory_human} | " <>
        "Total entries: #{format_number(ets.total_entries)}"
    )

    IO.puts("")
    IO.puts("  \e[1mTop by memory:\e[0m")

    Enum.take(ets.top_by_memory, 5)
    |> Enum.each(fn table ->
      IO.puts(
        "    #{String.pad_trailing(truncate(table.name, 35), 37)} " <>
          "#{String.pad_leading(table.memory_human, 12)} " <>
          "(#{format_number(table.size)} entries, #{table.type})"
      )
    end)

    :ok
  end

  @spec print_recon_section(map(), keyword()) :: :ok
  defp print_recon_section(recon, _opts) do
    IO.puts("")
    IO.puts("\e[1m  RECON ANALYSIS\e[0m")
    IO.puts("\e[90m  " <> String.duplicate("-", 66) <> "\e[0m")

    if recon.binary_leak_suspects != [] do
      IO.puts("  \e[1;33mBinary leak suspects:\e[0m")

      Enum.take(recon.binary_leak_suspects, 5)
      |> Enum.each(fn suspect ->
        name =
          case suspect.info do
            %{registered_name: n} when n not in [nil, ""] -> n
            %{current_function: f} when f not in [nil, ""] -> f
            _ -> suspect.pid
          end

        IO.puts(
          "    #{String.pad_trailing(truncate(to_string(name), 40), 42)} " <>
            "delta: #{format_bytes(suspect.binary_delta)}"
        )
      end)
    else
      IO.puts("  No binary leak suspects detected.")
    end

    :ok
  end

  @spec print_recommendations(list(map())) :: :ok
  defp print_recommendations([]) do
    IO.puts("")
    IO.puts("\e[1m  RECOMMENDATIONS\e[0m")
    IO.puts("\e[90m  " <> String.duplicate("-", 66) <> "\e[0m")
    IO.puts("  \e[32mNo issues detected. Runtime performance looks healthy.\e[0m")
    :ok
  end

  defp print_recommendations(recommendations) do
    IO.puts("")
    IO.puts("\e[1m  RECOMMENDATIONS\e[0m")
    IO.puts("\e[90m  " <> String.duplicate("-", 66) <> "\e[0m")

    Enum.each(recommendations, fn rec ->
      icon = severity_icon(rec.severity)
      color = severity_color(rec.severity)
      category = String.upcase(to_string(rec.category))

      IO.puts("")
      IO.puts("  #{color}#{icon} [#{category}]\e[0m")
      IO.puts("    #{rec.message}")
    end)

    IO.puts("")

    critical_count = Enum.count(recommendations, fn r -> r.severity == :critical end)
    warning_count = Enum.count(recommendations, fn r -> r.severity == :warning end)
    info_count = Enum.count(recommendations, fn r -> r.severity == :info end)

    IO.puts(
      "  Total: " <>
        "\e[31m#{critical_count} critical\e[0m | " <>
        "\e[33m#{warning_count} warnings\e[0m | " <>
        "\e[36m#{info_count} info\e[0m"
    )

    :ok
  end

  # ---------------------------------------------------------------------------
  # Report saving
  # ---------------------------------------------------------------------------

  @spec save_report(analysis()) :: :ok
  defp save_report(analysis) do
    dir = Path.join([File.cwd!(), ".claude", "reports", "performance"])
    File.mkdir_p!(dir)

    timestamp =
      DateTime.utc_now()
      |> DateTime.to_iso8601(:basic)
      |> String.replace(~r/[^0-9T]/, "")

    filename = Path.join(dir, "runtime_#{timestamp}.json")

    json = Jason.encode!(analysis, pretty: true)
    File.write!(filename, json)

    IO.puts("")
    IO.puts("  \e[32mReport saved to #{filename}\e[0m")
    :ok
  end

  # ---------------------------------------------------------------------------
  # Formatting helpers
  # ---------------------------------------------------------------------------

  @spec format_bytes(integer()) :: String.t()
  defp format_bytes(bytes) when bytes >= 1_073_741_824 do
    "#{Float.round(bytes / 1_073_741_824, 2)} GB"
  end

  defp format_bytes(bytes) when bytes >= 1_048_576 do
    "#{Float.round(bytes / 1_048_576, 2)} MB"
  end

  defp format_bytes(bytes) when bytes >= 1024 do
    "#{Float.round(bytes / 1024, 2)} KB"
  end

  defp format_bytes(bytes), do: "#{bytes} B"

  @spec format_number(integer()) :: String.t()
  defp format_number(n) when n >= 1_000_000_000 do
    "#{Float.round(n / 1_000_000_000, 2)}B"
  end

  defp format_number(n) when n >= 1_000_000 do
    "#{Float.round(n / 1_000_000, 2)}M"
  end

  defp format_number(n) when n >= 1_000 do
    "#{Float.round(n / 1_000, 1)}K"
  end

  defp format_number(n), do: to_string(n)

  @spec format_process_name(atom() | nil | []) :: String.t() | nil
  defp format_process_name(nil), do: nil
  defp format_process_name([]), do: nil
  defp format_process_name(name) when is_atom(name), do: inspect(name)

  @spec format_mfa(tuple() | nil) :: String.t() | nil
  defp format_mfa(nil), do: nil
  defp format_mfa({m, f, a}), do: "#{inspect(m)}.#{f}/#{a}"
  defp format_mfa(other), do: inspect(other)

  @spec format_ets_name(atom() | reference()) :: String.t()
  defp format_ets_name(name) when is_atom(name), do: inspect(name)
  defp format_ets_name(name), do: inspect(name)

  @spec pct(float()) :: String.t()
  defp pct(value) do
    "#{Float.round(value * 100.0, 1)}%"
  end

  @spec sign(integer()) :: String.t()
  defp sign(n) when n > 0, do: "+"
  defp sign(_n), do: ""

  @spec truncate(String.t() | nil, pos_integer()) :: String.t()
  defp truncate(nil, _max), do: ""

  defp truncate(str, max) when is_binary(str) do
    if String.length(str) > max do
      String.slice(str, 0, max - 3) <> "..."
    else
      str
    end
  end

  defp truncate(other, max), do: truncate(to_string(other), max)

  @spec render_bar(float(), pos_integer()) :: String.t()
  defp render_bar(value, width) do
    filled = round(value * width)
    filled = max(0, min(filled, width))
    empty = width - filled
    "[" <> String.duplicate("#", filled) <> String.duplicate(".", empty) <> "]"
  end

  @spec utilization_color(float()) :: String.t()
  defp utilization_color(u) when u >= @scheduler_critical_threshold, do: "\e[31m"
  defp utilization_color(u) when u >= @scheduler_warning_threshold, do: "\e[33m"
  defp utilization_color(_u), do: "\e[32m"

  @spec severity_icon(atom()) :: String.t()
  defp severity_icon(:critical), do: "[CRITICAL]"
  defp severity_icon(:warning), do: "[WARNING]"
  defp severity_icon(:info), do: "[INFO]"
  defp severity_icon(_), do: "[--]"

  @spec severity_color(atom()) :: String.t()
  defp severity_color(:critical), do: "\e[31m"
  defp severity_color(:warning), do: "\e[33m"
  defp severity_color(:info), do: "\e[36m"
  defp severity_color(_), do: "\e[0m"
end
