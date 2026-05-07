# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Profiling task — startup diagnostics require detailed output.
defmodule Mix.Tasks.Profile.Startup do
  @moduledoc """
  Profile application startup performance using built-in Erlang/Elixir profiling tools.

  Supports multiple profiling backends to analyze startup bottlenecks, hot paths,
  and function call frequency during application boot.

  ## Backends

  - **fprof** (default) - Full function profiler with call graph and cumulative time
  - **eprof** - Elapsed time profiler, lighter weight, good for hot path detection
  - **cprof** - Call count profiler, counts function invocations without timing overhead
  - **eflame** - Flame graph generation (requires eflame dependency)

  ## Usage

      # Default fprof profiling
      mix profile.startup

      # Use eprof backend
      mix profile.startup --backend eprof

      # Use cprof backend
      mix profile.startup --backend cprof

      # Generate flame graph (requires eflame dep)
      mix profile.startup --backend eflame

      # Show top N functions (default 30)
      mix profile.startup --top 50

      # Profile specific app only
      mix profile.startup --app prismatic_web

      # Combine options
      mix profile.startup --backend eprof --top 20 --app prismatic

  ## Output

  Console output shows a summary of the top functions. Full profiling data is written to:

  - fprof:  `.claude/reports/performance/startup_fprof.txt`
  - eprof:  `.claude/reports/performance/startup_eprof.txt`
  - cprof:  `.claude/reports/performance/startup_cprof.txt`
  - eflame: `.claude/reports/performance/startup_flame.svg`

  ## Notes

  Phoenix endpoints are NOT started during profiling (they would block). Only the
  OTP application supervision tree and its non-web children are measured. If you
  specify `--app`, only that specific application (and its dependencies) will be
  started.
  """

  use Mix.Task

  @shortdoc "Profile application startup performance"

  @output_dir ".claude/reports/performance"

  @switches [
    backend: :string,
    top: :integer,
    app: :string
  ]

  @aliases [
    b: :backend,
    t: :top,
    a: :app
  ]

  @impl Mix.Task
  @spec run(list(String.t())) :: :ok
  def run(args) do
    {opts, _rest, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    backend = parse_backend(Keyword.get(opts, :backend, "fprof"))
    top_n = Keyword.get(opts, :top, 30)
    target_app = parse_app(Keyword.get(opts, :app))

    ensure_output_dir()

    IO.puts("")
    IO.puts("PRISMATIC STARTUP PROFILER")
    IO.puts("=========================")
    IO.puts("")
    IO.puts("  Backend:    #{backend}")
    IO.puts("  Top N:      #{top_n}")
    IO.puts("  Target app: #{target_app || "all (no-server)"}")
    IO.puts("")

    # Prevent Phoenix endpoints from starting
    System.put_env("PHX_SERVER", "false")
    Application.put_env(:phoenix, :serve_endpoints, false)

    case backend do
      :fprof -> profile_fprof(target_app, top_n)
      :eprof -> profile_eprof(target_app, top_n)
      :cprof -> profile_cprof(target_app, top_n)
      :eflame -> profile_eflame(target_app)
    end

    IO.puts("")
    IO.puts("[OK] Profiling complete")
  end

  # ---------------------------------------------------------------------------
  # fprof backend
  # ---------------------------------------------------------------------------

  defp profile_fprof(target_app, top_n) do
    IO.puts("Starting fprof trace...")

    output_file = output_path("startup_fprof.txt")
    analysis_file = output_path("startup_fprof_analysis.fprof")

    # fprof traces the calling process
    :fprof.trace([:start, {:procs, [self()]}])

    {elapsed_us, _result} = :timer.tc(fn -> start_apps(target_app) end)

    :fprof.trace(:stop)

    IO.puts("Startup took #{format_duration(elapsed_us)}. Analyzing trace...")

    # Profile the trace data
    :fprof.profile()

    # Redirect analysis output to file
    :fprof.analyse([
      {:dest, String.to_charlist(analysis_file)},
      {:sort, :own},
      :totals
    ])

    # Parse the analysis file and produce readable output
    {summary, full_output} = parse_fprof_analysis(analysis_file, top_n)

    File.write!(output_file, full_output)

    IO.puts("")
    IO.puts("FPROF SUMMARY (top #{top_n} by own time)")
    IO.puts(String.duplicate("-", 90))

    IO.puts(
      String.pad_trailing("Function", 55) <>
        String.pad_leading("Own (ms)", 12) <>
        String.pad_leading("ACC (ms)", 12) <>
        String.pad_leading("Calls", 11)
    )

    IO.puts(String.duplicate("-", 90))

    Enum.each(summary, fn {func_name, own_ms, acc_ms, calls} ->
      IO.puts(
        String.pad_trailing(truncate_string(func_name, 54), 55) <>
          String.pad_leading(format_ms(own_ms), 12) <>
          String.pad_leading(format_ms(acc_ms), 12) <>
          String.pad_leading(Integer.to_string(calls), 11)
      )
    end)

    IO.puts(String.duplicate("-", 90))
    IO.puts("Elapsed: #{format_duration(elapsed_us)}")
    IO.puts("Full output: #{output_file}")
    IO.puts("Raw analysis: #{analysis_file}")
  end

  defp parse_fprof_analysis(analysis_file, top_n) do
    content = File.read!(analysis_file)
    lines = String.split(content, "\n")

    # fprof analysis format: each function block starts with a line containing
    # {Module, Function, Arity} or similar, followed by calling/called info.
    # The analysis lines with brackets have the format:
    # [{Module,Function,Arity}]  Calls  ACC  Own
    #
    # We parse lines that match the pattern of function entries.
    entries =
      lines
      |> Enum.filter(fn line ->
        # Match lines that look like function entries with timing data
        # They typically contain curly braces and numeric data
        String.contains?(line, "{") and
          Regex.match?(~r/\d+\.\d+/, line) and
          not String.starts_with?(String.trim(line), "%")
      end)
      |> Enum.map(&parse_fprof_line/1)
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(fn {_func, own, _acc, _calls} -> own end, :desc)

    top_entries = Enum.take(entries, top_n)

    header = """
    PRISMATIC STARTUP PROFILER - fprof Analysis
    =============================================
    Generated: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}

    Top #{top_n} functions by own time:

    #{String.pad_trailing("Function", 55)}#{String.pad_leading("Own (ms)", 12)}#{String.pad_leading("ACC (ms)", 12)}#{String.pad_leading("Calls", 11)}
    #{String.duplicate("-", 90)}
    """

    body =
      top_entries
      |> Enum.map(fn {func_name, own_ms, acc_ms, calls} ->
        String.pad_trailing(truncate_string(func_name, 54), 55) <>
          String.pad_leading(format_ms(own_ms), 12) <>
          String.pad_leading(format_ms(acc_ms), 12) <>
          String.pad_leading(Integer.to_string(calls), 11)
      end)
      |> Enum.join("\n")

    total_own =
      entries
      |> Enum.map(fn {_, own, _, _} -> own end)
      |> Enum.sum()

    footer = """

    #{String.duplicate("-", 90)}
    Total own time: #{format_ms(total_own)}
    Total entries: #{length(entries)}

    Raw fprof output follows:
    =========================

    #{content}
    """

    full_output = header <> body <> footer

    {top_entries, full_output}
  end

  defp parse_fprof_line(line) do
    trimmed = String.trim(line)

    # Try to extract: [{Module,Function,Arity}]  Calls  ACC  Own
    # or: {Module,Function,Arity}  Calls  ACC  Own
    case Regex.run(
           ~r/[\[\{]([^\]]+?)[\}\]]\s+(\d+)\s+([\d.]+)\s+([\d.]+)/,
           trimmed
         ) do
      [_full, func_raw, calls_str, acc_str, own_str] ->
        func_name = cleanup_func_name(func_raw)
        calls = String.to_integer(calls_str)
        acc = parse_fprof_time(acc_str)
        own = parse_fprof_time(own_str)
        {func_name, own, acc, calls}

      nil ->
        nil
    end
  end

  defp parse_fprof_time(str) do
    case Float.parse(str) do
      {val, _} -> Float.round(val, 3)
      :error -> 0.0
    end
  end

  defp cleanup_func_name(raw) do
    raw
    |> String.replace(~r/^'/, "")
    |> String.replace(~r/'$/, "")
    |> String.replace("Elixir.", "")
    |> String.trim()
  end

  # ---------------------------------------------------------------------------
  # eprof backend
  # ---------------------------------------------------------------------------

  defp profile_eprof(target_app, top_n) do
    IO.puts("Starting eprof trace...")

    output_file = output_path("startup_eprof.txt")

    {:ok, _pid} = :eprof.start()

    # Profile the calling process during startup
    :eprof.start_profiling([self()])

    {elapsed_us, _result} = :timer.tc(fn -> start_apps(target_app) end)

    :eprof.stop_profiling()

    IO.puts("Startup took #{format_duration(elapsed_us)}. Analyzing...")

    # Capture eprof output by redirecting group leader
    eprof_output = capture_eprof_output()

    :eprof.stop()

    # Parse and display
    {summary, full_output} = parse_eprof_output(eprof_output, top_n, elapsed_us)

    File.write!(output_file, full_output)

    IO.puts("")
    IO.puts("EPROF SUMMARY (top #{top_n} by time)")
    IO.puts(String.duplicate("-", 80))

    IO.puts(
      String.pad_trailing("Function", 50) <>
        String.pad_leading("Time (ms)", 12) <>
        String.pad_leading("Calls", 10) <>
        String.pad_leading("us/call", 8)
    )

    IO.puts(String.duplicate("-", 80))

    Enum.each(summary, fn {func_name, time_us, calls} ->
      per_call = if calls > 0, do: Float.round(time_us / calls, 1), else: 0.0

      IO.puts(
        String.pad_trailing(truncate_string(func_name, 49), 50) <>
          String.pad_leading(format_ms(time_us / 1000), 12) <>
          String.pad_leading(Integer.to_string(calls), 10) <>
          String.pad_leading("#{per_call}", 8)
      )
    end)

    IO.puts(String.duplicate("-", 80))
    IO.puts("Elapsed: #{format_duration(elapsed_us)}")
    IO.puts("Full output: #{output_file}")
  end

  defp capture_eprof_output do
    # Use a StringIO to capture eprof's analyze output
    {:ok, string_io} = StringIO.open("")
    old_gl = Process.group_leader()
    Process.group_leader(self(), string_io)

    try do
      :eprof.analyze(:total)
    after
      Process.group_leader(self(), old_gl)
    end

    {_input, output} = StringIO.contents(string_io)
    StringIO.close(string_io)
    output
  end

  defp parse_eprof_output(output, top_n, elapsed_us) do
    lines = String.split(output, "\n")

    entries =
      lines
      |> Enum.map(&parse_eprof_line/1)
      |> Enum.reject(&is_nil/1)
      |> Enum.sort_by(fn {_func, time, _calls} -> time end, :desc)

    top_entries = Enum.take(entries, top_n)

    header = """
    PRISMATIC STARTUP PROFILER - eprof Analysis
    =============================================
    Generated: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}
    Elapsed: #{format_duration(elapsed_us)}

    Top #{top_n} functions by elapsed time:

    #{String.pad_trailing("Function", 50)}#{String.pad_leading("Time (us)", 12)}#{String.pad_leading("Calls", 10)}#{String.pad_leading("us/call", 8)}
    #{String.duplicate("-", 80)}
    """

    body =
      top_entries
      |> Enum.map(fn {func_name, time_us, calls} ->
        per_call = if calls > 0, do: Float.round(time_us / calls, 1), else: 0.0

        String.pad_trailing(truncate_string(func_name, 49), 50) <>
          String.pad_leading("#{time_us}", 12) <>
          String.pad_leading(Integer.to_string(calls), 10) <>
          String.pad_leading("#{per_call}", 8)
      end)
      |> Enum.join("\n")

    footer = """

    #{String.duplicate("-", 80)}

    Raw eprof output:
    =================

    #{output}
    """

    full_output = header <> body <> footer

    {top_entries, full_output}
  end

  defp parse_eprof_line(line) do
    trimmed = String.trim(line)

    # eprof output format varies, but typically:
    # Module:function/arity   calls_count   time_us   percentage
    case Regex.run(
           ~r/^(.+?)\s+(\d+)\s+(\d+)\s+[\d.]+\s*$/,
           trimmed
         ) do
      [_full, func_raw, calls_str, time_str] ->
        func_name = cleanup_func_name(func_raw)
        calls = String.to_integer(calls_str)
        time_us = String.to_integer(time_str)
        {func_name, time_us, calls}

      nil ->
        nil
    end
  end

  # ---------------------------------------------------------------------------
  # cprof backend
  # ---------------------------------------------------------------------------

  defp profile_cprof(target_app, top_n) do
    IO.puts("Starting cprof trace...")

    output_file = output_path("startup_cprof.txt")

    # Start counting all function calls
    :cprof.start()

    {elapsed_us, _result} = :timer.tc(fn -> start_apps(target_app) end)

    # Pause to stop counting
    :cprof.pause()

    IO.puts("Startup took #{format_duration(elapsed_us)}. Analyzing call counts...")

    # Collect results per module
    {total_calls, module_results} = collect_cprof_results()

    :cprof.stop()

    # Flatten to per-function entries and sort by call count
    function_entries =
      module_results
      |> Enum.flat_map(fn {_mod_count, _mod, func_list} ->
        Enum.map(func_list, fn {{m, f, a}, count} ->
          func_name = "#{inspect(m)}.#{f}/#{a}" |> String.replace("Elixir.", "")
          {func_name, count}
        end)
      end)
      |> Enum.sort_by(fn {_name, count} -> count end, :desc)

    top_entries = Enum.take(function_entries, top_n)

    # Module-level summary sorted by call count
    module_summary =
      module_results
      |> Enum.map(fn {mod_count, mod_name, _funcs} ->
        {inspect(mod_name) |> String.replace("Elixir.", ""), mod_count}
      end)
      |> Enum.sort_by(fn {_name, count} -> count end, :desc)
      |> Enum.take(top_n)

    # Write full output
    full_output = format_cprof_output(top_entries, module_summary, total_calls, elapsed_us, top_n)
    File.write!(output_file, full_output)

    # Console summary
    IO.puts("")
    IO.puts("CPROF SUMMARY (top #{top_n} functions by call count)")
    IO.puts(String.duplicate("-", 70))

    IO.puts(
      String.pad_trailing("Function", 55) <>
        String.pad_leading("Calls", 15)
    )

    IO.puts(String.duplicate("-", 70))

    Enum.each(top_entries, fn {func_name, count} ->
      IO.puts(
        String.pad_trailing(truncate_string(func_name, 54), 55) <>
          String.pad_leading(format_number(count), 15)
      )
    end)

    IO.puts(String.duplicate("-", 70))
    IO.puts("Total function calls: #{format_number(total_calls)}")
    IO.puts("")

    IO.puts("TOP MODULES BY CALL COUNT")
    IO.puts(String.duplicate("-", 70))

    IO.puts(
      String.pad_trailing("Module", 55) <>
        String.pad_leading("Calls", 15)
    )

    IO.puts(String.duplicate("-", 70))

    Enum.each(module_summary, fn {mod_name, count} ->
      IO.puts(
        String.pad_trailing(truncate_string(mod_name, 54), 55) <>
          String.pad_leading(format_number(count), 15)
      )
    end)

    IO.puts(String.duplicate("-", 70))
    IO.puts("Elapsed: #{format_duration(elapsed_us)}")
    IO.puts("Full output: #{output_file}")
  end

  defp collect_cprof_results do
    # :cprof.analyse/0 returns {AllCallCount, [{ModCallCount, Mod, [{MFA, Count}]}]}
    case :cprof.analyse() do
      {total, results} when is_list(results) ->
        {total, results}

      other ->
        IO.puts("  [WARN] Unexpected cprof result format: #{inspect(other, limit: 5)}")
        {0, []}
    end
  end

  defp format_cprof_output(top_entries, module_summary, total_calls, elapsed_us, top_n) do
    func_lines =
      top_entries
      |> Enum.map(fn {name, count} ->
        String.pad_trailing(name, 55) <> String.pad_leading(format_number(count), 15)
      end)
      |> Enum.join("\n")

    mod_lines =
      module_summary
      |> Enum.map(fn {name, count} ->
        String.pad_trailing(name, 55) <> String.pad_leading(format_number(count), 15)
      end)
      |> Enum.join("\n")

    """
    PRISMATIC STARTUP PROFILER - cprof Analysis
    =============================================
    Generated: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}
    Elapsed: #{format_duration(elapsed_us)}
    Total function calls: #{format_number(total_calls)}

    Top #{top_n} functions by call count:

    #{String.pad_trailing("Function", 55)}#{String.pad_leading("Calls", 15)}
    #{String.duplicate("-", 70)}
    #{func_lines}
    #{String.duplicate("-", 70)}

    Top #{top_n} modules by call count:

    #{String.pad_trailing("Module", 55)}#{String.pad_leading("Calls", 15)}
    #{String.duplicate("-", 70)}
    #{mod_lines}
    #{String.duplicate("-", 70)}
    """
  end

  # ---------------------------------------------------------------------------
  # eflame backend
  # ---------------------------------------------------------------------------

  defp profile_eflame(target_app) do
    if Code.ensure_loaded?(:eflame) do
      do_profile_eflame(target_app)
    else
      IO.puts("[ERROR] eflame is not available.")
      IO.puts("")
      IO.puts("To use the eflame backend, add it as a dependency in your mix.exs:")
      IO.puts("")
      IO.puts("  {:eflame, \"~> 1.0\", only: :dev}")
      IO.puts("")
      IO.puts("Then run: mix deps.get && mix deps.compile")
      IO.puts("")
      IO.puts("Alternatively, use one of the built-in backends:")
      IO.puts("  mix profile.startup --backend fprof")
      IO.puts("  mix profile.startup --backend eprof")
      IO.puts("  mix profile.startup --backend cprof")
    end
  end

  defp do_profile_eflame(target_app) do
    IO.puts("Starting eflame trace (flame graph generation)...")

    svg_output = output_path("startup_flame.svg")
    trace_output = output_path("startup_flame.trace")

    # Use apply/3 for runtime dispatch to avoid compile-time warnings
    # when :eflame module is not present as a dependency
    {elapsed_us, _result} =
      :timer.tc(fn ->
        apply(:eflame, :apply, [
          :normal_with_children,
          String.to_charlist(trace_output),
          fn -> start_apps(target_app) end
        ])
      end)

    IO.puts("Startup took #{format_duration(elapsed_us)}.")

    # Convert trace to SVG if the stackcollapse/flamegraph scripts are available
    # eflame can generate SVG directly in some versions
    if File.exists?(trace_output) do
      trace_size = File.stat!(trace_output).size

      IO.puts("Trace file: #{trace_output} (#{format_bytes(trace_size)})")

      # Try to generate SVG using eflame's built-in SVG generation
      try do
        svg_content = apply(:eflame, :format_trace, [String.to_charlist(trace_output)])
        File.write!(svg_output, svg_content)
        IO.puts("Flame graph SVG: #{svg_output}")
      rescue
        error in [RuntimeError, ArgumentError] ->
          IO.puts("[WARN] Could not generate SVG: #{inspect(error)}")
          IO.puts("Raw trace file available at: #{trace_output}")
          IO.puts("Convert manually with: flamegraph.pl < #{trace_output} > #{svg_output}")
      end
    else
      IO.puts("[WARN] No trace file generated.")
    end

    IO.puts("")
    IO.puts("Elapsed: #{format_duration(elapsed_us)}")
  end

  # ---------------------------------------------------------------------------
  # Application startup helpers
  # ---------------------------------------------------------------------------

  defp start_apps(nil) do
    # Start all apps but suppress Phoenix server
    # Use app.start with --no-start first to load code, then selectively start
    Mix.Task.run("app.config", [])
    Mix.Task.run("app.start", ["--no-start"])

    # Get all umbrella apps and start them, skipping web endpoints
    apps_to_start = get_umbrella_apps()

    Enum.each(apps_to_start, fn app ->
      try do
        {:ok, _started} = Application.ensure_all_started(app)
      rescue
        error in [RuntimeError, ArgumentError] ->
          IO.puts("  [WARN] Could not start #{app}: #{Exception.message(error)}")
      end
    end)
  end

  defp start_apps(app_name) do
    app_atom = String.to_existing_atom(app_name)

    Mix.Task.run("app.config", [])
    Mix.Task.run("app.start", ["--no-start"])

    try do
      {:ok, _started} = Application.ensure_all_started(app_atom)
    rescue
      error in [RuntimeError, ArgumentError] ->
        IO.puts("  [ERROR] Could not start #{app_name}: #{Exception.message(error)}")
    end
  end

  defp get_umbrella_apps do
    # Read umbrella apps from mix.exs config
    case Mix.Project.apps_paths() do
      nil ->
        # Not an umbrella, just start the current app
        [Mix.Project.config()[:app]]

      apps_paths when is_map(apps_paths) ->
        Map.keys(apps_paths)
    end
  rescue
    _e in [RuntimeError, ArgumentError] -> [:prismatic]
  end

  # ---------------------------------------------------------------------------
  # Option parsing
  # ---------------------------------------------------------------------------

  defp parse_backend("fprof"), do: :fprof
  defp parse_backend("eprof"), do: :eprof
  defp parse_backend("cprof"), do: :cprof
  defp parse_backend("eflame"), do: :eflame

  defp parse_backend(other) do
    IO.puts("[ERROR] Unknown backend: #{other}")
    IO.puts("Available backends: fprof, eprof, cprof, eflame")
    System.halt(1)
  end

  defp parse_app(nil), do: nil

  defp parse_app(app_string) do
    String.to_existing_atom(app_string)
    app_string
  rescue
    ArgumentError ->
      IO.puts("[WARN] App '#{app_string}' is not a known atom; skipping.")
      nil
  end

  # ---------------------------------------------------------------------------
  # Formatting helpers
  # ---------------------------------------------------------------------------

  defp ensure_output_dir do
    path = Path.join(File.cwd!(), @output_dir)
    File.mkdir_p!(path)
  end

  defp output_path(filename) do
    Path.join([File.cwd!(), @output_dir, filename])
  end

  defp format_duration(microseconds) when microseconds < 1_000 do
    "#{microseconds}us"
  end

  defp format_duration(microseconds) when microseconds < 1_000_000 do
    ms = Float.round(microseconds / 1_000, 1)
    "#{ms}ms"
  end

  defp format_duration(microseconds) do
    seconds = Float.round(microseconds / 1_000_000, 2)
    "#{seconds}s"
  end

  defp format_ms(value) when is_float(value) do
    cond do
      value >= 1000.0 -> "#{Float.round(value / 1000, 2)}s"
      value >= 1.0 -> "#{Float.round(value, 2)}ms"
      value >= 0.001 -> "#{Float.round(value * 1000, 1)}us"
      true -> "0.0ms"
    end
  end

  defp format_ms(value) when is_integer(value) do
    format_ms(value / 1.0)
  end

  defp format_number(n) when n >= 1_000_000 do
    "#{Float.round(n / 1_000_000, 1)}M"
  end

  defp format_number(n) when n >= 1_000 do
    "#{Float.round(n / 1_000, 1)}K"
  end

  defp format_number(n), do: Integer.to_string(n)

  defp format_bytes(bytes) when bytes >= 1_048_576 do
    "#{Float.round(bytes / 1_048_576, 1)} MB"
  end

  defp format_bytes(bytes) when bytes >= 1_024 do
    "#{Float.round(bytes / 1_024, 1)} KB"
  end

  defp format_bytes(bytes), do: "#{bytes} B"

  defp truncate_string(str, max_len) when byte_size(str) <= max_len, do: str

  defp truncate_string(str, max_len) do
    String.slice(str, 0, max_len - 2) <> ".."
  end
end
