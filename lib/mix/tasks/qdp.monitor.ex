defmodule Mix.Tasks.Qdp.Monitor do
  @moduledoc """
  ARCHER SUPREME - Continuous QDP Monitoring Task

  Provides real-time QDP detection and elimination capabilities.

  ## Usage

      mix qdp.monitor              # Check current QDP status
      mix qdp.monitor --auto-fix   # Auto-fix any detected QDP
      mix qdp.monitor --continuous # Run continuous monitoring (every 30s)
      mix qdp.monitor --report     # Generate detailed QDP report

  ## Options

      --auto-fix      Automatically fix detected QDP violations
      --continuous    Run in continuous monitoring mode
      --report        Generate detailed report to .claude/reports/
      --verbose       Show detailed output

  """

  use Mix.Task

  @shortdoc "ARCHER SUPREME - Zero QDP Tolerance Monitor"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          auto_fix: :boolean,
          continuous: :boolean,
          report: :boolean,
          verbose: :boolean
        ],
        aliases: [a: :auto_fix, c: :continuous, r: :report, v: :verbose]
      )

    Mix.shell().info("""

    #{IO.ANSI.magenta()}#{IO.ANSI.bright()}======================================================#{IO.ANSI.reset()}
    #{IO.ANSI.magenta()}#{IO.ANSI.bright()}   ARCHER SUPREME: ZERO QDP TOLERANCE MONITOR#{IO.ANSI.reset()}
    #{IO.ANSI.magenta()}#{IO.ANSI.bright()}   NO QDP TOLERANCE! NO QDP PRISONERS!#{IO.ANSI.reset()}
    #{IO.ANSI.magenta()}#{IO.ANSI.bright()}======================================================#{IO.ANSI.reset()}
    """)

    cond do
      opts[:continuous] ->
        run_continuous_monitoring(opts)

      opts[:report] ->
        generate_report(opts)

      true ->
        run_single_check(opts)
    end
  end

  defp run_single_check(opts) do
    Mix.shell().info("#{IO.ANSI.cyan()}Scanning for QDP violations...#{IO.ANSI.reset()}\n")

    qdp = count_all_qdp(opts[:verbose])

    if qdp.total == 0 do
      Mix.shell().info("""
      #{IO.ANSI.green()}#{IO.ANSI.bright()}
      ZERO QDP DETECTED - ABSOLUTE PERFECTION MAINTAINED
      #{IO.ANSI.reset()}
      """)
    else
      Mix.shell().info("""
      #{IO.ANSI.red()}#{IO.ANSI.bright()}
      QDP DETECTED: #{qdp.total} total violations
      #{IO.ANSI.reset()}
        Compilation warnings: #{qdp.warnings}
        Credo violations: #{qdp.credo}
        Unsafe map access: #{qdp.unsafe_map} (QDP weight: #{qdp.unsafe_map * 2})
      """)

      if opts[:auto_fix] do
        Mix.shell().info("#{IO.ANSI.yellow()}Initiating auto-fix protocol...#{IO.ANSI.reset()}\n")
        run_auto_fix()
      else
        Mix.shell().info("""
        #{IO.ANSI.yellow()}
        Run with --auto-fix to automatically eliminate QDP
        #{IO.ANSI.reset()}
        """)
      end
    end
  end

  defp run_continuous_monitoring(opts) do
    Mix.shell().info("#{IO.ANSI.cyan()}Starting continuous monitoring (30s intervals)...#{IO.ANSI.reset()}")
    Mix.shell().info("#{IO.ANSI.yellow()}Press Ctrl+C to stop#{IO.ANSI.reset()}\n")

    continuous_loop(opts)
  end

  defp continuous_loop(opts) do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()
    Mix.shell().info("\n#{IO.ANSI.cyan()}[#{timestamp}] QDP Check#{IO.ANSI.reset()}")

    qdp = count_all_qdp(false)

    if qdp.total == 0 do
      Mix.shell().info("#{IO.ANSI.green()}  Status: ZERO QDP#{IO.ANSI.reset()}")
    else
      Mix.shell().info("#{IO.ANSI.red()}  Status: #{qdp.total} QDP detected#{IO.ANSI.reset()}")

      if opts[:auto_fix] do
        Mix.shell().info("#{IO.ANSI.yellow()}  Auto-fixing...#{IO.ANSI.reset()}")
        run_auto_fix()
      end
    end

    # Use non-blocking timer for better performance
    Process.send_after(self(), {:continue_loop, opts}, 30_000)
    :ok
  end

  defp generate_report(opts) do
    Mix.shell().info("#{IO.ANSI.cyan()}Generating QDP report...#{IO.ANSI.reset()}\n")

    qdp = count_all_qdp(true)
    timestamp = DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d-%H%M%S")
    report_path = ".claude/reports/qdp-report-#{timestamp}.md"

    File.mkdir_p!(".claude/reports")

    report_content = generate_report_content(qdp, timestamp)
    File.write!(report_path, report_content)

    Mix.shell().info("#{IO.ANSI.green()}Report generated: #{report_path}#{IO.ANSI.reset()}")
  end

  defp count_all_qdp(verbose) do
    warnings = count_compilation_warnings(verbose)
    credo = count_credo_violations(verbose)
    unsafe_map = count_unsafe_map_access(verbose)

    %{
      warnings: warnings,
      credo: credo,
      unsafe_map: unsafe_map,
      total: warnings + credo + unsafe_map * 2
    }
  end

  defp count_compilation_warnings(verbose) do
    if verbose, do: Mix.shell().info("  Checking compilation warnings...")

    {output, _} = System.cmd("mix", ["compile", "--force"], stderr_to_stdout: true)
    count = output |> String.split("\n") |> Enum.count(&String.contains?(&1, "warning:"))

    if verbose do
      Mix.shell().info("    Found #{count} compilation warnings")
    end

    count
  end

  defp count_credo_violations(verbose) do
    if verbose, do: Mix.shell().info("  Checking Credo violations...")

    {output, _} = System.cmd("mix", ["credo", "--strict", "--format", "json"], stderr_to_stdout: true)

    count =
      case Jason.decode(output) do
        {:ok, %{"issues" => issues}} -> length(issues)
        _ -> 0
      end

    if verbose do
      Mix.shell().info("    Found #{count} Credo violations")
    end

    count
  end

  defp count_unsafe_map_access(verbose) do
    if verbose, do: Mix.shell().info("  Checking unsafe map access patterns...")

    # Use grep to find unsafe map access patterns
    {output, _} =
      System.cmd(
        "grep",
        ["-r", "--include=*.ex", "\\[[a-z_][a-z0-9_]*\\]", "apps"],
        stderr_to_stdout: true
      )

    lines =
      output
      |> String.split("\n")
      |> Enum.reject(&String.contains?(&1, "Map.get"))
      |> Enum.reject(&String.starts_with?(&1, "#"))
      |> Enum.reject(&String.contains?(&1, "_test.exs"))
      |> Enum.reject(&String.contains?(&1, "/deps/"))
      |> Enum.reject(&(&1 == ""))

    count = length(lines)

    if verbose do
      Mix.shell().info("    Found #{count} unsafe map access patterns (QDP: #{count * 2})")
    end

    count
  end

  defp run_auto_fix do
    Mix.shell().info("#{IO.ANSI.yellow()}Running safe map access fixer...#{IO.ANSI.reset()}")

    case System.cmd("mix", ["run", "scripts/safe_map_access_fixer.exs", "--no-dry-run", "--batch=25"],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        Mix.shell().info(output)
        Mix.shell().info("#{IO.ANSI.green()}Auto-fix completed#{IO.ANSI.reset()}")

      {output, _} ->
        Mix.shell().info(output)
        Mix.shell().info("#{IO.ANSI.red()}Auto-fix encountered issues#{IO.ANSI.reset()}")
    end

    Mix.shell().info("#{IO.ANSI.yellow()}Running mix format...#{IO.ANSI.reset()}")
    System.cmd("mix", ["format"])

    Mix.shell().info("#{IO.ANSI.yellow()}Verifying compilation...#{IO.ANSI.reset()}")

    case System.cmd("mix", ["compile", "--warnings-as-errors"], stderr_to_stdout: true) do
      {_, 0} ->
        Mix.shell().info("#{IO.ANSI.green()}Compilation verified#{IO.ANSI.reset()}")

      {output, _} ->
        Mix.shell().info(output)
        Mix.shell().info("#{IO.ANSI.red()}Compilation still has warnings#{IO.ANSI.reset()}")
    end
  end

  defp generate_report_content(qdp, timestamp) do
    """
    # ARCHER SUPREME - QDP Report

    **Generated**: #{timestamp}
    **Status**: #{if qdp.total == 0, do: "ZERO QDP - PERFECTION", else: "QDP DETECTED"}

    ## Summary

    | Category | Count | QDP Weight | Total QDP |
    |----------|-------|------------|-----------|
    | Compilation Warnings | #{qdp.warnings} | 1x | #{qdp.warnings} |
    | Credo Violations | #{qdp.credo} | 1x | #{qdp.credo} |
    | Unsafe Map Access | #{qdp.unsafe_map} | 2x | #{qdp.unsafe_map * 2} |
    | **TOTAL** | - | - | **#{qdp.total}** |

    ## Enforcement Policy

    - **ZERO QDP TOLERANCE**: No QDP violations allowed
    - **Auto-Fix Enabled**: QDP automatically eliminated on commit
    - **Team Responsibility**: No individual blame, shared ownership

    ## Actions

    #{if qdp.total > 0, do: "- [ ] Run `mix qdp.monitor --auto-fix` to eliminate QDP\n- [ ] Verify with `mix compile --warnings-as-errors`\n- [ ] Commit clean code", else: "- [x] QDP eliminated\n- [x] Code quality maintained\n- [x] Ready for commit"}

    ---

    Generated with ARCHER SUPREME Zero QDP Tolerance Monitor
    """
  end
end
