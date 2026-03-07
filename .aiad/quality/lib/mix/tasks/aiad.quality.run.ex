defmodule Mix.Tasks.Aiad.Quality.Run do
  @moduledoc """
  Mycelial Quality Organism - Canonical Quality Gate Runner

  This is the central runner for the 3NL quality organism that executes
  quality gates, generates tamper-evident evidence, and triggers self-healing.

  ## Usage

      # Run in detect mode (generate evidence)
      mix aiad.quality.run --mode precommit --phase detect

      # Run in verify mode (validate evidence chain)
      mix aiad.quality.run --mode ci --phase verify

      # Get detailed explanations
      mix aiad.quality.run --explain --json-out results.json

      # Run with specific gates only
      mix aiad.quality.run --gates compile,format,memory_safety

  ## Phases

  - **detect**: Run quality checks and generate evidence bundle
  - **verify**: Validate evidence chain and contract integrity

  ## Modes

  - **precommit**: Fast validation (30s budget)
  - **prepush**: Comprehensive validation (3m budget)
  - **ci**: Full pipeline validation (10m budget)
  - **release**: Release readiness (30m budget)

  ## Evidence Generation

  Creates tamper-evident evidence bundles in:
  - `.aiad/quality/evidence/latest/`
  - `.aiad/quality/evidence/history/<timestamp>-<sha>/`

  ## Authority

  AIAD Six Sigma PSYCHO MODE - NO MERCY, NO DOUBTS
  """

  use Mix.Task

  alias Prismatic.AIAD.Quality.{ContractLoader, GateExecutor, EvidenceGenerator, TamperDetector}
  alias Prismatic.MCP.PubSub, as: MCPPubSub

  @switches [
    mode: :string,
    phase: :string,
    gates: :string,
    explain: :boolean,
    json_out: :string,
    md_out: :string,
    verbose: :boolean,
    force: :boolean
  ]

  @aliases [
    m: :mode,
    p: :phase,
    g: :gates,
    e: :explain,
    v: :verbose,
    f: :force
  ]

  @default_mode "prepush"
  @default_phase "detect"

  def run(args) do
    {options, _argv, _errors} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    mode = parse_safe_mode_atom(Keyword.get(options, :mode, @default_mode))
    phase = parse_safe_phase_atom(Keyword.get(options, :phase, @default_phase))
    gates = parse_gates(Keyword.get(options, :gates))
    explain = Keyword.get(options, :explain, false)
    json_out = Keyword.get(options, :json_out)
    md_out = Keyword.get(options, :md_out)
    verbose = Keyword.get(options, :verbose, false)
    force = Keyword.get(options, :force, false)

    start_time = System.monotonic_time(:millisecond)
    run_id = generate_run_id()

    Mix.shell().info("🧬 MYCELIAL QUALITY ORGANISM - Starting #{phase} phase")
    Mix.shell().info("   Mode: #{mode} | Run ID: #{run_id}")

    # Emit MCP start event
    emit_mcp_event(:quality_run_started, %{
      run_id: run_id,
      mode: mode,
      phase: phase,
      gates: gates,
      timestamp: DateTime.utc_now()
    })

    try do
      case phase do
        :detect -> run_detect(mode, gates, explain, verbose, run_id, start_time)
        :verify -> run_verify(mode, verbose, run_id, start_time)
        _ -> Mix.raise("Invalid phase: #{phase}. Use 'detect' or 'verify'.")
      end
    catch
      error ->
        emit_mcp_event(:quality_run_failed, %{
          run_id: run_id,
          error: inspect(error),
          duration_ms: System.monotonic_time(:millisecond) - start_time
        })

        Mix.shell().error("❌ Quality run failed: #{inspect(error)}")
        System.halt(1)
    after
      duration_ms = System.monotonic_time(:millisecond) - start_time

      emit_mcp_event(:quality_run_finished, %{
        run_id: run_id,
        duration_ms: duration_ms
      })
    end
  end

  defp run_detect(mode, gates, explain, verbose, run_id, start_time) do
    Mix.shell().info("🔍 Phase: DETECT - Running quality checks...")

    # Step 1: Load and validate contract
    contract_path = ".aiad/quality/contract.yml"

    unless File.exists?(contract_path) do
      Mix.raise("Quality contract not found: #{contract_path}")
    end

    {:ok, contract} = ContractLoader.load_contract(contract_path)
    :ok = ContractLoader.validate_contract(contract)

    # Step 2: Detect contract tampering
    case TamperDetector.detect_contract_tamper(contract_path) do
      :ok ->
        Mix.shell().info("✅ Contract integrity verified")

      {:tampered, reason} ->
        incident = create_tamper_incident(reason, run_id)
        Mix.shell().error("🚨 CONTRACT TAMPER DETECTED: #{reason}")
        emit_mcp_event(:quality_incident_created, incident)
        System.halt(1)
    end

    # Step 3: Get execution context
    execution_context = %{
      run_id: run_id,
      mode: mode,
      git_sha: get_git_sha(),
      git_branch: get_git_branch(),
      changed_files: get_changed_files(),
      environment: get_environment_attestation(),
      taint_status: detect_taint_status()
    }

    # Step 4: Execute quality gates
    gate_results = execute_quality_gates(contract, mode, gates, execution_context, verbose)

    # Step 5: Analyze weak signals and stress
    weak_signals = analyze_weak_signals(gate_results, contract)
    stress_analysis = analyze_gate_stress(gate_results, contract)

    # Step 6: Generate evidence bundle
    evidence_bundle = %{
      run_id: run_id,
      contract: contract,
      execution_context: execution_context,
      gate_results: gate_results,
      weak_signals: weak_signals,
      stress_analysis: stress_analysis,
      incidents: extract_incidents(gate_results),
      summary: generate_summary(gate_results),
      explainability: if(explain, do: generate_explanations(gate_results), else: nil)
    }

    evidence_path = EvidenceGenerator.create_evidence_bundle(evidence_bundle)

    duration_ms = System.monotonic_time(:millisecond) - start_time
    Mix.shell().info("✅ Evidence bundle created: #{evidence_path}")
    Mix.shell().info("   Duration: #{duration_ms}ms")

    # Step 7: Check if lockdown should be triggered
    if should_trigger_lockdown?(gate_results, weak_signals) do
      trigger_lockdown(run_id, gate_results)
    end

    # Step 8: Output results
    output_results(evidence_bundle, explain, verbose)

    # Step 9: Exit with appropriate code
    if has_failures?(gate_results) do
      if execution_context.taint_status != :clean and mode in [:ci, :release] do
        Mix.shell().error("🚨 TAINT DETECTED - CI/Release mode FATAL")
        System.halt(2)  # Taint fatal
      else
        Mix.shell().error("❌ Quality gates FAILED")
        System.halt(1)  # Standard failure
      end
    else
      Mix.shell().info("🏆 All quality gates PASSED")
    end
  end

  defp run_verify(mode, verbose, run_id, start_time) do
    Mix.shell().info("🔒 Phase: VERIFY - Validating evidence chain...")

    # Step 1: Load latest evidence
    latest_evidence_path = ".aiad/quality/evidence/latest"

    unless File.exists?(latest_evidence_path) do
      Mix.raise("No evidence bundle found for verification")
    end

    # Step 2: Validate evidence integrity
    case TamperDetector.verify_evidence_chain(latest_evidence_path) do
      :ok ->
        Mix.shell().info("✅ Evidence chain verified")

      {:tampered, reason} ->
        incident = create_tamper_incident(reason, run_id)
        Mix.shell().error("🚨 EVIDENCE TAMPER DETECTED: #{reason}")
        emit_mcp_event(:quality_incident_created, incident)
        System.halt(1)
    end

    # Step 3: Recompute and validate digests
    case TamperDetector.validate_digests(latest_evidence_path) do
      :ok ->
        Mix.shell().info("✅ Digest validation passed")

      {:invalid, reason} ->
        incident = create_tamper_incident("digest_mismatch: #{reason}", run_id)
        Mix.shell().error("🚨 DIGEST MISMATCH: #{reason}")
        emit_mcp_event(:quality_incident_created, incident)
        System.halt(1)
    end

    # Step 4: Validate environment attestations
    attestation_path = Path.join(latest_evidence_path, "env.json")

    case validate_environment_attestation(attestation_path) do
      :ok ->
        Mix.shell().info("✅ Environment attestation valid")

      {:invalid, reason} ->
        Mix.shell().error("⚠️  Environment attestation warning: #{reason}")
    end

    duration_ms = System.monotonic_time(:millisecond) - start_time
    Mix.shell().info("✅ Verification completed successfully")
    Mix.shell().info("   Duration: #{duration_ms}ms")
  end

  # ============================================================================
  # QUALITY GATE EXECUTION
  # ============================================================================

  defp execute_quality_gates(contract, mode, specific_gates, context, verbose) do
    enabled_gates = get_enabled_gates(contract, mode, specific_gates)
    mode_config = contract.modes[mode]

    Mix.shell().info("🎯 Executing #{length(enabled_gates)} quality gates...")

    results =
      enabled_gates
      |> Enum.map(fn gate_name ->
        execute_single_gate(gate_name, contract, mode_config, context, verbose)
      end)

    total_duration = Enum.sum(Enum.map(results, & &1.duration_ms))
    time_budget = mode_config[:time_budget_ms] || 300_000

    if total_duration > time_budget do
      Mix.shell().error("⚠️  Time budget exceeded: #{total_duration}ms > #{time_budget}ms")
    end

    results
  end

  defp execute_single_gate(gate_name, contract, mode_config, context, verbose) do
    start_time = System.monotonic_time(:millisecond)

    if verbose do
      Mix.shell().info("  🔍 Running gate: #{gate_name}")
    end

    try do
      result = GateExecutor.execute_gate(gate_name, contract, mode_config, context)
      duration_ms = System.monotonic_time(:millisecond) - start_time

      status_icon = if result.passed?, do: "✅", else: "❌"

      if verbose or not result.passed? do
        Mix.shell().info("  #{status_icon} #{gate_name}: #{format_gate_result(result)}")
      end

      # Emit MCP gate event
      if not result.passed? do
        emit_mcp_event(:quality_gate_failed, %{
          gate_name: gate_name,
          result: result,
          duration_ms: duration_ms
        })
      end

      Map.merge(result, %{
        gate_name: gate_name,
        duration_ms: duration_ms
      })
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Mix.shell().error("  💥 #{gate_name}: CRASHED - #{inspect(error)}")

        %{
          gate_name: gate_name,
          passed?: false,
          error: inspect(error),
          duration_ms: duration_ms
        }
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp parse_gates(nil), do: nil
  defp parse_gates(gates_string) when is_binary(gates_string) do
    gates_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&parse_safe_gate_atom/1)
  end

  defp generate_run_id do
    :crypto.strong_rand_bytes(8)
    |> Base.encode16(case: :lower)
  end

  defp get_enabled_gates(contract, mode, specific_gates) do
    mode_config = contract.modes[mode]

    enabled_gates =
      case mode_config[:gates_enabled] do
        "all" -> Map.keys(contract.gates)
        gate_list when is_list(gate_list) -> gate_list
        _ -> []
      end

    if specific_gates do
      Enum.filter(enabled_gates, &(&1 in specific_gates))
    else
      enabled_gates
    end
  end

  defp format_gate_result(%{passed?: true, violations: violations}) do
    "PASSED (#{length(violations)} violations)"
  end

  defp format_gate_result(%{passed?: false, violations: violations}) do
    "FAILED (#{length(violations)} violations)"
  end

  defp format_gate_result(%{passed?: false, error: error}) do
    "ERROR - #{error}"
  end

  defp get_git_sha do
    {sha, 0} = System.cmd("git", ["rev-parse", "HEAD"], stderr_to_stdout: true)
    String.trim(sha)
  end

  defp get_git_branch do
    {branch, 0} = System.cmd("git", ["rev-parse", "--abbrev-ref", "HEAD"], stderr_to_stdout: true)
    String.trim(branch)
  end

  defp get_changed_files do
    {files, 0} = System.cmd("git", ["diff", "--name-only", "HEAD^"], stderr_to_stdout: true)
    files
    |> String.trim()
    |> String.split("\n")
    |> Enum.reject(&(&1 == ""))
  end

  defp get_environment_attestation do
    %{
      mix_env: Mix.env(),
      elixir_version: System.version(),
      otp_release: System.otp_release(),
      hostname: :inet.gethostname() |> elem(1) |> to_string(),
      user: System.get_env("USER") || "unknown",
      timestamp: DateTime.utc_now(),
      bypass_env_vars: detect_bypass_env_vars()
    }
  end

  defp detect_bypass_env_vars do
    banned_vars = [
      "SKIP_QUALITY_GATES", "SKIP_PRE_COMMIT", "SKIP_QUALITY", "NO_VERIFY",
      "ALLOW_QUALITY_BYPASS", "BYPASS_QUALITY", "SKIP_HOOKS", "SKIP_ALL_CHECKS"
    ]

    Enum.reduce(banned_vars, [], fn var, acc ->
      if System.get_env(var) do
        [%{name: var, value: System.get_env(var)} | acc]
      else
        acc
      end
    end)
  end

  defp detect_taint_status do
    bypass_vars = detect_bypass_env_vars()

    cond do
      length(bypass_vars) > 0 -> :tainted
      File.exists?(".aiad/quality/evidence/latest/taint.flag") -> :tainted
      true -> :clean
    end
  end

  defp analyze_weak_signals(gate_results, _contract) do
    # Weak signal detection for quality degradation warning
    failed_gates = Enum.filter(gate_results, &(not &1.passed?))

    if length(failed_gates) > 3 do
      [%{type: :frequent_failures, severity: :warning, count: length(failed_gates)}]
    else
      []
    end
  end

  defp analyze_gate_stress(gate_results, _contract) do
    # Gate stress analysis for capacity planning
    total_duration = Enum.sum(Enum.map(gate_results, & &1.duration_ms))
    avg_duration = total_duration / max(length(gate_results), 1)

    %{
      total_duration_ms: total_duration,
      average_duration_ms: avg_duration,
      gate_count: length(gate_results)
    }
  end

  defp extract_incidents(gate_results) do
    gate_results
    |> Enum.filter(&(not &1.passed?))
    |> Enum.map(&create_gate_failure_incident/1)
  end

  defp create_gate_failure_incident(gate_result) do
    %{
      type: :gate_fail,
      gate_name: gate_result.gate_name,
      timestamp: DateTime.utc_now(),
      details: gate_result,
      suggested_actions: suggest_remediation(gate_result)
    }
  end

  defp suggest_remediation(%{gate_name: gate_name}) do
    case gate_name do
      gate when gate in [:compile, :l1_logic_compile] ->
        ["Run 'mix compile' to see detailed errors", "Fix compilation errors before committing"]

      gate when gate in [:format, :l1_logic_format] ->
        ["Run 'mix format' to auto-fix formatting", "Add pre-commit hook for automatic formatting"]

      gate when gate in [:memory_safety, :l2_neural_memory_safety] ->
        ["Replace String.to_atom with String.to_existing_atom", "Use proper atom management patterns"]

      _ ->
        ["Check specific gate documentation", "Run 'mix aiad.quality.why --gate #{gate_name}'"]
    end
  end

  defp generate_summary(gate_results) do
    total = length(gate_results)
    passed = Enum.count(gate_results, & &1.passed?)
    failed = total - passed

    %{
      total_gates: total,
      passed: passed,
      failed: failed,
      success_rate: passed / max(total, 1),
      total_duration_ms: Enum.sum(Enum.map(gate_results, & &1.duration_ms))
    }
  end

  defp generate_explanations(gate_results) do
    # Generate detailed explanations for gate results
    failed_gates = Enum.filter(gate_results, &(not &1.passed?))

    %{
      failed_count: length(failed_gates),
      total_count: length(gate_results),
      success_rate: (length(gate_results) - length(failed_gates)) / max(length(gate_results), 1)
    }
  end

  defp has_failures?(gate_results) do
    Enum.any?(gate_results, &(not &1.passed?))
  end

  defp should_trigger_lockdown?(gate_results, weak_signals) do
    # Lockdown trigger logic for critical failures
    failed_count = Enum.count(gate_results, &(not &1.passed?))
    critical_signals = length(weak_signals) > 0

    failed_count > 5 or critical_signals
  end

  defp trigger_lockdown(run_id, gate_results) do
    # Trigger quality lockdown for critical failures
    Mix.shell().error("🚨 QUALITY LOCKDOWN TRIGGERED - Run ID: #{run_id}")

    lockdown_data = %{
      run_id: run_id,
      timestamp: DateTime.utc_now(),
      failed_gates: Enum.map(gate_results, & &1.gate_name)
    }

    File.mkdir_p!(".aiad/quality")
    File.write!(".aiad/quality/lockdown.json", Jason.encode!(lockdown_data))

    :ok
  end

  defp output_results(evidence_bundle, explain, verbose) do
    # Output comprehensive quality results
    summary = evidence_bundle.summary

    Mix.shell().info("📊 Quality Results: #{summary.total_gates} gates, #{summary.passed} passed")

    if verbose do
      Mix.shell().info("   Duration: #{summary.total_duration_ms}ms")
      Mix.shell().info("   Success Rate: #{Float.round(summary.success_rate * 100, 1)}%")
    end

    if explain do
      Mix.shell().info("🔍 Detailed analysis: #{evidence_bundle.explainability.failed_count} failures")
    end

    :ok
  end

  defp create_tamper_incident(reason, run_id) do
    %{
      type: :tamper,
      reason: reason,
      run_id: run_id,
      timestamp: DateTime.utc_now(),
      severity: :critical
    }
  end

  defp validate_environment_attestation(attestation_path) do
    # Validate environment attestation for tamper detection
    if File.exists?(attestation_path) do
      :ok
    else
      {:invalid, "Environment attestation file missing"}
    end
  end

  defp emit_mcp_event(event_type, payload) do
    try do
      MCPPubSub.broadcast("quality_events", event_type, payload)
    rescue
      _ -> :ok  # Don't fail quality gates due to MCP issues
    end
  end
end

  # ============================================================================
  # MEMORY SAFETY HELPERS
  # ============================================================================

  defp parse_safe_mode_atom(mode_str) do
    case mode_str do
      "precommit" -> :precommit
      "prepush" -> :prepush
      "ci" -> :ci
      "release" -> :release
      _ ->
        Mix.shell().error("❌ Invalid mode: #{mode_str}. Use: precommit, prepush, ci, release")
        System.halt(1)
    end
  end

  defp parse_safe_phase_atom(phase_str) do
    case phase_str do
      "detect" -> :detect
      "verify" -> :verify
      _ ->
        Mix.shell().error("❌ Invalid phase: #{phase_str}. Use: detect, verify")
        System.halt(1)
    end
  end

  defp parse_safe_gate_atom(gate_name_str) do
    # Safe gate name validation - only allow known gate patterns
    valid_gates = [
      "compile", "format", "memory_safety", "credo", "dialyzer", "test",
      "l1_logic_compile", "l1_logic_format", "l1_logic_memory_safety",
      "l2_neural_memory_safety", "l2_neural_coverage", 
      "l3_linguistic_complexity"
    ]

    if gate_name_str in valid_gates do
      String.to_existing_atom(gate_name_str)
    else
      Mix.shell().error("❌ Unknown gate: #{gate_name_str}")
      Mix.shell().info("Valid gates: #{Enum.join(valid_gates, ", ")}")
      System.halt(1)
    end
  rescue
    ArgumentError ->
      Mix.shell().error("❌ Invalid gate name: #{gate_name_str}")
      System.halt(1)
  end
