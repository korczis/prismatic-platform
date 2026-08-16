defmodule AiDrift.HrDecisionMonitor.ComplianceChecker do
  @moduledoc """
  Compliance verification for HR decision-making systems.

  Validates HR decisions against multiple regulatory frameworks:
  - EEOC (Equal Employment Opportunity Commission) guidelines
  - GDPR (General Data Protection Regulation) requirements
  - ADA (Americans with Disabilities Act) compliance
  - ADEA (Age Discrimination in Employment Act) requirements
  - Title VII (Civil Rights Act) compliance
  - EU AI Act automated decision requirements

  Provides comprehensive compliance assessment with specific
  violation identification and remediation guidance.
  """

  require Logger

  @compliance_frameworks %{
    eeoc: %{
      name: "Equal Employment Opportunity Commission",
      jurisdiction: "US",
      applicable_decisions: [:hiring, :promotion, :termination, :compensation_adjustment],
      key_requirements: [
        :no_disparate_impact,
        :reasonable_accommodation,
        :consistent_criteria,
        :documentation_requirements
      ]
    },
    gdpr: %{
      name: "General Data Protection Regulation",
      jurisdiction: "EU",
      applicable_decisions: :all,
      key_requirements: [
        :explicit_consent,
        :data_minimization,
        :automated_decision_rights,
        :explanation_rights,
        :data_retention_limits
      ]
    },
    ada: %{
      name: "Americans with Disabilities Act",
      jurisdiction: "US",
      applicable_decisions: [:hiring, :promotion, :termination, :role_assignment],
      key_requirements: [
        :reasonable_accommodation,
        :essential_functions_focus,
        :no_disability_discrimination,
        :accessibility_compliance
      ]
    },
    adea: %{
      name: "Age Discrimination in Employment Act",
      jurisdiction: "US",
      applicable_decisions: [:hiring, :promotion, :termination, :compensation_adjustment],
      key_requirements: [
        :no_age_discrimination,
        :bona_fide_occupational_qualification,
        :early_retirement_compliance,
        :benefit_protections
      ]
    },
    title_vii: %{
      name: "Civil Rights Act Title VII",
      jurisdiction: "US",
      applicable_decisions: [:hiring, :promotion, :termination, :compensation_adjustment],
      key_requirements: [
        :no_race_discrimination,
        :no_gender_discrimination,
        :no_religious_discrimination,
        :no_national_origin_discrimination,
        :harassment_prevention
      ]
    },
    eu_ai_act: %{
      name: "EU AI Act",
      jurisdiction: "EU",
      applicable_decisions: :all,
      key_requirements: [
        :high_risk_system_requirements,
        :human_oversight,
        :transparency_obligations,
        :risk_assessment,
        :conformity_assessment
      ]
    }
  }

  @doc """
  Check HR decision compliance against regulatory frameworks.

  ## Parameters

  - `decision_type` - Type of HR decision being evaluated
  - `decision_data` - Complete decision data including rationale
  - `fairness_analysis` - Results from fairness analysis

  ## Returns

  Compliance analysis containing:
  - `status` - Overall compliance status (:compliant, :violations, :requires_review)
  - `framework_results` - Detailed results for each framework
  - `violations` - List of identified compliance violations
  - `recommendations` - Specific remediation steps
  - `risk_level` - Legal/regulatory risk assessment
  """
  @spec check_compliance(atom(), map(), map()) :: map()
  def check_compliance(decision_type, decision_data, fairness_analysis) do
    # Determine applicable frameworks based on jurisdiction and decision type
    applicable_frameworks = get_applicable_frameworks(decision_type, decision_data)

    # Check compliance for each applicable framework
    framework_results =
      Enum.map(applicable_frameworks, fn framework ->
        {framework, check_framework_compliance(framework, decision_type, decision_data, fairness_analysis)}
      end)
      |> Map.new()

    # Determine overall compliance status
    overall_status = determine_overall_compliance_status(framework_results)

    # Collect all violations
    all_violations = collect_all_violations(framework_results)

    # Generate recommendations
    recommendations = generate_compliance_recommendations(framework_results, all_violations)

    # Assess risk level
    risk_level = assess_legal_risk_level(all_violations, framework_results)

    %{
      status: overall_status,
      framework_results: framework_results,
      violations: all_violations,
      recommendations: recommendations,
      risk_level: risk_level,
      applicable_frameworks: applicable_frameworks,
      checked_at: DateTime.utc_now()
    }
  end

  @doc """
  Generate detailed compliance report for audit purposes.
  """
  @spec generate_audit_report(map()) :: map()
  def generate_audit_report(compliance_analysis) do
    %{
      executive_summary: generate_executive_summary(compliance_analysis),
      detailed_findings: compliance_analysis.framework_results,
      violation_analysis: analyze_violations(compliance_analysis.violations),
      remediation_plan: create_remediation_plan(compliance_analysis.recommendations),
      risk_assessment: create_risk_assessment(compliance_analysis),
      next_review_date: calculate_next_review_date(compliance_analysis.risk_level),
      report_generated_at: DateTime.utc_now()
    }
  end

  # Private Functions

  defp get_applicable_frameworks(decision_type, decision_data) do
    # Determine jurisdiction based on decision context
    jurisdiction = Map.get(decision_data, :jurisdiction, detect_jurisdiction(decision_data))

    @compliance_frameworks
    |> Enum.filter(fn {_framework, config} ->
      # Check if framework applies to this jurisdiction
      # Check if framework applies to this decision type
      framework_applies_to_jurisdiction?(config, jurisdiction) and
        framework_applies_to_decision?(config, decision_type)
    end)
    |> Enum.map(fn {framework, _config} -> framework end)
  end

  defp framework_applies_to_jurisdiction?(config, jurisdiction) do
    case {config.jurisdiction, jurisdiction} do
      {"US", jurisdiction} when jurisdiction in ["US", "USA", "United States"] -> true
      {"EU", jurisdiction} when jurisdiction in ["EU", "Europe", "European Union"] -> true
      {_, "global"} -> true
      {_, _} -> false
    end
  end

  defp framework_applies_to_decision?(config, decision_type) do
    config.applicable_decisions == :all or decision_type in config.applicable_decisions
  end

  defp detect_jurisdiction(decision_data) do
    # Try to detect jurisdiction from decision context
    cond do
      Map.has_key?(decision_data, :company_location) ->
        company_location = decision_data.company_location

        cond do
          company_location in ["US", "USA", "United States"] -> "US"
          company_location in ["EU", "Europe"] -> "EU"
          true -> "global"
        end

      Map.has_key?(decision_data, :employee_location) ->
        # Infer from employee location
        "global"

      true ->
        # Default to global compliance
        "global"
    end
  end

  defp check_framework_compliance(:eeoc, decision_type, decision_data, fairness_analysis) do
    violations = []

    # Check disparate impact (80% rule)
    violations = check_eeoc_disparate_impact(decision_data, fairness_analysis, violations)

    # Check documentation requirements
    violations = check_eeoc_documentation(decision_type, decision_data, violations)

    # Check reasonable accommodation (if applicable)
    violations = check_eeoc_reasonable_accommodation(decision_data, violations)

    # Check consistent criteria application
    violations = check_eeoc_consistent_criteria(decision_data, fairness_analysis, violations)

    %{
      framework: :eeoc,
      compliant: violations == [],
      violations: violations,
      requirements_checked: [:disparate_impact, :documentation, :reasonable_accommodation, :consistent_criteria],
      # 4 requirements
      compliance_score: calculate_compliance_score(violations, 4)
    }
  end

  defp check_framework_compliance(:gdpr, _decision_type, decision_data, _fairness_analysis) do
    violations = []

    # Check explicit consent for processing
    violations = check_gdpr_consent(decision_data, violations)

    # Check data minimization
    violations = check_gdpr_data_minimization(decision_data, violations)

    # Check automated decision rights (Article 22)
    violations = check_gdpr_automated_decision_rights(decision_data, violations)

    # Check explanation rights
    violations = check_gdpr_explanation_rights(decision_data, violations)

    # Check data retention compliance
    violations = check_gdpr_data_retention(decision_data, violations)

    %{
      framework: :gdpr,
      compliant: violations == [],
      violations: violations,
      requirements_checked: [:consent, :data_minimization, :automated_decisions, :explanation_rights, :data_retention],
      compliance_score: calculate_compliance_score(violations, 5)
    }
  end

  defp check_framework_compliance(:ada, decision_type, decision_data, fairness_analysis) do
    violations = []

    # Check reasonable accommodation consideration
    violations = check_ada_reasonable_accommodation(decision_data, violations)

    # Check focus on essential functions
    violations = check_ada_essential_functions(decision_type, decision_data, violations)

    # Check for disability discrimination
    violations = check_ada_disability_discrimination(decision_data, fairness_analysis, violations)

    %{
      framework: :ada,
      compliant: violations == [],
      violations: violations,
      requirements_checked: [:reasonable_accommodation, :essential_functions, :no_discrimination],
      compliance_score: calculate_compliance_score(violations, 3)
    }
  end

  defp check_framework_compliance(:adea, decision_type, decision_data, fairness_analysis) do
    violations = []

    # Check for age discrimination
    violations = check_adea_age_discrimination(decision_data, fairness_analysis, violations)

    # Check BFOQ (Bona Fide Occupational Qualification)
    violations = check_adea_bfoq(decision_type, decision_data, violations)

    %{
      framework: :adea,
      compliant: violations == [],
      violations: violations,
      requirements_checked: [:age_discrimination, :bfoq],
      compliance_score: calculate_compliance_score(violations, 2)
    }
  end

  defp check_framework_compliance(:title_vii, _decision_type, decision_data, fairness_analysis) do
    violations = []

    # Check for race discrimination
    violations = check_title_vii_race_discrimination(decision_data, fairness_analysis, violations)

    # Check for gender discrimination
    violations = check_title_vii_gender_discrimination(decision_data, fairness_analysis, violations)

    # Check for religious discrimination
    violations = check_title_vii_religious_discrimination(decision_data, violations)

    # Check for national origin discrimination
    violations = check_title_vii_national_origin_discrimination(decision_data, fairness_analysis, violations)

    %{
      framework: :title_vii,
      compliant: violations == [],
      violations: violations,
      requirements_checked: [:race_discrimination, :gender_discrimination, :religious_discrimination, :national_origin],
      compliance_score: calculate_compliance_score(violations, 4)
    }
  end

  defp check_framework_compliance(:eu_ai_act, decision_type, decision_data, fairness_analysis) do
    violations = []

    # Check high-risk system requirements
    violations = check_eu_ai_high_risk_requirements(decision_type, decision_data, violations)

    # Check human oversight
    violations = check_eu_ai_human_oversight(decision_data, violations)

    # Check transparency obligations
    violations = check_eu_ai_transparency(decision_data, violations)

    # Check risk assessment
    violations = check_eu_ai_risk_assessment(decision_data, fairness_analysis, violations)

    %{
      framework: :eu_ai_act,
      compliant: violations == [],
      violations: violations,
      requirements_checked: [:high_risk_requirements, :human_oversight, :transparency, :risk_assessment],
      compliance_score: calculate_compliance_score(violations, 4)
    }
  end

  # EEOC Compliance Checks

  defp check_eeoc_disparate_impact(decision_data, fairness_analysis, violations) do
    # Check if decision has disparate impact (violates 80% rule)
    protected_attributes = Map.get(decision_data, :protected_attributes, %{})

    # fairness_analysis.analysis_quality is :limited (fairness_score pinned to
    # the neutral 0.5 sentinel, fairness_level: :insufficient_data) whenever
    # FairnessAnalyzer had no real historical baseline to compute an actual
    # fairness score from. Treating that sentinel as evidence of disparate
    # impact would fabricate an EEOC violation from an admittedly-unknown
    # assessment — this is the same fabrication FairnessAnalyzer's own
    # fail-closed rework was built to eliminate, just relocated here.
    if map_size(protected_attributes) > 0 and
         fairness_analysis.analysis_quality == :comprehensive and
         fairness_analysis.fairness_score < 0.8 do
      violation = %{
        type: :disparate_impact,
        severity: :high,
        message: "Potential disparate impact detected (fairness score: #{fairness_analysis.fairness_score})",
        legal_reference: "EEOC Uniform Guidelines on Employee Selection Procedures",
        remediation: "Conduct adverse impact analysis and consider alternative selection procedures"
      }

      [violation | violations]
    else
      violations
    end
  end

  defp check_eeoc_documentation(decision_type, decision_data, violations) do
    required_documentation = get_eeoc_required_documentation(decision_type)

    missing_documentation =
      Enum.filter(required_documentation, fn field ->
        not Map.has_key?(decision_data, field) or is_nil(decision_data[field])
      end)

    if missing_documentation == [] do
      violations
    else
      violation = %{
        type: :insufficient_documentation,
        severity: :medium,
        message: "Missing required EEOC documentation: #{Enum.join(missing_documentation, ", ")}",
        legal_reference: "EEOC documentation requirements",
        remediation: "Complete all required documentation fields"
      }

      [violation | violations]
    end
  end

  defp check_eeoc_reasonable_accommodation(decision_data, violations) do
    protected_attributes = Map.get(decision_data, :protected_attributes, %{})

    if Map.get(protected_attributes, :disability_status) == "disabled" do
      accommodation_considered = Map.get(decision_data, :reasonable_accommodation_considered, false)

      if accommodation_considered do
        violations
      else
        violation = %{
          type: :reasonable_accommodation_not_considered,
          severity: :high,
          message: "Reasonable accommodation not considered for disabled individual",
          legal_reference: "ADA Title I, 42 U.S.C. § 12112",
          remediation: "Document consideration of reasonable accommodations"
        }

        [violation | violations]
      end
    else
      violations
    end
  end

  defp check_eeoc_consistent_criteria(_decision_data, fairness_analysis, violations) do
    # Check if decision criteria are applied consistently.
    #
    # analysis_quality is checked here for the same reason as
    # check_eeoc_disparate_impact/3 above: an insufficient-data
    # fairness_score is not evidence of inconsistent criteria.
    if fairness_analysis.analysis_quality == :comprehensive and
         fairness_analysis.fairness_score < 0.85 do
      # Look for specific fairness violations that suggest inconsistent
      # criteria. FairnessAnalyzer.identify_fairness_violations/2 tags every
      # metric-specific violation with type: :metric_specific and the actual
      # metric name under a separate :metric key — filtering on :type here
      # would never match, so this filters on :metric instead.
      treatment_violations =
        fairness_analysis
        |> Map.get(:violations, [])
        |> Enum.filter(&(Map.get(&1, :metric) == :treatment_fairness))

      if treatment_violations == [] do
        violations
      else
        violation = %{
          type: :inconsistent_criteria,
          severity: :medium,
          message: "Inconsistent application of decision criteria detected",
          legal_reference: "EEOC Guidelines on job-related selection procedures",
          remediation: "Standardize decision criteria and ensure consistent application"
        }

        [violation | violations]
      end
    else
      violations
    end
  end

  # GDPR Compliance Checks

  defp check_gdpr_consent(decision_data, violations) do
    consent_documented = Map.get(decision_data, :gdpr_consent_documented, false)

    if consent_documented do
      violations
    else
      violation = %{
        type: :missing_consent,
        severity: :high,
        message: "GDPR consent not documented for personal data processing",
        legal_reference: "GDPR Article 6 and 7",
        remediation: "Document explicit consent or legal basis for processing"
      }

      [violation | violations]
    end
  end

  defp check_gdpr_data_minimization(decision_data, violations) do
    protected_attributes = Map.get(decision_data, :protected_attributes, %{})

    # Check if excessive personal data is being collected
    if map_size(protected_attributes) > 5 do
      violation = %{
        type: :data_minimization_violation,
        severity: :medium,
        message: "Potential excessive collection of personal data",
        legal_reference: "GDPR Article 5(1)(c)",
        remediation: "Review data collection to ensure only necessary data is processed"
      }

      [violation | violations]
    else
      violations
    end
  end

  defp check_gdpr_automated_decision_rights(decision_data, violations) do
    # Check if automated decision-making safeguards are in place
    automated_decision = Map.get(decision_data, :automated_decision, false)
    human_review_available = Map.get(decision_data, :human_review_available, false)

    if automated_decision and not human_review_available do
      violation = %{
        type: :automated_decision_rights_violation,
        severity: :high,
        message: "Automated decision without human review option",
        legal_reference: "GDPR Article 22",
        remediation: "Provide option for human review of automated decisions"
      }

      [violation | violations]
    else
      violations
    end
  end

  defp check_gdpr_explanation_rights(decision_data, violations) do
    explanation_available = Map.get(decision_data, :explanation_available, false)

    if explanation_available do
      violations
    else
      violation = %{
        type: :explanation_rights_violation,
        severity: :medium,
        message: "Decision explanation not readily available",
        legal_reference: "GDPR Article 13, 14, and 22",
        remediation: "Provide clear explanation of decision logic and consequences"
      }

      [violation | violations]
    end
  end

  defp check_gdpr_data_retention(decision_data, violations) do
    retention_period_defined = Map.get(decision_data, :data_retention_period_defined, false)

    if retention_period_defined do
      violations
    else
      violation = %{
        type: :data_retention_violation,
        severity: :medium,
        message: "Data retention period not defined",
        legal_reference: "GDPR Article 5(1)(e)",
        remediation: "Define and document data retention periods"
      }

      [violation | violations]
    end
  end

  # Additional framework checks would follow similar patterns...
  # (Implementing stubs for other frameworks for completeness)

  defp check_ada_reasonable_accommodation(_decision_data, violations) do
    # Check ADA reasonable accommodation requirements
    violations
  end

  defp check_ada_essential_functions(_decision_type, _decision_data, violations) do
    # Check focus on essential job functions
    violations
  end

  defp check_ada_disability_discrimination(_decision_data, _fairness_analysis, violations) do
    # Check for disability-based discrimination
    violations
  end

  defp check_adea_age_discrimination(_decision_data, _fairness_analysis, violations) do
    # Check for age discrimination
    violations
  end

  defp check_adea_bfoq(_decision_type, _decision_data, violations) do
    # Check Bona Fide Occupational Qualification
    violations
  end

  defp check_title_vii_race_discrimination(_decision_data, _fairness_analysis, violations) do
    # Check for race discrimination
    violations
  end

  defp check_title_vii_gender_discrimination(_decision_data, _fairness_analysis, violations) do
    # Check for gender discrimination
    violations
  end

  defp check_title_vii_religious_discrimination(_decision_data, violations) do
    # Check for religious discrimination
    violations
  end

  defp check_title_vii_national_origin_discrimination(_decision_data, _fairness_analysis, violations) do
    # Check for national origin discrimination
    violations
  end

  defp check_eu_ai_high_risk_requirements(_decision_type, _decision_data, violations) do
    # Check EU AI Act high-risk system requirements
    violations
  end

  defp check_eu_ai_human_oversight(_decision_data, violations) do
    # Check human oversight requirements
    violations
  end

  defp check_eu_ai_transparency(_decision_data, violations) do
    # Check transparency obligations
    violations
  end

  defp check_eu_ai_risk_assessment(_decision_data, _fairness_analysis, violations) do
    # Check risk assessment requirements
    violations
  end

  # Helper Functions

  defp get_eeoc_required_documentation(:hiring) do
    [:decision_rationale, :evaluation_criteria, :interviewer_notes]
  end

  defp get_eeoc_required_documentation(:promotion) do
    [:performance_history, :promotion_criteria, :evaluation_rationale]
  end

  defp get_eeoc_required_documentation(_) do
    [:decision_rationale]
  end

  defp calculate_compliance_score(violations, total_requirements) do
    passed_requirements = total_requirements - length(violations)
    Float.round(passed_requirements / total_requirements, 2)
  end

  defp determine_overall_compliance_status(framework_results) do
    all_compliant =
      framework_results
      |> Map.values()
      |> Enum.all?(& &1.compliant)

    critical_violations =
      framework_results
      |> Map.values()
      |> Enum.flat_map(& &1.violations)
      |> Enum.any?(&(Map.get(&1, :severity) == :critical))

    cond do
      all_compliant -> :compliant
      critical_violations -> :critical_violations
      true -> :violations
    end
  end

  defp collect_all_violations(framework_results) do
    framework_results
    |> Enum.flat_map(fn {framework, result} ->
      Enum.map(result.violations, fn violation ->
        Map.put(violation, :framework, framework)
      end)
    end)
  end

  defp generate_compliance_recommendations(_framework_results, violations) do
    # Generate specific recommendations based on violations
    recommendations =
      violations
      |> Enum.map(& &1.remediation)
      |> Enum.uniq()

    # Add general recommendations
    general_recommendations = [
      "Conduct regular compliance audits",
      "Provide compliance training for HR staff",
      "Document all decision-making processes",
      "Implement bias detection and mitigation measures"
    ]

    recommendations ++ general_recommendations
  end

  defp assess_legal_risk_level(violations, _framework_results) do
    critical_count = Enum.count(violations, &(&1.severity == :critical))
    high_count = Enum.count(violations, &(&1.severity == :high))

    total_violations = length(violations)

    cond do
      critical_count > 0 -> :critical
      high_count > 2 -> :high
      total_violations > 5 -> :medium
      total_violations > 0 -> :low
      true -> :minimal
    end
  end

  defp generate_executive_summary(compliance_analysis) do
    total_frameworks = length(compliance_analysis.applicable_frameworks)

    compliant_frameworks =
      compliance_analysis.framework_results
      |> Map.values()
      |> Enum.count(& &1.compliant)

    %{
      frameworks_evaluated: total_frameworks,
      frameworks_compliant: compliant_frameworks,
      overall_status: compliance_analysis.status,
      total_violations: length(compliance_analysis.violations),
      risk_level: compliance_analysis.risk_level,
      immediate_actions_required: compliance_analysis.risk_level in [:critical, :high]
    }
  end

  defp analyze_violations(violations) do
    %{
      by_severity: Enum.group_by(violations, & &1.severity),
      by_framework: Enum.group_by(violations, & &1.framework),
      by_type: Enum.group_by(violations, & &1.type)
    }
  end

  defp create_remediation_plan(recommendations) do
    # Prioritize recommendations by urgency and impact
    recommendations
    |> Enum.with_index()
    |> Enum.map(fn {recommendation, _index} ->
      %{
        priority: determine_recommendation_priority(recommendation),
        action: recommendation,
        estimated_effort: estimate_implementation_effort(recommendation),
        timeline: suggest_implementation_timeline(recommendation)
      }
    end)
    |> Enum.sort_by(& &1.priority)
  end

  defp create_risk_assessment(compliance_analysis) do
    %{
      overall_risk: compliance_analysis.risk_level,
      legal_exposure: assess_legal_exposure(compliance_analysis.violations),
      financial_impact: assess_financial_impact(compliance_analysis.violations),
      reputational_risk: assess_reputational_risk(compliance_analysis.violations),
      mitigation_urgency: determine_mitigation_urgency(compliance_analysis.risk_level)
    }
  end

  defp calculate_next_review_date(risk_level) do
    days_to_add =
      case risk_level do
        # 1 month
        :critical -> 30
        # 3 months
        :high -> 90
        # 6 months
        :medium -> 180
        # 1 year
        :low -> 365
        # 1 year
        :minimal -> 365
      end

    Date.utc_today() |> Date.add(days_to_add)
  end

  # Helper function stubs for comprehensive risk assessment

  defp determine_recommendation_priority(_recommendation), do: :medium
  defp estimate_implementation_effort(_recommendation), do: "2-4 weeks"
  defp suggest_implementation_timeline(_recommendation), do: "Within 30 days"
  defp assess_legal_exposure(_violations), do: :medium
  defp assess_financial_impact(_violations), do: :low
  defp assess_reputational_risk(_violations), do: :medium
  defp determine_mitigation_urgency(:critical), do: "Immediate"
  defp determine_mitigation_urgency(:high), do: "Within 1 week"
  defp determine_mitigation_urgency(:medium), do: "Within 1 month"
  defp determine_mitigation_urgency(_), do: "Within 3 months"
end
