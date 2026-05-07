# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Mix benchmark startup task — synthetic startup-load data.
defmodule Mix.Tasks.Benchmark.Startup do
  @moduledoc """
  Comprehensive startup performance benchmarking for the Prismatic Platform.

  Measures per-app startup time, total boot time, memory profiling,
  process census, top memory consumers, ETS table analysis, and
  supervision tree depth across the entire umbrella.

  ## Usage

      mix benchmark.startup                    # Full startup benchmark
      mix benchmark.startup --quick            # Skip per-app, just total
      mix benchmark.startup --format json      # JSON output for CI
      mix benchmark.startup --save-baseline    # Save as baseline
      mix benchmark.startup --check-regression # Compare vs baseline
      mix benchmark.startup --top 10           # Top N consumers (default 20)
      mix benchmark.startup --verbose          # Include detailed per-process info

  ## Options

    * `--quick` - Skip per-app measurement, only measure total boot and system census
    * `--format` - Output format: `console` (default) or `json`
    * `--save-baseline` - Save results as baseline for regression detection
    * `--check-regression` - Compare against saved baseline
    * `--top` - Number of top consumers to display (default: 20)
    * `--verbose` - Include additional detail in output

  ## Baseline

  Baselines are stored at `.claude/reports/performance/startup_baseline.json`.
  Regression thresholds: 20% slower = warning, 50% slower = failure.

  ## Exit Codes

    * 0 - Benchmark completed (or regression check passed)
    * 1 - Regression detected above failure threshold (50%)
    * 2 - Configuration or runtime error
  """

  use Mix.Task

  @shortdoc "Benchmark application startup performance"

  @baseline_path ".claude/reports/performance/startup_baseline.json"
  @regression_warn_threshold 0.20
  @regression_fail_threshold 0.50
  @default_top 20

  @switches [
    quick: :boolean,
    format: :string,
    save_baseline: :boolean,
    check_regression: :boolean,
    top: :integer,
    verbose: :boolean
  ]

  @aliases [
    q: :quick,
    f: :format,
    s: :save_baseline,
    c: :check_regression,
    t: :top,
    v: :verbose
  ]

  @impl Mix.Task
  @spec run(list(String.t())) :: :ok
  def run(args) do
    {opts, _rest, _invalid} =
      OptionParser.parse(args, switches: @switches, aliases: @aliases)

    opts = apply_defaults(opts)

    pre_boot_memory = :erlang.memory()
    pre_boot_process_count = :erlang.system_info(:process_count)

    unless Map.get(opts, :format) == "json" do
      print_header()
    end

    # Phase 1: Per-app startup timing (unless --quick)
    per_app_timings =
      if Map.get(opts, :quick) do
        []
      else
        measure_per_app_startup(opts)
      end

    # Phase 2: Full platform boot
    {total_boot_us, _} = :timer.tc(fn -> ensure_all_started() end)

    post_boot_memory = :erlang.memory()
    post_boot_process_count = :erlang.system_info(:process_count)

    # Phase 3: System census
    census = collect_system_census()

    # Phase 4: Memory profiling
    memory_profile = collect_memory_profile(pre_boot_memory, post_boot_memory)

    # Phase 5: Top memory consumers (processes)
    top_processes = collect_top_processes(Map.get(opts, :top))

    # Phase 6: Top ETS tables
    top_ets = collect_top_ets_tables(Map.get(opts, :top))

    # Phase 7: Supervisor tree analysis
    sup_tree = analyze_supervisor_tree()

    # Assemble results
    results = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      otp_release: :erlang.system_info(:otp_release) |> to_string(),
      elixir_version: System.version(),
      schedulers_online: System.schedulers_online(),
      total_boot_us: total_boot_us,
      total_boot_ms: Float.round(total_boot_us / 1_000, 2),
      pre_boot_process_count: pre_boot_process_count,
      post_boot_process_count: post_boot_process_count,
      per_app_timings: per_app_timings,
      census: census,
      memory_profile: memory_profile,
      top_processes: top_processes,
      top_ets_tables: top_ets,
      supervisor_tree: sup_tree
    }

    # Output
    case Map.get(opts, :format) do
      "json" -> output_json(results)
      _ -> output_console(results, opts)
    end

    # Save baseline if requested
    if Map.get(opts, :save_baseline) do
      save_baseline(results, opts)
    end

    # Check regression if requested
    exit_code =
      if Map.get(opts, :check_regression) do
        check_regression(results, opts)
      else
        0
      end

    System.halt(exit_code)
  end

  # ---------------------------------------------------------------------------
  # Defaults
  # ---------------------------------------------------------------------------

  defp apply_defaults(opts) do
    Keyword.merge(
      [
        quick: false,
        format: "console",
        save_baseline: false,
        check_regression: false,
        top: @default_top,
        verbose: false
      ],
      opts
    )
  end

  # ---------------------------------------------------------------------------
  # Phase 1: Per-app startup timing
  # ---------------------------------------------------------------------------

  defp measure_per_app_startup(opts) do
    apps = discover_umbrella_apps()

    unless Map.get(opts, :format) == "json" do
      Mix.shell().info(
        "\n#{IO.ANSI.cyan()}Measuring per-app startup time " <>
          "(#{length(apps)} apps)...#{IO.ANSI.reset()}\n"
      )
    end

    apps
    |> Enum.map(fn app ->
      {time_us, result} =
        :timer.tc(fn ->
          try do
            Application.ensure_all_started(app)
            :ok
          rescue
            e -> {:error, Exception.message(e)}
          catch
            kind, reason -> {:error, "#{kind}: #{inspect(reason)}"}
          end
        end)

      status =
        case result do
          :ok -> :ok
          {:ok, _} -> :ok
          {:error, msg} -> {:error, msg}
          _ -> :ok
        end

      unless Map.get(opts, :format) == "json" do
        status_indicator =
          case status do
            :ok -> "#{IO.ANSI.green()}OK#{IO.ANSI.reset()}"
            {:error, _} -> "#{IO.ANSI.red()}FAIL#{IO.ANSI.reset()}"
          end

        time_ms = Float.round(time_us / 1_000, 2)
        time_color = time_color(time_ms)

        Mix.shell().info(
          "  #{String.pad_trailing(to_string(app), 45)} " <>
            "#{time_color}#{String.pad_leading(format_ms(time_ms), 12)}#{IO.ANSI.reset()} " <>
            "[#{status_indicator}]"
        )
      end

      %{
        app: app,
        time_us: time_us,
        time_ms: Float.round(time_us / 1_000, 2),
        status: format_status(status)
      }
    end)
    |> Enum.sort_by(& &1.time_us, :desc)
  end

  defp discover_umbrella_apps do
    apps_path = Path.join([File.cwd!(), "apps"])

    case File.ls(apps_path) do
      {:ok, dirs} ->
        dirs
        |> Enum.filter(fn dir ->
          mix_file = Path.join([apps_path, dir, "mix.exs"])
          File.exists?(mix_file)
        end)
        |> Enum.flat_map(fn dir ->
          name = String.replace(dir, "-", "_")

          try do
            [String.to_existing_atom(name)]
          rescue
            ArgumentError -> []
          end
        end)
        |> Enum.sort()

      {:error, _} ->
        Mix.shell().error("Cannot read apps directory: #{apps_path}")
        []
    end
  end

  defp ensure_all_started do
    Mix.Task.run("app.start", ["--no-compile"])
  rescue
    _e in [RuntimeError, ArgumentError] -> :ok
  catch
    _, _ -> :ok
  end

  # ---------------------------------------------------------------------------
  # Phase 3: System census
  # ---------------------------------------------------------------------------

  defp collect_system_census do
    %{
      process_count: :erlang.system_info(:process_count),
      process_limit: :erlang.system_info(:process_limit),
      port_count: :erlang.system_info(:port_count),
      port_limit: :erlang.system_info(:port_limit),
      ets_count: length(:ets.all()),
      atom_count: :erlang.system_info(:atom_count),
      atom_limit: :erlang.system_info(:atom_limit),
      run_queue: :erlang.statistics(:run_queue),
      schedulers_online: System.schedulers_online(),
      wordsize: :erlang.system_info(:wordsize)
    }
  end

  # ---------------------------------------------------------------------------
  # Phase 4: Memory profiling
  # ---------------------------------------------------------------------------

  defp collect_memory_profile(pre_boot, post_boot) do
    categories = [
      :total,
      :processes,
      :processes_used,
      :system,
      :atom,
      :atom_used,
      :binary,
      :code,
      :ets
    ]

    breakdown =
      Enum.map(categories, fn cat ->
        pre = Keyword.get(pre_boot, cat, 0)
        post = Keyword.get(post_boot, cat, 0)
        delta = post - pre

        %{
          category: cat,
          pre_boot_bytes: pre,
          post_boot_bytes: post,
          delta_bytes: delta,
          post_boot_mb: Float.round(post / 1_048_576, 2),
          delta_mb: Float.round(delta / 1_048_576, 2)
        }
      end)

    total_post = Keyword.get(post_boot, :total, 0)

    %{
      total_mb: Float.round(total_post / 1_048_576, 2),
      breakdown: breakdown
    }
  end

  # ---------------------------------------------------------------------------
  # Phase 5: Top memory-consuming processes
  # ---------------------------------------------------------------------------

  defp collect_top_processes(top_n) do
    Process.list()
    |> Enum.map(fn pid ->
      info =
        Process.info(pid, [
          :memory,
          :registered_name,
          :current_function,
          :message_queue_len,
          :reductions,
          :heap_size
        ])

      case info do
        nil ->
          nil

        info_list ->
          %{
            pid: inspect(pid),
            memory_bytes: Keyword.get(info_list, :memory, 0),
            memory_kb: Float.round(Keyword.get(info_list, :memory, 0) / 1_024, 2),
            name: format_process_name(Keyword.get(info_list, :registered_name)),
            current_function: format_mfa(Keyword.get(info_list, :current_function)),
            message_queue_len: Keyword.get(info_list, :message_queue_len, 0),
            reductions: Keyword.get(info_list, :reductions, 0),
            heap_size: Keyword.get(info_list, :heap_size, 0)
          }
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1.memory_bytes, :desc)
    |> Enum.take(top_n)
  end

  defp format_process_name([]), do: nil
  defp format_process_name(name) when is_atom(name), do: inspect(name)
  defp format_process_name(_), do: nil

  defp format_mfa({mod, fun, arity}), do: "#{inspect(mod)}.#{fun}/#{arity}"
  defp format_mfa(nil), do: "unknown"
  defp format_mfa(other), do: inspect(other)

  # ---------------------------------------------------------------------------
  # Phase 6: Top ETS tables by memory
  # ---------------------------------------------------------------------------

  defp collect_top_ets_tables(top_n) do
    wordsize = :erlang.system_info(:wordsize)

    :ets.all()
    |> Enum.map(fn table ->
      try do
        info = :ets.info(table)

        %{
          name: format_ets_name(table),
          id: inspect(table),
          memory_words: Keyword.get(info, :memory, 0),
          memory_bytes: Keyword.get(info, :memory, 0) * wordsize,
          memory_kb: Float.round(Keyword.get(info, :memory, 0) * wordsize / 1_024, 2),
          size: Keyword.get(info, :size, 0),
          type: Keyword.get(info, :type, :unknown),
          protection: Keyword.get(info, :protection, :unknown),
          owner: inspect(Keyword.get(info, :owner, :unknown)),
          compressed: Keyword.get(info, :compressed, false),
          read_concurrency: Keyword.get(info, :read_concurrency, false),
          write_concurrency: Keyword.get(info, :write_concurrency, false)
        }
      rescue
        _e in [RuntimeError, ArgumentError] -> nil
      catch
        _, _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1.memory_bytes, :desc)
    |> Enum.take(top_n)
  end

  defp format_ets_name(table) when is_atom(table), do: inspect(table)
  defp format_ets_name(table), do: inspect(table)

  # ---------------------------------------------------------------------------
  # Phase 7: Supervisor tree analysis
  # ---------------------------------------------------------------------------

  defp analyze_supervisor_tree do
    root_supervisors = find_root_supervisors()

    tree_stats =
      Enum.map(root_supervisors, fn {name, pid} ->
        {depth, width, total_children} = measure_tree(pid, 0)

        %{
          name: inspect(name),
          pid: inspect(pid),
          max_depth: depth,
          max_width: width,
          total_children: total_children
        }
      end)

    total_depth =
      case tree_stats do
        [] -> 0
        stats -> Enum.max_by(stats, & &1.max_depth) |> Map.get(:max_depth)
      end

    total_children = Enum.sum(Enum.map(tree_stats, & &1.total_children))

    %{
      root_supervisor_count: length(root_supervisors),
      max_tree_depth: total_depth,
      total_supervised_children: total_children,
      trees: tree_stats
    }
  end

  defp find_root_supervisors do
    # Look for known root supervisors and application supervisors
    Process.registered()
    |> Enum.filter(fn name ->
      pid = Process.whereis(name)
      pid != nil and supervisor?(pid)
    end)
    |> Enum.map(fn name -> {name, Process.whereis(name)} end)
    |> Enum.filter(fn {_name, pid} -> pid != nil end)
    # Deduplicate by pid
    |> Enum.uniq_by(fn {_name, pid} -> pid end)
    |> Enum.take(50)
  end

  defp supervisor?(pid) do
    case Process.info(pid, :dictionary) do
      {:dictionary, dict} ->
        Keyword.get(dict, :"$initial_call") |> supervisor_initial_call?()

      _ ->
        false
    end
  end

  defp supervisor_initial_call?({:supervisor, _, _}), do: true

  defp supervisor_initial_call?({mod, _, _}) when is_atom(mod) do
    mod_str = to_string(mod)
    String.contains?(mod_str, "Supervisor") or String.contains?(mod_str, "supervisor")
  end

  defp supervisor_initial_call?(_), do: false

  defp measure_tree(pid, current_depth) do
    children =
      try do
        Supervisor.which_children(pid)
      catch
        _, _ -> []
      end

    case children do
      [] ->
        {current_depth, 0, 0}

      child_list ->
        width = length(child_list)

        child_stats =
          Enum.map(child_list, fn {_id, child_pid, type, _modules} ->
            if type == :supervisor and is_pid(child_pid) do
              measure_tree(child_pid, current_depth + 1)
            else
              {current_depth + 1, 0, 0}
            end
          end)

        max_depth = Enum.max_by(child_stats, &elem(&1, 0)) |> elem(0)
        max_child_width = Enum.max_by(child_stats, &elem(&1, 1)) |> elem(1)
        total = width + Enum.sum(Enum.map(child_stats, &elem(&1, 2)))

        {max_depth, max(width, max_child_width), total}
    end
  end

  # ---------------------------------------------------------------------------
  # Console output
  # ---------------------------------------------------------------------------

  defp print_header do
    Mix.shell().info("")

    Mix.shell().info(
      "#{IO.ANSI.bright()}#{IO.ANSI.magenta()}" <>
        "PRISMATIC STARTUP BENCHMARK" <>
        "#{IO.ANSI.reset()}"
    )

    Mix.shell().info(
      "#{IO.ANSI.faint()}" <>
        String.duplicate("=", 70) <>
        "#{IO.ANSI.reset()}"
    )
  end

  defp output_console(results, opts) do
    output_total_boot(results)
    output_memory_profile(results.memory_profile)
    output_census(results.census)
    output_top_processes(results.top_processes, Map.get(opts, :top))
    output_top_ets(results.top_ets_tables, Map.get(opts, :top))
    output_supervisor_tree(results.supervisor_tree, opts)

    unless results.per_app_timings == [] do
      output_per_app_summary(results.per_app_timings, opts)
    end

    Mix.shell().info("")
  end

  defp output_total_boot(results) do
    Mix.shell().info("")
    Mix.shell().info(section_header("TOTAL BOOT TIME"))
    Mix.shell().info("")

    boot_ms = results.total_boot_ms

    color =
      cond do
        boot_ms < 5_000 -> IO.ANSI.green()
        boot_ms < 15_000 -> IO.ANSI.yellow()
        true -> IO.ANSI.red()
      end

    Mix.shell().info(
      "  Total boot time:    #{color}#{format_duration(boot_ms)}#{IO.ANSI.reset()}"
    )

    Mix.shell().info("  Elixir version:     #{results.elixir_version}")

    Mix.shell().info("  OTP release:        #{results.otp_release}")

    Mix.shell().info("  Schedulers online:  #{results.schedulers_online}")

    Mix.shell().info("  Processes (pre):    #{results.pre_boot_process_count}")

    Mix.shell().info(
      "  Processes (post):   #{results.post_boot_process_count} " <>
        "(+#{results.post_boot_process_count - results.pre_boot_process_count})"
    )
  end

  defp output_memory_profile(profile) do
    Mix.shell().info("")
    Mix.shell().info(section_header("MEMORY PROFILE"))
    Mix.shell().info("")

    Mix.shell().info(
      "  #{IO.ANSI.bright()}Total memory: #{profile.total_mb} MB#{IO.ANSI.reset()}"
    )

    Mix.shell().info("")

    Mix.shell().info(
      "  #{String.pad_trailing("Category", 20)} " <>
        "#{String.pad_leading("Post-Boot", 12)} " <>
        "#{String.pad_leading("Delta", 12)}"
    )

    Mix.shell().info(
      "  #{String.duplicate("-", 20)} " <>
        "#{String.duplicate("-", 12)} " <>
        "#{String.duplicate("-", 12)}"
    )

    Enum.each(profile.breakdown, fn entry ->
      cat_name =
        entry.category
        |> to_string()
        |> String.replace("_", " ")
        |> String.pad_trailing(20)

      post = String.pad_leading("#{entry.post_boot_mb} MB", 12)

      delta_str =
        if entry.delta_mb >= 0 do
          "+#{entry.delta_mb} MB"
        else
          "#{entry.delta_mb} MB"
        end

      delta = String.pad_leading(delta_str, 12)

      Mix.shell().info("  #{cat_name} #{post} #{delta}")
    end)
  end

  defp output_census(census) do
    Mix.shell().info("")
    Mix.shell().info(section_header("SYSTEM CENSUS"))
    Mix.shell().info("")

    proc_pct = Float.round(census.process_count / census.process_limit * 100, 2)
    atom_pct = Float.round(census.atom_count / census.atom_limit * 100, 2)

    rows = [
      {"Processes", "#{census.process_count} / #{census.process_limit} (#{proc_pct}%)"},
      {"Ports", "#{census.port_count} / #{census.port_limit}"},
      {"ETS tables", "#{census.ets_count}"},
      {"Atoms", "#{census.atom_count} / #{census.atom_limit} (#{atom_pct}%)"},
      {"Run queue", "#{census.run_queue}"},
      {"Schedulers", "#{census.schedulers_online}"},
      {"Word size", "#{census.wordsize} bytes"}
    ]

    Enum.each(rows, fn {label, value} ->
      Mix.shell().info("  #{String.pad_trailing(label, 20)} #{value}")
    end)
  end

  defp output_top_processes(processes, top_n) do
    Mix.shell().info("")
    Mix.shell().info(section_header("TOP #{top_n} PROCESSES BY MEMORY"))
    Mix.shell().info("")

    if Enum.empty?(processes) do
      Mix.shell().info("  No processes found.")
    else
      Mix.shell().info(
        "  #{String.pad_trailing("#", 4)}" <>
          "#{String.pad_trailing("Name / PID", 42)}" <>
          "#{String.pad_leading("Memory", 12)}" <>
          "#{String.pad_leading("MsgQ", 8)}" <>
          "#{String.pad_leading("Reductions", 14)}"
      )

      Mix.shell().info(
        "  #{String.duplicate("-", 4)}" <>
          "#{String.duplicate("-", 42)}" <>
          "#{String.duplicate("-", 12)}" <>
          "#{String.duplicate("-", 8)}" <>
          "#{String.duplicate("-", 14)}"
      )

      processes
      |> Enum.with_index(1)
      |> Enum.each(fn {proc, idx} ->
        display_name = proc.name || proc.pid
        truncated_name = String.slice(to_string(display_name), 0, 40)

        Mix.shell().info(
          "  #{String.pad_trailing(to_string(idx), 4)}" <>
            "#{String.pad_trailing(truncated_name, 42)}" <>
            "#{String.pad_leading(format_bytes(proc.memory_bytes), 12)}" <>
            "#{String.pad_leading(to_string(proc.message_queue_len), 8)}" <>
            "#{String.pad_leading(format_number(proc.reductions), 14)}"
        )
      end)
    end
  end

  defp output_top_ets(tables, top_n) do
    Mix.shell().info("")
    Mix.shell().info(section_header("TOP #{top_n} ETS TABLES BY MEMORY"))
    Mix.shell().info("")

    if Enum.empty?(tables) do
      Mix.shell().info("  No ETS tables found.")
    else
      Mix.shell().info(
        "  #{String.pad_trailing("#", 4)}" <>
          "#{String.pad_trailing("Table Name", 38)}" <>
          "#{String.pad_leading("Memory", 12)}" <>
          "#{String.pad_leading("Objects", 10)}" <>
          "#{String.pad_leading("Type", 10)}"
      )

      Mix.shell().info(
        "  #{String.duplicate("-", 4)}" <>
          "#{String.duplicate("-", 38)}" <>
          "#{String.duplicate("-", 12)}" <>
          "#{String.duplicate("-", 10)}" <>
          "#{String.duplicate("-", 10)}"
      )

      tables
      |> Enum.with_index(1)
      |> Enum.each(fn {table, idx} ->
        truncated_name = String.slice(to_string(table.name), 0, 36)

        Mix.shell().info(
          "  #{String.pad_trailing(to_string(idx), 4)}" <>
            "#{String.pad_trailing(truncated_name, 38)}" <>
            "#{String.pad_leading(format_bytes(table.memory_bytes), 12)}" <>
            "#{String.pad_leading(format_number(table.size), 10)}" <>
            "#{String.pad_leading(to_string(table.type), 10)}"
        )
      end)
    end
  end

  defp output_supervisor_tree(tree, opts) do
    Mix.shell().info("")
    Mix.shell().info(section_header("SUPERVISOR TREE ANALYSIS"))
    Mix.shell().info("")

    Mix.shell().info("  Root supervisors:        #{tree.root_supervisor_count}")

    Mix.shell().info("  Max tree depth:          #{tree.max_tree_depth}")

    Mix.shell().info("  Total supervised procs:  #{tree.total_supervised_children}")

    if Map.get(opts, :verbose) and not Enum.empty?(tree.trees) do
      Mix.shell().info("")
      Mix.shell().info("  Individual trees:")
      Mix.shell().info("")

      tree.trees
      |> Enum.sort_by(& &1.total_children, :desc)
      |> Enum.take(20)
      |> Enum.each(fn t ->
        Mix.shell().info(
          "    #{String.pad_trailing(t.name, 45)} " <>
            "depth=#{t.max_depth} width=#{t.max_width} " <>
            "children=#{t.total_children}"
        )
      end)
    end
  end

  defp output_per_app_summary(timings, opts) do
    Mix.shell().info("")
    Mix.shell().info(section_header("PER-APP STARTUP SUMMARY"))
    Mix.shell().info("")

    # Show top slowest apps
    show_count = min(Map.get(opts, :top), length(timings))
    slowest = Enum.take(timings, show_count)

    Mix.shell().info("  Showing top #{show_count} slowest of #{length(timings)} apps:")

    Mix.shell().info("")

    Mix.shell().info(
      "  #{String.pad_trailing("#", 4)}" <>
        "#{String.pad_trailing("Application", 45)}" <>
        "#{String.pad_leading("Time", 12)}" <>
        "#{String.pad_leading("Status", 8)}"
    )

    Mix.shell().info(
      "  #{String.duplicate("-", 4)}" <>
        "#{String.duplicate("-", 45)}" <>
        "#{String.duplicate("-", 12)}" <>
        "#{String.duplicate("-", 8)}"
    )

    slowest
    |> Enum.with_index(1)
    |> Enum.each(fn {entry, idx} ->
      time_color = time_color(entry.time_ms)
      status_str = if entry.status == "ok", do: "OK", else: "FAIL"

      status_color =
        if entry.status == "ok",
          do: IO.ANSI.green(),
          else: IO.ANSI.red()

      Mix.shell().info(
        "  #{String.pad_trailing(to_string(idx), 4)}" <>
          "#{String.pad_trailing(to_string(entry.app), 45)}" <>
          "#{time_color}#{String.pad_leading(format_ms(entry.time_ms), 12)}#{IO.ANSI.reset()}" <>
          "#{status_color}#{String.pad_leading(status_str, 8)}#{IO.ANSI.reset()}"
      )
    end)

    # Totals
    total_ms =
      timings
      |> Enum.map(& &1.time_ms)
      |> Enum.sum()
      |> Float.round(2)

    failed = Enum.count(timings, fn t -> t.status != "ok" end)

    Mix.shell().info("")
    Mix.shell().info("  Total per-app cumulative: #{format_duration(total_ms)}")
    Mix.shell().info("  Apps measured: #{length(timings)}")

    if failed > 0 do
      Mix.shell().info("  #{IO.ANSI.red()}Failed apps: #{failed}#{IO.ANSI.reset()}")
    end
  end

  # ---------------------------------------------------------------------------
  # JSON output
  # ---------------------------------------------------------------------------

  defp output_json(results) do
    # Convert atoms to strings for JSON compatibility
    json_results = %{
      timestamp: results.timestamp,
      otp_release: results.otp_release,
      elixir_version: results.elixir_version,
      schedulers_online: results.schedulers_online,
      total_boot_us: results.total_boot_us,
      total_boot_ms: results.total_boot_ms,
      pre_boot_process_count: results.pre_boot_process_count,
      post_boot_process_count: results.post_boot_process_count,
      per_app_timings:
        Enum.map(results.per_app_timings, fn t ->
          %{app: to_string(t.app), time_us: t.time_us, time_ms: t.time_ms, status: t.status}
        end),
      census: stringify_census(results.census),
      memory_profile: %{
        total_mb: results.memory_profile.total_mb,
        breakdown:
          Enum.map(results.memory_profile.breakdown, fn b ->
            %{
              category: to_string(b.category),
              pre_boot_bytes: b.pre_boot_bytes,
              post_boot_bytes: b.post_boot_bytes,
              delta_bytes: b.delta_bytes,
              post_boot_mb: b.post_boot_mb,
              delta_mb: b.delta_mb
            }
          end)
      },
      top_processes:
        Enum.map(results.top_processes, fn p ->
          %{
            pid: p.pid,
            name: p.name,
            memory_bytes: p.memory_bytes,
            memory_kb: p.memory_kb,
            current_function: p.current_function,
            message_queue_len: p.message_queue_len,
            reductions: p.reductions
          }
        end),
      top_ets_tables:
        Enum.map(results.top_ets_tables, fn t ->
          %{
            name: t.name,
            memory_bytes: t.memory_bytes,
            memory_kb: t.memory_kb,
            size: t.size,
            type: to_string(t.type),
            protection: to_string(t.protection)
          }
        end),
      supervisor_tree: %{
        root_supervisor_count: results.supervisor_tree.root_supervisor_count,
        max_tree_depth: results.supervisor_tree.max_tree_depth,
        total_supervised_children: results.supervisor_tree.total_supervised_children,
        trees:
          Enum.map(results.supervisor_tree.trees, fn t ->
            %{
              name: t.name,
              max_depth: t.max_depth,
              max_width: t.max_width,
              total_children: t.total_children
            }
          end)
      }
    }

    IO.puts(Jason.encode!(json_results, pretty: true))
  end

  defp stringify_census(census) do
    %{
      process_count: census.process_count,
      process_limit: census.process_limit,
      port_count: census.port_count,
      port_limit: census.port_limit,
      ets_count: census.ets_count,
      atom_count: census.atom_count,
      atom_limit: census.atom_limit,
      run_queue: census.run_queue,
      schedulers_online: census.schedulers_online,
      wordsize: census.wordsize
    }
  end

  # ---------------------------------------------------------------------------
  # Baseline management
  # ---------------------------------------------------------------------------

  defp save_baseline(results, opts) do
    path = Path.join(File.cwd!(), @baseline_path)
    dir = Path.dirname(path)
    File.mkdir_p!(dir)

    baseline = %{
      saved_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      total_boot_ms: results.total_boot_ms,
      total_boot_us: results.total_boot_us,
      memory_total_mb: results.memory_profile.total_mb,
      process_count: results.census.process_count,
      ets_count: results.census.ets_count,
      per_app_timings:
        Enum.map(results.per_app_timings, fn t ->
          %{app: to_string(t.app), time_ms: t.time_ms}
        end),
      supervisor_tree_depth: results.supervisor_tree.max_tree_depth,
      supervised_children: results.supervisor_tree.total_supervised_children,
      otp_release: results.otp_release,
      elixir_version: results.elixir_version,
      schedulers_online: results.schedulers_online
    }

    File.write!(path, Jason.encode!(baseline, pretty: true))

    unless Map.get(opts, :format) == "json" do
      Mix.shell().info("")

      Mix.shell().info(
        "  #{IO.ANSI.green()}Baseline saved to #{@baseline_path}#{IO.ANSI.reset()}"
      )
    end
  end

  defp check_regression(results, opts) do
    path = Path.join(File.cwd!(), @baseline_path)

    case File.read(path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, baseline} ->
            perform_regression_check(results, baseline, opts)

          {:error, _} ->
            unless Map.get(opts, :format) == "json" do
              Mix.shell().error("  Failed to parse baseline file. Save a new baseline first.")
            end

            2
        end

      {:error, :enoent} ->
        unless Map.get(opts, :format) == "json" do
          Mix.shell().info("")

          Mix.shell().info(
            "  #{IO.ANSI.yellow()}No baseline found at #{@baseline_path}. " <>
              "Run with --save-baseline first.#{IO.ANSI.reset()}"
          )
        end

        0
    end
  end

  defp perform_regression_check(results, baseline, opts) do
    unless Map.get(opts, :format) == "json" do
      Mix.shell().info("")
      Mix.shell().info(section_header("REGRESSION CHECK"))
      Mix.shell().info("")
      Mix.shell().info("  Baseline saved at: #{baseline["saved_at"]}")
      Mix.shell().info("")
    end

    checks = [
      check_metric(
        "Total boot time",
        results.total_boot_ms,
        baseline["total_boot_ms"],
        "ms"
      ),
      check_metric(
        "Total memory",
        results.memory_profile.total_mb,
        baseline["memory_total_mb"],
        "MB"
      ),
      check_metric(
        "Process count",
        results.census.process_count,
        baseline["process_count"],
        ""
      ),
      check_metric(
        "ETS table count",
        results.census.ets_count,
        baseline["ets_count"],
        ""
      )
    ]

    has_failure = Enum.any?(checks, fn {status, _, _, _, _} -> status == :fail end)
    has_warning = Enum.any?(checks, fn {status, _, _, _, _} -> status == :warn end)

    unless Map.get(opts, :format) == "json" do
      Enum.each(checks, fn {status, name, current, baseline_val, unit} ->
        {icon, color} =
          case status do
            :ok -> {"PASS", IO.ANSI.green()}
            :warn -> {"WARN", IO.ANSI.yellow()}
            :fail -> {"FAIL", IO.ANSI.red()}
          end

        pct_change =
          if is_number(baseline_val) and baseline_val > 0 do
            pct = Float.round((current - baseline_val) / baseline_val * 100, 1)
            sign = if pct >= 0, do: "+", else: ""
            " (#{sign}#{pct}%)"
          else
            ""
          end

        Mix.shell().info(
          "  #{color}[#{icon}]#{IO.ANSI.reset()} " <>
            "#{String.pad_trailing(name, 25)} " <>
            "current=#{current}#{unit} " <>
            "baseline=#{baseline_val}#{unit}" <>
            "#{color}#{pct_change}#{IO.ANSI.reset()}"
        )
      end)

      Mix.shell().info("")

      cond do
        has_failure ->
          Mix.shell().info(
            "  #{IO.ANSI.red()}REGRESSION DETECTED: " <>
              "Performance degraded beyond #{Float.round(@regression_fail_threshold * 100, 0)}% " <>
              "failure threshold.#{IO.ANSI.reset()}"
          )

        has_warning ->
          Mix.shell().info(
            "  #{IO.ANSI.yellow()}WARNING: " <>
              "Performance degraded beyond #{Float.round(@regression_warn_threshold * 100, 0)}% " <>
              "warning threshold.#{IO.ANSI.reset()}"
          )

        true ->
          Mix.shell().info(
            "  #{IO.ANSI.green()}All metrics within acceptable range.#{IO.ANSI.reset()}"
          )
      end
    end

    if has_failure, do: 1, else: 0
  end

  defp check_metric(name, current, baseline_val, unit)
       when is_number(baseline_val) and baseline_val > 0 do
    ratio = (current - baseline_val) / baseline_val

    status =
      cond do
        ratio > @regression_fail_threshold -> :fail
        ratio > @regression_warn_threshold -> :warn
        true -> :ok
      end

    {status, name, current, baseline_val, unit}
  end

  defp check_metric(name, current, baseline_val, unit) do
    {:ok, name, current, baseline_val, unit}
  end

  # ---------------------------------------------------------------------------
  # Formatting helpers
  # ---------------------------------------------------------------------------

  defp section_header(title) do
    "#{IO.ANSI.bright()}#{IO.ANSI.cyan()}#{title}#{IO.ANSI.reset()}\n" <>
      "  #{IO.ANSI.faint()}#{String.duplicate("-", 68)}#{IO.ANSI.reset()}"
  end

  defp format_ms(ms) when ms < 1.0, do: "#{Float.round(ms * 1_000, 0)} us"
  defp format_ms(ms) when ms < 1_000, do: "#{Float.round(ms, 2)} ms"
  defp format_ms(ms), do: "#{Float.round(ms / 1_000, 2)} s"

  defp format_duration(ms) when ms < 1_000, do: "#{Float.round(ms, 2)} ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1_000, 2)} s"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 1)} min"

  defp format_bytes(bytes) when bytes < 1_024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1_024, 1)} KB"
  defp format_bytes(bytes), do: "#{Float.round(bytes / 1_048_576, 2)} MB"

  defp format_number(n) when n >= 1_000_000_000, do: "#{Float.round(n / 1_000_000_000, 1)}B"
  defp format_number(n) when n >= 1_000_000, do: "#{Float.round(n / 1_000_000, 1)}M"
  defp format_number(n) when n >= 1_000, do: "#{Float.round(n / 1_000, 1)}K"
  defp format_number(n), do: to_string(n)

  defp time_color(ms) when ms < 100, do: IO.ANSI.green()
  defp time_color(ms) when ms < 500, do: IO.ANSI.yellow()
  defp time_color(_ms), do: IO.ANSI.red()

  defp format_status(:ok), do: "ok"
  defp format_status({:error, msg}), do: "error: #{msg}"
  defp format_status(other), do: inspect(other)
end
