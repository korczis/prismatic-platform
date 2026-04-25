defmodule AiDrift.Enterprise.RegulatoryConstraints do
  @moduledoc """
  Regulatory framework constraints for enterprise compliance.

  Implements framework-specific requirements for SOX, GDPR, Basel III,
  ISO 27001, PCI DSS, HIPAA, and custom regulatory standards.

  Each framework defines:
  - Minimum confidence thresholds
  - Uncertainty tolerance limits
  - Documentation requirements
  - Audit trail specifications
  - Risk management constraints

  ## Supported Frameworks

  ### NIS2 Directive (EU 2022/2555 - Network and Information Security)
  - Minimum threshold: 0.95
  - Uncertainty tolerance: 0.02
  - Documentation: Operational resilience assessment required
  - Audit: Incident detection and response compliance trail

  ### SOX (Sarbanes-Oxley Act)
  - Minimum threshold: 0.95
  - Uncertainty tolerance: 0.02
  - Documentation: Financial impact assessment required
  - Audit: Full decision trail with executive attestation

  ### GDPR (General Data Protection Regulation)
  - Minimum threshold: 0.99
  - Uncertainty tolerance: 0.01
  - Documentation: Privacy impact assessment required
  - Audit: Data subject rights compliance trail

  ### Basel III (Banking Regulation)
  - Minimum threshold: 0.975
  - Uncertainty tolerance: 0.015
  - Documentation: Risk management framework alignment
  - Audit: Regulatory capital adequacy compliance

  ### ISO 27001 (Information Security)
  - Minimum threshold: 0.95
  - Uncertainty tolerance: 0.02
  - Documentation: Security risk assessment required
  - Audit: Information security controls verification

  ### PCI DSS (Payment Card Industry)
  - Minimum threshold: 0.98
  - Uncertainty tolerance: 0.015
  - Documentation: Cardholder data protection assessment
  - Audit: Payment security compliance trail

  ### HIPAA (Healthcare Information Protection)
  - Minimum threshold: 0.99
  - Uncertainty tolerance: 0.01
  - Documentation: Healthcare privacy impact assessment
  - Audit: Patient data protection compliance

  ## Usage

      # Create NIS2 constraints
      {:ok, constraints} = RegulatoryConstraints.for_framework(:nis2, %{
        minimum_threshold: 0.95,
        uncertainty_tolerance: 0.02,
        confidence_level: 0.99
      })

      # Create SOX constraints
      {:ok, constraints} = RegulatoryConstraints.for_framework(:sox, %{
        minimum_threshold: 0.95,
        uncertainty_tolerance: 0.02,
        confidence_level: 0.99
      })

      # Check compliance
      {:ok, compliant} = RegulatoryConstraints.check_compliance(constraints, %{
        threshold: 0.96,
        uncertainty: 0.015,
        documentation: %{financial_impact: true}
      })
  """

  @type framework :: :nis2 | :sox | :gdpr | :basel_iii | :iso_27001 | :pci_dss | :hipaa | :custom

  @type confidence_requirements :: %{
          minimum_threshold: float(),
          uncertainty_tolerance: float(),
          confidence_level: float()
        }

  @type documentation_requirements :: %{
          impact_assessment: boolean(),
          risk_evaluation: boolean(),
          compliance_statement: boolean(),
          executive_attestation: boolean(),
          audit_trail: boolean()
        }

  @type audit_requirements :: %{
          decision_logging: boolean(),
          evidence_preservation: boolean(),
          periodic_review: boolean(),
          external_audit: boolean(),
          regulatory_reporting: boolean()
        }

  @type t :: %__MODULE__{
          framework: framework(),
          minimum_threshold: float(),
          uncertainty_tolerance: float(),
          confidence_level: float(),
          documentation_requirements: documentation_requirements(),
          audit_requirements: audit_requirements(),
          risk_constraints: map(),
          compliance_metadata: map(),
          created_at: DateTime.t()
        }

  defstruct [
    :framework,
    :minimum_threshold,
    :uncertainty_tolerance,
    :confidence_level,
    :documentation_requirements,
    :audit_requirements,
    :risk_constraints,
    :compliance_metadata,
    :created_at
  ]

  @doc """
  Creates regulatory constraints for a specific framework.

  ## Examples

      # SOX compliance for financial reporting
      {:ok, sox_constraints} = RegulatoryConstraints.for_framework(:sox, %{
        minimum_threshold: 0.95,
        uncertainty_tolerance: 0.02,
        confidence_level: 0.99
      })

      # GDPR compliance for privacy-sensitive decisions
      {:ok, gdpr_constraints} = RegulatoryConstraints.for_framework(:gdpr, %{
        minimum_threshold: 0.99,
        uncertainty_tolerance: 0.01,
        confidence_level: 0.999
      })

      # Custom framework
      {:ok, custom_constraints} = RegulatoryConstraints.for_framework(:custom, %{
        minimum_threshold: 0.92,
        uncertainty_tolerance: 0.025,
        confidence_level: 0.95
      })
  """
  @spec for_framework(framework(), confidence_requirements()) :: {:ok, t()} | {:error, term()}
  def for_framework(framework, confidence_requirements) do
    with {:ok, framework_config} <- get_framework_config(framework),
         {:ok, validated_requirements} <- validate_confidence_requirements(framework, confidence_requirements),
         {:ok, final_requirements} <- merge_framework_requirements(framework_config, validated_requirements) do
      constraints = %__MODULE__{
        framework: framework,
        minimum_threshold: final_requirements.minimum_threshold,
        uncertainty_tolerance: final_requirements.uncertainty_tolerance,
        confidence_level: final_requirements.confidence_level,
        documentation_requirements: framework_config.documentation_requirements,
        audit_requirements: framework_config.audit_requirements,
        risk_constraints: framework_config.risk_constraints,
        compliance_metadata: framework_config.metadata,
        created_at: DateTime.utc_now()
      }

      {:ok, constraints}
    end
  end

  @doc """
  Returns the minimum threshold for the regulatory framework.

  ## Examples

      {:ok, threshold} = RegulatoryConstraints.minimum_threshold(sox_constraints)
      threshold  # => 0.95

      {:ok, threshold} = RegulatoryConstraints.minimum_threshold(gdpr_constraints)
      threshold  # => 0.99
  """
  @spec minimum_threshold(t()) :: {:ok, float()} | {:error, term()}
  def minimum_threshold(%__MODULE__{minimum_threshold: threshold}) do
    {:ok, threshold}
  end

  @doc """
  Checks compliance with regulatory constraints.

  Validates that a decision configuration meets all framework requirements
  including thresholds, uncertainty bounds, and documentation standards.

  ## Examples

      {:ok, compliance} = RegulatoryConstraints.check_compliance(constraints, %{
        threshold: 0.96,
        uncertainty: 0.015,
        documentation: %{
          impact_assessment: true,
          risk_evaluation: true,
          compliance_statement: true
        },
        audit_trail: %{
          decision_logging: true,
          evidence_preservation: true
        }
      })

      compliance.compliant              # => true/false
      compliance.violations            # => []
      compliance.recommendations       # => []
  """
  @spec check_compliance(t(), map()) :: {:ok, map()} | {:error, term()}
  def check_compliance(%__MODULE__{} = constraints, decision_config) do
    violations = []
    recommendations = []

    # Check threshold compliance
    {violations, recommendations} =
      check_threshold_compliance(
        constraints,
        decision_config,
        violations,
        recommendations
      )

    # Check uncertainty tolerance
    {violations, recommendations} =
      check_uncertainty_compliance(
        constraints,
        decision_config,
        violations,
        recommendations
      )

    # Check documentation requirements
    {violations, recommendations} =
      check_documentation_compliance(
        constraints,
        decision_config,
        violations,
        recommendations
      )

    # Check audit requirements
    {violations, recommendations} =
      check_audit_compliance(
        constraints,
        decision_config,
        violations,
        recommendations
      )

    compliance_result = %{
      compliant: violations == [],
      violations: violations,
      recommendations: recommendations,
      framework: constraints.framework,
      checked_at: DateTime.utc_now()
    }

    {:ok, compliance_result}
  end

  @doc """
  Generates compliance documentation for a regulatory framework.

  Creates standardized documentation templates required for regulatory
  audits and compliance verification.

  ## Examples

      {:ok, docs} = RegulatoryConstraints.generate_compliance_docs(constraints, %{
        system_description: "AI Drift Detection System",
        decision_scope: "Financial Risk Assessment",
        data_classification: "Confidential Financial Data"
      })

      docs.impact_assessment      # Generated assessment document
      docs.compliance_statement   # Regulatory compliance statement
      docs.audit_checklist       # Required audit items
  """
  @spec generate_compliance_docs(t(), map()) :: {:ok, map()} | {:error, term()}
  def generate_compliance_docs(%__MODULE__{} = constraints, system_info) do
    docs = %{
      impact_assessment: generate_impact_assessment(constraints, system_info),
      compliance_statement: generate_compliance_statement(constraints, system_info),
      audit_checklist: generate_audit_checklist(constraints),
      risk_assessment: generate_risk_assessment(constraints, system_info),
      documentation_requirements: format_documentation_requirements(constraints)
    }

    {:ok, docs}
  end

  @doc """
  Updates regulatory constraints with new requirements.

  Allows dynamic adjustment while maintaining framework compliance.
  """
  @spec update_requirements(t(), confidence_requirements()) :: {:ok, t()} | {:error, term()}
  def update_requirements(%__MODULE__{} = constraints, new_requirements) do
    for_framework(constraints.framework, new_requirements)
  end

  # Private implementation functions

  defp get_framework_config(:nis2) do
    config = %{
      minimum_threshold: 0.95,
      uncertainty_tolerance: 0.02,
      confidence_level: 0.99,
      documentation_requirements: %{
        impact_assessment: true,
        risk_evaluation: true,
        compliance_statement: true,
        executive_attestation: false,
        audit_trail: true
      },
      audit_requirements: %{
        decision_logging: true,
        evidence_preservation: true,
        periodic_review: true,
        external_audit: false,
        regulatory_reporting: true
      },
      risk_constraints: %{
        operational_resilience_threshold: :high,
        # hours
        incident_detection_time: 72,
        service_continuity_required: true,
        supply_chain_monitoring: true
      },
      metadata: %{
        regulation: "Directive (EU) 2022/2555 - NIS2 Directive",
        article: "Articles 20-23 - Cybersecurity Risk Management",
        authority: "European Union Agency for Cybersecurity (ENISA)"
      }
    }

    {:ok, config}
  end

  defp get_framework_config(:sox) do
    config = %{
      minimum_threshold: 0.95,
      uncertainty_tolerance: 0.02,
      confidence_level: 0.99,
      documentation_requirements: %{
        impact_assessment: true,
        risk_evaluation: true,
        compliance_statement: true,
        executive_attestation: true,
        audit_trail: true
      },
      audit_requirements: %{
        decision_logging: true,
        evidence_preservation: true,
        periodic_review: true,
        external_audit: true,
        regulatory_reporting: true
      },
      risk_constraints: %{
        financial_materiality_threshold: 10_000,
        executive_review_required: true,
        quarterly_attestation: true
      },
      metadata: %{
        regulation: "Sarbanes-Oxley Act of 2002",
        section: "Section 302 - Corporate Responsibility for Financial Reports",
        authority: "SEC"
      }
    }

    {:ok, config}
  end

  defp get_framework_config(:gdpr) do
    config = %{
      minimum_threshold: 0.99,
      uncertainty_tolerance: 0.01,
      confidence_level: 0.999,
      documentation_requirements: %{
        impact_assessment: true,
        risk_evaluation: true,
        compliance_statement: true,
        executive_attestation: false,
        audit_trail: true
      },
      audit_requirements: %{
        decision_logging: true,
        evidence_preservation: true,
        periodic_review: true,
        external_audit: false,
        regulatory_reporting: true
      },
      risk_constraints: %{
        privacy_impact_threshold: :high,
        data_subject_rights: true,
        lawful_basis_required: true,
        consent_tracking: true
      },
      metadata: %{
        regulation: "General Data Protection Regulation",
        article: "Article 35 - Data Protection Impact Assessment",
        authority: "European Data Protection Board"
      }
    }

    {:ok, config}
  end

  defp get_framework_config(:basel_iii) do
    config = %{
      minimum_threshold: 0.975,
      uncertainty_tolerance: 0.015,
      confidence_level: 0.995,
      documentation_requirements: %{
        impact_assessment: true,
        risk_evaluation: true,
        compliance_statement: true,
        executive_attestation: true,
        audit_trail: true
      },
      audit_requirements: %{
        decision_logging: true,
        evidence_preservation: true,
        periodic_review: true,
        external_audit: true,
        regulatory_reporting: true
      },
      risk_constraints: %{
        capital_adequacy_ratio: 8.0,
        stress_testing_required: true,
        model_validation: true,
        back_testing: true
      },
      metadata: %{
        regulation: "Basel III International Regulatory Framework",
        pillar: "Pillar 1 - Minimum Capital Requirements",
        authority: "Basel Committee on Banking Supervision"
      }
    }

    {:ok, config}
  end

  defp get_framework_config(:iso_27001) do
    config = %{
      minimum_threshold: 0.95,
      uncertainty_tolerance: 0.02,
      confidence_level: 0.99,
      documentation_requirements: %{
        impact_assessment: true,
        risk_evaluation: true,
        compliance_statement: true,
        executive_attestation: false,
        audit_trail: true
      },
      audit_requirements: %{
        decision_logging: true,
        evidence_preservation: true,
        periodic_review: true,
        external_audit: true,
        regulatory_reporting: false
      },
      risk_constraints: %{
        security_classification: :confidential,
        access_controls: true,
        incident_reporting: true
      },
      metadata: %{
        regulation: "ISO/IEC 27001:2022",
        clause: "Clause 6.1.2 - Information Security Risk Assessment",
        authority: "International Organization for Standardization"
      }
    }

    {:ok, config}
  end

  defp get_framework_config(:pci_dss) do
    config = %{
      minimum_threshold: 0.98,
      uncertainty_tolerance: 0.015,
      confidence_level: 0.99,
      documentation_requirements: %{
        impact_assessment: true,
        risk_evaluation: true,
        compliance_statement: true,
        executive_attestation: false,
        audit_trail: true
      },
      audit_requirements: %{
        decision_logging: true,
        evidence_preservation: true,
        periodic_review: true,
        external_audit: true,
        regulatory_reporting: true
      },
      risk_constraints: %{
        cardholder_data_scope: true,
        network_segmentation: true,
        quarterly_scanning: true
      },
      metadata: %{
        regulation: "Payment Card Industry Data Security Standard",
        version: "PCI DSS v4.0",
        authority: "PCI Security Standards Council"
      }
    }

    {:ok, config}
  end

  defp get_framework_config(:hipaa) do
    config = %{
      minimum_threshold: 0.99,
      uncertainty_tolerance: 0.01,
      confidence_level: 0.999,
      documentation_requirements: %{
        impact_assessment: true,
        risk_evaluation: true,
        compliance_statement: true,
        executive_attestation: false,
        audit_trail: true
      },
      audit_requirements: %{
        decision_logging: true,
        evidence_preservation: true,
        periodic_review: true,
        external_audit: false,
        regulatory_reporting: true
      },
      risk_constraints: %{
        phi_classification: :protected,
        minimum_necessary: true,
        access_logging: true,
        business_associate_agreement: true
      },
      metadata: %{
        regulation: "Health Insurance Portability and Accountability Act",
        rule: "HIPAA Privacy Rule and Security Rule",
        authority: "Department of Health and Human Services"
      }
    }

    {:ok, config}
  end

  defp get_framework_config(:custom) do
    config = %{
      minimum_threshold: 0.9,
      uncertainty_tolerance: 0.05,
      confidence_level: 0.95,
      documentation_requirements: %{
        impact_assessment: false,
        risk_evaluation: true,
        compliance_statement: false,
        executive_attestation: false,
        audit_trail: true
      },
      audit_requirements: %{
        decision_logging: true,
        evidence_preservation: false,
        periodic_review: false,
        external_audit: false,
        regulatory_reporting: false
      },
      risk_constraints: %{},
      metadata: %{
        regulation: "Custom Framework",
        authority: "Organization-Defined"
      }
    }

    {:ok, config}
  end

  defp get_framework_config(framework) when is_atom(framework) do
    if String.starts_with?(Atom.to_string(framework), "custom_") do
      get_framework_config(:custom)
    else
      {:error, "Unknown regulatory framework: #{framework}"}
    end
  end

  defp validate_confidence_requirements(framework, requirements) do
    case get_framework_config(framework) do
      {:ok, framework_config} ->
        # For custom frameworks, respect user-defined thresholds directly.
        # For regulated frameworks, enforce framework minimums.
        {final_threshold, final_tolerance, final_confidence} =
          if framework == :custom do
            {
              requirements.minimum_threshold,
              requirements.uncertainty_tolerance,
              requirements.confidence_level
            }
          else
            {
              max(requirements.minimum_threshold, framework_config.minimum_threshold),
              min(requirements.uncertainty_tolerance, framework_config.uncertainty_tolerance),
              max(requirements.confidence_level, framework_config.confidence_level)
            }
          end

        validated = %{
          minimum_threshold: final_threshold,
          uncertainty_tolerance: final_tolerance,
          confidence_level: final_confidence
        }

        {:ok, validated}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp merge_framework_requirements(_framework_config, user_requirements) do
    merged = %{
      minimum_threshold: user_requirements.minimum_threshold,
      uncertainty_tolerance: user_requirements.uncertainty_tolerance,
      confidence_level: user_requirements.confidence_level
    }

    {:ok, merged}
  end

  @float_epsilon 1.0e-9

  defp check_threshold_compliance(constraints, config, violations, recommendations) do
    threshold = Map.get(config, :threshold, 0.0)

    # Use epsilon comparison for floating-point safety
    if constraints.minimum_threshold - threshold > @float_epsilon do
      violation = "Threshold #{threshold} below minimum #{constraints.minimum_threshold} for #{constraints.framework}"
      {[violation | violations], recommendations}
    else
      {violations, recommendations}
    end
  end

  defp check_uncertainty_compliance(constraints, config, violations, recommendations) do
    uncertainty = Map.get(config, :uncertainty, 1.0)
    # Use epsilon comparison to avoid floating-point precision issues
    epsilon = 1.0e-9

    if uncertainty - constraints.uncertainty_tolerance > epsilon do
      violation =
        "Uncertainty #{uncertainty} exceeds tolerance #{constraints.uncertainty_tolerance} for #{constraints.framework}"

      {[violation | violations], recommendations}
    else
      {violations, recommendations}
    end
  end

  defp check_documentation_compliance(constraints, config, violations, recommendations) do
    doc_config = Map.get(config, :documentation, %{})
    required_docs = constraints.documentation_requirements

    missing_docs =
      Enum.reduce(required_docs, [], fn {doc_type, required}, acc ->
        if required and not Map.get(doc_config, doc_type, false) do
          ["Missing required documentation: #{doc_type}" | acc]
        else
          acc
        end
      end)

    {missing_docs ++ violations, recommendations}
  end

  defp check_audit_compliance(constraints, config, violations, recommendations) do
    audit_config = Map.get(config, :audit_trail, %{})
    required_audit = constraints.audit_requirements

    missing_audit =
      Enum.reduce(required_audit, [], fn {audit_type, required}, acc ->
        if required and not Map.get(audit_config, audit_type, false) do
          ["Missing required audit capability: #{audit_type}" | acc]
        else
          acc
        end
      end)

    {missing_audit ++ violations, recommendations}
  end

  defp generate_impact_assessment(constraints, system_info) do
    """
    # Impact Assessment for #{constraints.framework}

    ## System Information
    - System: #{Map.get(system_info, :system_description, "AI Decision System")}
    - Scope: #{Map.get(system_info, :decision_scope, "Automated Decision Making")}
    - Data: #{Map.get(system_info, :data_classification, "Sensitive")}

    ## Regulatory Framework
    - Framework: #{constraints.framework}
    - Authority: #{get_in(constraints.compliance_metadata, [:authority])}

    ## Compliance Requirements
    - Minimum Threshold: #{constraints.minimum_threshold}
    - Uncertainty Tolerance: #{constraints.uncertainty_tolerance}
    - Confidence Level: #{constraints.confidence_level}

    ## Risk Assessment
    Decision errors could impact:
    #{generate_risk_impact_list(constraints)}

    Generated on: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    """
  end

  defp generate_compliance_statement(constraints, system_info) do
    """
    # Compliance Statement - #{constraints.framework}

    This system is designed to comply with #{get_in(constraints.compliance_metadata, [:regulation])}.

    ## Compliance Measures
    - Decision thresholds exceed regulatory minimums
    - Uncertainty quantification meets tolerance requirements
    - Audit logging captures all required events
    - Documentation standards implemented per framework requirements

    ## System Certification
    System: #{Map.get(system_info, :system_description)}
    Assessed on: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    Framework Version: #{Map.get(constraints.compliance_metadata, :version, "Current")}
    """
  end

  defp generate_audit_checklist(constraints) do
    required_items = []

    required_items =
      if constraints.audit_requirements.decision_logging do
        ["✓ All decisions logged with timestamps and context" | required_items]
      else
        required_items
      end

    required_items =
      if constraints.audit_requirements.evidence_preservation do
        ["✓ Evidence preserved per retention policy" | required_items]
      else
        required_items
      end

    required_items =
      if constraints.audit_requirements.periodic_review do
        ["✓ Periodic reviews scheduled and documented" | required_items]
      else
        required_items
      end

    required_items =
      if constraints.documentation_requirements.impact_assessment do
        ["✓ Impact assessment completed and approved" | required_items]
      else
        required_items
      end

    Enum.reverse(required_items)
  end

  defp generate_risk_assessment(constraints, _system_info) do
    """
    # Risk Assessment - #{constraints.framework}

    ## Decision Risk Profile
    - False Positive Impact: #{assess_fp_impact(constraints)}
    - False Negative Impact: #{assess_fn_impact(constraints)}
    - Regulatory Risk: #{assess_regulatory_risk(constraints)}

    ## Mitigation Measures
    - High confidence thresholds (≥#{constraints.minimum_threshold})
    - Uncertainty monitoring (≤#{constraints.uncertainty_tolerance})
    - Comprehensive audit trails
    - Regular compliance reviews
    """
  end

  defp format_documentation_requirements(constraints) do
    constraints.documentation_requirements
    |> Enum.map(fn {requirement, needed} ->
      status = if needed, do: "Required", else: "Optional"
      "#{requirement}: #{status}"
    end)
  end

  defp generate_risk_impact_list(_constraints) do
    # Framework-specific risk impacts
    """
    - Financial exposure from incorrect decisions
    - Regulatory penalties for non-compliance
    - Reputational damage from system failures
    - Operational costs of manual intervention
    """
  end

  defp assess_fp_impact(_constraints), do: "Medium - False alerts require investigation resources"
  defp assess_fn_impact(_constraints), do: "High - Missed events could have significant consequences"
  defp assess_regulatory_risk(_constraints), do: "High - Non-compliance could result in penalties"
end
