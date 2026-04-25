defmodule AiDrift.Enterprise.RegulatoryConstraintsTest do
  use ExUnit.Case, async: true

  alias AiDrift.Enterprise.RegulatoryConstraints

  describe "for_framework/2" do
    test "creates SOX constraints with proper requirements" do
      confidence_requirements = %{
        minimum_threshold: 0.95,
        uncertainty_tolerance: 0.02,
        confidence_level: 0.99
      }

      assert {:ok, constraints} = RegulatoryConstraints.for_framework(:sox, confidence_requirements)

      assert constraints.framework == :sox
      assert constraints.minimum_threshold == 0.95
      assert constraints.uncertainty_tolerance == 0.02
      assert constraints.confidence_level == 0.99

      # SOX-specific requirements
      assert constraints.documentation_requirements.impact_assessment == true
      assert constraints.documentation_requirements.executive_attestation == true
      assert constraints.audit_requirements.external_audit == true
      assert constraints.audit_requirements.regulatory_reporting == true

      # Metadata should contain SOX-specific information
      assert constraints.compliance_metadata.regulation == "Sarbanes-Oxley Act of 2002"
      assert constraints.compliance_metadata.authority == "SEC"
      assert %DateTime{} = constraints.created_at
    end

    test "creates GDPR constraints with stricter privacy requirements" do
      confidence_requirements = %{
        minimum_threshold: 0.99,
        uncertainty_tolerance: 0.01,
        confidence_level: 0.999
      }

      assert {:ok, constraints} = RegulatoryConstraints.for_framework(:gdpr, confidence_requirements)

      assert constraints.framework == :gdpr
      assert constraints.minimum_threshold == 0.99
      assert constraints.uncertainty_tolerance == 0.01
      assert constraints.confidence_level == 0.999

      # GDPR-specific requirements
      assert constraints.documentation_requirements.impact_assessment == true
      # Not required for GDPR
      assert constraints.documentation_requirements.executive_attestation == false
      # Not required for GDPR
      assert constraints.audit_requirements.external_audit == false
      assert constraints.risk_constraints.privacy_impact_threshold == :high

      # Metadata should contain GDPR-specific information
      assert constraints.compliance_metadata.regulation == "General Data Protection Regulation"
      assert constraints.compliance_metadata.authority == "European Data Protection Board"
    end

    test "creates Basel III constraints with banking-specific requirements" do
      confidence_requirements = %{
        minimum_threshold: 0.975,
        uncertainty_tolerance: 0.015,
        confidence_level: 0.995
      }

      assert {:ok, constraints} = RegulatoryConstraints.for_framework(:basel_iii, confidence_requirements)

      assert constraints.framework == :basel_iii
      assert constraints.minimum_threshold == 0.975
      assert constraints.uncertainty_tolerance == 0.015
      assert constraints.confidence_level == 0.995

      # Basel III-specific requirements
      assert constraints.risk_constraints.capital_adequacy_ratio == 8.0
      assert constraints.risk_constraints.stress_testing_required == true
      assert constraints.risk_constraints.model_validation == true
      assert constraints.risk_constraints.back_testing == true

      # Metadata should contain Basel III-specific information
      assert constraints.compliance_metadata.regulation == "Basel III International Regulatory Framework"
      assert constraints.compliance_metadata.authority == "Basel Committee on Banking Supervision"
    end

    test "creates ISO 27001 constraints with information security requirements" do
      confidence_requirements = %{
        minimum_threshold: 0.95,
        uncertainty_tolerance: 0.02,
        confidence_level: 0.99
      }

      assert {:ok, constraints} = RegulatoryConstraints.for_framework(:iso_27001, confidence_requirements)

      assert constraints.framework == :iso_27001
      assert constraints.risk_constraints.security_classification == :confidential
      assert constraints.risk_constraints.access_controls == true
      assert constraints.risk_constraints.incident_reporting == true

      # Metadata should contain ISO 27001-specific information
      assert constraints.compliance_metadata.regulation == "ISO/IEC 27001:2022"
      assert constraints.compliance_metadata.authority == "International Organization for Standardization"
    end

    test "creates PCI DSS constraints with payment security requirements" do
      confidence_requirements = %{
        minimum_threshold: 0.98,
        uncertainty_tolerance: 0.015,
        confidence_level: 0.99
      }

      assert {:ok, constraints} = RegulatoryConstraints.for_framework(:pci_dss, confidence_requirements)

      assert constraints.framework == :pci_dss
      assert constraints.minimum_threshold == 0.98
      assert constraints.risk_constraints.cardholder_data_scope == true
      assert constraints.risk_constraints.network_segmentation == true
      assert constraints.risk_constraints.quarterly_scanning == true

      # Metadata should contain PCI DSS-specific information
      assert constraints.compliance_metadata.regulation == "Payment Card Industry Data Security Standard"
      assert constraints.compliance_metadata.authority == "PCI Security Standards Council"
    end

    test "creates HIPAA constraints with healthcare privacy requirements" do
      confidence_requirements = %{
        minimum_threshold: 0.99,
        uncertainty_tolerance: 0.01,
        confidence_level: 0.999
      }

      assert {:ok, constraints} = RegulatoryConstraints.for_framework(:hipaa, confidence_requirements)

      assert constraints.framework == :hipaa
      assert constraints.minimum_threshold == 0.99
      assert constraints.risk_constraints.phi_classification == :protected
      assert constraints.risk_constraints.minimum_necessary == true
      assert constraints.risk_constraints.access_logging == true
      assert constraints.risk_constraints.business_associate_agreement == true

      # Metadata should contain HIPAA-specific information
      assert constraints.compliance_metadata.regulation == "Health Insurance Portability and Accountability Act"
      assert constraints.compliance_metadata.authority == "Department of Health and Human Services"
    end

    test "creates custom framework constraints" do
      confidence_requirements = %{
        minimum_threshold: 0.85,
        uncertainty_tolerance: 0.05,
        confidence_level: 0.95
      }

      assert {:ok, constraints} = RegulatoryConstraints.for_framework(:custom, confidence_requirements)

      assert constraints.framework == :custom
      assert constraints.minimum_threshold == 0.85
      assert constraints.uncertainty_tolerance == 0.05

      # Custom framework should have minimal requirements
      assert constraints.documentation_requirements.impact_assessment == false
      assert constraints.documentation_requirements.executive_attestation == false
      assert constraints.audit_requirements.external_audit == false
      assert constraints.audit_requirements.regulatory_reporting == false

      # Metadata should indicate custom framework
      assert constraints.compliance_metadata.regulation == "Custom Framework"
      assert constraints.compliance_metadata.authority == "Organization-Defined"
    end

    test "enforces framework minimum thresholds" do
      # Try to create SOX constraints with threshold below minimum
      low_requirements = %{
        # Below SOX minimum of 0.95
        minimum_threshold: 0.90,
        uncertainty_tolerance: 0.02,
        confidence_level: 0.99
      }

      assert {:ok, constraints} = RegulatoryConstraints.for_framework(:sox, low_requirements)

      # Should be elevated to framework minimum
      # Elevated to SOX minimum
      assert constraints.minimum_threshold == 0.95
      # User requirement respected
      assert constraints.uncertainty_tolerance == 0.02
      # User requirement respected
      assert constraints.confidence_level == 0.99
    end

    test "enforces framework maximum uncertainty tolerance" do
      # Try to create GDPR constraints with high uncertainty tolerance
      high_uncertainty_requirements = %{
        minimum_threshold: 0.99,
        # Above GDPR maximum of 0.01
        uncertainty_tolerance: 0.05,
        confidence_level: 0.999
      }

      assert {:ok, constraints} = RegulatoryConstraints.for_framework(:gdpr, high_uncertainty_requirements)

      # Should be reduced to framework maximum
      assert constraints.minimum_threshold == 0.99
      # Reduced to GDPR maximum
      assert constraints.uncertainty_tolerance == 0.01
      assert constraints.confidence_level == 0.999
    end

    test "fails with unknown framework" do
      confidence_requirements = %{
        minimum_threshold: 0.95,
        uncertainty_tolerance: 0.02,
        confidence_level: 0.99
      }

      assert {:error, reason} = RegulatoryConstraints.for_framework(:unknown_framework, confidence_requirements)
      assert reason =~ "Unknown regulatory framework: unknown_framework"
    end
  end

  describe "minimum_threshold/1" do
    test "returns correct minimum threshold for each framework" do
      frameworks_and_thresholds = [
        {:sox, 0.95},
        {:gdpr, 0.99},
        {:basel_iii, 0.975},
        {:iso_27001, 0.95},
        {:pci_dss, 0.98},
        {:hipaa, 0.99}
      ]

      for {framework, expected_threshold} <- frameworks_and_thresholds do
        confidence_requirements = %{
          minimum_threshold: expected_threshold,
          uncertainty_tolerance: 0.02,
          confidence_level: 0.99
        }

        {:ok, constraints} = RegulatoryConstraints.for_framework(framework, confidence_requirements)
        assert {:ok, threshold} = RegulatoryConstraints.minimum_threshold(constraints)
        assert threshold == expected_threshold
      end
    end

    test "returns user-defined threshold for custom framework" do
      custom_threshold = 0.87

      confidence_requirements = %{
        minimum_threshold: custom_threshold,
        uncertainty_tolerance: 0.03,
        confidence_level: 0.95
      }

      {:ok, constraints} = RegulatoryConstraints.for_framework(:custom, confidence_requirements)
      assert {:ok, threshold} = RegulatoryConstraints.minimum_threshold(constraints)
      assert threshold == custom_threshold
    end
  end

  describe "check_compliance/2" do
    setup do
      confidence_requirements = %{
        minimum_threshold: 0.95,
        uncertainty_tolerance: 0.02,
        confidence_level: 0.99
      }

      {:ok, sox_constraints} = RegulatoryConstraints.for_framework(:sox, confidence_requirements)
      %{sox_constraints: sox_constraints}
    end

    test "passes compliance for valid configuration", %{sox_constraints: constraints} do
      decision_config = %{
        # Above minimum
        threshold: 0.96,
        # Below tolerance
        uncertainty: 0.015,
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

      assert {:ok, compliance} = RegulatoryConstraints.check_compliance(constraints, decision_config)

      assert compliance.compliant == true
      assert compliance.violations == []
      assert compliance.recommendations == []
      assert compliance.framework == :sox
      assert %DateTime{} = compliance.checked_at
    end

    test "fails compliance for threshold below minimum", %{sox_constraints: constraints} do
      decision_config = %{
        # Below SOX minimum of 0.95
        threshold: 0.90,
        uncertainty: 0.015,
        documentation: %{impact_assessment: true},
        audit_trail: %{decision_logging: true}
      }

      assert {:ok, compliance} = RegulatoryConstraints.check_compliance(constraints, decision_config)

      assert compliance.compliant == false
      assert compliance.violations != []

      violation = Enum.find(compliance.violations, &String.contains?(&1, "Threshold"))
      assert violation != nil
      assert String.contains?(violation, "0.9")
      assert String.contains?(violation, "0.95")
      assert String.contains?(violation, "sox")
    end

    test "fails compliance for uncertainty above tolerance", %{sox_constraints: constraints} do
      decision_config = %{
        threshold: 0.96,
        # Above SOX tolerance of 0.02
        uncertainty: 0.05,
        documentation: %{impact_assessment: true},
        audit_trail: %{decision_logging: true}
      }

      assert {:ok, compliance} = RegulatoryConstraints.check_compliance(constraints, decision_config)

      assert compliance.compliant == false

      violation = Enum.find(compliance.violations, &String.contains?(&1, "Uncertainty"))
      assert violation != nil
      assert String.contains?(violation, "0.05")
      assert String.contains?(violation, "0.02")
    end

    test "fails compliance for missing documentation", %{sox_constraints: constraints} do
      decision_config = %{
        threshold: 0.96,
        uncertainty: 0.015,
        documentation: %{
          # Required for SOX
          impact_assessment: false,
          risk_evaluation: true,
          # Required for SOX
          compliance_statement: false,
          # Required for SOX
          executive_attestation: false
        },
        audit_trail: %{decision_logging: true}
      }

      assert {:ok, compliance} = RegulatoryConstraints.check_compliance(constraints, decision_config)

      assert compliance.compliant == false

      # Should have violations for missing documentation
      impact_violation = Enum.find(compliance.violations, &String.contains?(&1, "impact_assessment"))
      compliance_violation = Enum.find(compliance.violations, &String.contains?(&1, "compliance_statement"))
      attestation_violation = Enum.find(compliance.violations, &String.contains?(&1, "executive_attestation"))

      assert impact_violation != nil
      assert compliance_violation != nil
      assert attestation_violation != nil
    end

    test "fails compliance for missing audit capabilities", %{sox_constraints: constraints} do
      decision_config = %{
        threshold: 0.96,
        uncertainty: 0.015,
        documentation: %{
          impact_assessment: true,
          risk_evaluation: true,
          compliance_statement: true,
          executive_attestation: true,
          audit_trail: true
        },
        audit_trail: %{
          # Required for SOX
          decision_logging: false,
          # Required for SOX
          evidence_preservation: false,
          periodic_review: true,
          # Required for SOX
          external_audit: false,
          # Required for SOX
          regulatory_reporting: false
        }
      }

      assert {:ok, compliance} = RegulatoryConstraints.check_compliance(constraints, decision_config)

      assert compliance.compliant == false

      # Should have violations for missing audit capabilities
      logging_violation = Enum.find(compliance.violations, &String.contains?(&1, "decision_logging"))
      preservation_violation = Enum.find(compliance.violations, &String.contains?(&1, "evidence_preservation"))
      audit_violation = Enum.find(compliance.violations, &String.contains?(&1, "external_audit"))
      reporting_violation = Enum.find(compliance.violations, &String.contains?(&1, "regulatory_reporting"))

      assert logging_violation != nil
      assert preservation_violation != nil
      assert audit_violation != nil
      assert reporting_violation != nil
    end

    test "handles partial configuration gracefully", %{sox_constraints: constraints} do
      # Missing documentation and audit_trail sections entirely
      decision_config = %{
        threshold: 0.96,
        uncertainty: 0.015
      }

      assert {:ok, compliance} = RegulatoryConstraints.check_compliance(constraints, decision_config)

      assert compliance.compliant == false
      # Should have violations for missing docs/audit
      assert compliance.violations != []
    end
  end

  describe "generate_compliance_docs/2" do
    setup do
      confidence_requirements = %{
        minimum_threshold: 0.95,
        uncertainty_tolerance: 0.02,
        confidence_level: 0.99
      }

      {:ok, sox_constraints} = RegulatoryConstraints.for_framework(:sox, confidence_requirements)

      system_info = %{
        system_description: "AI Drift Detection System",
        decision_scope: "Financial Risk Assessment",
        data_classification: "Confidential Financial Data"
      }

      %{sox_constraints: sox_constraints, system_info: system_info}
    end

    test "generates complete compliance documentation", %{sox_constraints: constraints, system_info: system_info} do
      assert {:ok, docs} = RegulatoryConstraints.generate_compliance_docs(constraints, system_info)

      # Should have all required document types
      assert is_binary(docs.impact_assessment)
      assert is_binary(docs.compliance_statement)
      assert is_list(docs.audit_checklist)
      assert is_binary(docs.risk_assessment)
      assert is_list(docs.documentation_requirements)
    end

    test "includes system information in impact assessment", %{sox_constraints: constraints, system_info: system_info} do
      {:ok, docs} = RegulatoryConstraints.generate_compliance_docs(constraints, system_info)

      impact_assessment = docs.impact_assessment

      # Should include system details
      assert String.contains?(impact_assessment, system_info.system_description)
      assert String.contains?(impact_assessment, system_info.decision_scope)
      assert String.contains?(impact_assessment, system_info.data_classification)

      # Should include framework details
      assert String.contains?(impact_assessment, "sox")
      # Minimum threshold
      assert String.contains?(impact_assessment, "0.95")
      # Uncertainty tolerance
      assert String.contains?(impact_assessment, "0.02")
    end

    test "includes regulatory authority in compliance statement", %{
      sox_constraints: constraints,
      system_info: system_info
    } do
      {:ok, docs} = RegulatoryConstraints.generate_compliance_docs(constraints, system_info)

      compliance_statement = docs.compliance_statement

      # Should include SOX-specific regulatory information
      assert String.contains?(compliance_statement, "Sarbanes-Oxley")
      assert String.contains?(compliance_statement, system_info.system_description)
    end

    test "generates framework-specific audit checklist", %{sox_constraints: constraints, system_info: system_info} do
      {:ok, docs} = RegulatoryConstraints.generate_compliance_docs(constraints, system_info)

      audit_checklist = docs.audit_checklist

      # Should include SOX-required items
      assert Enum.any?(audit_checklist, &String.contains?(&1, "All decisions logged"))
      assert Enum.any?(audit_checklist, &String.contains?(&1, "Evidence preserved"))
      assert Enum.any?(audit_checklist, &String.contains?(&1, "Impact assessment completed"))
    end

    test "includes risk assessment with framework context", %{sox_constraints: constraints, system_info: system_info} do
      {:ok, docs} = RegulatoryConstraints.generate_compliance_docs(constraints, system_info)

      risk_assessment = docs.risk_assessment

      # Should include framework-specific risk information
      assert String.contains?(risk_assessment, "sox")
      assert String.contains?(risk_assessment, "False Positive Impact")
      assert String.contains?(risk_assessment, "False Negative Impact")
      assert String.contains?(risk_assessment, "Regulatory Risk")
    end

    test "formats documentation requirements properly", %{sox_constraints: constraints, system_info: system_info} do
      {:ok, docs} = RegulatoryConstraints.generate_compliance_docs(constraints, system_info)

      doc_requirements = docs.documentation_requirements

      # Should be a list of formatted requirement strings
      assert is_list(doc_requirements)
      assert doc_requirements != []

      # Each item should indicate requirement status
      for requirement <- doc_requirements do
        assert String.contains?(requirement, "Required") or String.contains?(requirement, "Optional")
      end
    end
  end

  describe "update_requirements/2" do
    setup do
      initial_requirements = %{
        minimum_threshold: 0.95,
        uncertainty_tolerance: 0.02,
        confidence_level: 0.99
      }

      {:ok, constraints} = RegulatoryConstraints.for_framework(:sox, initial_requirements)
      %{constraints: constraints}
    end

    test "updates requirements successfully", %{constraints: constraints} do
      new_requirements = %{
        # Higher than before
        minimum_threshold: 0.97,
        # Stricter than before
        uncertainty_tolerance: 0.015,
        # Higher than before
        confidence_level: 0.995
      }

      assert {:ok, updated_constraints} = RegulatoryConstraints.update_requirements(constraints, new_requirements)

      # Same framework
      assert updated_constraints.framework == :sox
      assert updated_constraints.minimum_threshold == 0.97
      assert updated_constraints.uncertainty_tolerance == 0.015
      assert updated_constraints.confidence_level == 0.995
    end

    test "maintains framework constraints during update", %{constraints: constraints} do
      # Try to update with requirements below SOX minimums
      new_requirements = %{
        # Below SOX minimum
        minimum_threshold: 0.90,
        # Above SOX maximum
        uncertainty_tolerance: 0.05,
        # Below SOX minimum
        confidence_level: 0.90
      }

      assert {:ok, updated_constraints} = RegulatoryConstraints.update_requirements(constraints, new_requirements)

      # Should be adjusted to meet SOX minimums
      # SOX minimum
      assert updated_constraints.minimum_threshold == 0.95
      # SOX maximum
      assert updated_constraints.uncertainty_tolerance == 0.02
      # SOX minimum
      assert updated_constraints.confidence_level == 0.99
    end

    test "preserves documentation and audit requirements", %{constraints: constraints} do
      new_requirements = %{
        minimum_threshold: 0.96,
        uncertainty_tolerance: 0.018,
        confidence_level: 0.995
      }

      {:ok, updated_constraints} = RegulatoryConstraints.update_requirements(constraints, new_requirements)

      # Framework-specific requirements should be preserved
      assert updated_constraints.documentation_requirements == constraints.documentation_requirements
      assert updated_constraints.audit_requirements == constraints.audit_requirements
      assert updated_constraints.risk_constraints == constraints.risk_constraints
      assert updated_constraints.compliance_metadata == constraints.compliance_metadata
    end
  end

  # Framework-specific requirement testing

  describe "framework-specific requirements" do
    test "all supported frameworks have complete configuration" do
      frameworks = [:sox, :gdpr, :basel_iii, :iso_27001, :pci_dss, :hipaa, :custom]

      for framework <- frameworks do
        confidence_requirements = %{
          # High value that should work for all
          minimum_threshold: 0.99,
          # Low value that should work for all
          uncertainty_tolerance: 0.01,
          confidence_level: 0.999
        }

        assert {:ok, constraints} = RegulatoryConstraints.for_framework(framework, confidence_requirements)

        # All frameworks should have complete structure
        assert constraints.framework == framework
        assert is_float(constraints.minimum_threshold)
        assert is_float(constraints.uncertainty_tolerance)
        assert is_float(constraints.confidence_level)
        assert is_map(constraints.documentation_requirements)
        assert is_map(constraints.audit_requirements)
        assert is_map(constraints.risk_constraints)
        assert is_map(constraints.compliance_metadata)
        assert %DateTime{} = constraints.created_at

        # Metadata should have required fields
        assert is_binary(constraints.compliance_metadata.regulation)
        assert is_binary(constraints.compliance_metadata.authority)
      end
    end

    test "regulatory frameworks have appropriate threshold hierarchies" do
      # Test that stricter frameworks have higher thresholds
      frameworks_by_strictness = [
        {:custom, 0.9},
        {:sox, 0.95},
        {:iso_27001, 0.95},
        {:basel_iii, 0.975},
        {:pci_dss, 0.98},
        {:gdpr, 0.99},
        {:hipaa, 0.99}
      ]

      for {framework, expected_min} <- frameworks_by_strictness do
        confidence_requirements = %{
          minimum_threshold: expected_min,
          uncertainty_tolerance: 0.02,
          confidence_level: 0.99
        }

        {:ok, constraints} = RegulatoryConstraints.for_framework(framework, confidence_requirements)
        assert constraints.minimum_threshold >= expected_min
      end
    end

    test "privacy-focused frameworks have stricter uncertainty tolerances" do
      # GDPR and HIPAA should have stricter uncertainty requirements
      privacy_frameworks = [:gdpr, :hipaa]

      for framework <- privacy_frameworks do
        confidence_requirements = %{
          minimum_threshold: 0.99,
          uncertainty_tolerance: 0.01,
          confidence_level: 0.999
        }

        {:ok, constraints} = RegulatoryConstraints.for_framework(framework, confidence_requirements)
        assert constraints.uncertainty_tolerance <= 0.01
      end
    end

    test "financial frameworks require executive attestation" do
      financial_frameworks = [:sox, :basel_iii]

      for framework <- financial_frameworks do
        confidence_requirements = %{
          minimum_threshold: 0.95,
          uncertainty_tolerance: 0.02,
          confidence_level: 0.99
        }

        {:ok, constraints} = RegulatoryConstraints.for_framework(framework, confidence_requirements)
        assert constraints.documentation_requirements.executive_attestation == true
      end
    end
  end
end
