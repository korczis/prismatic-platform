defmodule Mix.Tasks.Timestamp.Enforce do
  @shortdoc "ARCHER SUPREME: Enforce pedantic millisecond timestamp precision"

  @moduledoc """
  ARCHER SUPREME COSMIC CLEARANCE PEDANTIC TIMESTAMP ENFORCEMENT

  This Mix task executes ABSOLUTE enforcement of millisecond precision timestamps
  across the ENTIRE Prismatic Platform as mandated by ARCHER SUPREME command.

  AUTHORITY: COSMIC CLEARANCE - ABSOLUTE PEDANTIC ENFORCEMENT
  PRECISION: MANDATORY MILLISECOND (3 decimal places) EVERYWHERE
  BYPASS: IMPOSSIBLE - Zero tolerance for imprecise timestamps

  ## Usage

      # Scan for violations (safe, read-only)
      mix timestamp.enforce --scan

      # Fix all violations (DANGEROUS, modifies files)
      mix timestamp.enforce --fix

      # Dry run to see what would be fixed
      mix timestamp.enforce --dry-run

      # Pre-commit hook validation
      mix timestamp.enforce --pre-commit

      # Get compliance statistics
      mix timestamp.enforce --stats

      # Migrate session files to pedantic naming
      mix timestamp.enforce --migrate-sessions

  ## Examples

      # Safe scan of all platform files
      mix timestamp.enforce --scan

      # Fix all timestamp violations (use with caution)
      mix timestamp.enforce --fix --verbose

      # Check what a fix would do without changing files
      mix timestamp.enforce --dry-run --verbose

  ## Enforcement Scope

  This task enforces millisecond precision across:
  - All session files (.claude/session-context/*.md)
  - All report files (.claude/reports/*.md)
  - All TODO files (.claude/todos/*.md)
  - All AIAD files (.aiad/**/*.md)
  - All Elixir source files (apps/**/*.ex, *.exs)
  - All protocol documentation (.claude/protocols/*.md)

  ## Safety

  - `--scan` and `--stats` are read-only and safe
  - `--dry-run` shows changes but doesn't modify files
  - `--fix` MODIFIES FILES - use with caution
  - `--migrate-sessions` RENAMES FILES - use with extreme caution

  """

  use Mix.Task

  require Logger
  alias Prismatic.Enforcement.PedanticTimestamp
  alias Prismatic.Session.TimestampEnforcer
  alias Prismatic.Timestamp

  @impl Mix.Task
  def run(args) do
    # Start the application to ensure modules are loaded
    {:ok, _} = Application.ensure_all_started(:prismatic)

    # Parse command line arguments
    {options, [], []} = OptionParser.parse(args,
      switches: [
        scan: :boolean,
        fix: :boolean,
        dry_run: :boolean,
        pre_commit: :boolean,
        stats: :boolean,
        migrate_sessions: :boolean,
        verbose: :boolean,
        help: :boolean
      ],
      aliases: [
        s: :scan,
        f: :fix,
        d: :dry_run,
        p: :pre_commit,
        v: :verbose,
        h: :help
      ]
    )

    if options[:help] do
      print_help()
    else
      execute_enforcement(options)
    end
  end

  defp execute_enforcement(options) do
    timestamp = Timestamp.now_millisecond(:iso8601)

    Mix.shell().info("""
    #{IO.ANSI.cyan()}
    ╔═══════════════════════════════════════════════════════════════╗
    ║               ARCHER SUPREME ENFORCEMENT                      ║
    ║           PEDANTIC MILLISECOND TIMESTAMP PRECISION           ║
    ╠═══════════════════════════════════════════════════════════════╣
    ║  Authority: COSMIC CLEARANCE                                  ║
    ║  Precision: MANDATORY MILLISECOND (3 decimal places)         ║
    ║  Tolerance: ZERO VIOLATIONS                                   ║
    ║  Started:   #{timestamp}                              ║
    ╚═══════════════════════════════════════════════════════════════╝
    #{IO.ANSI.reset()}
    """)

    cond do
      options[:stats] ->
        execute_stats()

      options[:scan] ->
        execute_scan(options)

      options[:fix] ->
        execute_fix(options)

      options[:dry_run] ->
        execute_dry_run(options)

      options[:pre_commit] ->
        execute_pre_commit()

      options[:migrate_sessions] ->
        execute_migrate_sessions(options)

      true ->
        # Default to scan if no specific action
        Mix.shell().info("#{IO.ANSI.yellow()}No action specified, defaulting to --scan#{IO.ANSI.reset()}")
        execute_scan(options)
    end
  end

  defp execute_scan(options) do
    Mix.shell().info("#{IO.ANSI.blue()}🔍 SCANNING platform for timestamp violations...#{IO.ANSI.reset()}")

    case PedanticTimestamp.execute_enforcement(fix_violations: false) do
      {:success, report} ->
        print_scan_results(report, options)
        :ok

      {:enforcement_failed, report} ->
        print_scan_results(report, options)
        System.halt(1)
    end
  end

  defp execute_fix(options) do
    Mix.shell().info("#{IO.ANSI.red()}⚠️ WARNING: This will MODIFY FILES to fix timestamp violations#{IO.ANSI.reset()}")

    if confirm_dangerous_operation("fix violations") do
      Mix.shell().info("#{IO.ANSI.green()}🔧 FIXING timestamp violations...#{IO.ANSI.reset()}")

      case PedanticTimestamp.execute_enforcement(fix_violations: true) do
        {:success, report} ->
          print_fix_results(report, options)
          :ok

        {:enforcement_failed, report} ->
          print_fix_results(report, options)
          System.halt(1)
      end
    else
      Mix.shell().info("#{IO.ANSI.yellow()}Operation cancelled by user.#{IO.ANSI.reset()}")
    end
  end

  defp execute_dry_run(options) do
    Mix.shell().info("#{IO.ANSI.cyan()}🔍 DRY RUN: Showing what would be fixed...#{IO.ANSI.reset()}")

    # First scan for violations
    case PedanticTimestamp.execute_enforcement(fix_violations: false) do
      {:success, report} ->
        print_dry_run_results(report, options)
        :ok

      {:enforcement_failed, report} ->
        print_dry_run_results(report, options)
    end
  end

  defp execute_stats() do
    Mix.shell().info("#{IO.ANSI.blue()}📊 COMPLIANCE STATISTICS#{IO.ANSI.reset()}")

    stats = PedanticTimestamp.compliance_stats()

    compliance_color = case stats.compliance_percentage do
      100.0 -> IO.ANSI.green()
      percentage when percentage >= 95.0 -> IO.ANSI.yellow()
      _ -> IO.ANSI.red()
    end

    Mix.shell().info("""
    #{IO.ANSI.white()}Platform Timestamp Compliance Report:#{IO.ANSI.reset()}

    📁 Total Files Scanned:    #{stats.total_files}
    ✅ Compliant Files:        #{stats.compliant_files}
    ❌ Files with Violations:  #{stats.violation_files}
    📈 Compliance Rate:        #{compliance_color}#{stats.compliance_percentage}%#{IO.ANSI.reset()}
    🕒 Last Scan:              #{stats.last_scan}

    #{get_compliance_status(stats.compliance_percentage)}
    """)
  end

  defp execute_pre_commit() do
    Mix.shell().info("#{IO.ANSI.blue()}🔒 PRE-COMMIT ENFORCEMENT CHECK#{IO.ANSI.reset()}")

    case PedanticTimestamp.pre_commit_enforcement() do
      {:allowed, message} ->
        Mix.shell().info("#{IO.ANSI.green()}✅ COMMIT ALLOWED: #{message}#{IO.ANSI.reset()}")
        :ok

      {:blocked, message} ->
        Mix.shell().info("#{IO.ANSI.red()}❌ COMMIT BLOCKED: #{message}#{IO.ANSI.reset()}")
        Mix.shell().info("""
        #{IO.ANSI.yellow()}
        To fix violations:
          mix timestamp.enforce --fix

        To see what would be fixed:
          mix timestamp.enforce --dry-run
        #{IO.ANSI.reset()}
        """)
        System.halt(1)
    end
  end

  defp execute_migrate_sessions(options) do
    Mix.shell().info("#{IO.ANSI.red()}⚠️ WARNING: This will RENAME session files to use millisecond precision#{IO.ANSI.reset()}")

    if confirm_dangerous_operation("migrate session files") do
      case TimestampEnforcer.migrate_existing_sessions(false) do
        {:no_migration_needed, []} ->
          Mix.shell().info("#{IO.ANSI.green()}✅ No migration needed - all session files already compliant#{IO.ANSI.reset()}")

        {:migrated, successful, failed} ->
          Mix.shell().info("#{IO.ANSI.green()}✅ Migration complete:#{IO.ANSI.reset()}")
          Mix.shell().info("   Successful: #{length(successful)}")
          Mix.shell().info("   Failed: #{length(failed)}")

          if options[:verbose] and not Enum.empty?(successful) do
            Mix.shell().info("\n#{IO.ANSI.blue()}Successful migrations:#{IO.ANSI.reset()}")
            Enum.each(successful, fn {:ok, old, new} ->
              Mix.shell().info("   #{old} → #{new}")
            end)
          end

          if not Enum.empty?(failed) do
            Mix.shell().info("\n#{IO.ANSI.red()}Failed migrations:#{IO.ANSI.reset()}")
            Enum.each(failed, fn {:error, file, reason} ->
              Mix.shell().info("   #{file}: #{reason}")
            end)
          end
      end
    else
      Mix.shell().info("#{IO.ANSI.yellow()}Operation cancelled by user.#{IO.ANSI.reset()}")
    end
  end

  defp print_scan_results(report, options) do
    violation_color = if report.violations_found == 0, do: IO.ANSI.green(), else: IO.ANSI.red()

    Mix.shell().info("""
    #{IO.ANSI.white()}SCAN RESULTS:#{IO.ANSI.reset()}

    📁 Files Scanned:          #{report.files_scanned}
    ❌ Violations Found:       #{violation_color}#{report.violations_found}#{IO.ANSI.reset()}
    📈 Compliance Rate:        #{get_compliance_color(report.compliance_rate)}#{report.compliance_rate}%#{IO.ANSI.reset()}
    ⏱️ Scan Duration:          #{report.duration_ms}ms

    #{get_compliance_status(report.compliance_rate)}
    """)

    if options[:verbose] and report.violations_found > 0 do
      Mix.shell().info("#{IO.ANSI.yellow()}To fix violations: mix timestamp.enforce --fix#{IO.ANSI.reset()}")
    end
  end

  defp print_fix_results(report, options) do
    Mix.shell().info("""
    #{IO.ANSI.white()}FIX RESULTS:#{IO.ANSI.reset()}

    📁 Files Scanned:          #{report.files_scanned}
    ❌ Violations Found:       #{report.violations_found}
    ✅ Violations Fixed:       #{IO.ANSI.green()}#{report.violations_fixed}#{IO.ANSI.reset()}
    ❌ Fix Failures:           #{if report.violations_failed > 0, do: IO.ANSI.red(), else: IO.ANSI.green()}#{report.violations_failed}#{IO.ANSI.reset()}
    📈 Final Compliance:       #{get_compliance_color(report.compliance_rate)}#{report.compliance_rate}%#{IO.ANSI.reset()}
    ⏱️ Total Duration:         #{report.duration_ms}ms

    #{get_fix_status(report)}
    """)
  end

  defp print_dry_run_results(report, options) do
    Mix.shell().info("""
    #{IO.ANSI.white()}DRY RUN RESULTS:#{IO.ANSI.reset()}

    📁 Files Scanned:          #{report.files_scanned}
    ❌ Violations Found:       #{if report.violations_found > 0, do: IO.ANSI.red(), else: IO.ANSI.green()}#{report.violations_found}#{IO.ANSI.reset()}
    🔧 Would Be Fixed:         #{IO.ANSI.yellow()}#{report.violations_found}#{IO.ANSI.reset()}
    📈 Compliance After Fix:   #{IO.ANSI.green()}100.0%#{IO.ANSI.reset()}

    #{IO.ANSI.cyan()}To execute fixes: mix timestamp.enforce --fix#{IO.ANSI.reset()}
    """)
  end

  defp confirm_dangerous_operation(operation) do
    Mix.shell().info("#{IO.ANSI.yellow()}Are you sure you want to #{operation}? [y/N]#{IO.ANSI.reset()}")
    response = IO.gets("") |> String.trim() |> String.downcase()
    response in ["y", "yes"]
  end

  defp get_compliance_color(rate) do
    case rate do
      100.0 -> IO.ANSI.green()
      rate when rate >= 95.0 -> IO.ANSI.yellow()
      _ -> IO.ANSI.red()
    end
  end

  defp get_compliance_status(rate) do
    case rate do
      100.0 ->
        "#{IO.ANSI.green()}🏆 PERFECT COMPLIANCE: All files meet pedantic precision requirements#{IO.ANSI.reset()}"
      rate when rate >= 95.0 ->
        "#{IO.ANSI.yellow()}⚠️  HIGH COMPLIANCE: Minor violations detected#{IO.ANSI.reset()}"
      rate when rate >= 90.0 ->
        "#{IO.ANSI.red()}❌ MODERATE COMPLIANCE: Several violations require attention#{IO.ANSI.reset()}"
      _ ->
        "#{IO.ANSI.red()}💥 LOW COMPLIANCE: Significant violations detected - enforcement required#{IO.ANSI.reset()}"
    end
  end

  defp get_fix_status(report) do
    if report.success do
      "#{IO.ANSI.green()}🏆 ENFORCEMENT SUCCESS: All violations fixed#{IO.ANSI.reset()}"
    else
      "#{IO.ANSI.red()}❌ ENFORCEMENT FAILED: Some violations remain unfixed#{IO.ANSI.reset()}"
    end
  end

  defp print_help() do
    Mix.shell().info("""
    #{IO.ANSI.cyan()}
    ARCHER SUPREME PEDANTIC TIMESTAMP ENFORCEMENT

    #{IO.ANSI.white()}USAGE:#{IO.ANSI.reset()}
      mix timestamp.enforce [OPTIONS]

    #{IO.ANSI.white()}OPTIONS:#{IO.ANSI.reset()}
      --scan              Scan for timestamp violations (safe, read-only)
      --fix               Fix all violations (DANGEROUS, modifies files)
      --dry-run           Show what would be fixed without changing files
      --pre-commit        Validate staged files for pre-commit hook
      --stats             Show platform-wide compliance statistics
      --migrate-sessions  Migrate session files to pedantic naming (DANGEROUS)
      --verbose           Show detailed output
      --help              Show this help message

    #{IO.ANSI.white()}EXAMPLES:#{IO.ANSI.reset()}
      mix timestamp.enforce --scan
      mix timestamp.enforce --fix --verbose
      mix timestamp.enforce --dry-run
      mix timestamp.enforce --stats

    #{IO.ANSI.red()}WARNING:#{IO.ANSI.reset()} --fix and --migrate-sessions modify files!
    """)
  end
end


