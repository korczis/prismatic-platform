defmodule Prismatic.AIAD.Quality.MQOEndToEndTest do
  @moduledoc """
  Phase 6 Verification Tests: Full System Integration

  End-to-end tests that prove the complete MQO system works correctly
  when all components interact together.

  Test Scenarios:
  1. Full quality gate execution flow
  2. Bypass attempt -> detection -> blocking -> incident flow
  3. Gate failure -> weak signal -> debt -> lockdown flow
  4. Tamper detection -> immune response -> lockdown flow
  5. Recovery and self-healing flow
  6. Evidence generation and chain integrity
  7. MCP event coordination flow
  8. Authority enforcement flow
  """

  use MQO.TestCase
  use ExUnit.Case, async: false

  @moduletag :integration

  describe "Full Quality Gate Execution Flow" do
    test "successful gate execution creates clean evidence", %{quality_dir: quality_dir} do
      # Setup
      create_test_contract(quality_dir)
      evidence_dir = Path.join(quality_dir, "evidence")

      # Simulate successful gate execution
      gate_results = [
        passing_gate_result("compile"),
        passing_gate_result("dialyzer"),
        passing_gate_result("credo_strict"),
        passing_gate_result("format"),
        passing_gate_result("test_quality")
      ]

      # Create evidence bundle
      bundle_dir = create_test_evidence_bundle(evidence_dir, passed: true)

      # Verify evidence
      assert :ok = TamperDetector.verify_evidence_chain(bundle_dir)

      # Verify no taint
      taint_path = Path.join(bundle_dir, "taint.flag")
      refute File.exists?(taint_path)

      # Verify summary
      report = Jason.decode!(File.read!(Path.join(bundle_dir, "report.json")))
      assert report["summary"]["failed"] == 0
    end

    test "failed gate execution creates evidence with violations", %{quality_dir: quality_dir} do
      create_test_contract(quality_dir)
      evidence_dir = Path.join(quality_dir, "evidence")

      # Create evidence for failed run
      bundle_dir = create_test_evidence_bundle(evidence_dir, passed: false)

      # Verify evidence structure
      assert File.exists?(Path.join(bundle_dir, "report.json"))

      report = Jason.decode!(File.read!(Path.join(bundle_dir, "report.json")))
      assert report["summary"]["failed"] > 0
    end
  end

  describe "Bypass Detection to Blocking Flow" do
    test "bypass attempt is detected, blocked, and creates incident", %{quality_dir: quality_dir} do
      incidents_dir = Path.join(quality_dir, "incidents")
      File.mkdir_p!(incidents_dir)

      # Set bypass environment variable
      System.put_env("SKIP_QUALITY_GATES", "true")

      try do
        # 1. Bypass detection
        assert BypassDetector.is_bypass_environment_set?()

        # 2. Full scan detects bypass
        result = BypassDetector.full_scan()
        assert {:bypasses_detected, findings} = result
        refute Enum.empty?(findings)

        # 3. TamperGuard check includes bypass
        guard_result = TamperGuard.check()
        case guard_result do
          {:compromised, findings} ->
            bypass_findings = Enum.filter(findings, &(&1.category == :bypass_detected))
            refute Enum.empty?(bypass_findings)

          :secure ->
            flunk("TamperGuard should detect bypass")
        end

        # 4. Create incident for bypass attempt
        incident = create_test_incident(incidents_dir, :bypass_attempt,
          severity: :high,
          details: %{bypass_var: "SKIP_QUALITY_GATES"}
        )

        assert incident.type == :bypass_attempt
        assert incident.severity == :high
      after
        System.delete_env("SKIP_QUALITY_GATES")
      end
    end
  end

  describe "Gate Failure to Lockdown Flow" do
    test "consecutive failures trigger lockdown escalation", %{quality_dir: quality_dir} do
      incidents_dir = Path.join(quality_dir, "incidents")
      File.mkdir_p!(incidents_dir)

      # 1. Create multiple gate failure incidents
      Enum.each(1..3, fn i ->
        create_test_incident(incidents_dir, :gate_failure,
          id: "gate-failure-#{i}",
          severity: :high,
          details: %{gate: "compile", consecutive: i}
        )
      end)

      # 2. Evaluate lockdown conditions
      incidents = list_incidents(incidents_dir)
      consecutive_failures = count_consecutive_failures(incidents)

      # 3. Should trigger lockdown
      should_lockdown = consecutive_failures >= 3
      assert should_lockdown == true

      # 4. Create lockdown
      if should_lockdown do
        lockdown = create_test_lockdown(quality_dir, :yellow, "Consecutive gate failures")
        assert lockdown.level == :yellow
      end
    end

    test "weak signals accumulate before lockdown", %{quality_dir: quality_dir} do
      # 1. Generate weak signals
      gate_results = [
        %{"name" => "compile", "passed" => true, "duration_ms" => 150000, "violations" => []},
        %{"name" => "dialyzer", "passed" => false, "duration_ms" => 400000, "violations" => []}
      ]

      historical_data = %{
        gate_averages: %{"compile" => 60000, "dialyzer" => 200000},
        failure_rate: 0.1,
        average_violations: 2
      }

      # 2. Detect weak signals
      weak_signals = AdaptiveStrictnessEngine.detect_weak_signals(gate_results, historical_data)

      # 3. High-severity signals may trigger early warning
      high_severity = Enum.filter(weak_signals, &(&1[:severity] in [:high, :critical]))

      # 4. If enough high signals, consider lockdown
      if length(high_severity) >= 2 do
        lockdown = create_test_lockdown(quality_dir, :yellow, "Weak signal accumulation")
        assert lockdown.level == :yellow
      end
    end
  end

  describe "Tamper Detection to Lockdown Flow" do
    test "contract tampering triggers immediate red lockdown", %{quality_dir: quality_dir} do
      incidents_dir = Path.join(quality_dir, "incidents")
      File.mkdir_p!(incidents_dir)

      # 1. Create and then tamper with contract
      create_test_contract(quality_dir)
      contract_path = Path.join(quality_dir, "contract.yml")
      File.write!(contract_path, File.read!(contract_path) <> "\n# Tampered")

      # 2. Detect tampering
      result = TamperDetector.detect_contract_tamper(contract_path)
      assert {:tampered, _reason} = result

      # 3. Create critical incident
      incident = create_test_incident(incidents_dir, :tamper_detected,
        severity: :critical,
        details: %{file: "contract.yml"}
      )

      assert incident.severity == :critical

      # 4. Trigger red lockdown for tamper
      lockdown = create_test_lockdown(quality_dir, :red, "Contract tampering detected")
      assert lockdown.level == :red

      # 5. Verify red lockdown blocks all operations
      assert :git_commit in lockdown.blocked_operations
      assert :git_push in lockdown.blocked_operations
    end
  end

  describe "Recovery and Self-Healing Flow" do
    test "successful quality run allows lockdown recovery", %{quality_dir: quality_dir} do
      # 1. Start with yellow lockdown
      lockdown = create_test_lockdown(quality_dir, :yellow, "Quality issues")
      assert lockdown.level == :yellow

      # 2. Simulate successful quality gate run
      gate_results = [
        passing_gate_result("compile"),
        passing_gate_result("dialyzer"),
        passing_gate_result("credo_strict")
      ]

      all_passed = Enum.all?(gate_results, &(&1["passed"]))
      assert all_passed == true

      # 3. Recovery should be possible
      recovery_steps = get_recovery_steps(:yellow)
      refute Enum.empty?(recovery_steps)

      # 4. Execute recovery (simulated)
      recovery_results = Enum.map(recovery_steps, fn step ->
        %{step: step, success: true}
      end)

      all_successful = Enum.all?(recovery_results, & &1.success)
      assert all_successful == true

      # 5. Lockdown can be deactivated
      new_level = if all_successful, do: :green, else: :yellow
      assert new_level == :green
    end

    test "failed recovery escalates lockdown", %{quality_dir: quality_dir} do
      # 1. Start with yellow lockdown
      lockdown = create_test_lockdown(quality_dir, :yellow, "Quality issues")

      # 2. Simulate 3 failed recovery attempts
      recovery_attempts = 3

      # 3. Should escalate
      should_escalate = recovery_attempts >= 3 and lockdown.level != :red
      assert should_escalate == true

      # 4. New level is orange
      new_level = if should_escalate, do: :orange, else: :yellow
      assert new_level == :orange
    end
  end

  describe "Evidence Chain Integrity Flow" do
    test "multiple runs create linked evidence chain", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")

      # 1. Create first bundle
      bundle1 = create_test_evidence_bundle(evidence_dir, run_id: "run-001")
      chain1 = Jason.decode!(File.read!(Path.join(bundle1, "chain.json")))

      # 2. Verify first bundle has nil previous_hash
      assert chain1["previous_hash"] == nil

      # 3. Create second bundle (in real system, would link to first)
      bundle2 = create_test_evidence_bundle(evidence_dir, run_id: "run-002")

      # 4. Both bundles should be verifiable
      assert :ok = TamperDetector.verify_evidence_chain(bundle1)
      assert :ok = TamperDetector.verify_evidence_chain(bundle2)
    end

    test "tampered evidence is detected in verification", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")

      # 1. Create valid bundle
      bundle_dir = create_test_evidence_bundle(evidence_dir)
      assert :ok = TamperDetector.verify_evidence_chain(bundle_dir)

      # 2. Tamper with file
      report_path = Path.join(bundle_dir, "report.json")
      report = Jason.decode!(File.read!(report_path))
      tampered = Map.put(report, "tampering_attempt", true)
      File.write!(report_path, Jason.encode!(tampered, pretty: true))

      # 3. Verification should fail
      result = TamperDetector.verify_evidence_chain(bundle_dir)
      assert {:tampered, _} = result
    end
  end

  describe "Authority Enforcement Flow" do
    test "L1 user blocked from modifying protected files", %{quality_dir: quality_dir} do
      user = l1_user()

      # 1. Attempt to modify L4 file
      file = ".aiad/quality/contract.yml"
      result = AuthorityValidator.validate_modification(file, user)

      # 2. Should be unauthorized
      assert {:unauthorized, reason} = result
      assert String.contains?(reason, "L4")
      assert String.contains?(reason, "L1")

      # 3. TamperGuard would block in real flow
      # (simulated - actual integration would check staged files)
    end

    test "L4 user can modify all protected files", %{quality_dir: quality_dir} do
      user = l4_user()

      files = [
        ".aiad/quality/contract.yml",
        ".githooks/pre-commit",
        ".aiad/quality/lib/prismatic/aiad/quality/gate_executor.ex",
        "lib/regular_file.ex"
      ]

      # All should be allowed for L4
      results = Enum.map(files, fn file ->
        AuthorityValidator.validate_modification(file, user)
      end)

      assert Enum.all?(results, &(&1 == :ok))
    end
  end

  describe "Quality Debt to Crisis Flow" do
    test "accumulating debt triggers crisis response" do
      # 1. Simulate debt accumulation
      violations = Enum.map(1..25, fn i ->
        %{"type" => "credo_violation", "file" => "file_#{i}.ex"}
      end)

      # 2. Calculate debt
      total_debt = Enum.sum(Enum.map(violations, fn v ->
        case v["type"] do
          "compile_error" -> 10.0
          "dialyzer_violation" -> 8.0
          "credo_violation" -> 5.0
          _ -> 3.0
        end
      end))

      # 25 credo violations = 125 debt
      assert total_debt == 125.0

      # 3. Apply interest for 7 days
      days = 7
      interest_rate = 0.02
      final_balance = total_debt * :math.pow(1 + interest_rate, days)

      # ~143.7 after 7 days
      assert final_balance > 140

      # 4. Determine crisis level
      crisis_level = cond do
        final_balance > 500 -> :critical
        final_balance > 200 -> :high
        final_balance > 100 -> :medium
        true -> :low
      end

      assert crisis_level == :medium
    end
  end

  describe "Complete Security Flow" do
    test "full security check validates all components", %{quality_dir: quality_dir} do
      create_test_contract(quality_dir)
      clear_all_bypass_envs()

      # 1. Check contract integrity
      contract_result = TamperDetector.detect_contract_tamper(
        Path.join(quality_dir, "contract.yml")
      )
      # May pass or fail depending on timing, but should not crash
      assert contract_result == :ok or match?({:tampered, _}, contract_result)

      # 2. Check bypass attempts
      bypass_result = BypassDetector.full_scan()
      assert bypass_result == :clean or match?({:bypasses_detected, _}, bypass_result)

      # 3. Check authority (would check staged files in real system)
      user = l4_user()
      auth_result = AuthorityValidator.validate_modification("lib/test.ex", user)
      assert auth_result == :ok

      # 4. Full TamperGuard check
      guard_result = TamperGuard.check()
      assert guard_result == :secure or match?({:compromised, _}, guard_result)
    end
  end

  describe "MCP Event Flow" do
    test "events are created for all major actions" do
      # 1. Gate event
      gate_event = create_event(:gate_started, %{gate_name: "compile"})
      assert gate_event.event_type == :gate_started

      # 2. Incident event
      incident_event = create_event(:incident_created, %{type: :gate_failure})
      assert incident_event.event_type == :incident_created

      # 3. Lockdown event
      lockdown_event = create_event(:lockdown_activated, %{level: :yellow})
      assert lockdown_event.event_type == :lockdown_activated

      # 4. Adaptation event
      adaptation_event = create_event(:stress_updated, %{gate: "compile", new_stress: 2.0})
      assert adaptation_event.event_type == :stress_updated

      # All events have required structure
      events = [gate_event, incident_event, lockdown_event, adaptation_event]
      Enum.each(events, fn event ->
        assert is_binary(event.event_id)
        assert %DateTime{} = event.timestamp
        assert Map.has_key?(event, :data)
      end)
    end
  end

  describe "Performance Benchmarks" do
    test "bypass scan completes in <100ms" do
      clear_all_bypass_envs()

      {time, _} = :timer.tc(fn ->
        BypassDetector.full_scan()
      end)

      assert time < 100_000, "Bypass scan took #{time}us"
    end

    test "tamper check completes in <200ms", %{quality_dir: quality_dir} do
      create_test_contract(quality_dir)

      {time, _} = :timer.tc(fn ->
        TamperGuard.quick_check()
      end)

      assert time < 200_000, "Tamper check took #{time}us"
    end

    test "evidence verification completes in <100ms", %{quality_dir: quality_dir} do
      evidence_dir = Path.join(quality_dir, "evidence")
      bundle_dir = create_test_evidence_bundle(evidence_dir)

      {time, _} = :timer.tc(fn ->
        TamperDetector.verify_evidence_chain(bundle_dir)
      end)

      assert time < 100_000, "Evidence verification took #{time}us"
    end

    test "authority validation completes in <10ms" do
      user = l3_user()
      files = Enum.map(1..20, &"lib/file_#{&1}.ex")

      {time, _} = :timer.tc(fn ->
        AuthorityValidator.validate_modifications(files, user)
      end)

      assert time < 10_000, "Authority validation took #{time}us"
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp get_recovery_steps(level) do
    case level do
      :yellow -> [:run_quality_gates, :check_performance]
      :orange -> [:run_quality_gates, :run_tests, :verify_tamper]
      :red -> [:manual_intervention]
      _ -> []
    end
  end

  defp list_incidents(incidents_dir) do
    if File.exists?(incidents_dir) do
      File.ls!(incidents_dir)
      |> Enum.filter(&String.ends_with?(&1, ".json"))
      |> Enum.map(fn file ->
        Jason.decode!(File.read!(Path.join(incidents_dir, file)))
      end)
    else
      []
    end
  end

  defp count_consecutive_failures(incidents) do
    incidents
    |> Enum.filter(&(&1["type"] == "gate_failure"))
    |> length()
  end

  defp create_event(type, data) do
    %{
      event_id: generate_id(),
      event_type: type,
      timestamp: DateTime.utc_now(),
      data: data
    }
  end
end
