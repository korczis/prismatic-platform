defmodule Mix.Tasks.Cascade.Fix do
  @shortdoc "Apply CASCADE fixes to resolve quality violations"

  @moduledoc """
  Apply automatic fixes for quality violations detected by CASCADE Scanner.

  ## Usage

      mix cascade.fix                      # Auto-fix high-confidence violations
      mix cascade.fix --interactive        # Review each fix before applying
      mix cascade.fix --dry-run            # Preview fixes without applying
      mix cascade.fix --domain memory_safety  # Fix specific domain only

  ## Options

    * `--interactive` or `-i` - Review each fix before applying
    * `--dry-run` or `-n` - Preview fixes without applying them
    * `--domain` - Filter to specific domain (can be repeated)
    * `--min-confidence` - Minimum confidence threshold (default: 0.90)
    * `--no-backup` - Skip creating backup before fixes
    * `--no-validate` - Skip compilation validation after fixes
    * `--critical` - Only fix critical severity violations
    * `--all` - Apply all fixable violations regardless of confidence

  ## Modes

    * **Auto** (default) - Apply all high-confidence fixes automatically
    * **Interactive** - Show diff for each fix, ask for confirmation
    * **Dry Run** - Show what would be fixed without making changes

  ## Examples

      # Auto-fix memory safety issues
      mix cascade.fix --domain memory_safety

      # Interactive mode for all domains
      mix cascade.fix --interactive

      # Preview all potential fixes
      mix cascade.fix --dry-run

      # Fix critical issues only with highest confidence
      mix cascade.fix --critical --min-confidence 0.95

      # Fix everything (be careful!)
      mix cascade.fix --all --min-confidence 0.7
  """

  use Mix.Task

  alias Prismatic.CASCADE.{Scanner, Fixer, PatternDB}

  @switches [
    interactive: :boolean,
    dry_run: :boolean,
    domain: :keep,
    min_confidence: :float,
    no_backup: :boolean,
    no_validate: :boolean,
    critical: :boolean,
    all: :boolean,
    help: :boolean
  ]

  @aliases [
    i: :interactive,
    n: :dry_run
  ]

  @impl Mix.Task
  def run(args) do
    {parsed_opts, _, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    # Extract multi-value :domain before converting to map (fixes multi-value support)
    domains = Keyword.get_values(parsed_opts, :domain)
    opts = parsed_opts |> Keyword.delete(:domain) |> Map.new()
    opts = if domains != [], do: Map.put(opts, :domain, domains), else: opts

    if Map.get(opts, :help) do
      Mix.shell().info(@moduledoc)
    else
      Application.ensure_all_started(:prismatic)

      mode = determine_mode(opts)
      domains = parse_domains(opts)
      min_confidence = determine_confidence(opts)

      Mix.shell().info("""

      ╔══════════════════════════════════════════════════════════════╗
      ║              CASCADE FIXER v2.0                              ║
      ║                 NO MERCY, NO DOUBTS                          ║
      ╚══════════════════════════════════════════════════════════════╝

      🔧 Mode: #{mode}
      📊 Domains: #{format_domains(domains)}
      📈 Min confidence: #{min_confidence * 100}%
      💾 Backup: #{if opts[:no_backup], do: "disabled", else: "enabled"}
      ✅ Validation: #{if opts[:no_validate], do: "disabled", else: "enabled"}

      """)

      # First scan for violations
      Mix.shell().info("Scanning for fixable violations...")

      scan_opts = [
        domains: domains,
        min_confidence: min_confidence
      ]

      # Scanner.scan_all always returns {:ok, results} - no error handling needed
      {:ok, results} = Scanner.scan_all(scan_opts)
      filtered = filter_results(results, opts)
      fixable = Enum.filter(filtered, &(&1.suggested_fix != nil))

      if length(fixable) == 0 do
        Mix.shell().info("""

        ✅ No fixable violations found matching criteria!

        Your code is looking good. Try:
        - Lowering --min-confidence to find more fixes
        - Removing domain filters to scan all domains
        - Running mix cascade.scan to see all violations

        """)
      else
        Mix.shell().info("Found #{length(fixable)} fixable violations\n")

        fix_opts = [
          mode: mode,
          min_confidence: min_confidence,
          backup: !Map.get(opts, :no_backup),
          validate: !Map.get(opts, :no_validate)
        ]

        case Fixer.apply_all(fixable, fix_opts) do
          {:ok, summary} ->
            print_summary(summary, mode)

          {:error, {:validation_failed, reason}} ->
            Mix.shell().error("""

            ❌ VALIDATION FAILED

            Fixes were applied but compilation failed.
            Files have been restored from backup.

            Error: #{inspect(reason)}

            Please review the violations manually or try fixing
            smaller batches with --domain or --critical flags.
            """)

            exit({:shutdown, 1})

          {:error, reason} ->
            Mix.shell().error("Fix failed: #{inspect(reason)}")
            exit({:shutdown, 1})
        end
      end
    end
  end

  defp determine_mode(opts) do
    cond do
      Map.get(opts, :dry_run) -> :dry_run
      Map.get(opts, :interactive) -> :interactive
      true -> :auto
    end
  end

  defp determine_confidence(opts) do
    cond do
      Map.get(opts, :all) -> 0.0
      Map.get(opts, :min_confidence) -> Map.get(opts, :min_confidence)
      true -> 0.90
    end
  end

  defp parse_domains(opts) do
    case Map.get(opts, :domain, []) do
      [] -> PatternDB.domains()
      domains -> Enum.map(domains, &String.to_existing_atom/1)
    end
  rescue
    ArgumentError ->
      Mix.shell().error("Invalid domain. Available: #{inspect(PatternDB.domains())}")
      exit({:shutdown, 1})
  end

  defp format_domains(domains) do
    if length(domains) == length(PatternDB.domains()) do
      "all (#{length(domains)})"
    else
      Enum.join(domains, ", ")
    end
  end

  defp filter_results(results, opts) do
    results
    |> maybe_filter_critical(Map.get(opts, :critical))
  end

  defp maybe_filter_critical(results, true) do
    Enum.filter(results, &(&1.pattern.severity == :critical))
  end

  defp maybe_filter_critical(results, _), do: results

  defp print_summary(summary, mode) do
    status_emoji =
      cond do
        summary.failed > 0 -> "⚠️"
        summary.applied > 0 -> "✅"
        true -> "ℹ️"
      end

    mode_label =
      case mode do
        :dry_run -> "DRY RUN"
        :interactive -> "INTERACTIVE"
        :auto -> "AUTOMATIC"
      end

    Mix.shell().info("""

    ═══════════════════════════════════════════════════════════════
                  CASCADE FIX SUMMARY (#{mode_label})
    ═══════════════════════════════════════════════════════════════

    #{status_emoji} Results:
       Total processed:  #{summary.total}
       Applied:          #{summary.applied}
       Skipped:          #{summary.skipped}
       Failed:           #{summary.failed}

    #{if length(summary.files_modified) > 0 do
      """
      📁 Files modified:
      #{Enum.map(summary.files_modified, fn f -> "   - #{f}" end) |> Enum.join("\n")}
      """
    else
      ""
    end}
    ═══════════════════════════════════════════════════════════════
    #{if mode == :dry_run, do: "\n💡 Run without --dry-run to apply these fixes.", else: ""}
    """)
  end
end
