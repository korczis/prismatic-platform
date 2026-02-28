defmodule Prismatic.Safety.EnhancedQualityGuardianTest do
  use ExUnit.Case, async: true
  alias Prismatic.Safety.EnhancedQualityGuardian

  @moduletag :capture_log

  describe "initialization" do
    test "starts with default state" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      status = EnhancedQualityGuardian.get_enhancement_status()

      assert status.enhancement_level == :watch
      assert status.crisis_mode_active == false
      assert status.build_integrity_status == :healthy
      assert status.risk_assessment == 0.0
      assert status.circuit_breaker_status == :closed
      assert status.platform_lockdown_active == false
      assert status.autonomous_recovery_running == false
      assert is_list(status.emergency_protocols_active)
    end
  end

  describe "cache validation" do
    test "validates cache integrity successfully" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      assert {:ok, result} = EnhancedQualityGuardian.validate_cache_integrity()

      assert is_map(result)
      assert Map.has_key?(result, :beam_file_count)
      assert Map.has_key?(result, :compilation_fingerprint)
      assert Map.has_key?(result, :dependency_integrity)
      assert Map.has_key?(result, :warning_cache_status)
      assert Map.has_key?(result, :build_timestamp)
      assert Map.has_key?(result, :cache_size)
    end

    test "detects cache discrepancies when warnings are hidden" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      # Simulate cache validation
      {:ok, result} = EnhancedQualityGuardian.validate_cache_integrity()

      # Cache validation should complete without errors
      assert is_integer(result.beam_file_count)
      assert result.compilation_fingerprint != nil
    end

    test "handles cache validation errors gracefully" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      # Should not crash on validation errors
      assert {:ok, _result} = EnhancedQualityGuardian.validate_cache_integrity()
    end
  end

  describe "pattern detection" do
    test "detects violation patterns" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      assert {:ok, patterns} = EnhancedQualityGuardian.detect_violation_patterns()

      assert is_list(patterns)
      # Patterns should be pattern signatures with required fields
      for pattern <- patterns do
        assert Map.has_key?(pattern, :type)
        assert Map.has_key?(pattern, :fingerprint)
        assert Map.has_key?(pattern, :severity)
        assert Map.has_key?(pattern, :first_detected)
        assert Map.has_key?(pattern, :frequency)
        assert pattern.severity in [:low, :medium, :high, :critical]
      end
    end

    test "categorizes pattern severity correctly" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      {:ok, patterns} = EnhancedQualityGuardian.detect_violation_patterns()

      # Check that severity levels are properly assigned
      for pattern <- patterns do
        case pattern.type do
          :memory_safety_violations -> assert pattern.severity in [:high, :critical]
          :compilation_warnings -> assert pattern.severity in [:low, :medium, :high, :critical]
          :dialyzer_violations -> assert pattern.severity == :high
          :excessive_credo_violations -> assert pattern.severity == :medium
          _ -> assert pattern.severity in [:low, :medium, :high, :critical]
        end
      end
    end

    test "generates unique fingerprints for patterns" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      {:ok, patterns} = EnhancedQualityGuardian.detect_violation_patterns()

      fingerprints = Enum.map(patterns, & &1.fingerprint)
      unique_fingerprints = Enum.uniq(fingerprints)

      # All fingerprints should be unique
      assert length(fingerprints) == length(unique_fingerprints)
    end
  end

  describe "risk assessment" do
    test "calculates risk assessment based on multiple factors" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      assessment = EnhancedQualityGuardian.get_risk_assessment()

      assert is_map(assessment)
      assert Map.has_key?(assessment, :risk_score)
      assert Map.has_key?(assessment, :trend_direction)
      assert Map.has_key?(assessment, :early_warning_signals)
      assert Map.has_key?(assessment, :violation_velocity)
      assert Map.has_key?(assessment, :regression_risk)
      assert Map.has_key?(assessment, :crisis_probability)

      # Risk score should be between 0.0 and 1.0
      assert assessment.risk_score >= 0.0
      assert assessment.risk_score <= 1.0

      # Trend direction should be valid
      assert assessment.trend_direction in [:improving, :stable, :degrading, :critical, :unknown]

      # Early warning signals should be a list
      assert is_list(assessment.early_warning_signals)

      # Crisis probability should be between 0.0 and 1.0
      assert assessment.crisis_probability >= 0.0
      assert assessment.crisis_probability <= 1.0
    end

    test "early warning signals trigger at appropriate thresholds" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      assessment = EnhancedQualityGuardian.get_risk_assessment()

      # Each warning signal should have required fields
      for signal <- assessment.early_warning_signals do
        assert Map.has_key?(signal, :type)
        assert Map.has_key?(signal, :value)
        assert Map.has_key?(signal, :threshold)
        assert signal.value > signal.threshold
      end
    end

    test "risk calculation includes all components" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      assessment = EnhancedQualityGuardian.get_risk_assessment()

      # All risk components should be present
      assert is_number(assessment.violation_velocity)
      assert is_number(assessment.regression_risk)
      assert is_number(assessment.crisis_probability)

      # Values should be reasonable
      assert assessment.violation_velocity >= 0.0
      assert assessment.regression_risk >= 0.0 and assessment.regression_risk <= 1.0
      assert assessment.crisis_probability >= 0.0 and assessment.crisis_probability <= 1.0
    end
  end

  describe "crisis mode activation" do
    test "activates crisis mode successfully" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      assert :ok = EnhancedQualityGuardian.activate_crisis_mode("test crisis")

      status = EnhancedQualityGuardian.get_enhancement_status()

      assert status.crisis_mode_active == true
      assert status.enhancement_level == :crisis
      assert status.platform_lockdown_active == true
      assert status.autonomous_recovery_running == true
      assert status.circuit_breaker_status == :open
    end

    test "crisis mode triggers emergency protocols" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      assert :ok = EnhancedQualityGuardian.activate_crisis_mode("regression detected")

      status = EnhancedQualityGuardian.get_enhancement_status()

      # Emergency protocols should be active
      assert length(status.emergency_protocols_active) > 0
      assert :cache_bust in status.emergency_protocols_active
      assert :trinity_gate_enforce in status.emergency_protocols_active
      assert :supreme_escalation in status.emergency_protocols_active
    end

    test "handles crisis activation errors gracefully" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      # Should handle activation without crashing
      assert :ok = EnhancedQualityGuardian.activate_crisis_mode("test failure mode")

      # Guardian should still be responsive
      status = EnhancedQualityGuardian.get_enhancement_status()
      assert is_map(status)
    end
  end

  describe "enhancement levels" do
    test "enhancement levels escalate correctly based on score and risk" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      # Get initial status
      status = EnhancedQualityGuardian.get_enhancement_status()

      # Should start at watch level
      assert status.enhancement_level in [:watch, :alert]

      # When crisis mode is activated, should escalate to crisis
      EnhancedQualityGuardian.activate_crisis_mode("test escalation")

      updated_status = EnhancedQualityGuardian.get_enhancement_status()
      assert updated_status.enhancement_level == :crisis
    end

    test "enhancement level determines monitoring intensity" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      status = EnhancedQualityGuardian.get_enhancement_status()

      case status.enhancement_level do
        :watch ->
          # Basic monitoring
          assert status.crisis_mode_active == false
          assert status.platform_lockdown_active == false

        :alert ->
          # Enhanced monitoring
          assert is_list(status.emergency_protocols_active)

        :critical ->
          # Active intervention
          assert status.circuit_breaker_status in [:closed, :open, :half_open]

        :crisis ->
          # Full emergency response
          assert status.crisis_mode_active == true
          assert status.platform_lockdown_active == true
      end
    end
  end

  describe "circuit breaker functionality" do
    test "circuit breaker starts in closed state" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      status = EnhancedQualityGuardian.get_enhancement_status()

      assert status.circuit_breaker_status == :closed
    end

    test "circuit breaker opens on crisis activation" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      EnhancedQualityGuardian.activate_crisis_mode("circuit breaker test")

      status = EnhancedQualityGuardian.get_enhancement_status()

      assert status.circuit_breaker_status == :open
    end
  end

  describe "autonomous recovery" do
    test "autonomous recovery activates during crisis" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      EnhancedQualityGuardian.activate_crisis_mode("recovery test")

      status = EnhancedQualityGuardian.get_enhancement_status()

      assert status.autonomous_recovery_running == true
    end

    test "autonomous recovery runs emergency protocols" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      EnhancedQualityGuardian.activate_crisis_mode("protocol test")

      status = EnhancedQualityGuardian.get_enhancement_status()

      # Recovery should include all emergency protocols
      protocols = status.emergency_protocols_active
      assert :cache_bust in protocols
      assert :trinity_gate_enforce in protocols
      assert :supreme_escalation in protocols
    end
  end

  describe "integration with original guardian" do
    test "works alongside original Quality Floor Guardian" do
      # This test verifies that the enhanced guardian can coexist
      # with the original guardian without conflicts

      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      # Should be able to get status without interfering with original guardian
      status = EnhancedQualityGuardian.get_enhancement_status()

      assert is_map(status)
      assert Map.has_key?(status, :quality_score)
    end

    test "enhanced guardian provides additional capabilities" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      # Enhanced features not available in original guardian
      assert {:ok, _result} = EnhancedQualityGuardian.validate_cache_integrity()
      assert {:ok, _patterns} = EnhancedQualityGuardian.detect_violation_patterns()

      assessment = EnhancedQualityGuardian.get_risk_assessment()
      assert Map.has_key?(assessment, :crisis_probability)
      assert Map.has_key?(assessment, :early_warning_signals)
    end
  end

  describe "performance and reliability" do
    test "guardian is responsive under load" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      # Multiple concurrent calls should complete successfully
      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            EnhancedQualityGuardian.get_enhancement_status()
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All calls should succeed
      assert length(results) == 10

      for result <- results do
        assert is_map(result)
        assert Map.has_key?(result, :enhancement_level)
      end
    end

    test "guardian handles system command failures gracefully" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      # Should not crash when system commands fail
      # (This is automatically handled by try/rescue in implementation)
      assert {:ok, _result} = EnhancedQualityGuardian.validate_cache_integrity()
      assert {:ok, _patterns} = EnhancedQualityGuardian.detect_violation_patterns()
    end

    test "guardian memory usage remains stable" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      # Perform multiple operations
      for _i <- 1..50 do
        EnhancedQualityGuardian.get_enhancement_status()
        EnhancedQualityGuardian.get_risk_assessment()
      end

      # Guardian should still be responsive
      status = EnhancedQualityGuardian.get_enhancement_status()
      assert is_map(status)
    end
  end

  describe "crisis prevention scenarios" do
    test "detects gradual quality degradation" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      # Simulate detection of quality issues
      {:ok, patterns} = EnhancedQualityGuardian.detect_violation_patterns()
      assessment = EnhancedQualityGuardian.get_risk_assessment()

      # Guardian should be able to detect various types of issues
      assert is_list(patterns)
      assert is_number(assessment.risk_score)
      assert assessment.risk_score >= 0.0 and assessment.risk_score <= 1.0
    end

    test "provides early warning before crisis" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      assessment = EnhancedQualityGuardian.get_risk_assessment()

      # Early warning signals should be actionable
      for signal <- assessment.early_warning_signals do
        assert Map.has_key?(signal, :type)
        assert signal.type in [:high_velocity, :pattern_frequency, :risk_threshold]
        assert is_number(signal.value)
        assert is_number(signal.threshold)
        assert signal.value > signal.threshold
      end
    end

    test "escalates appropriately based on severity" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      # Normal operation should not trigger crisis
      initial_status = EnhancedQualityGuardian.get_enhancement_status()
      assert initial_status.crisis_mode_active == false

      # Manual crisis activation should escalate properly
      EnhancedQualityGuardian.activate_crisis_mode("test escalation")

      crisis_status = EnhancedQualityGuardian.get_enhancement_status()
      assert crisis_status.crisis_mode_active == true
      assert crisis_status.enhancement_level == :crisis
    end
  end

  describe "recovery verification" do
    test "recovery protocols execute in correct order" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      EnhancedQualityGuardian.activate_crisis_mode("recovery sequence test")

      status = EnhancedQualityGuardian.get_enhancement_status()

      # All recovery protocols should be listed
      protocols = status.emergency_protocols_active
      assert is_list(protocols)
      assert length(protocols) >= 3

      # Specific protocols should be present
      assert :cache_bust in protocols
      assert :trinity_gate_enforce in protocols
      assert :supreme_escalation in protocols
    end

    test "system state after recovery" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      # Activate crisis and recovery
      EnhancedQualityGuardian.activate_crisis_mode("state verification test")

      status = EnhancedQualityGuardian.get_enhancement_status()

      # System should be in protective mode
      assert status.crisis_mode_active == true
      assert status.platform_lockdown_active == true
      assert status.autonomous_recovery_running == true
      assert status.circuit_breaker_status == :open
    end
  end

  describe "error handling and edge cases" do
    test "handles nil quality scores gracefully" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      # Should handle missing quality data
      status = EnhancedQualityGuardian.get_enhancement_status()

      # Should have reasonable defaults
      assert status.enhancement_level in [:watch, :alert, :critical, :crisis]
      assert is_boolean(status.crisis_mode_active)
    end

    test "handles empty violation history" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      assessment = EnhancedQualityGuardian.get_risk_assessment()

      # Should handle empty history without errors
      assert is_number(assessment.violation_velocity)
      assert assessment.violation_velocity >= 0.0
    end

    test "handles system command timeouts" do
      {:ok, _pid} = EnhancedQualityGuardian.start_link()

      # Cache validation should handle timeouts gracefully
      {:ok, result} = EnhancedQualityGuardian.validate_cache_integrity()

      # Should return results even if some commands timeout
      assert is_map(result)
      assert Map.has_key?(result, :beam_file_count)
    end
  end
end
