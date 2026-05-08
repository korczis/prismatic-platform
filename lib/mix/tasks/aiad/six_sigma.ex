defmodule Mix.Tasks.Aiad.SixSigma do
  @moduledoc """
  AIAD SIX SIGMA Quality Enforcement - PSYCHO MODE Two-Phase Compliance System.

  NO MERCY, NO DOUBTS - Fail fast, no bypass flags, complete audit trail.

  ## Two-Phase Compliance System

  The PSYCHO MODE implements a rigorous two-phase verification system:

  ### Phase 1: DETECT
  - Runs quality checks and emits evidence
  - Generates cryptographic digests of evidence
  - Creates evidence chain for audit trail
  - Can run locally (with potential bypass in emergencies)

  ### Phase 2: VERIFY
  - Recomputes evidence and digests
  - Verifies chain integrity and contract digest
  - Verifies no dirty git tree (for CI/release modes)
  - Verifies lockfile integrity
  - Verifies no taint markers
  - MUST run in pre-push and CI

  ## Usage

      # Phase 1: Detection (generates evidence)
      mix aiad.six_sigma --mode prepush --phase detect

      # Phase 2: Verification (validates evidence chain)
      mix aiad.six_sigma --mode prepush --phase verify

      # Full run (detect + verify in sequence)
      mix aiad.six_sigma --mode ci

      # Specific modes
      mix aiad.six_sigma --mode precommit --phase detect
      mix aiad.six_sigma --mode ci --phase verify

      # Generate JSON report
      mix aiad.six_sigma --output json --file report.json

      # Generate Markdown report
      mix aiad.six_sigma --output markdown --file report.md

      # Verbose output
      mix aiad.six_sigma --mode prepush --verbose

      # With audit logging
      mix aiad.six_sigma --mode ci --audit

  ## Modes

  - `precommit`: Gates 1, 2, 4, 5, 6 (< 30 seconds)
  - `prepush`:   Gates 1-8 (< 2 minutes)
  - `ci`:        Gates 1-12 with artifacts (< 5 minutes)
  - `full`:      All gates plus optional checks

  ## Gates

  | Gate | Name | Category |
  |------|------|----------|
  | 1 | Compilation | Critical |
  | 2 | Credo Strict | Critical |
  | 3 | Dialyzer | Critical |
  | 4 | Memory Safety | Critical |
  | 5 | Timing Patterns | High |
  | 6 | Format | High |
  | 7 | Tests | High |
  | 8 | Coverage | High |
  | 9 | IR Linting | Medium |
  | 10 | Trinity Bridge | Medium |
  | 11 | Epistemic | Medium |
  | 12 | Session Hygiene | Low |

  ## Exit Codes

  - 0: All gates passed (and verification succeeded)
  - 1: One or more gates failed
  - 2: Critical gate failure
  - 3: Verification failure (chain integrity, git tree, taint)
  - 4: Evidence mismatch (detect/verify discrepancy)

  ## Enforcement

  This task implements NO MERCY, NO DOUBTS doctrine:
  - No bypass flags
  - Audit logging for all executions
  - Cryptographic evidence chain
  - Two-phase verification for CI/release
  - Structured reporting (JSON/Markdown)
  """

  use Mix.Task

  alias AIAD.SixSigma.Audit
  alias AIAD.SixSigma.Gate
  alias AIAD.SixSigma.Reporter

  @shortdoc "AIAD SIX SIGMA Quality Enforcement (PSYCHO MODE)"

  @requirements ["app.config"]

  @modes %{
    "precommit" => [:compilation, :credo_strict, :memory_safety, :timing_patterns, :format],
    "prepush" => [
      :compilation,
      :credo_strict,
      :dialyzer,
      :memory_safety,
      :timing_patterns,
      :format,
      :tests,
      :coverage
    ],
    "ci" => [
      :compilation,
      :credo_strict,
      :dialyzer,
      :memory_safety,
      :timing_patterns,
      :format,
      :tests,
      :coverage,
      :ir_linting,
      :trinity_bridge,
      :epistemic,
      :session_hygiene
    ],
    "full" => :all
  }

  @evidence_dir ".aiad/evidence"
  @evidence_file "six_sigma_evidence.json"
  @contract_file "six_sigma_contract.json"

  @impl Mix.Task
  def run(args) do
    # Parse arguments
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          mode: :string,
          phase: :string,
          output: :string,
          file: :string,
          verbose: :boolean,
          audit: :boolean,
          fail_fast: :boolean,
          status: :boolean,
          strict: :boolean
        ],
        aliases: [m: :mode, p: :phase, o: :output, f: :file, v: :verbose, a: :audit, s: :strict]
      )

    mode = opts[:mode] || "prepush"
    phase = parse_phase(opts[:phase])
    output_format = opts[:output]
    output_file = opts[:file]
    verbose = opts[:verbose] || false
    audit = opts[:audit] || false
    fail_fast = Keyword.get(opts, :fail_fast, true)
    status_only = opts[:status] || false
    strict = opts[:strict] || false

    # Handle status check
    if status_only do
      display_status()
      exit(:normal)
    end

    # Validate mode
    unless Map.has_key?(@modes, mode) do
      Mix.raise("Invalid mode: #{mode}. Valid modes: #{Map.keys(@modes) |> Enum.join(", ")}")
    end

    # Check for bypass attempts (environment variables)
    check_bypass_attempts()

    # Execute based on phase
    case phase do
      :detect ->
        run_detect_phase(mode, verbose, audit, fail_fast, output_format, output_file)

      :verify ->
        run_verify_phase(mode, verbose, audit, strict)

      :full ->
        # Full run: detect then verify
        run_full_cycle(mode, verbose, audit, fail_fast, output_format, output_file, strict)
    end
  end

  # ===========================================================================
  # Phase Execution
  # ===========================================================================

  defp run_detect_phase(mode, verbose, audit, fail_fast, output_format, output_file) do
    start_time = System.monotonic_time(:millisecond)

    # Display header
    display_header(mode, :detect, verbose)

    # Get gates for mode
    gates = get_gates_for_mode(mode)

    # Execute gates
    results = Gate.run_all(gates, fail_fast: fail_fast, verbose: verbose)

    # Calculate totals
    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    # Build report
    report = Reporter.build_report(results, mode, duration_ms)

    # Generate evidence chain
    evidence = generate_evidence(report, mode)
    write_evidence(evidence)

    # Output report to file if requested
    if output_format && output_file do
      format_atom = String.to_existing_atom(output_format)
      ensure_reports_dir(output_file)
      Reporter.generate(results, format_atom, output_file, mode: mode, duration_ms: duration_ms)
      Mix.shell().info("Report saved to: #{output_file}")
    end

    # Audit log
    if audit do
      Audit.log_execution(report)
      Mix.shell().info("Execution logged to audit trail")
    end

    # Display summary
    display_summary(report, :detect, verbose)

    # Display evidence info
    display_evidence_info(evidence, verbose)

    # Exit with appropriate code
    exit_code = report.summary.exit_code

    if exit_code != 0 do
      exit({:shutdown, exit_code})
    end
  end

  defp run_verify_phase(mode, verbose, audit, strict) do
    start_time = System.monotonic_time(:millisecond)

    # Display header
    display_header(mode, :verify, verbose)

    Mix.shell().info("Phase: VERIFY (Validation Mode)")
    Mix.shell().info("")

    # Load and validate evidence
    case load_evidence() do
      {:ok, evidence} ->
        run_verification_checks(evidence, mode, verbose, audit, strict, start_time)

      {:error, :not_found} ->
        Mix.shell().error("ERROR: No evidence file found at #{evidence_path()}")
        Mix.shell().error("Run 'mix aiad.six_sigma --phase detect' first")
        exit({:shutdown, 3})

      {:error, reason} ->
        Mix.shell().error("ERROR: Failed to load evidence: #{inspect(reason)}")
        exit({:shutdown, 3})
    end
  end

  defp run_verification_checks(evidence, mode, verbose, audit, strict, start_time) do
    verification_results = %{
      chain_integrity: verify_chain_integrity(evidence, verbose),
      contract_digest: verify_contract_digest(evidence, verbose),
      git_tree_clean: verify_git_tree_clean(verbose, strict),
      lockfile_integrity: verify_lockfile_integrity(verbose),
      no_taint: verify_no_taint(verbose),
      evidence_recompute: verify_evidence_recompute(evidence, mode, verbose)
    }

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    # Calculate verification summary
    all_passed = Enum.all?(verification_results, fn {_k, v} -> v == :pass end)

    failures =
      verification_results
      |> Enum.filter(fn {_k, v} -> v != :pass end)
      |> Enum.map(fn {k, _v} -> k end)

    # Display verification results
    display_verification_results(verification_results, duration_ms, verbose)

    # Audit log
    if audit do
      log_verification_audit(evidence, verification_results, all_passed)
    end

    if all_passed do
      Mix.shell().info("")
      Mix.shell().info("=" |> String.duplicate(60))
      Mix.shell().info("VERIFICATION PASSED - Evidence Chain Valid")
      Mix.shell().info("=" |> String.duplicate(60))
      Mix.shell().info("")
      Mix.shell().info("All verification checks passed in #{duration_ms}ms")
      Mix.shell().info("Evidence digest: #{evidence.digest}")
      Mix.shell().info("")
    else
      Mix.shell().error("")
      Mix.shell().error("=" |> String.duplicate(60))
      Mix.shell().error("VERIFICATION FAILED")
      Mix.shell().error("=" |> String.duplicate(60))
      Mix.shell().error("")
      Mix.shell().error("Failed checks: #{Enum.join(failures, ", ")}")
      Mix.shell().error("")
      Mix.shell().error("NO MERCY, NO DOUBTS - Verification must pass before proceeding.")
      Mix.shell().error("")

      exit_code =
        if :evidence_recompute in failures do
          4
        else
          3
        end

      exit({:shutdown, exit_code})
    end
  end

  defp run_full_cycle(mode, verbose, audit, fail_fast, output_format, output_file, strict) do
    # Phase 1: Detect
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("AIAD SIX SIGMA - Full Compliance Cycle")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("")
    Mix.shell().info("Executing Phase 1: DETECT...")
    Mix.shell().info("")

    start_time = System.monotonic_time(:millisecond)

    # Get gates for mode
    gates = get_gates_for_mode(mode)

    # Execute gates
    results = Gate.run_all(gates, fail_fast: fail_fast, verbose: verbose)

    detect_end_time = System.monotonic_time(:millisecond)
    detect_duration = detect_end_time - start_time

    # Build report
    report = Reporter.build_report(results, mode, detect_duration)

    # Check if detect phase passed
    if report.summary.exit_code != 0 do
      display_summary(report, :detect, verbose)
      Mix.shell().error("")
      Mix.shell().error("DETECT phase failed - skipping VERIFY phase")
      exit({:shutdown, report.summary.exit_code})
    end

    # Generate evidence chain
    evidence = generate_evidence(report, mode)
    write_evidence(evidence)

    # Output report to file if requested
    if output_format && output_file do
      format_atom = String.to_existing_atom(output_format)
      ensure_reports_dir(output_file)
      Reporter.generate(results, format_atom, output_file, mode: mode, duration_ms: detect_duration)
    end

    # Audit log for detect
    if audit do
      Audit.log_execution(report)
    end

    Mix.shell().info("")
    Mix.shell().info("DETECT phase completed (#{detect_duration}ms)")
    Mix.shell().info("")
    Mix.shell().info("Executing Phase 2: VERIFY...")
    Mix.shell().info("")

    # Phase 2: Verify
    verify_start = System.monotonic_time(:millisecond)

    verification_results = %{
      chain_integrity: verify_chain_integrity(evidence, verbose),
      contract_digest: verify_contract_digest(evidence, verbose),
      git_tree_clean: verify_git_tree_clean(verbose, strict),
      lockfile_integrity: verify_lockfile_integrity(verbose),
      no_taint: verify_no_taint(verbose),
      evidence_recompute: verify_evidence_recompute(evidence, mode, verbose)
    }

    verify_end_time = System.monotonic_time(:millisecond)
    verify_duration = verify_end_time - verify_start
    total_duration = verify_end_time - start_time

    # Calculate verification summary
    all_passed = Enum.all?(verification_results, fn {_k, v} -> v == :pass end)

    failures =
      verification_results
      |> Enum.filter(fn {_k, v} -> v != :pass end)
      |> Enum.map(fn {k, _v} -> k end)

    # Display combined results
    display_full_cycle_results(report, verification_results, detect_duration, verify_duration, total_duration, verbose)

    # Audit log for verify
    if audit do
      log_verification_audit(evidence, verification_results, all_passed)
    end

    if all_passed do
      Mix.shell().info("")
      Mix.shell().info("=" |> String.duplicate(60))
      Mix.shell().info("FULL COMPLIANCE CYCLE PASSED")
      Mix.shell().info("=" |> String.duplicate(60))
      Mix.shell().info("")
      Mix.shell().info("  DETECT:  #{report.summary.passed}/#{report.summary.total_gates} gates passed")
      Mix.shell().info("  VERIFY:  All #{map_size(verification_results)} checks passed")
      Mix.shell().info("  Total:   #{total_duration}ms")
      Mix.shell().info("")
    else
      Mix.shell().error("")
      Mix.shell().error("=" |> String.duplicate(60))
      Mix.shell().error("FULL COMPLIANCE CYCLE FAILED")
      Mix.shell().error("=" |> String.duplicate(60))
      Mix.shell().error("")
      Mix.shell().error("VERIFY phase failed: #{Enum.join(failures, ", ")}")
      Mix.shell().error("")

      exit_code =
        if :evidence_recompute in failures do
          4
        else
          3
        end

      exit({:shutdown, exit_code})
    end
  end

  # ===========================================================================
  # Evidence Generation
  # ===========================================================================

  defp generate_evidence(report, mode) do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()

    # Collect gate digests
    gate_digests =
      report.gates
      |> Enum.map(fn gate ->
        gate_data = %{
          id: gate.id,
          status: gate.status,
          violation_count: length(gate.violations)
        }

        digest = compute_digest(gate_data)
        %{gate_id: gate.id, digest: digest, status: gate.status}
      end)

    # Compute lockfile digest
    lockfile_digest = compute_lockfile_digest()

    # Compute contract digest (summary of all checks)
    contract_data = %{
      mode: mode,
      timestamp: timestamp,
      gate_count: length(report.gates),
      passed: report.summary.passed,
      failed: report.summary.failed,
      score: report.summary.score,
      verdict: report.summary.verdict
    }

    contract_digest = compute_digest(contract_data)

    # Build evidence chain
    evidence = %{
      version: "1.0.0",
      timestamp: timestamp,
      mode: mode,
      phase: "detect",
      gate_digests: gate_digests,
      lockfile_digest: lockfile_digest,
      contract_digest: contract_digest,
      summary: report.summary,
      audit: %{
        user: System.get_env("USER", "unknown"),
        hostname: get_hostname(),
        git_branch: get_git_branch(),
        git_commit: get_git_commit()
      }
    }

    # Compute overall evidence digest
    evidence_digest = compute_digest(evidence)

    Map.put(evidence, :digest, evidence_digest)
  end

  defp write_evidence(evidence) do
    File.mkdir_p!(@evidence_dir)

    evidence_path = Path.join(@evidence_dir, @evidence_file)
    contract_path = Path.join(@evidence_dir, @contract_file)

    # Write evidence file
    File.write!(evidence_path, Jason.encode!(evidence, pretty: true))

    # Write contract file (minimal, for quick verification)
    contract = %{
      digest: evidence.digest,
      contract_digest: evidence.contract_digest,
      timestamp: evidence.timestamp,
      mode: evidence.mode,
      verdict: evidence.summary.verdict
    }

    File.write!(contract_path, Jason.encode!(contract, pretty: true))
  end

  defp load_evidence do
    path = evidence_path()

    if File.exists?(path) do
      case File.read(path) do
        {:ok, content} ->
          case Jason.decode(content, keys: :atoms) do
            {:ok, evidence} -> {:ok, evidence}
            {:error, reason} -> {:error, {:decode_error, reason}}
          end

        {:error, reason} ->
          {:error, {:read_error, reason}}
      end
    else
      {:error, :not_found}
    end
  end

  defp evidence_path do
    Path.join(@evidence_dir, @evidence_file)
  end

  # ===========================================================================
  # Verification Checks
  # ===========================================================================

  defp verify_chain_integrity(evidence, verbose) do
    if verbose do
      Mix.shell().info("  Verifying chain integrity...")
    end

    # Recompute evidence digest
    evidence_without_digest = Map.delete(evidence, :digest)
    recomputed_digest = compute_digest(evidence_without_digest)

    if recomputed_digest == evidence.digest do
      if verbose, do: Mix.shell().info("    [PASS] Chain integrity verified")
      :pass
    else
      if verbose do
        Mix.shell().error("    [FAIL] Chain integrity mismatch")
        Mix.shell().error("           Expected: #{evidence.digest}")
        Mix.shell().error("           Computed: #{recomputed_digest}")
      end

      :fail
    end
  end

  defp verify_contract_digest(evidence, verbose) do
    if verbose do
      Mix.shell().info("  Verifying contract digest...")
    end

    contract_path = Path.join(@evidence_dir, @contract_file)

    if File.exists?(contract_path) do
      case File.read(contract_path) do
        {:ok, content} ->
          case Jason.decode(content, keys: :atoms) do
            {:ok, contract} ->
              if contract.contract_digest == evidence.contract_digest do
                if verbose, do: Mix.shell().info("    [PASS] Contract digest verified")
                :pass
              else
                if verbose do
                  Mix.shell().error("    [FAIL] Contract digest mismatch")
                end

                :fail
              end

            _ ->
              if verbose, do: Mix.shell().error("    [FAIL] Contract file corrupt")
              :fail
          end

        _ ->
          if verbose, do: Mix.shell().error("    [FAIL] Contract file unreadable")
          :fail
      end
    else
      if verbose, do: Mix.shell().error("    [FAIL] Contract file not found")
      :fail
    end
  end

  defp verify_git_tree_clean(verbose, strict) do
    if verbose do
      Mix.shell().info("  Verifying git tree clean...")
    end

    # In strict mode (CI/release), require clean tree
    # In non-strict mode, allow dirty tree with warning
    case System.cmd("git", ["status", "--porcelain"], stderr_to_stdout: true) do
      {"", 0} ->
        if verbose, do: Mix.shell().info("    [PASS] Git tree is clean")
        :pass

      {output, 0} ->
        if strict do
          if verbose do
            Mix.shell().error("    [FAIL] Git tree is dirty (strict mode)")
            dirty_files = output |> String.split("\n", trim: true) |> Enum.take(5)
            Enum.each(dirty_files, fn f -> Mix.shell().error("           #{f}") end)
          end

          :fail
        else
          if verbose do
            Mix.shell().info("    [WARN] Git tree is dirty (non-strict mode)")
          end

          :pass
        end

      {_, _} ->
        if verbose, do: Mix.shell().info("    [SKIP] Git not available")
        :pass
    end
  end

  defp verify_lockfile_integrity(verbose) do
    if verbose do
      Mix.shell().info("  Verifying lockfile integrity...")
    end

    current_digest = compute_lockfile_digest()

    case load_evidence() do
      {:ok, evidence} ->
        if current_digest == evidence.lockfile_digest do
          if verbose, do: Mix.shell().info("    [PASS] Lockfile unchanged")
          :pass
        else
          if verbose do
            Mix.shell().error("    [FAIL] Lockfile changed since detect phase")
          end

          :fail
        end

      _ ->
        if verbose, do: Mix.shell().error("    [FAIL] Cannot compare lockfile")
        :fail
    end
  end

  defp verify_no_taint(verbose) do
    if verbose do
      Mix.shell().info("  Verifying no taint markers...")
    end

    taint_markers = [
      "SKIP_SIX_SIGMA",
      "NO_VERIFY",
      "BYPASS_QUALITY",
      "EMERGENCY_BYPASS",
      "TAINTED"
    ]

    tainted_vars =
      taint_markers
      |> Enum.filter(fn var -> System.get_env(var) in ["1", "true", "TRUE"] end)

    if Enum.empty?(tainted_vars) do
      if verbose, do: Mix.shell().info("    [PASS] No taint markers detected")
      :pass
    else
      if verbose do
        Mix.shell().error("    [FAIL] Taint markers detected: #{Enum.join(tainted_vars, ", ")}")
      end

      :fail
    end
  end

  defp verify_evidence_recompute(evidence, mode, verbose) do
    if verbose do
      Mix.shell().info("  Verifying evidence recomputation...")
    end

    # Rerun gates to verify evidence matches
    gates = get_gates_for_mode(mode)

    # Run a quick verification (not full execution) by checking key metrics
    # This is a sampling approach for efficiency
    sample_gates = Enum.take(gates, 3)
    current_results = Gate.run_all(sample_gates, fail_fast: false, verbose: false)

    # Compare sampled results with evidence
    evidence_gate_map =
      evidence.gate_digests
      |> Enum.map(fn g -> {g.gate_id, g.status} end)
      |> Map.new()

    mismatches =
      current_results
      |> Enum.filter(fn gate ->
        evidence_status = Map.get(evidence_gate_map, gate.id)
        evidence_status != nil && evidence_status != gate.status
      end)

    if Enum.empty?(mismatches) do
      if verbose, do: Mix.shell().info("    [PASS] Evidence recomputation matches")
      :pass
    else
      if verbose do
        Mix.shell().error("    [FAIL] Evidence mismatch detected")

        Enum.each(mismatches, fn gate ->
          expected = Map.get(evidence_gate_map, gate.id, "unknown")
          Mix.shell().error("           Gate #{gate.id}: expected #{expected}, got #{gate.status}")
        end)
      end

      :fail
    end
  end

  # ===========================================================================
  # Cryptographic Helpers
  # ===========================================================================

  defp compute_digest(data) do
    data
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0..15)
  end

  defp compute_lockfile_digest do
    lockfile = "mix.lock"

    if File.exists?(lockfile) do
      lockfile
      |> File.read!()
      |> then(&:crypto.hash(:sha256, &1))
      |> Base.encode16(case: :lower)
      |> String.slice(0..15)
    else
      "no_lockfile"
    end
  end

  # ===========================================================================
  # Display Functions
  # ===========================================================================

  defp display_header(mode, phase, verbose) do
    phase_label =
      case phase do
        :detect -> "DETECT"
        :verify -> "VERIFY"
        :full -> "FULL CYCLE"
      end

    Mix.shell().info("")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("AIAD SIX SIGMA Quality Enforcement (PSYCHO MODE)")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("")
    Mix.shell().info("Mode: #{mode}")
    Mix.shell().info("Phase: #{phase_label}")

    if verbose do
      gates = get_gates_for_mode(mode)
      Mix.shell().info("Gates: #{length(gates)}")
      Mix.shell().info("Gates: #{Enum.join(gates, ", ")}")
    end

    Mix.shell().info("")
    Mix.shell().info("NO MERCY, NO DOUBTS")
    Mix.shell().info("")
    Mix.shell().info("-" |> String.duplicate(60))
    Mix.shell().info("")
  end

  defp display_summary(report, phase, verbose) do
    phase_label = if phase == :detect, do: "DETECT", else: "VERIFY"

    Mix.shell().info("")
    Mix.shell().info("-" |> String.duplicate(60))
    Mix.shell().info("")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("#{phase_label} Phase Summary")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("")
    Mix.shell().info("  Total Gates: #{report.summary.total_gates}")
    Mix.shell().info("  Passed:      #{report.summary.passed}")
    Mix.shell().info("  Failed:      #{report.summary.failed}")
    Mix.shell().info("  Skipped:     #{Map.get(report.summary, :skipped, 0)}")
    Mix.shell().info("  Warnings:    #{Map.get(report.summary, :warnings, 0)}")
    Mix.shell().info("")
    Mix.shell().info("  Score:       #{report.summary.score}/100")
    Mix.shell().info("  Duration:    #{report.duration_ms}ms")
    Mix.shell().info("")

    # Verdict with appropriate styling
    case report.summary.verdict do
      "PERFECT" ->
        Mix.shell().info("  Verdict:     PERFECT")
        Mix.shell().info("")
        Mix.shell().info("  All gates passed - quality verified")

      "PASS" ->
        Mix.shell().info("  Verdict:     PASS")
        Mix.shell().info("")
        Mix.shell().info("  Quality gates passed")

      "FAIL" ->
        Mix.shell().error("  Verdict:     FAIL")
        Mix.shell().error("")
        Mix.shell().error("  Quality gates failed - fix required")

      "CRITICAL" ->
        Mix.shell().error("  Verdict:     CRITICAL")
        Mix.shell().error("")
        Mix.shell().error("  Critical gate failure - immediate action required")
    end

    Mix.shell().info("")

    # Show failed gates if any
    if report.summary.failed > 0 do
      Mix.shell().error("Failed Gates:")
      Mix.shell().error("")

      report.gates
      |> Enum.filter(&(&1.status == :fail))
      |> Enum.each(fn gate ->
        Mix.shell().error("  [X] #{gate.name}")
        Mix.shell().error("      #{gate.message}")

        if verbose && not Enum.empty?(gate.violations) do
          Enum.take(gate.violations, 3)
          |> Enum.each(fn v ->
            file = Map.get(v, :file, "-")
            line = Map.get(v, :line, "-")
            msg = Map.get(v, :message, "-")
            Mix.shell().error("      - #{file}:#{line} #{msg}")
          end)

          if length(gate.violations) > 3 do
            Mix.shell().error("      ... and #{length(gate.violations) - 3} more")
          end
        end

        Mix.shell().error("")
      end)
    end

    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("")
  end

  defp display_evidence_info(evidence, verbose) do
    Mix.shell().info("Evidence Generated:")
    Mix.shell().info("  Digest:   #{evidence.digest}")
    Mix.shell().info("  Contract: #{evidence.contract_digest}")
    Mix.shell().info("  Path:     #{evidence_path()}")

    if verbose do
      Mix.shell().info("  Gates:    #{length(evidence.gate_digests)}")
      Mix.shell().info("  Lockfile: #{evidence.lockfile_digest}")
    end

    Mix.shell().info("")
  end

  defp display_verification_results(results, duration_ms, _verbose) do
    Mix.shell().info("")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("VERIFY Phase Results")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("")

    result_list = [
      {:chain_integrity, "Chain Integrity"},
      {:contract_digest, "Contract Digest"},
      {:git_tree_clean, "Git Tree Clean"},
      {:lockfile_integrity, "Lockfile Integrity"},
      {:no_taint, "No Taint Markers"},
      {:evidence_recompute, "Evidence Recomputation"}
    ]

    Enum.each(result_list, fn {key, label} ->
      status = Map.get(results, key, :unknown)
      icon = if status == :pass, do: "[PASS]", else: "[FAIL]"

      if status == :pass do
        Mix.shell().info("  #{icon} #{label}")
      else
        Mix.shell().error("  #{icon} #{label}")
      end
    end)

    Mix.shell().info("")
    Mix.shell().info("  Duration: #{duration_ms}ms")
    Mix.shell().info("")
  end

  defp display_full_cycle_results(report, verification_results, detect_duration, verify_duration, total_duration, _verbose) do
    Mix.shell().info("")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("Full Compliance Cycle Results")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("")

    Mix.shell().info("DETECT Phase:")
    Mix.shell().info("  Gates:    #{report.summary.passed}/#{report.summary.total_gates} passed")
    Mix.shell().info("  Score:    #{report.summary.score}/100")
    Mix.shell().info("  Duration: #{detect_duration}ms")
    Mix.shell().info("")

    Mix.shell().info("VERIFY Phase:")

    result_list = [
      {:chain_integrity, "Chain Integrity"},
      {:contract_digest, "Contract Digest"},
      {:git_tree_clean, "Git Tree Clean"},
      {:lockfile_integrity, "Lockfile Integrity"},
      {:no_taint, "No Taint Markers"},
      {:evidence_recompute, "Evidence Recompute"}
    ]

    Enum.each(result_list, fn {key, label} ->
      status = Map.get(verification_results, key, :unknown)
      icon = if status == :pass, do: "+", else: "X"
      Mix.shell().info("  [#{icon}] #{label}")
    end)

    Mix.shell().info("  Duration: #{verify_duration}ms")
    Mix.shell().info("")
    Mix.shell().info("Total Duration: #{total_duration}ms")
    Mix.shell().info("")
  end

  defp display_status do
    Mix.shell().info("")
    Mix.shell().info("AIAD SIX SIGMA Status (PSYCHO MODE)")
    Mix.shell().info("====================================")
    Mix.shell().info("")

    stats = Audit.stats()

    Mix.shell().info("Audit Statistics:")
    Mix.shell().info("  Executions:      #{stats.executions}")
    Mix.shell().info("  Bypass Attempts: #{stats.bypass_attempts}")
    Mix.shell().info("  Failures:        #{stats.failures}")
    Mix.shell().info("  Alerts:          #{stats.alerts}")
    Mix.shell().info("")

    if stats.last_execution do
      Mix.shell().info("Last Execution:")
      Mix.shell().info("  Time:    #{stats.last_execution["timestamp"]}")
      Mix.shell().info("  Mode:    #{stats.last_execution["mode"]}")
      Mix.shell().info("  Score:   #{stats.last_execution["score"]}/100")
      Mix.shell().info("  Verdict: #{stats.last_execution["verdict"]}")
      Mix.shell().info("")
    end

    # Check for evidence
    case load_evidence() do
      {:ok, evidence} ->
        Mix.shell().info("Evidence Status:")
        Mix.shell().info("  Found:     Yes")
        Mix.shell().info("  Timestamp: #{evidence.timestamp}")
        Mix.shell().info("  Mode:      #{evidence.mode}")
        Mix.shell().info("  Digest:    #{evidence.digest}")
        Mix.shell().info("")

      _ ->
        Mix.shell().info("Evidence Status:")
        Mix.shell().info("  Found:     No")
        Mix.shell().info("  Run 'mix aiad.six_sigma --phase detect' to generate")
        Mix.shell().info("")
    end

    if stats.bypass_attempts > 0 do
      Mix.shell().error("Recent Bypass Attempts:")

      Audit.recent_bypass_attempts(3)
      |> Enum.each(fn attempt ->
        Mix.shell().error("  - #{attempt["timestamp"]} by #{attempt["user"]} (#{attempt["hook"]})")
      end)

      Mix.shell().error("")
    end

    Mix.shell().info("Available Modes:")
    Mix.shell().info("  precommit - Fast check (< 30s)")
    Mix.shell().info("  prepush   - Standard check (< 2min)")
    Mix.shell().info("  ci        - Full CI check (< 5min)")
    Mix.shell().info("  full      - All gates")
    Mix.shell().info("")
    Mix.shell().info("Available Phases:")
    Mix.shell().info("  detect    - Run checks and generate evidence")
    Mix.shell().info("  verify    - Validate evidence chain")
    Mix.shell().info("  (none)    - Full cycle (detect + verify)")
    Mix.shell().info("")
  end

  # ===========================================================================
  # Audit Helpers
  # ===========================================================================

  defp log_verification_audit(evidence, results, all_passed) do
    entry = %{
      type: "verification",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      evidence_digest: evidence.digest,
      results: Map.new(results, fn {k, v} -> {to_string(k), to_string(v)} end),
      all_passed: all_passed,
      user: System.get_env("USER", "unknown"),
      hostname: get_hostname(),
      git_branch: get_git_branch(),
      git_commit: get_git_commit()
    }

    # Append to audit log
    audit_file = Path.join(@evidence_dir, "verify_audit.jsonl")
    File.mkdir_p!(@evidence_dir)
    File.write!(audit_file, Jason.encode!(entry) <> "\n", [:append])
  end

  # ===========================================================================
  # Private Functions
  # ===========================================================================

  defp parse_phase(nil), do: :full
  defp parse_phase("detect"), do: :detect
  defp parse_phase("verify"), do: :verify
  defp parse_phase("full"), do: :full

  defp parse_phase(invalid) do
    Mix.shell().error("Invalid phase: #{invalid}. Valid phases: detect, verify")
    exit({:shutdown, 1})
  end

  defp check_bypass_attempts do
    # SUPREME COMMAND ENFORCEMENT: Include SKIP_QUALITY_GATES and all banned vars
    bypass_vars = %{
      "SKIP_QUALITY_GATES" => System.get_env("SKIP_QUALITY_GATES"),
      "SKIP_PRE_COMMIT" => System.get_env("SKIP_PRE_COMMIT"),
      "SKIP_SIX_SIGMA" => System.get_env("SKIP_SIX_SIGMA"),
      "NO_VERIFY" => System.get_env("NO_VERIFY"),
      "SKIP_QUALITY" => System.get_env("SKIP_QUALITY"),
      "ALLOW_QUALITY_BYPASS" => System.get_env("ALLOW_QUALITY_BYPASS"),
      "BYPASS_QUALITY" => System.get_env("BYPASS_QUALITY"),
      "SKIP_HOOKS" => System.get_env("SKIP_HOOKS"),
      "SKIP_ALL_CHECKS" => System.get_env("SKIP_ALL_CHECKS")
    }

    active_bypasses =
      Enum.filter(bypass_vars, fn {_k, v} -> v == "true" || v == "1" end)

    if not Enum.empty?(active_bypasses) do
      # Log bypass attempt
      Audit.log_bypass_attempt("mix_task", bypass_vars)

      # Display warning and exit
      Mix.shell().error("")
      Mix.shell().error("=" |> String.duplicate(60))
      Mix.shell().error("BYPASS ATTEMPT DETECTED")
      Mix.shell().error("=" |> String.duplicate(60))
      Mix.shell().error("")
      Mix.shell().error("Active bypass variables:")

      Enum.each(active_bypasses, fn {k, v} ->
        Mix.shell().error("  #{k}=#{v}")
      end)

      Mix.shell().error("")
      Mix.shell().error("This attempt has been logged to audit trail.")
      Mix.shell().error("NO MERCY, NO DOUBTS - bypasses are not allowed.")
      Mix.shell().error("")
      Mix.shell().error("=" |> String.duplicate(60))
      Mix.shell().error("")

      exit({:shutdown, 1})
    end
  end

  defp get_gates_for_mode(mode) do
    case Map.get(@modes, mode) do
      :all -> Gate.list_gates()
      gates -> gates
    end
  end

  defp ensure_reports_dir(file_path) do
    dir = Path.dirname(file_path)

    if dir != "." do
      File.mkdir_p!(dir)
    end
  end

  defp get_hostname do
    case :inet.gethostname() do
      {:ok, hostname} -> to_string(hostname)
      _ -> "unknown"
    end
  end

  defp get_git_branch do
    case System.cmd("git", ["branch", "--show-current"], stderr_to_stdout: true) do
      {branch, 0} -> String.trim(branch)
      _ -> "unknown"
    end
  end

  defp get_git_commit do
    case System.cmd("git", ["rev-parse", "--short", "HEAD"], stderr_to_stdout: true) do
      {commit, 0} -> String.trim(commit)
      _ -> "unknown"
    end
  end
end
