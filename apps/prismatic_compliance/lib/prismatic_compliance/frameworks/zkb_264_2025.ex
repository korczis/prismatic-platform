# credo:disable-for-this-file Credo.Check.Readability.ModuleNames
defmodule PrismaticCompliance.Frameworks.ZKB264_2025 do
  @moduledoc """
  Czech Cybersecurity Act (ZKB) 264/2025 Sb. compliance framework.

  Law 264/2025 Sb. is the Czech transposition of the EU NIS2 Directive
  (Directive 2022/2555), establishing cybersecurity requirements for
  operators of essential services and important entities in the Czech Republic.

  ## Effective Date

  - Published: 2024 (effective 2025)
  - Based on: NIS2 Directive (Directive 2022/2555)
  - Replaces: Law 181/2014 Sb. (original Czech Cybersecurity Act)

  ## Scope

  ZKB 264/2025 Sb. applies to:
  - Essential entities (podoborovec zakladnich sluzeb)
  - Important entities (dulezite subjekty)

  ### Essential Entities (Section 3)
  - Energy sector (electricity, gas, oil, hydrogen)
  - Transport (air, rail, water, road)
  - Banking and financial infrastructure
  - Healthcare
  - Drinking water supply
  - Digital infrastructure
  - ICT service management (B2B)
  - Public administration
  - Space

  ### Important Entities (Section 4)
  - Postal services
  - Waste management
  - Chemical manufacturing
  - Food production
  - Manufacturing (medical devices, electronics, machinery)
  - Digital providers (online platforms, social networks)
  - Research institutions

  ## Key Requirements

  1. Risk Management Measures (Section 8)
  2. Incident Reporting (Section 11)
  3. Supply Chain Security (Section 9)
  4. Business Continuity (Section 10)
  5. Cybersecurity Training (Section 13)
  6. Asset Management (Section 7)
  7. Access Control (Section 14)
  8. Encryption (Section 15)
  9. Vulnerability Management (Section 16)
  10. Compliance Auditing (Section 17)

  ## Penalties

  - Essential entities: up to 10,000,000 EUR or 2% annual turnover
  - Important entities: up to 7,000,000 EUR or 1.4% annual turnover

  ## Reference

  - Zakon c. 264/2025 Sb., o kyberneticke bezpecnosti
  - EU Directive 2022/2555 (NIS2)
  - NUKIB guidelines and implementing regulations
  """

  alias PrismaticCompliance.Schema.{Control, Framework, Requirement}

  @doc """
  Returns the ZKB 264/2025 Sb. framework definition.
  """
  @spec definition() :: Framework.t()
  def definition do
    Framework.new(
      id: :zkb_264_2025,
      name: "ZKB 264/2025 Sb. (Czech Cybersecurity Act)",
      version: "1.0.0",
      description: "Czech transposition of NIS2 Directive - Cybersecurity requirements for essential and important entities",
      authority: "Czech Republic (NUKIB)",
      effective_date: ~D[2025-01-01],
      requirements: requirements(),
      metadata: %{
        source: "Zakon c. 264/2025 Sb.",
        eu_directive: "Directive (EU) 2022/2555",
        jurisdiction: "Czech Republic",
        regulator: "NUKIB (National Cyber and Information Security Agency)",
        sector: "Cross-sector",
        penalty_essential: "10,000,000 EUR or 2% turnover",
        penalty_important: "7,000,000 EUR or 1.4% turnover"
      }
    )
  end

  defp requirements do
    [
      # Section 7 - Asset Management
      asset_management_requirement(),

      # Section 8 - Risk Management
      risk_management_requirement(),

      # Section 9 - Supply Chain Security
      supply_chain_requirement(),

      # Section 10 - Business Continuity
      business_continuity_requirement(),

      # Section 11 - Incident Reporting
      incident_reporting_requirement(),

      # Section 13 - Cybersecurity Training
      training_requirement(),

      # Section 14 - Access Control
      access_control_requirement(),

      # Section 15 - Encryption
      encryption_requirement(),

      # Section 16 - Vulnerability Management
      vulnerability_management_requirement(),

      # Section 17 - Compliance Auditing
      audit_requirement()
    ]
  end

  # ============================================================================
  # Section 7 - Asset Management
  # ============================================================================

  defp asset_management_requirement do
    Requirement.new(
      id: "ZKB264-AM-001",
      name: "Asset Identification and Management",
      description: "Maintain comprehensive inventory of information systems, networks, and assets critical to service delivery",
      category: "Asset Management",
      priority: :critical,
      references: ["Section 7", "Article 21(2)(i) NIS2"],
      controls: [
        Control.new(
          id: "ZKB264-AM-001-C1",
          name: "Asset Inventory Evidence",
          description: "Evidence of comprehensive asset inventory",
          evidence_types: [:osint_data, :analysis],
          evidence_matchers: [
            %{field: "data.domains", exists: true},
            %{field: "data.hosts", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB264-AM-001-C2",
          name: "Asset Classification",
          description: "Classification of assets by criticality",
          evidence_types: [:analysis, :documentation],
          evidence_matchers: [
            %{field: "data.asset_classification", exists: true}
          ],
          weight: 0.9,
          automation_level: :semi_automated
        ),
        Control.new(
          id: "ZKB264-AM-001-C3",
          name: "Cloud Asset Discovery",
          description: "Discovery and tracking of cloud resources",
          evidence_types: [:osint_data],
          evidence_matchers: [
            %{field: "data.cloud_resources", exists: true}
          ],
          weight: 0.8,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # ============================================================================
  # Section 8 - Risk Management
  # ============================================================================

  defp risk_management_requirement do
    Requirement.new(
      id: "ZKB264-RM-001",
      name: "Cybersecurity Risk Management",
      description: "Implement appropriate technical and organizational measures for risk management",
      category: "Risk Management",
      priority: :critical,
      references: ["Section 8", "Article 21(2)(a) NIS2"],
      controls: [
        Control.new(
          id: "ZKB264-RM-001-C1",
          name: "Risk Assessment Evidence",
          description: "Evidence of systematic risk assessment",
          evidence_types: [:analysis, :risk_score],
          evidence_matchers: [
            %{field: "artifact_type", value: :analysis},
            %{field: "data.risk_level", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB264-RM-001-C2",
          name: "Risk Score Calculation",
          description: "Quantified risk scoring methodology",
          evidence_types: [:risk_score],
          evidence_matchers: [
            %{field: "data.risk_score", exists: true},
            %{field: "confidence", min: 0.7}
          ],
          weight: 0.9,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB264-RM-001-C3",
          name: "Risk Treatment Plan",
          description: "Evidence of risk treatment decisions",
          evidence_types: [:documentation, :analysis],
          evidence_matchers: [
            %{field: "data.risk_treatment", exists: true}
          ],
          weight: 0.8,
          automation_level: :semi_automated
        )
      ]
    )
  end

  # ============================================================================
  # Section 9 - Supply Chain Security
  # ============================================================================

  defp supply_chain_requirement do
    Requirement.new(
      id: "ZKB264-SC-001",
      name: "Supply Chain Security",
      description: "Security measures for supplier relationships and third-party dependencies",
      category: "Supply Chain",
      priority: :high,
      references: ["Section 9", "Article 21(2)(d) NIS2"],
      controls: [
        Control.new(
          id: "ZKB264-SC-001-C1",
          name: "Supplier Assessment",
          description: "Evidence of supplier security assessment",
          evidence_types: [:analysis, :osint_data],
          evidence_matchers: [
            %{field: "data.supplier_risk", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB264-SC-001-C2",
          name: "Third Party Due Diligence",
          description: "Czech registry verification for suppliers",
          evidence_types: [:osint_data, :verification],
          evidence_matchers: [
            %{field: "agent_id", contains: "business-intelligence"},
            %{field: "data.ico", exists: true}
          ],
          weight: 0.9,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB264-SC-001-C3",
          name: "Supplier Monitoring",
          description: "Ongoing supplier security monitoring",
          evidence_types: [:analysis],
          evidence_matchers: [
            %{field: "data.monitoring_status", exists: true}
          ],
          weight: 0.8,
          automation_level: :semi_automated
        )
      ]
    )
  end

  # ============================================================================
  # Section 10 - Business Continuity
  # ============================================================================

  defp business_continuity_requirement do
    Requirement.new(
      id: "ZKB264-BC-001",
      name: "Business Continuity Management",
      description: "Business continuity, backup management, disaster recovery, and crisis management",
      category: "Business Continuity",
      priority: :high,
      references: ["Section 10", "Article 21(2)(c) NIS2"],
      controls: [
        Control.new(
          id: "ZKB264-BC-001-C1",
          name: "Business Continuity Plan",
          description: "Evidence of BCP documentation",
          evidence_types: [:documentation, :analysis],
          evidence_matchers: [
            %{field: "data.business_continuity", exists: true}
          ],
          weight: 1.0,
          automation_level: :manual
        ),
        Control.new(
          id: "ZKB264-BC-001-C2",
          name: "Backup Verification",
          description: "Evidence of backup systems",
          evidence_types: [:analysis, :osint_data],
          evidence_matchers: [
            %{field: "data.backup_status", exists: true}
          ],
          weight: 0.9,
          automation_level: :semi_automated
        )
      ]
    )
  end

  # ============================================================================
  # Section 11 - Incident Reporting
  # ============================================================================

  defp incident_reporting_requirement do
    Requirement.new(
      id: "ZKB264-IR-001",
      name: "Incident Reporting",
      description: "Notification obligations for significant cybersecurity incidents to NUKIB",
      category: "Incident Reporting",
      priority: :critical,
      references: ["Section 11", "Article 23 NIS2"],
      controls: [
        Control.new(
          id: "ZKB264-IR-001-C1",
          name: "Incident Detection Capability",
          description: "Evidence of incident detection systems",
          evidence_types: [:analysis, :osint_data],
          evidence_matchers: [
            %{field: "data.incident_detection", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB264-IR-001-C2",
          name: "Incident Response Procedure",
          description: "Evidence of incident response capability",
          evidence_types: [:documentation, :analysis],
          evidence_matchers: [
            %{field: "agent_id", contains: "incident"}
          ],
          weight: 0.9,
          automation_level: :semi_automated
        ),
        Control.new(
          id: "ZKB264-IR-001-C3",
          name: "NUKIB Reporting Channel",
          description: "Configured NUKIB incident reporting",
          evidence_types: [:documentation],
          evidence_matchers: [
            %{field: "data.nukib_integration", exists: true}
          ],
          weight: 0.8,
          automation_level: :manual
        )
      ]
    )
  end

  # ============================================================================
  # Section 13 - Cybersecurity Training
  # ============================================================================

  defp training_requirement do
    Requirement.new(
      id: "ZKB264-TR-001",
      name: "Cybersecurity Awareness and Training",
      description: "Regular cybersecurity training for management and staff",
      category: "Training",
      priority: :medium,
      references: ["Section 13", "Article 21(2)(j) NIS2"],
      controls: [
        Control.new(
          id: "ZKB264-TR-001-C1",
          name: "Training Program Evidence",
          description: "Evidence of security awareness program",
          evidence_types: [:documentation],
          evidence_matchers: [
            %{field: "data.training_program", exists: true}
          ],
          weight: 1.0,
          automation_level: :manual
        ),
        Control.new(
          id: "ZKB264-TR-001-C2",
          name: "Management Training",
          description: "Evidence of management cybersecurity training",
          evidence_types: [:documentation],
          evidence_matchers: [
            %{field: "data.management_training", exists: true}
          ],
          weight: 0.9,
          automation_level: :manual
        )
      ]
    )
  end

  # ============================================================================
  # Section 14 - Access Control
  # ============================================================================

  defp access_control_requirement do
    Requirement.new(
      id: "ZKB264-AC-001",
      name: "Access Control and Identity Management",
      description: "Identity verification and access control policies",
      category: "Access Control",
      priority: :high,
      references: ["Section 14", "Article 21(2)(i) NIS2"],
      controls: [
        Control.new(
          id: "ZKB264-AC-001-C1",
          name: "Identity Verification",
          description: "Evidence of identity verification processes",
          evidence_types: [:verification, :osint_data],
          evidence_matchers: [
            %{field: "agent_id", contains: "identity"}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB264-AC-001-C2",
          name: "MFA Implementation",
          description: "Evidence of multi-factor authentication",
          evidence_types: [:analysis, :osint_data],
          evidence_matchers: [
            %{field: "data.mfa_enabled", exists: true}
          ],
          weight: 0.9,
          automation_level: :semi_automated
        )
      ]
    )
  end

  # ============================================================================
  # Section 15 - Encryption
  # ============================================================================

  defp encryption_requirement do
    Requirement.new(
      id: "ZKB264-EN-001",
      name: "Cryptography and Encryption",
      description: "Policies and procedures for cryptographic protection",
      category: "Encryption",
      priority: :medium,
      references: ["Section 15", "Article 21(2)(h) NIS2"],
      controls: [
        Control.new(
          id: "ZKB264-EN-001-C1",
          name: "TLS/SSL Configuration",
          description: "Evidence of proper TLS configuration",
          evidence_types: [:analysis, :osint_data],
          evidence_matchers: [
            %{field: "data.tls_version", exists: true},
            %{field: "data.certificate_valid", value: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB264-EN-001-C2",
          name: "Certificate Management",
          description: "Evidence of certificate lifecycle management",
          evidence_types: [:osint_data],
          evidence_matchers: [
            %{field: "data.certificates", exists: true}
          ],
          weight: 0.8,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # ============================================================================
  # Section 16 - Vulnerability Management
  # ============================================================================

  defp vulnerability_management_requirement do
    Requirement.new(
      id: "ZKB264-VM-001",
      name: "Vulnerability Handling and Disclosure",
      description: "Policies and procedures for vulnerability management and disclosure",
      category: "Vulnerability Management",
      priority: :high,
      references: ["Section 16", "Article 21(2)(f) NIS2"],
      controls: [
        Control.new(
          id: "ZKB264-VM-001-C1",
          name: "Vulnerability Assessment",
          description: "Evidence of vulnerability scanning",
          evidence_types: [:osint_data, :analysis],
          evidence_matchers: [
            %{field: "data.vulnerabilities", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB264-VM-001-C2",
          name: "CVE Tracking",
          description: "Tracking of known CVEs affecting systems",
          evidence_types: [:osint_data],
          evidence_matchers: [
            %{field: "data.cves", exists: true}
          ],
          weight: 0.9,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB264-VM-001-C3",
          name: "Patch Management",
          description: "Evidence of patch management process",
          evidence_types: [:analysis],
          evidence_matchers: [
            %{field: "data.patch_status", exists: true}
          ],
          weight: 0.8,
          automation_level: :semi_automated
        )
      ]
    )
  end

  # ============================================================================
  # Section 17 - Compliance Auditing
  # ============================================================================

  defp audit_requirement do
    Requirement.new(
      id: "ZKB264-AU-001",
      name: "Compliance Auditing",
      description: "Regular compliance audits and security assessments",
      category: "Auditing",
      priority: :high,
      references: ["Section 17", "Article 21(2)(g) NIS2"],
      controls: [
        Control.new(
          id: "ZKB264-AU-001-C1",
          name: "Security Assessment Evidence",
          description: "Evidence of security effectiveness measurement",
          evidence_types: [:analysis, :risk_score],
          evidence_matchers: [
            %{field: "confidence", min: 0.7}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB264-AU-001-C2",
          name: "Audit Trail",
          description: "Evidence of audit logging",
          evidence_types: [:documentation, :analysis],
          evidence_matchers: [
            %{field: "data.audit_trail", exists: true}
          ],
          weight: 0.9,
          automation_level: :semi_automated
        ),
        Control.new(
          id: "ZKB264-AU-001-C3",
          name: "NUKIB Compliance",
          description: "Evidence of NUKIB regulatory compliance",
          evidence_types: [:documentation],
          evidence_matchers: [
            %{field: "data.nukib_compliance", exists: true}
          ],
          weight: 0.8,
          automation_level: :manual
        )
      ]
    )
  end
end
