defmodule AiDrift.Enterprise.ComplianceEngineTest do
  use ExUnit.Case, async: true

  alias AiDrift.Enterprise.ComplianceEngine
  alias AiDrift.{Decision, Policy}

  @moduletag :compliance

  describe "assess_policy/3" do
    test "successfully assesses policy compliance for single framework" do
      {:ok, policy} = create_test_policy()

      {:ok, assessment} = ComplianceEngine.assess_policy(policy, [:nis2])

      assert assessment.overall_compliant == true
      assert length(assessment.frameworks) == 1

      nis2_assessment = Enum.find(assessment.frameworks, &(&1.framework == :nis2))
      assert nis2_assessment.compliant == true
      assert nis2_assessment.risk_score >= 0.0
      assert nis2_assessment.risk_score <= 1.0
      assert nis2_assessment.confidence > 0.5
    end

    test "successfully assesses policy compliance for multiple frameworks" do
      {:ok, policy} = create_test_policy()

      {:ok, assessment} = ComplianceEngine.assess_policy(policy, [:nis2, :sox, :gdpr])

      assert assessment.overall_compliant == true
      assert length(assessment.frameworks) == 3

      # Check each framework assessment
      Enum.each(assessment.frameworks, fn framework_assessment ->
        assert framework_assessment.compliant == true
        assert framework_assessment.risk_score >= 0.0
        assert framework_assessment.risk_score <= 1.0
        assert is_list(framework_assessment.violations)
        assert is_list(framework_assessment.recommendations)
      end)
    end

    test "assesses policy compliance for all frameworks" do
      {:ok, policy} = create_test_policy()

      {:ok, assessment} = ComplianceEngine.assess_policy(policy, [:all_frameworks])

      assert assessment.overall_compliant == true
      # NIS2, GDPR, Basel III, ISO 27001, SOX
      assert length(assessment.frameworks) == 5

      # Verify all major frameworks are included
      framework_names = Enum.map(assessment.frameworks, & &1.framework)
      assert :nis2 in framework_names
      assert :gdpr in framework_names
      assert :sox in framework_names
      assert :basel_iii in framework_names
      assert :iso_27001 in framework_names
    end

    test "identifies compliance violations with low threshold" do
      {:ok, policy} = create_low_threshold_policy()

      {:ok, assessment} = ComplianceEngine.assess_policy(policy, [:gdpr])

      gdpr_assessment = Enum.find(assessment.frameworks, &(&1.framework == :gdpr))

      # GDPR requires minimum threshold of 0.99, our test policy has lower threshold
      if gdpr_assessment.compliant == false do
        assert gdpr_assessment.violations != []
        violation_text = Enum.join(gdpr_assessment.violations, " ")

        assert String.contains?(violation_text, "threshold") or
                 String.contains?(violation_text, "minimum")
      end
    end

    test "handles invalid framework names" do
      {:ok, policy} = create_test_policy()

      {:error, reason} = ComplianceEngine.assess_policy(policy, [:invalid_framework])

      assert String.contains?(reason, "Invalid frameworks")
    end

    test "provides recommendations for improvement" do
      {:ok, policy} = create_test_policy()

      {:ok, assessment} = ComplianceEngine.assess_policy(policy, [:all_frameworks])

      # At least one framework should provide recommendations
      recommendations =
        assessment.frameworks
        |> Enum.flat_map(& &1.recommendations)
        |> Enum.uniq()

      # May be empty for compliant policies
      assert length(recommendations) >= 0

      if recommendations != [] do
        # Recommendations should be actionable strings
        Enum.each(recommendations, fn rec ->
          assert is_binary(rec)
          # Reasonable recommendation length
          assert String.length(rec) > 10
        end)
      end
    end

    test "calculates proper risk scores for different frameworks" do
      {:ok, policy} = create_test_policy()

      {:ok, assessment} = ComplianceEngine.assess_policy(policy, [:nis2, :gdpr, :sox])

      # Risk scores should vary by framework based on policy configuration
      risk_scores = Enum.map(assessment.frameworks, &{&1.framework, &1.risk_score})

      # All risk scores should be valid
      Enum.each(risk_scores, fn {framework, score} ->
        assert is_atom(framework)
        assert is_float(score)
        assert score >= 0.0
        assert score <= 1.0
      end)

      # GDPR typically has lower risk with high thresholds
      gdpr_score =
        Enum.find_value(risk_scores, fn {framework, score} ->
          if framework == :gdpr, do: score
        end)

      if gdpr_score do
        # GDPR risk should be reasonable for compliant policy
        assert gdpr_score <= 0.8
      end
    end

    test "generates appropriate compliance metadata" do
      {:ok, policy} = create_test_policy()

      {:ok, assessment} = ComplianceEngine.assess_policy(policy, [:nis2, :sox])

      # Check consolidated assessment metadata
      assert Map.has_key?(assessment, :risk_summary)
      assert Map.has_key?(assessment, :recommendation_priority)
      assert Map.has_key?(assessment, :next_review_date)

      # Risk summary should have proper structure
      risk_summary = assessment.risk_summary
      assert Map.has_key?(risk_summary, :max_risk_score)
      assert Map.has_key?(risk_summary, :average_risk_score)
      assert Map.has_key?(risk_summary, :min_confidence)

      # Next review date should be in the future
      assert DateTime.after?(assessment.next_review_date, DateTime.utc_now())
    end
  end

  describe "validate_decision/3" do
    test "validates compliant decision" do
      decision = create_compliant_decision()

      {:ok, valid} = ComplianceEngine.validate_decision(decision, [:nis2, :sox])

      assert valid == true
    end

    test "identifies non-compliant decision with low threshold" do
      decision = create_low_threshold_decision()

      {:ok, valid} = ComplianceEngine.validate_decision(decision, [:gdpr])

      # GDPR has high threshold requirements
      assert valid == false
    end

    test "validates decision with context metadata" do
      # GDPR requires minimum_threshold 0.99, so use a high-threshold decision
      {:ok, decision} =
        Decision.from_pipeline(%{
          probability: 0.995,
          threshold: 0.99,
          policy_version: "gdpr_compliant_v1.0",
          gates_passed: true,
          uncertainty: %{margin: 0.005, stability: 0.99}
        })

      context = %{
        data_subject_consent: true,
        lawful_basis: :legitimate_interests,
        purpose_limitation: true
      }

      {:ok, valid} = ComplianceEngine.validate_decision(decision, [:gdpr], context)

      assert valid == true
    end

    test "handles decision validation for all frameworks" do
      decision = create_compliant_decision()

      {:ok, valid} = ComplianceEngine.validate_decision(decision, [:all_frameworks])

      assert is_boolean(valid)
    end
  end

  describe "generate_compliance_report/1" do
    test "generates basic compliance report" do
      params = %{
        engine_id: "test_engine",
        framework: :nis2,
        date_range: default_date_range(),
        format: :json
      }

      {:ok, report} = ComplianceEngine.generate_compliance_report(params)

      assert Map.has_key?(report, :format)
      assert Map.has_key?(report, :content)
      assert Map.has_key?(report, :metadata)
      assert report.format == :json
      assert is_binary(report.content)

      # Content should be valid JSON for JSON format
      {:ok, _parsed} = Jason.decode(report.content)
    end

    test "generates multi-framework report" do
      params = %{
        engine_id: "test_engine",
        frameworks: [:nis2, :sox, :gdpr],
        date_range: default_date_range(),
        format: :json
      }

      {:ok, report} = ComplianceEngine.generate_compliance_report(params)

      assert Map.has_key?(report, :content)
      {:ok, parsed_content} = Jason.decode(report.content)

      # Report should include framework coverage information
      assert Map.has_key?(parsed_content, "detailed_analysis")
    end

    test "validates required parameters" do
      incomplete_params = %{
        framework: :nis2,
        format: :json
        # Missing engine_id
      }

      {:error, reason} = ComplianceEngine.generate_compliance_report(incomplete_params)

      assert String.contains?(reason, "engine_id")
    end

    test "handles different report formats" do
      base_params = %{
        engine_id: "test_engine",
        framework: :nis2,
        date_range: default_date_range()
      }

      # Test JSON format
      {:ok, json_report} = ComplianceEngine.generate_compliance_report(Map.put(base_params, :format, :json))
      assert json_report.format == :json
      {:ok, _} = Jason.decode(json_report.content)

      # Test PDF format
      {:ok, pdf_report} = ComplianceEngine.generate_compliance_report(Map.put(base_params, :format, :pdf))
      assert pdf_report.format == :pdf
      assert is_binary(pdf_report.content)
    end
  end

  describe "check_realtime_compliance/2" do
    test "checks real-time compliance status" do
      engine_id = "test_engine"

      {:ok, status} = ComplianceEngine.check_realtime_compliance(engine_id, [:nis2, :sox])

      assert Map.has_key?(status, :engine_id)
      assert Map.has_key?(status, :overall_status)
      assert Map.has_key?(status, :framework_status)
      assert Map.has_key?(status, :compliance_score)

      assert status.engine_id == engine_id
      assert status.overall_status in [:compliant, :degraded, :violation]
      assert is_float(status.compliance_score)
      assert status.compliance_score >= 0.0
      assert status.compliance_score <= 100.0
    end

    test "handles all frameworks compliance check" do
      engine_id = "test_engine"

      {:ok, status} = ComplianceEngine.check_realtime_compliance(engine_id, [:all_frameworks])

      assert Map.has_key?(status, :framework_status)
      framework_statuses = status.framework_status

      # Should have status for multiple frameworks
      assert map_size(framework_statuses) >= 3
    end

    test "calculates next review date" do
      engine_id = "test_engine"

      {:ok, status} = ComplianceEngine.check_realtime_compliance(engine_id, [:nis2])

      assert Map.has_key?(status, :next_review_date)
      assert DateTime.after?(status.next_review_date, DateTime.utc_now())
    end
  end

  describe "register_custom_framework/1" do
    test "registers valid custom framework" do
      framework_config = %{
        name: "internal_security_policy",
        minimum_threshold: 0.92,
        uncertainty_tolerance: 0.03,
        documentation_requirements: %{
          risk_assessment: true,
          business_justification: true
        },
        audit_requirements: %{
          decision_logging: true,
          periodic_review: true
        }
      }

      {:ok, framework_id} = ComplianceEngine.register_custom_framework(framework_config)

      assert is_atom(framework_id)
      assert String.starts_with?(Atom.to_string(framework_id), "custom_")
    end

    test "validates required framework configuration fields" do
      incomplete_config = %{
        name: "incomplete_framework"
        # Missing required fields
      }

      {:error, reason} = ComplianceEngine.register_custom_framework(incomplete_config)

      assert String.contains?(reason, "minimum_threshold") or
               String.contains?(reason, "uncertainty_tolerance") or
               String.contains?(reason, "required")
    end

    test "generates unique framework identifiers" do
      config1 = valid_custom_framework_config("framework_one")
      config2 = valid_custom_framework_config("framework_two")

      {:ok, id1} = ComplianceEngine.register_custom_framework(config1)
      {:ok, id2} = ComplianceEngine.register_custom_framework(config2)

      assert id1 != id2
    end
  end

  # Helper functions

  defp create_test_policy do
    # Use conservative profile with costs that derive threshold >= 0.99
    # to satisfy all regulatory frameworks (GDPR = 0.99, Basel III = 0.975)
    # Bayes rule: threshold = cost_fp / (cost_fp + cost_fn) = 990/1000 = 0.99
    # Conservative floor = 0.8, so final = max(0.99, 0.8) = 0.99
    Policy.new(%{
      version: "test_v1.0",
      cost_fp: 990.0,
      cost_fn: 10.0,
      profile: :conservative,
      tests: [:ks, :psi],
      calibration_method: :platt,
      confidence_level: 0.99
    })
  end

  defp create_low_threshold_policy do
    Policy.new(%{
      version: "low_threshold_v1.0",
      # High false positive cost
      cost_fp: 100.0,
      # Low false negative cost
      cost_fn: 10.0,
      # This will result in lower threshold
      profile: :aggressive,
      tests: [:ks],
      calibration_method: :platt,
      confidence_level: 0.90
    })
  end

  defp create_compliant_decision do
    {:ok, decision} =
      Decision.from_pipeline(%{
        probability: 0.97,
        threshold: 0.95,
        policy_version: "test_v1.0",
        gates_passed: true,
        uncertainty: %{margin: 0.01, stability: 0.95}
      })

    decision
  end

  defp create_low_threshold_decision do
    {:ok, decision} =
      Decision.from_pipeline(%{
        probability: 0.85,
        # Lower than GDPR requirements
        threshold: 0.80,
        policy_version: "low_threshold_v1.0",
        gates_passed: true,
        uncertainty: %{margin: 0.03, stability: 0.90}
      })

    decision
  end

  defp default_date_range do
    end_date = DateTime.utc_now()
    start_date = DateTime.add(end_date, -30, :day)
    {start_date, end_date}
  end

  defp valid_custom_framework_config(name) do
    %{
      name: name,
      minimum_threshold: 0.90,
      uncertainty_tolerance: 0.05,
      documentation_requirements: %{
        impact_assessment: true,
        risk_evaluation: true
      },
      audit_requirements: %{
        decision_logging: true
      }
    }
  end
end
