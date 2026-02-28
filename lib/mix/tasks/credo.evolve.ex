defmodule Mix.Tasks.Credo.Evolve do
  @moduledoc """
  AIAD Quality Evolution - Auto-evolve Credo checks from session patterns.

  This task implements the `bug → fix → test → improvement` cycle:

  1. Analyzes session context files for recurring error patterns
  2. Identifies patterns that need new Credo checks
  3. Generates check modules and tests
  4. Updates configuration

  ## Usage

      # Run analysis (default)
      mix credo.evolve

      # Full evolution cycle
      mix credo.evolve --mode full

      # Preview without generating
      mix credo.evolve --mode full --dry-run

      # Status check
      mix credo.evolve --status

      # Generate report only
      mix credo.evolve --report

  ## Options

      --mode MODE     Evolution mode: analyze, generate, full, status, report
      --dry-run       Preview changes without generating files
      --sessions N    Number of sessions to analyze (default: 100)
      --threshold N   Minimum occurrences for check generation (default: 10)
      --status        Quick status check
      --report        Generate evolution report

  ## Examples

      # Analyze patterns from last 50 sessions
      mix credo.evolve --sessions 50

      # Generate checks for patterns with 20+ occurrences
      mix credo.evolve --mode full --threshold 20

  """

  use Mix.Task

  alias Prismatic.Credo.Evolution.AutoEvolve
  alias Prismatic.Credo.Evolution.SessionPatternAnalyzer

  @shortdoc "Auto-evolve Credo checks from session patterns"

  @switches [
    mode: :string,
    dry_run: :boolean,
    sessions: :integer,
    threshold: :integer,
    status: :boolean,
    report: :boolean,
    help: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    if opts[:help] do
      print_help()
    else
      # Start application for pattern analysis
      Mix.Task.run("app.start", ["--no-start"])

      cond do
        opts[:status] ->
          run_status()

        opts[:report] ->
          run_report()

        true ->
          run_evolution(opts)
      end
    end
  end

  defp run_evolution(opts) do
    mode = opts[:mode] || "analyze"
    dry_run = opts[:dry_run] || false

    case mode do
      "analyze" ->
        run_analysis()

      "generate" ->
        run_generate(dry_run)

      "full" ->
        run_full(dry_run)

      "status" ->
        run_status()

      "report" ->
        run_report()

      unknown ->
        Mix.shell().error("Unknown mode: #{unknown}")
        Mix.shell().info("Valid modes: analyze, generate, full, status, report")
    end
  end

  defp run_analysis do
    Mix.shell().info("\n🧬 #{IO.ANSI.cyan()}Credo Auto-Evolution - Analysis Mode#{IO.ANSI.reset()}\n")

    case AutoEvolve.analyze() do
      {:ok, patterns} ->
        top = SessionPatternAnalyzer.top_patterns(patterns, 10)
        needing = SessionPatternAnalyzer.patterns_needing_checks(patterns)

        Mix.shell().info("#{IO.ANSI.green()}✓#{IO.ANSI.reset()} Analysis complete\n")
        Mix.shell().info("📊 Pattern Summary:")
        Mix.shell().info("   ├── Patterns tracked: #{map_size(patterns)}")
        Mix.shell().info("   ├── Checks needed: #{length(needing)}")
        Mix.shell().info("   └── Coverage: #{calculate_coverage(patterns, needing)}%\n")

        Mix.shell().info("🔝 Top Patterns by Frequency:\n")

        top
        |> Enum.with_index(1)
        |> Enum.each(fn {{category, data}, rank} ->
          status = if has_check?(category), do: "✅", else: "❌"
          Mix.shell().info("   #{rank}. #{format_category(category)} - #{data.occurrences} occurrences #{status}")
        end)

        needing_count = length(needing)
        if needing_count > 0 do
          Mix.shell().info("\n⚠️  #{needing_count} patterns need new Credo checks")
          Mix.shell().info("   Run `mix credo.evolve --mode full` to generate them\n")
        else
          Mix.shell().info("\n✅ All high-frequency patterns are covered!\n")
        end

      {:error, reason} ->
        Mix.shell().error("❌ Analysis failed: #{inspect(reason)}")
    end
  end

  defp run_generate(dry_run) do
    Mix.shell().info("\n🔧 #{IO.ANSI.cyan()}Credo Auto-Evolution - Generate Mode#{IO.ANSI.reset()}\n")

    if dry_run do
      Mix.shell().info("#{IO.ANSI.yellow()}DRY RUN - No files will be created#{IO.ANSI.reset()}\n")
    end

    case AutoEvolve.run(dry_run: dry_run, generate: true) do
      {:ok, result} ->
        Mix.shell().info("#{IO.ANSI.green()}✓#{IO.ANSI.reset()} Generation complete\n")
        Mix.shell().info("📊 Results:")
        Mix.shell().info("   ├── Patterns analyzed: #{result.patterns_analyzed}")
        Mix.shell().info("   ├── Checks needed: #{result.checks_needed}")
        Mix.shell().info("   ├── Checks generated: #{result.checks_generated}")
        Mix.shell().info("   └── Report: #{result.report_path}\n")

      {:error, reason} ->
        Mix.shell().error("❌ Generation failed: #{inspect(reason)}")
    end
  end

  defp run_full(dry_run) do
    Mix.shell().info("\n🧬 #{IO.ANSI.cyan()}Credo Auto-Evolution - Full Cycle#{IO.ANSI.reset()}\n")

    if dry_run do
      Mix.shell().info("#{IO.ANSI.yellow()}DRY RUN - No files will be created#{IO.ANSI.reset()}\n")
    end

    case AutoEvolve.run(dry_run: dry_run, generate: true) do
      {:ok, result} ->
        Mix.shell().info("#{IO.ANSI.green()}✓#{IO.ANSI.reset()} Full evolution cycle complete!\n")

        Mix.shell().info("📊 Evolution Summary:")
        Mix.shell().info("   ├── Patterns analyzed: #{result.patterns_analyzed}")
        Mix.shell().info("   ├── Checks needed: #{result.checks_needed}")
        Mix.shell().info("   ├── Checks generated: #{result.checks_generated}")
        Mix.shell().info("   └── Report: #{result.report_path}\n")

        if result.checks_generated > 0 and not dry_run do
          Mix.shell().info("📋 Next Steps:")
          Mix.shell().info("   1. Run `mix compile` to verify generated checks")
          Mix.shell().info("   2. Run `mix test` to verify tests pass")
          Mix.shell().info("   3. Add checks to .credo.exs configuration")
          Mix.shell().info("   4. Run `mix credo` to see new violations\n")
        end

      {:error, reason} ->
        Mix.shell().error("❌ Evolution cycle failed: #{inspect(reason)}")
    end
  end

  defp run_status do
    Mix.shell().info("\n📊 #{IO.ANSI.cyan()}Credo Evolution Status#{IO.ANSI.reset()}\n")

    case AutoEvolve.status() do
      {:ok, status} ->
        health_color =
          case status.health do
            :excellent -> IO.ANSI.green()
            :good -> IO.ANSI.cyan()
            :fair -> IO.ANSI.yellow()
            :poor -> IO.ANSI.red()
            _ -> IO.ANSI.white()
          end

        Mix.shell().info("   Health: #{health_color}#{status.health}#{IO.ANSI.reset()}")
        Mix.shell().info("   Patterns Tracked: #{status.patterns_tracked}")
        Mix.shell().info("   Checks Needed: #{status.checks_needed}")
        Mix.shell().info("   Last Evolution: #{status.last_evolution}\n")

        Mix.shell().info("   Top Patterns:")

        status.top_patterns
        |> Enum.each(fn {cat, count} ->
          Mix.shell().info("      #{format_category(cat)}: #{count}")
        end)

        Mix.shell().info("")

      {:error, reason} ->
        Mix.shell().error("❌ Status check failed: #{inspect(reason)}")
    end
  end

  defp run_report do
    Mix.shell().info("\n📋 #{IO.ANSI.cyan()}Generating Evolution Report#{IO.ANSI.reset()}\n")

    case AutoEvolve.analyze() do
      {:ok, patterns} ->
        report = SessionPatternAnalyzer.generate_report(patterns)

        timestamp = DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d-%H%M%S")
        filename = "evolution-report-#{timestamp}.md"
        report_dir = Path.join(File.cwd!(), ".claude/reports/credo-evolution")
        File.mkdir_p!(report_dir)
        report_path = Path.join(report_dir, filename)

        File.write!(report_path, report)

        Mix.shell().info("#{IO.ANSI.green()}✓#{IO.ANSI.reset()} Report generated: #{report_path}\n")

      {:error, reason} ->
        Mix.shell().error("❌ Report generation failed: #{inspect(reason)}")
    end
  end

  defp print_help do
    Mix.shell().info("""

    #{IO.ANSI.cyan()}Credo Auto-Evolution#{IO.ANSI.reset()} - Automatically evolve quality checks

    #{IO.ANSI.yellow()}Usage:#{IO.ANSI.reset()}
      mix credo.evolve [options]

    #{IO.ANSI.yellow()}Options:#{IO.ANSI.reset()}
      --mode MODE     Evolution mode (analyze, generate, full, status, report)
      --dry-run       Preview changes without generating files
      --sessions N    Number of sessions to analyze (default: 100)
      --threshold N   Minimum occurrences for check generation (default: 10)
      --status        Quick status check
      --report        Generate evolution report
      --help          Show this help

    #{IO.ANSI.yellow()}Examples:#{IO.ANSI.reset()}
      mix credo.evolve                    # Run analysis
      mix credo.evolve --mode full        # Full evolution cycle
      mix credo.evolve --mode full --dry-run  # Preview generation
      mix credo.evolve --status           # Quick status check

    #{IO.ANSI.yellow()}Evolution Cycle:#{IO.ANSI.reset()}
      bug → fix → test → improvement to AIAD

    """)
  end

  defp format_category(category) do
    category
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp has_check?(category) do
    module_name =
      category
      |> Atom.to_string()
      |> Macro.camelize()

    full_module = Module.concat([Prismatic.Credo.Check, module_name])
    Code.ensure_loaded?(full_module)
  end

  defp calculate_coverage(patterns, needing) do
    total = map_size(patterns)

    if total == 0 do
      100
    else
      covered = total - length(needing)
      Float.round(covered / total * 100, 1)
    end
  end
end
