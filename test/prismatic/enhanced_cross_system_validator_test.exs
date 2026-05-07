defmodule Prismatic.EnhancedCrossSystemValidatorTest do
  use ExUnit.Case, async: true

  @moduletag :integration

  setup do
    # Ensure the enhanced cross-system validator is running
    case GenServer.whereis(Prismatic.EnhancedCrossSystemValidator) do
      nil ->
        {:ok, _pid} = Prismatic.EnhancedCrossSystemValidator.start_link([])
        :ok
      _pid ->
        :ok
    end

    :ok
  end

  describe "enhanced cross-system validation" do
    test "comprehensive validation returns valid structure" do
      {:ok, results} = Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation()

      assert is_map(results)
      assert Map.has_key?(results, :validation_timestamp)
      assert Map.has_key?(results, :overall_health)
      assert Map.has_key?(results, :system_validations)
      assert Map.has_key?(results, :integration_validations)
      assert Map.has_key?(results, :dependency_validations)
      assert Map.has_key?(results, :evidence_validations)
      assert Map.has_key?(results, :healing_recommendations)
    end

    test "overall health assessment provides meaningful metrics" do
      {:ok, results} = Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation()
      overall_health = results.overall_health

      assert is_map(overall_health)
      assert Map.has_key?(overall_health, :health_score)
      assert Map.has_key?(overall_health, :status)
      assert Map.has_key?(overall_health, :component_scores)
      assert Map.has_key?(overall_health, :critical_issues)

      # Health score should be between 0 and 1
      assert overall_health.health_score >= 0.0
      assert overall_health.health_score <= 1.0

      # Status should be valid
      assert overall_health.status in [:healthy, :warning, :critical]

      # Component scores should exist
      component_scores = overall_health.component_scores
      assert Map.has_key?(component_scores, :system_health)
      assert Map.has_key?(component_scores, :integration_health)
      assert Map.has_key?(component_scores, :dependency_health)
      assert Map.has_key?(component_scores, :evidence_health)
    end

    test "system validations cover monitored systems" do
      {:ok, results} = Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation()
      system_validations = results.system_validations

      assert is_list(system_validations)
      assert not Enum.empty?(system_validations)

      # Should validate core systems
      system_names = Enum.map(system_validations, & &1.system)

      expected_systems = [
        :dynamic_statistics_engine,
        :unified_validation_orchestrator,
        :authority_framework,
        :consciousness_validator,
        :documentation_engine,
        :glossary_engine,
        :data_intelligence_validator
      ]

      # At least some expected systems should be validated
      assert length(Enum.filter(expected_systems, &(&1 in system_names))) > 0

      # Each system validation should have proper structure
      Enum.each(system_validations, fn system_validation ->
        assert Map.has_key?(system_validation, :system)
        assert Map.has_key?(system_validation, :status)
        assert Map.has_key?(system_validation, :health_score)
        assert Map.has_key?(system_validation, :issues)
        assert Map.has_key?(system_validation, :evidence)

        assert system_validation.status in [:healthy, :warning, :critical, :unknown]
        assert system_validation.health_score >= 0.0
        assert system_validation.health_score <= 1.0
        assert is_list(system_validation.issues)
        assert is_map(system_validation.evidence)
      end)
    end

    test "integration validations assess cross-system relationships" do
      {:ok, results} = Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation()
      integration_validations = results.integration_validations

      assert is_list(integration_validations)

      # Each integration validation should have proper structure
      Enum.each(integration_validations, fn integration ->
        assert Map.has_key?(integration, :rule_id)
        assert Map.has_key?(integration, :system_from)
        assert Map.has_key?(integration, :system_to)
        assert Map.has_key?(integration, :validation_type)
        assert Map.has_key?(integration, :integration_result)
        assert Map.has_key?(integration, :validated_at)

        integration_result = integration.integration_result
        assert Map.has_key?(integration_result, :status)
        assert Map.has_key?(integration_result, :integration_score)
        assert Map.has_key?(integration_result, :issues)

        assert integration_result.status in [:healthy, :warning, :critical]
        assert integration_result.integration_score >= 0.0
        assert integration_result.integration_score <= 1.0
        assert is_list(integration_result.issues)
      end)
    end

    test "dependency validations track system dependencies" do
      {:ok, results} = Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation()
      dependency_validations = results.dependency_validations

      assert is_map(dependency_validations)
      assert Map.has_key?(dependency_validations, :total_dependencies)
      assert Map.has_key?(dependency_validations, :healthy_dependencies)
      assert Map.has_key?(dependency_validations, :dependency_validations)

      assert dependency_validations.total_dependencies >= 0
      assert dependency_validations.healthy_dependencies >= 0
      assert dependency_validations.healthy_dependencies <= dependency_validations.total_dependencies

      # Each dependency validation should have proper structure
      Enum.each(dependency_validations.dependency_validations, fn dep_val ->
        assert Map.has_key?(dep_val, :from)
        assert Map.has_key?(dep_val, :to)
        assert Map.has_key?(dep_val, :relationship)
        assert Map.has_key?(dep_val, :dependency_health)
        assert Map.has_key?(dep_val, :validated_at)

        dependency_health = dep_val.dependency_health
        assert Map.has_key?(dependency_health, :status)
        assert Map.has_key?(dependency_health, :score)

        assert dependency_health.status in [:healthy, :warning, :critical]
        assert dependency_health.score >= 0.0
        assert dependency_health.score <= 1.0
      end)
    end

    test "evidence validations ensure consistency" do
      {:ok, results} = Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation()
      evidence_validations = results.evidence_validations

      assert is_map(evidence_validations)
      assert Map.has_key?(evidence_validations, :total_evidence_sources)
      assert Map.has_key?(evidence_validations, :consistent_sources)
      assert Map.has_key?(evidence_validations, :evidence_validations)

      assert evidence_validations.total_evidence_sources >= 0
      assert evidence_validations.consistent_sources >= 0
      assert evidence_validations.consistent_sources <= evidence_validations.total_evidence_sources

      # Each evidence validation should have proper structure
      Enum.each(evidence_validations.evidence_validations, fn ev_val ->
        assert Map.has_key?(ev_val, :system)
        assert Map.has_key?(ev_val, :evidence_type)
        assert Map.has_key?(ev_val, :evidence_consistency)
        assert Map.has_key?(ev_val, :validated_at)

        evidence_consistency = ev_val.evidence_consistency
        assert Map.has_key?(evidence_consistency, :status)
        assert Map.has_key?(evidence_consistency, :consistency_score)
        assert Map.has_key?(evidence_consistency, :issues)

        assert evidence_consistency.status in [:consistent, :inconsistent]
        assert evidence_consistency.consistency_score >= 0.0
        assert evidence_consistency.consistency_score <= 1.0
        assert is_list(evidence_consistency.issues)
      end)
    end

    test "healing recommendations provide actionable guidance" do
      {:ok, results} = Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation()
      healing_recommendations = results.healing_recommendations

      assert is_list(healing_recommendations)

      # Each recommendation should be a string
      Enum.each(healing_recommendations, fn recommendation ->
        assert is_binary(recommendation)
        assert String.length(recommendation) > 0
      end)
    end

    test "validation summary provides overview" do
      {:ok, results} = Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation()
      validation_summary = results.validation_summary

      assert is_map(validation_summary)
      assert Map.has_key?(validation_summary, :overall_status)
      assert Map.has_key?(validation_summary, :health_percentage)
      assert Map.has_key?(validation_summary, :critical_issues_count)
      assert Map.has_key?(validation_summary, :systems_healthy)
      assert Map.has_key?(validation_summary, :integrations_healthy)
      assert Map.has_key?(validation_summary, :evidence_consistent)

      assert validation_summary.overall_status in [:healthy, :warning, :critical]
      assert validation_summary.health_percentage >= 0.0
      assert validation_summary.health_percentage <= 100.0
      assert validation_summary.critical_issues_count >= 0
      assert is_boolean(validation_summary.systems_healthy)
      assert is_boolean(validation_summary.integrations_healthy)
      assert is_boolean(validation_summary.evidence_consistent)
    end
  end

  describe "system-specific validation" do
    test "validates individual system integration" do
      system = :dynamic_statistics_engine

      {:ok, integration_result} = Prismatic.EnhancedCrossSystemValidator.validate_system_integration(system)

      assert is_map(integration_result)
      assert Map.has_key?(integration_result, :system)
      assert Map.has_key?(integration_result, :system_health)
      assert Map.has_key?(integration_result, :related_integrations)
      assert Map.has_key?(integration_result, :integration_score)

      assert integration_result.system == system
      assert integration_result.integration_score >= 0.0
      assert integration_result.integration_score <= 1.0
    end

    test "handles unknown systems gracefully" do
      unknown_system = :nonexistent_system

      {:ok, integration_result} = Prismatic.EnhancedCrossSystemValidator.validate_system_integration(unknown_system)

      assert is_map(integration_result)
      assert integration_result.system == unknown_system

      # Should still provide meaningful result
      assert Map.has_key?(integration_result, :system_health)
      assert Map.has_key?(integration_result, :integration_score)
    end
  end

  describe "validation status and dependencies" do
    test "gets current validation status" do
      # Run validation first to populate status
      {:ok, _results} = Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation()

      {:ok, status} = Prismatic.EnhancedCrossSystemValidator.get_validation_status()

      assert is_map(status)
      assert Map.has_key?(status, :health_score)
      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :component_scores)

      assert status.health_score >= 0.0
      assert status.health_score <= 1.0
      assert status.status in [:healthy, :warning, :critical, :unknown]
    end

    test "gets system dependencies" do
      {:ok, dependencies} = Prismatic.EnhancedCrossSystemValidator.get_system_dependencies()

      assert is_map(dependencies)
      assert Map.has_key?(dependencies, :total_systems)
      assert Map.has_key?(dependencies, :dependency_map)
      assert Map.has_key?(dependencies, :dependency_count)

      assert dependencies.total_systems >= 0
      assert dependencies.dependency_count >= 0
      assert is_map(dependencies.dependency_map)
    end
  end

  describe "healing functionality" do
    test "triggers healing actions for systems" do
      system = :dynamic_statistics_engine
      issue_type = :health_check_failed

      {:ok, healing_result} = Prismatic.EnhancedCrossSystemValidator.trigger_healing(system, issue_type)

      assert is_map(healing_result)
      assert Map.has_key?(healing_result, :system)
      assert Map.has_key?(healing_result, :issue_type)
      assert Map.has_key?(healing_result, :healing_action)
      assert Map.has_key?(healing_result, :healing_result)
      assert Map.has_key?(healing_result, :triggered_at)

      assert healing_result.system == system
      assert healing_result.issue_type == issue_type

      healing_action = healing_result.healing_action
      assert is_map(healing_action)
      assert Map.has_key?(healing_action, :action_type)
      assert Map.has_key?(healing_action, :description)
      assert Map.has_key?(healing_action, :priority)
    end

    test "registers custom validation rules" do
      custom_rule = %{
        rule_id: "test_custom_rule",
        system_from: :test_system_a,
        system_to: :test_system_b,
        validation_type: :consistency,
        description: "Test custom validation rule",
        severity: :medium
      }

      {:ok, registered_rule} = Prismatic.EnhancedCrossSystemValidator.register_validation_rule(custom_rule)

      assert registered_rule == custom_rule
    end

    test "rejects invalid validation rules" do
      invalid_rule = %{
        # Missing required fields
        description: "Invalid rule"
      }

      {:error, reason} = Prismatic.EnhancedCrossSystemValidator.register_validation_rule(invalid_rule)

      assert is_binary(reason)
      assert String.contains?(reason, "Invalid")
    end
  end

  describe "error handling" do
    test "validation handles system errors gracefully" do
      # Even if some systems are not available, validation should complete
      {:ok, results} = Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation()

      # Should always return results even with errors
      assert is_map(results)
      assert Map.has_key?(results, :overall_health)

      # Some systems may be unavailable, but validation should not crash
      assert is_list(results.system_validations)
    end

    test "provides meaningful error information" do
      # Validate that error information is included in results
      {:ok, results} = Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation()

      # Check that systems with issues provide error information
      systems_with_issues = Enum.filter(results.system_validations, fn system ->
        not Enum.empty?(system.issues)
      end)

      Enum.each(systems_with_issues, fn system ->
        # Issues should be descriptive strings
        Enum.each(system.issues, fn issue ->
          assert is_binary(issue)
          assert String.length(issue) > 0
        end)

        # Evidence should contain relevant error information
        assert is_map(system.evidence)
      end)
    end
  end
end
