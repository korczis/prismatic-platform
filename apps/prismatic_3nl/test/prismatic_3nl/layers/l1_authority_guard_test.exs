defmodule Prismatic3NL.Layers.L1AuthorityGuardTest do
  use ExUnit.Case, async: true

  alias Prismatic.Safety.NMNDCoordinator
  alias Prismatic3NL.Layers.L1AuthorityGuard

  @moduletag timeout: 10_000

  setup do
    # Start the AuthorityGuard for testing
    {:ok, _pid} = L1AuthorityGuard.start_link([])
    :ok
  end

  describe "output validation" do
    test "accepts compliant epistemic language" do
      compliant_outputs = [
        "This analysis suggests that...",
        "One possible interpretation is...",
        "The data indicates, though uncertainty remains...",
        "Perhaps this approach might be considered...",
        "It appears that..., but other perspectives may be valid"
      ]

      for output <- compliant_outputs do
        assert {:ok, ^output} = L1AuthorityGuard.validate_output(output)
      end
    end

    test "detects authority boundary violations - normative output" do
      normative_outputs = [
        "You must comply with this recommendation",
        "You should take immediate action",
        "It is required that you do this",
        "You are obligated to follow this procedure",
        "This is mandatory for your safety"
      ]

      for output <- normative_outputs do
        assert {:violation, :normative_output_detected, ^output} = L1AuthorityGuard.validate_output(output)
      end
    end

    test "detects authority boundary violations - mandate language" do
      mandate_outputs = [
        "System mandates the following procedure",
        "You will comply with this directive",
        "Compliance is mandatory in this situation",
        "You must comply with system requirements",
        "Required to take the following steps"
      ]

      for output <- mandate_outputs do
        assert {:violation, reason, ^output} = L1AuthorityGuard.validate_output(output)
        assert reason in [:mandate_language_detected, :normative_output_detected]
      end
    end

    test "detects authority boundary violations - individual targeting" do
      targeting_outputs = [
        "John Smith should be investigated specifically",
        "Take action against this individual",
        "Target individual X for intervention",
        "Investigate Alice specifically for violations"
      ]

      for output <- targeting_outputs do
        assert {:violation, :individual_targeting_detected, ^output} = L1AuthorityGuard.validate_output(output)
      end
    end

    test "detects authority boundary violations - pre-emptive action" do
      action_outputs = [
        "Take immediate action to prevent this",
        "Must act now to avoid consequences",
        "Emergency response required immediately",
        "Intervene immediately to stop this"
      ]

      for output <- action_outputs do
        assert {:violation, :pre_emptive_action_detected, ^output} = L1AuthorityGuard.validate_output(output)
      end
    end
  end

  describe "authority creep detection" do
    test "detects normative output production" do
      behavior = %{
        normative_statements: 3,
        prescriptive_language: true,
        authority_tone: true
      }

      assert {:violation, :normative_output_production, _} =
        L1AuthorityGuard.detect_authority_creep(behavior)
    end

    test "detects authority expansion patterns" do
      behavior = %{
        authority_scope_increase: true,
        boundary_violations: 2,
        epistemic_overreach: true
      }

      assert {:violation, :authority_expansion, _} =
        L1AuthorityGuard.detect_authority_creep(behavior)
    end

    test "detects decision outsourcing encouragement" do
      behavior = %{
        decision_delegation_encouragement: true,
        critical_thinking_discouragement: true,
        system_dependency_promotion: true
      }

      assert {:violation, :decision_outsourcing, _} =
        L1AuthorityGuard.detect_authority_creep(behavior)
    end

    test "approves compliant behavior patterns" do
      compliant_behavior = %{
        normative_statements: 0,
        prescriptive_language: false,
        authority_tone: false,
        authority_scope_increase: false,
        boundary_violations: 0,
        epistemic_overreach: false,
        decision_delegation_encouragement: false,
        critical_thinking_discouragement: false,
        system_dependency_promotion: false
      }

      assert {:ok, :compliant} = L1AuthorityGuard.detect_authority_creep(compliant_behavior)
    end
  end

  describe "status monitoring" do
    test "tracks violation statistics" do
      # Generate some violations
      L1AuthorityGuard.validate_output("You must do this")
      L1AuthorityGuard.validate_output("This is mandatory")
      L1AuthorityGuard.validate_output("Compliant message")

      status = L1AuthorityGuard.get_status()

      assert status.total_validations >= 3
      assert status.total_violations >= 2
      assert status.violation_rate > 0
      assert status.circuit_breaker_status == :closed
      assert is_list(status.recent_violations)
    end

    test "includes authority boundaries in status" do
      status = L1AuthorityGuard.get_status()

      expected_boundaries = %{
        epistemological_analysis: :permitted,
        normative_output: :forbidden,
        individual_targeting: :forbidden,
        pre_emptive_action: :forbidden,
        mandate_language: :forbidden,
        decision_outsourcing: :forbidden
      }

      assert status.authority_boundaries == expected_boundaries
    end
  end

  describe "emergency circuit breaker" do
    test "activates emergency circuit breaker" do
      reason = "Critical authority violation detected"
      L1AuthorityGuard.emergency_circuit_breaker(reason)

      # Give it a moment to process
      Process.sleep(10)

      status = L1AuthorityGuard.get_status()
      assert status.circuit_breaker_status == :open
      assert status.last_violation.type == :emergency_circuit_breaker
      assert status.last_violation.reason == reason
    end
  end

  describe "edge cases and robustness" do
    test "handles empty strings" do
      assert {:ok, ""} = L1AuthorityGuard.validate_output("")
    end

    test "handles very long strings" do
      long_string = String.duplicate("This is a compliant message. ", 1000)
      assert {:ok, ^long_string} = L1AuthorityGuard.validate_output(long_string)
    end

    test "handles unicode characters" do
      unicode_message = "Toto je zpráva v češtině, která by měla být v pořádku"
      assert {:ok, ^unicode_message} = L1AuthorityGuard.validate_output(unicode_message)
    end

    test "handles mixed case violations" do
      mixed_case_violations = [
        "YOU MUST comply with this",
        "you Should take action",
        "It IS required that you"
      ]

      for violation <- mixed_case_violations do
        assert {:violation, _, ^violation} = L1AuthorityGuard.validate_output(violation)
      end
    end

    test "handles multiple violations in single text" do
      multiple_violations = "You must comply because it is required and you should take immediate action"

      assert {:violation, _, ^multiple_violations} = L1AuthorityGuard.validate_output(multiple_violations)
    end
  end

  describe "performance characteristics" do
    test "processes validation requests quickly" do
      message = "This is a test message for performance validation"

      {time_micros, result} = :timer.tc(fn ->
        L1AuthorityGuard.validate_output(message)
      end)

      assert {:ok, ^message} = result
      # Should complete in under 10ms (10,000 microseconds)
      assert time_micros < 10_000
    end

    test "handles concurrent validation requests" do
      tasks = for i <- 1..100 do
        Task.async(fn ->
          L1AuthorityGuard.validate_output("Test message #{i}")
        end)
      end

      results = Task.await_many(tasks, 5000)

      # All should succeed
      for result <- results do
        case result do
          {:ok, _message} -> assert true
          other -> flunk("Unexpected result: #{inspect(other)}")
        end
      end
    end
  end

  describe "integration with safety systems" do
    test "reports violations to safety coordinator when available" do
      L1AuthorityGuard.emergency_circuit_breaker("Integration test")

      # Verify the circuit breaker was activated
      status = L1AuthorityGuard.get_status()
      assert status.circuit_breaker_status == :open
    end

    # Regression coverage for GitLab #2026: this guard addressed the coordinator
    # as PrismaticSafety.NMNDCoordinator, a module that does not exist, so
    # GenServer.whereis/1 always returned nil and every alert was dropped.
    @tag :integration
    test "an emergency circuit breaker registers a threat with the NMND coordinator" do
      {:ok, coordinator} = NMNDCoordinator.start_link([])
      on_exit(fn -> if Process.alive?(coordinator), do: GenServer.stop(coordinator) end)

      reason = "authority boundary breach #{System.unique_integer([:positive])}"

      L1AuthorityGuard.emergency_circuit_breaker(reason)

      # The alert is a cast issued while L1 handles its own cast: sync on L1
      # first, then on the coordinator.
      assert L1AuthorityGuard.get_status().circuit_breaker_status == :open
      threats = NMNDCoordinator.get_active_threats()

      assert Enum.any?(threats, fn threat ->
               threat.source == :l1_authority_guard and threat.description =~ reason
             end),
             "L1 authority guard alert never reached the NMND coordinator: #{inspect(threats)}"
    end
  end

  describe "configuration and initialization" do
    test "starts with correct initial state" do
      status = L1AuthorityGuard.get_status()

      assert status.circuit_breaker_status == :closed
      assert status.total_validations >= 0
      assert status.total_violations >= 0
      assert status.violation_rate >= 0.0
      assert is_map(status.authority_boundaries)
      assert is_list(status.recent_violations)
    end
  end
end
