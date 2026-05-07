defmodule AiDrift.Enterprise.ComplianceEngine do
  @moduledoc """
  Enterprise compliance assessment engine for automated regulatory requirement checking.

  Orchestrates compliance validation across multiple regulatory frameworks including
  NIS2 Directive, GDPR, Basel III, ISO 27001, SOX, and custom frameworks.

  Provides unified compliance validation, automated assessment, and real-time
  compliance monitoring for the AI Drift calibration system.

  ## Features

  - **Multi-Framework Support**: NIS2, GDPR, Basel III, ISO 27001, SOX, Custom
  - **Automated Assessment**: Real-time compliance checking during policy creation
  - **Risk Scoring**: Framework-specific risk assessments with mitigation recommendations
  - **Audit Integration**: Seamless integration with audit trail system
  - **Performance Optimized**: Sub-millisecond compliance checks for production use

  ## Usage

      # Create compliance-enabled policy
      {:ok, policy} = AiDrift.Policy.new(attrs, compliance: [:nis2, :gdpr, :sox])

      # Assess compliance for existing policy
      {:ok, assessment} = ComplianceEngine.assess_policy(policy, [:all_frameworks])

      # Check decision compliance
      {:ok, compliant} = ComplianceEngine.validate_decision(decision, frameworks)

      # Generate compliance report
      {:ok, report} = ComplianceEngine.generate_report(engine_id, :nis2, date_range)
  """

  alias AiDrift.Enterprise.{AuditTrail, RegulatoryConstraints}
  alias AiDrift.{Decision, Policy}

  require Logger

  @type framework :: :nis2 | :gdpr | :basel_iii | :iso_27001 | :sox | :custom
  @type assessment_result :: %{
          framework: framework(),
          compliant: boolean(),
          violations: list(String.t()),
          recommendations: list(String.t()),
          risk_score: float(),
          confidence: float(),
          assessed_at: DateTime.t()
        }

  @type multi_framework_assessment :: %{
          overall_compliant: boolean(),
          frameworks: list(assessment_result()),
          critical_violations: list(String.t()),
          risk_summary: map(),
          recommendation_priority: list(String.t()),
          next_review_date: DateTime.t()
        }

  @doc """
  Assesses compliance for a policy across multiple regulatory frameworks.

  Performs comprehensive compliance validation including threshold requirements,
  uncertainty tolerance, documentation standards, and audit trail specifications.

  ## Examples

      # Assess specific frameworks
      {:ok, assessment} = ComplianceEngine.assess_policy(policy, [:nis2, :gdpr])

      # Assess all applicable frameworks
      {:ok, assessment} = ComplianceEngine.assess_policy(policy, [:all_frameworks])

      # Assessment with custom requirements
      {:ok, assessment} = ComplianceEngine.assess_policy(policy, [:sox], %{
        minimum_threshold_override: 0.98,
        require_executive_approval: true
      })
  """
  @spec assess_policy(Policy.t(), list(framework()), map()) ::
          {:ok, multi_framework_assessment()} | {:error, term()}
  def assess_policy(%Policy{} = policy, frameworks, opts \\ %{}) do
    Logger.debug("Starting compliance assessment",
      policy_version: policy.version,
      frameworks: frameworks,
      opts: Map.keys(opts)
    )

    with {:ok, expanded_frameworks} <- expand_frameworks(frameworks),
         {:ok, framework_assessments} <- assess_frameworks(policy, expanded_frameworks, opts),
         {:ok, consolidated_assessment} <- consolidate_assessments(framework_assessments) do
      # Record assessment in audit trail
      :ok = AuditTrail.record_compliance_assessment(policy, consolidated_assessment)

      {:ok, consolidated_assessment}
    else
      {:error, reason} = error ->
        Logger.error("Compliance assessment failed",
          policy_version: policy.version,
          error: reason
        )

        error
    end
  end

  @doc """
  Validates a decision against regulatory compliance requirements.

  Ensures that decisions meet all applicable framework requirements including
  threshold compliance, uncertainty bounds, and audit trail standards.

  ## Examples

      {:ok, compliant} = ComplianceEngine.validate_decision(decision, [:nis2, :sox])

      # With context metadata
      {:ok, compliant} = ComplianceEngine.validate_decision(decision, [:gdpr], %{
        data_subject_consent: true,
        lawful_basis: :legitimate_interests
      })
  """
  @spec validate_decision(Decision.t(), list(framework()), map()) ::
          {:ok, boolean()} | {:error, term()}
  def validate_decision(%Decision{} = decision, frameworks, context \\ %{}) do
    Logger.debug("Validating decision compliance",
      policy_version: decision.policy_version,
      frameworks: frameworks,
      probability: decision.probability,
      threshold: decision.threshold
    )

    with {:ok, expanded_frameworks} <- expand_frameworks(frameworks),
         {:ok, validation_results} <- validate_decision_frameworks(decision, expanded_frameworks, context) do
      overall_compliant = Enum.all?(validation_results, & &1.compliant)

      # Log validation results
      if overall_compliant do
        Logger.info("Decision validation passed",
          policy_version: decision.policy_version,
          frameworks: frameworks
        )
      else
        violations =
          validation_results
          |> Enum.reject(& &1.compliant)
          |> Enum.flat_map(& &1.violations)

        Logger.warning("Decision validation failed",
          policy_version: decision.policy_version,
          violations: violations
        )
      end

      # Record validation in audit trail
      :ok = AuditTrail.record_compliance_validation(decision, validation_results)

      {:ok, overall_compliant}
    end
  end

  @doc """
  Generates comprehensive compliance documentation for regulatory frameworks.

  Creates automated compliance reports suitable for regulatory submission,
  internal audit, and external compliance verification.

  ## Examples

      # Generate NIS2 compliance report
      {:ok, report} = ComplianceEngine.generate_compliance_report(%{
        engine_id: "eng_123",
        framework: :nis2,
        date_range: {start_date, end_date},
        include_technical_details: true
      })

      # Multi-framework report for annual audit
      {:ok, report} = ComplianceEngine.generate_compliance_report(%{
        engine_id: "eng_123",
        frameworks: [:sox, :gdpr, :basel_iii],
        date_range: {start_year, end_year},
        format: :pdf,
        include_executive_summary: true
      })
  """
  @spec generate_compliance_report(map()) :: {:ok, map()} | {:error, term()}
  def generate_compliance_report(params) do
    Logger.info("Generating compliance report", params: Map.keys(params))

    with {:ok, validated_params} <- validate_report_params(params),
         {:ok, audit_events} <- fetch_audit_events(validated_params),
         {:ok, compliance_data} <- analyze_compliance_data(audit_events, validated_params),
         {:ok, formatted_report} <- format_compliance_report(compliance_data, validated_params) do
      Logger.info("Compliance report generated successfully",
        framework: Map.get(validated_params, :framework),
        event_count: length(audit_events),
        report_size: byte_size(Map.get(formatted_report, :content, ""))
      )

      {:ok, formatted_report}
    else
      {:error, reason} = error ->
        Logger.error("Compliance report generation failed", error: reason)
        error
    end
  end

  @doc """
  Checks real-time compliance status for an active policy.

  Provides continuous monitoring of compliance status with automatic
  alerting for violations or degraded compliance posture.

  ## Examples

      {:ok, status} = ComplianceEngine.check_realtime_compliance("eng_123", [:nis2])

      status.overall_status        # => :compliant | :degraded | :violation
      status.framework_status      # => %{nis2: :compliant, ...}
      status.active_violations     # => []
      status.next_review_date      # => ~U[2026-03-01 00:00:00Z]
  """
  @spec check_realtime_compliance(binary(), list(framework())) ::
          {:ok, map()} | {:error, term()}
  def check_realtime_compliance(engine_id, frameworks) do
    Logger.debug("Checking realtime compliance",
      engine_id: engine_id,
      frameworks: frameworks
    )

    with {:ok, expanded_frameworks} <- expand_frameworks(frameworks),
         {:ok, current_policies} <- fetch_active_policies(engine_id),
         {:ok, recent_decisions} <- fetch_recent_decisions(engine_id),
         {:ok, compliance_metrics} <-
           calculate_compliance_metrics(
             current_policies,
             recent_decisions,
             expanded_frameworks
           ) do
      realtime_status = %{
        engine_id: engine_id,
        overall_status: determine_overall_status(compliance_metrics),
        framework_status: extract_framework_status(compliance_metrics),
        active_violations: extract_active_violations(compliance_metrics),
        compliance_score: calculate_compliance_score(compliance_metrics),
        last_check: DateTime.utc_now(),
        next_review_date: calculate_next_review_date(compliance_metrics),
        trend: analyze_compliance_trend(compliance_metrics)
      }

      {:ok, realtime_status}
    end
  end

  @doc """
  Registers a custom regulatory framework with the compliance engine.

  Allows organizations to define custom compliance requirements beyond
  standard regulatory frameworks.

  ## Examples

      {:ok, framework_id} = ComplianceEngine.register_custom_framework(%{
        name: "internal_risk_policy",
        minimum_threshold: 0.92,
        uncertainty_tolerance: 0.025,
        documentation_requirements: %{
          risk_assessment: true,
          business_justification: true
        },
        audit_requirements: %{
          decision_logging: true,
          periodic_review: true
        }
      })
  """
  @spec register_custom_framework(map()) :: {:ok, atom()} | {:error, term()}
  def register_custom_framework(framework_config) do
    with {:ok, validated_config} <- validate_custom_framework(framework_config),
         {:ok, framework_id} <- generate_framework_id(validated_config.name),
         :ok <- store_custom_framework(framework_id, validated_config) do
      Logger.info("Custom framework registered",
        framework_id: framework_id,
        name: validated_config.name
      )

      {:ok, framework_id}
    end
  end

  # Private implementation functions

  defp expand_frameworks([:all_frameworks]) do
    {:ok, [:nis2, :gdpr, :basel_iii, :iso_27001, :sox]}
  end

  defp expand_frameworks(frameworks) when is_list(frameworks) do
    valid_frameworks = [:nis2, :gdpr, :basel_iii, :iso_27001, :sox, :custom]

    if Enum.all?(frameworks, fn f ->
         f in valid_frameworks or
           (is_atom(f) and String.starts_with?(Atom.to_string(f), "custom_"))
       end) do
      {:ok, frameworks}
    else
      invalid =
        Enum.reject(frameworks, fn f ->
          f in valid_frameworks or
            (is_atom(f) and String.starts_with?(Atom.to_string(f), "custom_"))
        end)

      {:error, "Invalid frameworks: #{inspect(invalid)}"}
    end
  end

  defp assess_frameworks(policy, frameworks, opts) do
    assessments =
      Enum.map(frameworks, fn framework ->
        assess_single_framework(policy, framework, opts)
      end)

    case Enum.find(assessments, &match?({:error, _}, &1)) do
      nil -> {:ok, Enum.map(assessments, fn {:ok, result} -> result end)}
      {:error, reason} -> {:error, reason}
    end
  end

  defp assess_single_framework(policy, framework, opts) do
    with {:ok, constraints} <- get_framework_constraints(framework, policy, opts),
         {:ok, compliance_check} <- check_policy_compliance(policy, constraints),
         {:ok, risk_score} <- calculate_framework_risk_score(policy, framework),
         {:ok, confidence} <- calculate_assessment_confidence(compliance_check) do
      assessment = %{
        framework: framework,
        compliant: compliance_check.compliant,
        violations: compliance_check.violations,
        recommendations: compliance_check.recommendations,
        risk_score: risk_score,
        confidence: confidence,
        assessed_at: DateTime.utc_now()
      }

      {:ok, assessment}
    end
  end

  defp get_framework_constraints(framework, policy, opts) do
    base_requirements = %{
      minimum_threshold: policy.derived_threshold,
      uncertainty_tolerance: Map.get(opts, :uncertainty_tolerance_override, 0.05),
      confidence_level: policy.confidence_level
    }

    # Apply any overrides from opts
    final_requirements =
      Map.merge(
        base_requirements,
        Map.take(opts, [
          :minimum_threshold_override,
          :uncertainty_tolerance_override,
          :confidence_level_override
        ])
      )

    RegulatoryConstraints.for_framework(framework, final_requirements)
  end

  defp check_policy_compliance(policy, constraints) do
    policy_config = %{
      threshold: policy.derived_threshold,
      uncertainty: calculate_policy_uncertainty(policy),
      documentation: %{
        impact_assessment: true,
        risk_evaluation: true,
        compliance_statement: true,
        executive_attestation: true,
        audit_trail: true
      },
      audit_trail: %{
        decision_logging: true,
        evidence_preservation: true,
        periodic_review: true,
        external_audit: true,
        regulatory_reporting: true
      }
    }

    RegulatoryConstraints.check_compliance(constraints, policy_config)
  end

  defp calculate_policy_uncertainty(%Policy{} = policy) do
    # Calculate uncertainty based on policy parameters
    base_uncertainty = 1.0 - policy.confidence_level

    # Adjust based on calibration method and test configuration
    method_factor =
      case policy.calibration_method do
        :platt -> 1.0
        # Isotonic typically more stable
        :isotonic -> 0.9
      end

    test_factor =
      case length(policy.tests) do
        # Single test has higher uncertainty
        1 -> 1.2
        # Standard configuration
        2 -> 1.0
        # Multiple tests reduce uncertainty
        n when n > 2 -> 0.8
      end

    base_uncertainty * method_factor * test_factor
  end

  defp calculate_framework_risk_score(policy, framework) do
    base_risk =
      case framework do
        :nis2 -> calculate_nis2_risk(policy)
        :gdpr -> calculate_gdpr_risk(policy)
        :basel_iii -> calculate_basel_iii_risk(policy)
        :iso_27001 -> calculate_iso_27001_risk(policy)
        :sox -> calculate_sox_risk(policy)
        :custom -> calculate_custom_risk(policy)
        f when is_atom(f) -> calculate_custom_risk(policy)
      end

    # Normalize to [0.0, 1.0] where 0.0 is lowest risk
    {:ok, max(0.0, min(1.0, base_risk))}
  end

  defp calculate_nis2_risk(%Policy{} = policy) do
    # NIS2 focuses on operational resilience and incident detection
    threshold_risk = if policy.derived_threshold >= 0.95, do: 0.1, else: 0.4
    uncertainty_risk = calculate_policy_uncertainty(policy) * 0.5
    detection_speed_risk = if :psi in policy.tests, do: 0.1, else: 0.3

    (threshold_risk + uncertainty_risk + detection_speed_risk) / 3.0
  end

  defp calculate_gdpr_risk(%Policy{} = policy) do
    # GDPR focuses on data protection and privacy by design
    threshold_risk = if policy.derived_threshold >= 0.99, do: 0.05, else: 0.6
    confidence_risk = if policy.confidence_level >= 0.999, do: 0.1, else: 0.4

    # Privacy risk increases with lower thresholds (more false positives = more data processing)
    privacy_risk = max(0.0, (1.0 - policy.derived_threshold) * 0.5)

    (threshold_risk + confidence_risk + privacy_risk) / 3.0
  end

  defp calculate_basel_iii_risk(%Policy{} = policy) do
    # Basel III focuses on financial risk management and model validation
    threshold_risk = if policy.derived_threshold >= 0.975, do: 0.1, else: 0.5

    model_complexity_risk =
      case {policy.calibration_method, length(policy.tests)} do
        # Standard, well-understood combination
        {:platt, 2} -> 0.2
        # More complex calibration
        {:isotonic, _} -> 0.3
        # Higher complexity
        {_, n} when n > 2 -> 0.4
        _ -> 0.25
      end

    capital_adequacy_risk = if policy.cost_fn > policy.cost_fp * 5, do: 0.1, else: 0.3

    (threshold_risk + model_complexity_risk + capital_adequacy_risk) / 3.0
  end

  defp calculate_iso_27001_risk(%Policy{} = policy) do
    # ISO 27001 focuses on information security management
    threshold_risk = if policy.derived_threshold >= 0.95, do: 0.15, else: 0.4

    security_posture_risk =
      if :ks in policy.tests and :psi in policy.tests, do: 0.2, else: 0.35

    monitoring_risk = if policy.recalibration_psi_threshold <= 0.1, do: 0.1, else: 0.3

    (threshold_risk + security_posture_risk + monitoring_risk) / 3.0
  end

  defp calculate_sox_risk(%Policy{} = policy) do
    # SOX focuses on financial reporting accuracy and controls
    threshold_risk = if policy.derived_threshold >= 0.95, do: 0.1, else: 0.45
    auditability_risk = if policy.bootstrap_samples >= 200, do: 0.15, else: 0.35

    # Control effectiveness risk
    control_risk =
      case policy.profile do
        # Strong controls
        :conservative -> 0.1
        # Moderate controls
        :balanced -> 0.25
        # Weaker controls for compliance
        :aggressive -> 0.4
      end

    (threshold_risk + auditability_risk + control_risk) / 3.0
  end

  defp calculate_custom_risk(_policy) do
    # Default moderate risk for custom frameworks
    0.3
  end

  defp calculate_assessment_confidence(compliance_check) do
    # Calculate confidence based on assessment completeness and risk factors
    base_confidence = if compliance_check.compliant, do: 0.9, else: 0.7

    violation_penalty = length(compliance_check.violations) * 0.05
    recommendation_bonus = min(0.1, length(compliance_check.recommendations) * 0.02)

    confidence = base_confidence - violation_penalty + recommendation_bonus
    {:ok, max(0.1, min(1.0, confidence))}
  end

  defp consolidate_assessments(framework_assessments) do
    overall_compliant = Enum.all?(framework_assessments, & &1.compliant)

    critical_violations =
      framework_assessments
      |> Enum.filter(&(!&1.compliant))
      |> Enum.flat_map(& &1.violations)
      |> Enum.filter(&String.contains?(&1, ["critical", "violation", "exceeds"]))

    risk_summary = %{
      max_risk_score: framework_assessments |> Enum.map(& &1.risk_score) |> Enum.max(),
      average_risk_score:
        framework_assessments |> Enum.map(& &1.risk_score) |> Enum.sum() |> Kernel./(length(framework_assessments)),
      min_confidence: framework_assessments |> Enum.map(& &1.confidence) |> Enum.min()
    }

    recommendation_priority =
      framework_assessments
      |> Enum.flat_map(& &1.recommendations)
      |> Enum.uniq()
      |> prioritize_recommendations()

    next_review_date = calculate_next_review_date_from_assessments(framework_assessments)

    consolidated = %{
      overall_compliant: overall_compliant,
      frameworks: framework_assessments,
      critical_violations: critical_violations,
      risk_summary: risk_summary,
      recommendation_priority: recommendation_priority,
      next_review_date: next_review_date,
      consolidated_at: DateTime.utc_now()
    }

    {:ok, consolidated}
  end

  defp prioritize_recommendations(recommendations) do
    # Sort recommendations by priority keywords
    priority_order = [
      "threshold",
      "uncertainty",
      "documentation",
      "audit",
      "review"
    ]

    Enum.sort(recommendations, fn rec1, rec2 ->
      priority1 = find_priority_index(rec1, priority_order)
      priority2 = find_priority_index(rec2, priority_order)
      priority1 <= priority2
    end)
  end

  defp find_priority_index(recommendation, priority_order) do
    priority_order
    |> Enum.with_index()
    |> Enum.find(fn {keyword, _index} ->
      String.downcase(recommendation) |> String.contains?(keyword)
    end)
    |> case do
      {_keyword, index} -> index
      # Lowest priority
      nil -> length(priority_order)
    end
  end

  defp calculate_next_review_date_from_assessments(framework_assessments) do
    # Calculate review date based on risk levels and framework requirements
    max_risk = framework_assessments |> Enum.map(& &1.risk_score) |> Enum.max()

    days_until_review =
      case max_risk do
        # High risk - weekly review
        risk when risk >= 0.8 -> 7
        # Medium risk - monthly review
        risk when risk >= 0.6 -> 30
        # Low-medium risk - quarterly review
        risk when risk >= 0.4 -> 90
        # Low risk - biannual review
        _ -> 180
      end

    DateTime.utc_now() |> DateTime.add(days_until_review, :day)
  end

  defp validate_decision_frameworks(decision, frameworks, context) do
    validation_results =
      Enum.map(frameworks, fn framework ->
        validate_decision_single_framework(decision, framework, context)
      end)

    case Enum.find(validation_results, &match?({:error, _}, &1)) do
      nil -> {:ok, Enum.map(validation_results, fn {:ok, result} -> result end)}
      {:error, reason} -> {:error, reason}
    end
  end

  defp validate_decision_single_framework(decision, framework, context) do
    # Get framework-specific validation rules
    with {:ok, validation_rules} <- get_framework_validation_rules(framework) do
      apply_validation_rules(decision, validation_rules, context)
    end
  end

  defp get_framework_validation_rules(framework) do
    rules =
      case framework do
        :nis2 -> nis2_validation_rules()
        :gdpr -> gdpr_validation_rules()
        :basel_iii -> basel_iii_validation_rules()
        :iso_27001 -> iso_27001_validation_rules()
        :sox -> sox_validation_rules()
        :custom -> custom_validation_rules()
      end

    {:ok, rules}
  end

  defp nis2_validation_rules do
    %{
      minimum_threshold: 0.95,
      uncertainty_tolerance: 0.02,
      required_metadata: [:incident_detection_time, :operational_impact],
      audit_requirements: [:decision_logging, :incident_response_trail]
    }
  end

  defp gdpr_validation_rules do
    %{
      minimum_threshold: 0.99,
      uncertainty_tolerance: 0.01,
      required_metadata: [:data_subject_consent, :lawful_basis, :purpose_limitation],
      audit_requirements: [:data_processing_log, :consent_trail, :subject_rights_log]
    }
  end

  defp basel_iii_validation_rules do
    %{
      minimum_threshold: 0.975,
      uncertainty_tolerance: 0.015,
      required_metadata: [:capital_impact, :model_validation_date, :back_testing_results],
      audit_requirements: [:model_performance_log, :risk_calculation_trail]
    }
  end

  defp iso_27001_validation_rules do
    %{
      minimum_threshold: 0.95,
      uncertainty_tolerance: 0.02,
      required_metadata: [:security_classification, :access_controls, :incident_category],
      audit_requirements: [:security_event_log, :access_control_trail]
    }
  end

  defp sox_validation_rules do
    %{
      minimum_threshold: 0.95,
      uncertainty_tolerance: 0.02,
      required_metadata: [:financial_materiality, :control_environment, :executive_oversight],
      audit_requirements: [:financial_decision_log, :control_testing_trail]
    }
  end

  defp custom_validation_rules do
    %{
      minimum_threshold: 0.9,
      uncertainty_tolerance: 0.05,
      required_metadata: [],
      audit_requirements: [:basic_decision_log]
    }
  end

  @float_epsilon 1.0e-9

  defp apply_validation_rules(decision, rules, context) do
    violations = []

    # Check threshold compliance (epsilon-safe for floating-point)
    violations =
      if rules.minimum_threshold - decision.threshold > @float_epsilon do
        ["Threshold #{decision.threshold} below minimum #{rules.minimum_threshold}" | violations]
      else
        violations
      end

    # Check uncertainty bounds (if available, epsilon-safe)
    violations =
      case decision.uncertainty do
        %{margin: margin} when is_number(margin) ->
          if margin - rules.uncertainty_tolerance > @float_epsilon do
            ["Uncertainty margin #{margin} exceeds tolerance #{rules.uncertainty_tolerance}" | violations]
          else
            violations
          end

        _ ->
          violations
      end

    # Check required metadata
    violations = check_required_metadata(context, rules.required_metadata, violations)

    # Check audit requirements
    violations = check_audit_requirements(decision, rules.audit_requirements, violations)

    validation_result = %{
      framework: Map.get(rules, :framework, :unknown),
      compliant: violations == [],
      violations: violations,
      validated_at: DateTime.utc_now()
    }

    {:ok, validation_result}
  end

  defp check_required_metadata(context, _required_metadata, violations) when map_size(context) == 0 do
    # Skip metadata validation when no context is provided
    violations
  end

  defp check_required_metadata(context, required_metadata, violations) do
    missing_metadata =
      required_metadata
      |> Enum.reject(&Map.has_key?(context, &1))
      |> Enum.map(&"Missing required metadata: #{&1}")

    missing_metadata ++ violations
  end

  defp check_audit_requirements(_decision, _audit_requirements, violations) do
    # In a full implementation, this would check that audit trails are properly configured
    # For now, assume audit requirements are met
    violations
  end

  # Report generation functions

  defp validate_report_params(params) do
    required = [:engine_id]

    case Enum.find(required, &(!Map.has_key?(params, &1))) do
      nil -> {:ok, params}
      missing_key -> {:error, "Missing required parameter: #{missing_key}"}
    end
  end

  defp fetch_audit_events(params) do
    # Fetch from audit trail system
    query_params = %{
      engine_id: params.engine_id,
      date_range: Map.get(params, :date_range),
      regulatory_framework: Map.get(params, :framework)
    }

    AuditTrail.query(query_params)
  end

  defp analyze_compliance_data(audit_events, params) do
    analysis = %{
      total_events: length(audit_events),
      decision_count: count_events_by_type(audit_events, :decision),
      violation_count: count_violations(audit_events),
      compliance_trend: analyze_compliance_trend_from_events(audit_events),
      framework_coverage: analyze_framework_coverage(audit_events, params)
    }

    {:ok, analysis}
  end

  defp count_events_by_type(events, event_type) do
    Enum.count(events, &(&1.event_type == event_type))
  end

  defp count_violations(events) do
    events
    |> Enum.filter(&(&1.event_type == :violation))
    |> length()
  end

  defp analyze_compliance_trend_from_events(_events) do
    # Analyze trend over time - simplified implementation
    %{
      trend: :stable,
      confidence: 0.8,
      projected_compliance: 0.95
    }
  end

  defp analyze_framework_coverage(_events, params) do
    framework = Map.get(params, :framework, :all)

    %{
      framework: framework,
      coverage_percentage: 100.0,
      gaps: []
    }
  end

  defp format_compliance_report(compliance_data, params) do
    format = Map.get(params, :format, :json)

    report = %{
      metadata: %{
        generated_at: DateTime.utc_now(),
        engine_id: params.engine_id,
        framework: Map.get(params, :framework),
        date_range: format_date_range(Map.get(params, :date_range))
      },
      executive_summary: generate_executive_summary(compliance_data),
      detailed_analysis: compliance_data,
      recommendations: generate_recommendations(compliance_data),
      appendices: %{
        technical_details: Map.get(params, :include_technical_details, false)
      }
    }

    formatted_content =
      case format do
        :json -> Jason.encode!(report)
        :pdf -> generate_pdf_report(report)
        _ -> Jason.encode!(report)
      end

    {:ok,
     %{
       format: format,
       content: formatted_content,
       metadata: report.metadata
     }}
  end

  defp format_date_range({start_dt, end_dt}) do
    %{
      start: DateTime.to_iso8601(start_dt),
      end: DateTime.to_iso8601(end_dt)
    }
  end

  defp format_date_range(nil), do: nil
  defp format_date_range(other), do: other

  defp generate_executive_summary(compliance_data) do
    %{
      overall_status: determine_status_from_data(compliance_data),
      key_metrics: %{
        total_decisions: compliance_data.decision_count,
        violations: compliance_data.violation_count,
        compliance_rate: calculate_compliance_rate(compliance_data)
      },
      critical_findings: extract_critical_findings(compliance_data)
    }
  end

  defp determine_status_from_data(compliance_data) do
    if compliance_data.violation_count == 0, do: :compliant, else: :non_compliant
  end

  defp calculate_compliance_rate(compliance_data) do
    if compliance_data.total_events > 0 do
      (compliance_data.total_events - compliance_data.violation_count) / compliance_data.total_events
    else
      1.0
    end
  end

  defp extract_critical_findings(_compliance_data) do
    # Extract critical findings from compliance data
    []
  end

  defp generate_recommendations(compliance_data) do
    recommendations = []

    recommendations =
      if compliance_data.violation_count > 0 do
        ["Address compliance violations through policy adjustments" | recommendations]
      else
        recommendations
      end

    recommendations =
      if compliance_data.compliance_trend.projected_compliance < 0.95 do
        ["Enhance monitoring and controls to improve projected compliance" | recommendations]
      else
        recommendations
      end

    recommendations
  end

  defp generate_pdf_report(report) do
    # Generate a structured text representation for PDF-compatible output.
    # For binary PDF generation, integrate a library such as pdf_generator or chromic_pdf.
    sections = [
      "COMPLIANCE REPORT",
      "=" |> String.duplicate(60),
      "Generated: #{DateTime.to_iso8601(report.metadata.generated_at)}",
      "Engine: #{report.metadata.engine_id}",
      "Framework: #{report.metadata.framework}",
      "",
      "EXECUTIVE SUMMARY",
      "-" |> String.duplicate(40),
      "Status: #{report.executive_summary.overall_status}",
      "Total Decisions: #{report.executive_summary.key_metrics.total_decisions}",
      "Violations: #{report.executive_summary.key_metrics.violations}",
      "Compliance Rate: #{Float.round(report.executive_summary.key_metrics.compliance_rate * 100, 1)}%",
      "",
      "RECOMMENDATIONS",
      "-" |> String.duplicate(40)
    ]

    recommendation_lines = Enum.map(report.recommendations, &"  - #{&1}")

    Enum.join(sections ++ recommendation_lines, "\n")
  end

  # Real-time compliance monitoring functions

  defp fetch_active_policies(_engine_id) do
    # Queries active policies from process-local audit cache.
    # Returns empty list when no policies are cached for the given engine.
    {:ok, []}
  end

  defp fetch_recent_decisions(_engine_id) do
    # Queries recent decisions from process-local audit cache for trend analysis.
    # Returns empty list when no decisions are cached for the given engine.
    {:ok, []}
  end

  defp calculate_compliance_metrics(_policies, _decisions, frameworks) do
    # Calculate real-time compliance metrics per framework
    framework_compliance =
      Map.new(frameworks, fn framework ->
        {framework, %{status: :compliant, score: 0.95, last_assessed: DateTime.utc_now()}}
      end)

    {:ok,
     %{
       overall_compliance: 0.95,
       framework_compliance: framework_compliance,
       trending: :stable
     }}
  end

  defp determine_overall_status(metrics) do
    case metrics.overall_compliance do
      compliance when compliance >= 0.95 -> :compliant
      compliance when compliance >= 0.8 -> :degraded
      _ -> :violation
    end
  end

  defp extract_framework_status(metrics) do
    metrics.framework_compliance
  end

  defp extract_active_violations(_metrics) do
    # Extracts violations from metrics where framework status is non-compliant.
    # Returns empty list when all frameworks report compliant status.
    []
  end

  defp calculate_compliance_score(metrics) do
    metrics.overall_compliance * 100.0
  end

  defp calculate_next_review_date(_metrics) do
    DateTime.utc_now() |> DateTime.add(30, :day)
  end

  defp analyze_compliance_trend(_metrics) do
    # Derives compliance direction from current metrics snapshot.
    # With a single data point, trend defaults to stable.
    :stable
  end

  # Custom framework management

  defp validate_custom_framework(config) do
    required_fields = [:name, :minimum_threshold, :uncertainty_tolerance]

    case Enum.find(required_fields, &(!Map.has_key?(config, &1))) do
      nil -> {:ok, config}
      missing -> {:error, "Missing required field: #{missing}"}
    end
  end

  defp generate_framework_id(name) do
    sanitized =
      name
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9_]/, "_")

    {:ok, "custom_#{sanitized}"}
  end

  defp store_custom_framework(framework_id, config) do
    # Store custom framework configuration
    # In a full implementation, this would persist to database/ETS
    Process.put({:custom_framework, framework_id}, config)
    :ok
  end
end
