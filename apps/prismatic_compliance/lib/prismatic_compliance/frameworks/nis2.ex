defmodule PrismaticCompliance.Frameworks.NIS2 do
  @moduledoc """
  NIS2 Directive compliance framework definition.

  The Network and Information Security Directive 2 (NIS2) is an EU-wide legislation
  on cybersecurity that provides legal measures to boost the overall level of
  cybersecurity in the EU.

  ## Scope

  NIS2 applies to:
  - Essential entities (energy, transport, banking, health, etc.)
  - Important entities (postal services, waste management, food, etc.)

  ## Key Requirements

  - Risk management measures
  - Incident handling
  - Business continuity
  - Supply chain security
  - Security in network and information systems
  - Vulnerability disclosure
  - Encryption and cryptography

  ## Reference

  - Directive (EU) 2022/2555
  - Effective date: 17 October 2024
  """

  alias PrismaticCompliance.Schema.{Control, Framework, Requirement}

  @doc """
  Returns the NIS2 framework definition.
  """
  @spec definition() :: Framework.t()
  def definition do
    Framework.new(
      id: :nis2,
      name: "NIS2 Directive",
      version: "2.0.0",
      description: "EU Network and Information Security Directive 2 - Cybersecurity requirements for essential and important entities",
      authority: "European Union",
      effective_date: ~D[2024-10-17],
      requirements: requirements(),
      metadata: %{
        source: "Directive (EU) 2022/2555",
        jurisdiction: "European Union",
        sector: "Cross-sector"
      }
    )
  end

  defp requirements do
    [
      # Article 21 - Cybersecurity risk-management measures
      risk_analysis_requirement(),
      incident_handling_requirement(),
      business_continuity_requirement(),
      supply_chain_security_requirement(),
      network_security_requirement(),
      vulnerability_management_requirement(),
      security_assessment_requirement(),
      cryptography_requirement(),
      access_control_requirement(),
      asset_management_requirement(),

      # Article 23 - Incident reporting
      incident_reporting_requirement(),

      # Additional requirements
      governance_requirement(),
      awareness_training_requirement()
    ]
  end

  # Risk Analysis (Article 21.2.a)
  defp risk_analysis_requirement do
    Requirement.new(
      id: "NIS2-RM-001",
      name: "Risk Analysis and Information System Security",
      description: "Policies on risk analysis and information system security",
      category: "Risk Management",
      priority: :critical,
      references: ["Article 21(2)(a)"],
      controls: [
        Control.new(
          id: "NIS2-RM-001-C1",
          name: "Risk Assessment Evidence",
          description: "Evidence of conducted risk assessment",
          evidence_types: [:analysis, :risk_score],
          evidence_matchers: [
            %{field: "artifact_type", value: :analysis},
            %{field: "data.risk_level", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "NIS2-RM-001-C2",
          name: "Risk Score Calculation",
          description: "Quantified risk scoring",
          evidence_types: [:risk_score],
          evidence_matchers: [
            %{field: "data.risk_score", exists: true}
          ],
          weight: 0.8,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # Incident Handling (Article 21.2.b)
  defp incident_handling_requirement do
    Requirement.new(
      id: "NIS2-IH-001",
      name: "Incident Handling",
      description: "Procedures for handling security incidents",
      category: "Incident Management",
      priority: :critical,
      references: ["Article 21(2)(b)"],
      controls: [
        Control.new(
          id: "NIS2-IH-001-C1",
          name: "Incident Response Evidence",
          description: "Evidence of incident response capability",
          evidence_types: [:analysis, :documentation],
          evidence_matchers: [
            %{field: "agent_id", contains: "incident"}
          ],
          weight: 1.0,
          automation_level: :semi_automated
        )
      ]
    )
  end

  # Business Continuity (Article 21.2.c)
  defp business_continuity_requirement do
    Requirement.new(
      id: "NIS2-BC-001",
      name: "Business Continuity and Crisis Management",
      description: "Business continuity, backup management, disaster recovery, and crisis management",
      category: "Business Continuity",
      priority: :high,
      references: ["Article 21(2)(c)"],
      controls: [
        Control.new(
          id: "NIS2-BC-001-C1",
          name: "Business Continuity Evidence",
          description: "Evidence of business continuity planning",
          evidence_types: [:documentation, :analysis],
          evidence_matchers: [
            %{field: "data.business_continuity", exists: true}
          ],
          weight: 1.0,
          automation_level: :semi_automated
        )
      ]
    )
  end

  # Supply Chain Security (Article 21.2.d)
  defp supply_chain_security_requirement do
    Requirement.new(
      id: "NIS2-SC-001",
      name: "Supply Chain Security",
      description: "Supply chain security including security-related aspects concerning relationships with suppliers",
      category: "Supply Chain",
      priority: :high,
      references: ["Article 21(2)(d)"],
      controls: [
        Control.new(
          id: "NIS2-SC-001-C1",
          name: "Supplier Risk Assessment",
          description: "Evidence of supplier security assessment",
          evidence_types: [:analysis, :osint_data],
          evidence_matchers: [
            %{field: "data.supplier_risk", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "NIS2-SC-001-C2",
          name: "Third Party Due Diligence",
          description: "Due diligence on third parties",
          evidence_types: [:osint_data, :verification],
          evidence_matchers: [
            %{field: "agent_id", contains: "business-intelligence"}
          ],
          weight: 0.9,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # Network Security (Article 21.2.e)
  defp network_security_requirement do
    Requirement.new(
      id: "NIS2-NS-001",
      name: "Network and Information Systems Security",
      description: "Security in network and information systems acquisition, development and maintenance",
      category: "Technical Security",
      priority: :high,
      references: ["Article 21(2)(e)"],
      controls: [
        Control.new(
          id: "NIS2-NS-001-C1",
          name: "Technical Security Assessment",
          description: "Evidence of technical security measures",
          evidence_types: [:analysis, :osint_data],
          evidence_matchers: [
            %{field: "data.technical_security", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # Vulnerability Management (Article 21.2.f)
  defp vulnerability_management_requirement do
    Requirement.new(
      id: "NIS2-VM-001",
      name: "Vulnerability Handling and Disclosure",
      description: "Policies and procedures for vulnerability handling and disclosure",
      category: "Vulnerability Management",
      priority: :high,
      references: ["Article 21(2)(f)"],
      controls: [
        Control.new(
          id: "NIS2-VM-001-C1",
          name: "Vulnerability Assessment Evidence",
          description: "Evidence of vulnerability assessment",
          evidence_types: [:osint_data, :analysis],
          evidence_matchers: [
            %{field: "data.vulnerabilities", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "NIS2-VM-001-C2",
          name: "Data Breach Detection",
          description: "Evidence of breach monitoring",
          evidence_types: [:osint_data],
          evidence_matchers: [
            %{field: "data.breaches", exists: true}
          ],
          weight: 0.8,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # Security Assessment (Article 21.2.g)
  defp security_assessment_requirement do
    Requirement.new(
      id: "NIS2-SA-001",
      name: "Security Effectiveness Assessment",
      description: "Policies and procedures to assess the effectiveness of cybersecurity measures",
      category: "Security Assessment",
      priority: :medium,
      references: ["Article 21(2)(g)"],
      controls: [
        Control.new(
          id: "NIS2-SA-001-C1",
          name: "Security Metrics",
          description: "Evidence of security effectiveness measurement",
          evidence_types: [:analysis, :risk_score],
          evidence_matchers: [
            %{field: "confidence", min: 0.7}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # Cryptography (Article 21.2.h)
  defp cryptography_requirement do
    Requirement.new(
      id: "NIS2-CR-001",
      name: "Cryptography and Encryption",
      description: "Policies and procedures regarding the use of cryptography and encryption",
      category: "Technical Security",
      priority: :medium,
      references: ["Article 21(2)(h)"],
      controls: [
        Control.new(
          id: "NIS2-CR-001-C1",
          name: "Encryption Evidence",
          description: "Evidence of encryption usage",
          evidence_types: [:analysis, :osint_data],
          evidence_matchers: [
            %{field: "data.encryption", exists: true}
          ],
          weight: 1.0,
          automation_level: :semi_automated
        )
      ]
    )
  end

  # Access Control (Article 21.2.i)
  defp access_control_requirement do
    Requirement.new(
      id: "NIS2-AC-001",
      name: "Human Resources and Access Control",
      description: "Human resources security, access control policies, and asset management",
      category: "Access Control",
      priority: :high,
      references: ["Article 21(2)(i)"],
      controls: [
        Control.new(
          id: "NIS2-AC-001-C1",
          name: "Identity Verification",
          description: "Evidence of identity verification processes",
          evidence_types: [:verification, :osint_data],
          evidence_matchers: [
            %{field: "agent_id", contains: "identity"}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # Asset Management (Article 21.2.i)
  defp asset_management_requirement do
    Requirement.new(
      id: "NIS2-AM-001",
      name: "Asset Management",
      description: "Asset management and classification",
      category: "Asset Management",
      priority: :medium,
      references: ["Article 21(2)(i)"],
      controls: [
        Control.new(
          id: "NIS2-AM-001-C1",
          name: "Asset Inventory Evidence",
          description: "Evidence of asset tracking",
          evidence_types: [:osint_data, :analysis],
          evidence_matchers: [
            %{field: "data.domains", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # Incident Reporting (Article 23)
  defp incident_reporting_requirement do
    Requirement.new(
      id: "NIS2-IR-001",
      name: "Incident Reporting",
      description: "Notification obligations for significant incidents",
      category: "Incident Reporting",
      priority: :critical,
      references: ["Article 23"],
      controls: [
        Control.new(
          id: "NIS2-IR-001-C1",
          name: "Incident Documentation",
          description: "Evidence of incident documentation capability",
          evidence_types: [:documentation, :analysis],
          evidence_matchers: [
            %{field: "artifact_type", in: [:analysis, :documentation]}
          ],
          weight: 1.0,
          automation_level: :semi_automated
        )
      ]
    )
  end

  # Governance
  defp governance_requirement do
    Requirement.new(
      id: "NIS2-GV-001",
      name: "Cybersecurity Governance",
      description: "Management accountability and governance structures",
      category: "Governance",
      priority: :high,
      references: ["Article 20"],
      controls: [
        Control.new(
          id: "NIS2-GV-001-C1",
          name: "Governance Structure Evidence",
          description: "Evidence of governance oversight",
          evidence_types: [:documentation, :analysis],
          evidence_matchers: [
            %{field: "data.governance", exists: true}
          ],
          weight: 1.0,
          automation_level: :manual
        )
      ]
    )
  end

  # Awareness Training
  defp awareness_training_requirement do
    Requirement.new(
      id: "NIS2-AT-001",
      name: "Cybersecurity Awareness and Training",
      description: "Basic cyber hygiene practices and cybersecurity training",
      category: "Training",
      priority: :medium,
      references: ["Article 21(2)(j)"],
      controls: [
        Control.new(
          id: "NIS2-AT-001-C1",
          name: "Training Evidence",
          description: "Evidence of security awareness",
          evidence_types: [:documentation],
          evidence_matchers: [
            %{field: "data.training", exists: true}
          ],
          weight: 1.0,
          automation_level: :manual
        )
      ]
    )
  end
end
