# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Mix task — infrastructure verification tooling with user-facing output.
defmodule Mix.Tasks.Aiad.TamperGuard do
  @shortdoc "AIAD SIX SIGMA Tamper Guard - Verify protected file integrity"
  @moduledoc """
  AIAD SIX SIGMA PSYCHO MODE - Tamper Guard CLI.

  Provides command-line interface for tamper detection and protection
  of critical AIAD infrastructure files.

  ## Commands

      # Verify all protected files
      mix aiad.tamper_guard --verify

      # Generate new contract digest (after authorized changes)
      mix aiad.tamper_guard --generate

      # Force regenerate digest
      mix aiad.tamper_guard --generate --force

      # Check specific file
      mix aiad.tamper_guard --check .github/CODEOWNERS

      # Pre-commit verification
      mix aiad.tamper_guard --pre-commit

      # List protected paths
      mix aiad.tamper_guard --list

      # Show evidence log
      mix aiad.tamper_guard --evidence

      # Verbose output
      mix aiad.tamper_guard --verify --verbose

      # JSON output
      mix aiad.tamper_guard --verify --output json

  ## Exit Codes

  - 0: All protected files verified / operation successful
  - 1: Tampering detected in non-critical files
  - 2: Tampering detected in critical files
  - 3: Contract digest mismatch or missing
  - 4: Evidence integrity violation

  ## Protected Paths

  1. `.aiad/` - AIAD standard, agents, policies
  2. `.gitlab-ci.yml` - CI/CD pipeline configuration
  3. `scripts/hooks/` - Git hook enforcement scripts
  4. `lib/mix/tasks/aiad.*` - Quality enforcement mix tasks
  5. `apps/prismatic/lib/prismatic/aiad/` - Quality guards implementation
  6. `.github/CODEOWNERS` - Code ownership definitions
  7. `apps/prismatic_safety/` - Safety and guardrail modules
  """

  use Mix.Task

  alias Prismatic.AIAD.TamperGuard

  @exit_codes %{
    success: 0,
    non_critical_tamper: 1,
    critical_tamper: 2,
    digest_mismatch: 3,
    evidence_violation: 4
  }

  @impl Mix.Task
  def run(args) do
    # Start required applications
    Mix.Task.run("app.start", ["--no-start"])
    Application.ensure_all_started(:jason)
    Application.ensure_all_started(:crypto)

    # Parse arguments
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          verify: :boolean,
          generate: :boolean,
          force: :boolean,
          check: :string,
          pre_commit: :boolean,
          list: :boolean,
          evidence: :boolean,
          verbose: :boolean,
          output: :string,
          help: :boolean
        ],
        aliases: [
          v: :verify,
          g: :generate,
          f: :force,
          c: :check,
          l: :list,
          e: :evidence,
          h: :help,
          o: :output
        ]
      )

    cond do
      Map.get(opts, :help) ->
        print_help()

      Map.get(opts, :verify) ->
        run_verify(opts)

      Map.get(opts, :generate) ->
        run_generate(opts)

      Map.get(opts, :check) ->
        run_check(Map.get(opts, :check), opts)

      Map.get(opts, :pre_commit) ->
        run_pre_commit(opts)

      Map.get(opts, :list) ->
        run_list(opts)

      Map.get(opts, :evidence) ->
        run_evidence(opts)

      true ->
        # Default to verify
        run_verify(opts)
    end
  end

  # ===========================================================================
  # Commands
  # ===========================================================================

  defp run_verify(opts) do
    verbose = Map.get(opts, :verbose, false)
    output_format = opts[:output] || "text"

    IO.puts("")
    IO.puts("========================================")
    IO.puts("AIAD SIX SIGMA PSYCHO MODE")
    IO.puts("Tamper Guard Verification")
    IO.puts("========================================")
    IO.puts("")

    case TamperGuard.verify_all(verbose: verbose) do
      {:ok, report} ->
        if output_format == "json" do
          IO.puts(Jason.encode!(report, pretty: true))
        else
          print_verification_report(report, verbose)
        end

        exit_code = determine_exit_code(report)
        if exit_code != 0, do: System.halt(exit_code)

      {:error, reason} ->
        IO.puts(:stderr, "ERROR: Verification failed - #{inspect(reason)}")
        System.halt(@exit_codes.digest_mismatch)
    end
  end

  defp run_generate(opts) do
    force = Map.get(opts, :force, false)

    IO.puts("")
    IO.puts("========================================")
    IO.puts("AIAD TAMPER GUARD")
    IO.puts("Generating Contract Digest")
    IO.puts("========================================")
    IO.puts("")

    case TamperGuard.generate_digest(force: force) do
      {:ok, digest} ->
        IO.puts("Contract digest generated successfully!")
        IO.puts("")
        IO.puts("  Digest:      #{digest.digest}")
        IO.puts("  Files:       #{digest.file_count}")
        IO.puts("  Generated:   #{digest.generated_at}")
        IO.puts("  Location:    .aiad/tamper_guard/contract_digest.json")
        IO.puts("")
        IO.puts("IMPORTANT: Commit this file to establish the protected baseline.")

      {:error, :digest_exists} ->
        IO.puts(:stderr, "ERROR: Contract digest already exists.")
        IO.puts(:stderr, "Use --force to regenerate (will overwrite existing digest)")
        System.halt(1)

      {:error, reason} ->
        IO.puts(:stderr, "ERROR: Generation failed - #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_check(file_path, opts) do
    verbose = Map.get(opts, :verbose, false)

    IO.puts("")
    IO.puts("Checking file: #{file_path}")
    IO.puts("")

    case TamperGuard.verify_file(file_path, verbose: verbose) do
      {:ok, result} ->
        print_file_result(result)

        if result.status in [:tampered, :missing] do
          System.halt(if(TamperGuard.critical?(file_path), do: 2, else: 1))
        end

      {:error, reason} ->
        IO.puts(:stderr, "ERROR: Check failed - #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_pre_commit(_opts) do
    case TamperGuard.pre_commit_check() do
      {:ok, :allowed} ->
        IO.puts("Pre-commit check: PASSED")

      {:error, {:blocked, files}} ->
        IO.puts(:stderr, "")
        IO.puts(:stderr, "========================================")
        IO.puts(:stderr, "AIAD SIX SIGMA PSYCHO MODE")
        IO.puts(:stderr, "PRE-COMMIT BLOCKED")
        IO.puts(:stderr, "========================================")
        IO.puts(:stderr, "")
        IO.puts(:stderr, "Critical protected files staged for commit:")
        Enum.each(files, fn f -> IO.puts(:stderr, "  - #{f}") end)
        IO.puts(:stderr, "")
        IO.puts(:stderr, "These files require explicit CODEOWNERS approval.")
        IO.puts(:stderr, "Contact @korczis for authorization.")
        IO.puts(:stderr, "")
        System.halt(@exit_codes.critical_tamper)
    end
  end

  defp run_list(_opts) do
    IO.puts("")
    IO.puts("========================================")
    IO.puts("AIAD TAMPER GUARD")
    IO.puts("Protected Paths")
    IO.puts("========================================")
    IO.puts("")

    IO.puts("PSYCHO MODE Protected Paths (L3):")
    IO.puts("")

    Enum.each(TamperGuard.protected_paths(), fn path ->
      IO.puts("  #{path}")
    end)

    IO.puts("")
    IO.puts("Critical Files (L3 - Highest Protection):")
    IO.puts("")

    Enum.each(TamperGuard.critical_files(), fn path ->
      IO.puts("  #{path}")
    end)

    IO.puts("")
  end

  defp run_evidence(opts) do
    verbose = Map.get(opts, :verbose, false)

    IO.puts("")
    IO.puts("========================================")
    IO.puts("AIAD TAMPER GUARD")
    IO.puts("Evidence Log")
    IO.puts("========================================")
    IO.puts("")

    case File.read(".aiad/tamper_guard/evidence.json") do
      {:ok, content} ->
        evidence = Jason.decode!(content)

        IO.puts("Last Updated: #{evidence["last_updated"] || "Never"}")

        IO.puts(
          "Integrity:    #{if TamperGuard.verify_evidence_integrity(), do: "VERIFIED", else: "COMPROMISED"}"
        )

        IO.puts("Entries:      #{length(evidence["entries"] || [])}")
        IO.puts("")

        if verbose do
          IO.puts("Recent Entries:")
          IO.puts("")

          (evidence["entries"] || [])
          |> Enum.take(10)
          |> Enum.each(fn entry ->
            IO.puts("  #{entry["timestamp"]}")
            IO.puts("    Type: #{entry["event"]["type"]}")
            IO.puts("    User: #{entry["user"]}")
            IO.puts("    Branch: #{entry["git_branch"]}")
            IO.puts("")
          end)
        end

      {:error, :enoent} ->
        IO.puts("No evidence log found.")
        IO.puts("Evidence is recorded automatically on tampering detection.")
    end
  end

  defp print_help do
    IO.puts(@moduledoc)
  end

  # ===========================================================================
  # Output Formatting
  # ===========================================================================

  defp print_verification_report(report, verbose) do
    # Status banner
    status_icon = if report.status == :clean, do: "[OK]", else: "[ALERT]"
    status_color = if report.status == :clean, do: :green, else: :red

    IO.puts(
      colorize("Status: #{status_icon} #{String.upcase(to_string(report.status))}", status_color)
    )

    IO.puts("")

    # Summary
    IO.puts("Summary:")
    IO.puts("  Verified:   #{report.verified_files}")
    IO.puts("  Tampered:   #{report.tampered_files}")
    IO.puts("  Missing:    #{report.missing_files}")
    IO.puts("  New:        #{report.new_files}")
    IO.puts("  Duration:   #{report.duration_ms}ms")
    IO.puts("")

    # Evidence integrity
    evidence_status = if report.evidence_integrity, do: "VERIFIED", else: "COMPROMISED"
    evidence_color = if report.evidence_integrity, do: :green, else: :red
    IO.puts("Evidence Integrity: #{colorize(evidence_status, evidence_color)}")
    IO.puts("")

    # Contract digest
    if report.contract_digest do
      IO.puts("Contract Digest: #{String.slice(report.contract_digest, 0, 16)}...")
    else
      IO.puts(colorize("Contract Digest: NOT FOUND", :yellow))
      IO.puts("Run 'mix aiad.tamper_guard --generate' to create initial digest.")
    end

    IO.puts("")

    # Tampered files
    if report.tampered_files > 0 || report.missing_files > 0 do
      IO.puts(colorize("TAMPERED/MISSING FILES:", :red))
      IO.puts("")

      report.results
      |> Enum.filter(&(&1.status in [:tampered, :missing]))
      |> Enum.each(fn result ->
        critical_tag = if TamperGuard.critical?(result.file), do: " [CRITICAL]", else: ""
        IO.puts("  #{result.file}#{critical_tag}")
        IO.puts("    Status:   #{result.status}")
        IO.puts("    Message:  #{result.message}")
        IO.puts("")
      end)
    end

    # New files
    if report.new_files > 0 && verbose do
      IO.puts(colorize("NEW FILES (not in digest):", :yellow))
      IO.puts("")

      report.results
      |> Enum.filter(&(&1.status == :new))
      |> Enum.each(fn result ->
        IO.puts("  #{result.file}")
      end)

      IO.puts("")
    end

    # Verbose: all verified files
    if verbose && report.verified_files > 0 do
      IO.puts("Verified Files:")
      IO.puts("")

      report.results
      |> Enum.filter(&(&1.status == :verified))
      |> Enum.each(fn result ->
        IO.puts("  [OK] #{result.file}")
      end)

      IO.puts("")
    end
  end

  defp print_file_result(result) do
    status_color =
      case result.status do
        :verified -> :green
        :tampered -> :red
        :missing -> :red
        :new -> :yellow
      end

    IO.puts("Status:  #{colorize(String.upcase(to_string(result.status)), status_color)}")
    IO.puts("Message: #{result.message}")

    if result.expected_hash do
      IO.puts("Expected Hash: #{result.expected_hash}")
    end

    if result.actual_hash do
      IO.puts("Actual Hash:   #{result.actual_hash}")
    end

    if TamperGuard.critical?(result.file) do
      IO.puts("")
      IO.puts(colorize("WARNING: This is a CRITICAL protected file (L3)", :yellow))
    end

    IO.puts("")
  end

  defp determine_exit_code(report) do
    cond do
      !report.evidence_integrity ->
        @exit_codes.evidence_violation

      report.tampered_files > 0 ->
        # Check if any critical files tampered
        critical_tampered =
          report.results
          |> Enum.filter(&(&1.status == :tampered))
          |> Enum.any?(&TamperGuard.critical?(&1.file))

        if critical_tampered do
          @exit_codes.critical_tamper
        else
          @exit_codes.non_critical_tamper
        end

      report.missing_files > 0 ->
        @exit_codes.non_critical_tamper

      is_nil(report.contract_digest) ->
        @exit_codes.digest_mismatch

      true ->
        @exit_codes.success
    end
  end

  defp colorize(text, color) do
    # Simple ANSI color support
    color_code =
      case color do
        :green -> "\e[32m"
        :red -> "\e[31m"
        :yellow -> "\e[33m"
        _ -> ""
      end

    reset = "\e[0m"
    "#{color_code}#{text}#{reset}"
  end
end
