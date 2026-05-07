defmodule PrismaticCompliance.Frameworks.ZKB do
  @moduledoc """
  ZKB (Czech Business Due Diligence) compliance framework definition.

  ZKB represents Czech business compliance requirements for due diligence,
  beneficial ownership verification, and anti-money laundering (AML)
  compliance in the Czech Republic.

  ## Scope

  ZKB applies to:
  - Business registration verification
  - Beneficial ownership identification
  - AML/KYC compliance
  - Sanctions screening
  - PEP (Politically Exposed Persons) checks

  ## Key Requirements

  - Business registration verification (ARES, Justice Registry)
  - Beneficial ownership structure verification
  - Sanctions and watchlist screening
  - Risk assessment and scoring
  - Ongoing monitoring

  ## Reference

  - Czech AML Act (Act No. 253/2008 Coll.)
  - EU AML Directives (AMLD4, AMLD5, AMLD6)
  - Czech Business Registry requirements
  """

  alias PrismaticCompliance.Schema.{Control, Framework, Requirement}

  @doc """
  Returns the ZKB framework definition.
  """
  @spec definition() :: Framework.t()
  def definition do
    Framework.new(
      id: :zkb,
      name: "Czech Business Due Diligence (ZKB)",
      version: "1.0.0",
      description: "Czech business compliance requirements for due diligence, beneficial ownership, and AML compliance",
      authority: "Czech Republic",
      effective_date: ~D[2021-01-01],
      requirements: requirements(),
      metadata: %{
        source: "Act No. 253/2008 Coll., EU AML Directives",
        jurisdiction: "Czech Republic",
        sector: "Financial Services, Business Services"
      }
    )
  end

  defp requirements do
    [
      # Business Identity
      business_registration_requirement(),
      ico_verification_requirement(),

      # Beneficial Ownership
      beneficial_ownership_requirement(),
      ubo_verification_requirement(),

      # AML/KYC
      sanctions_screening_requirement(),
      pep_screening_requirement(),
      adverse_media_requirement(),

      # Risk Assessment
      risk_assessment_requirement(),
      country_risk_requirement(),

      # Ongoing Monitoring
      monitoring_requirement()
    ]
  end

  # Business Registration Verification
  defp business_registration_requirement do
    Requirement.new(
      id: "ZKB-BR-001",
      name: "Business Registration Verification",
      description: "Verify business registration in official Czech registries (ARES, Justice)",
      category: "Business Identity",
      priority: :critical,
      references: ["AML Act Section 8", "Commercial Code"],
      controls: [
        Control.new(
          id: "ZKB-BR-001-C1",
          name: "ARES Registry Check",
          description: "Verification against ARES (Business Register)",
          evidence_types: [:osint_data, :verification],
          evidence_matchers: [
            %{field: "agent_id", contains: "business-intelligence"},
            %{field: "data.ico", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB-BR-001-C2",
          name: "Justice Registry Check",
          description: "Verification against Justice Ministry registry",
          evidence_types: [:osint_data],
          evidence_matchers: [
            %{field: "data.justice_registry", exists: true}
          ],
          weight: 0.9,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # ICO Verification
  defp ico_verification_requirement do
    Requirement.new(
      id: "ZKB-ICO-001",
      name: "ICO Number Verification",
      description: "Verify Czech company identification number (ICO) format and validity",
      category: "Business Identity",
      priority: :critical,
      references: ["Commercial Code Section 2"],
      controls: [
        Control.new(
          id: "ZKB-ICO-001-C1",
          name: "ICO Format Validation",
          description: "Valid 8-digit ICO with checksum",
          evidence_types: [:verification, :osint_data],
          evidence_matchers: [
            %{field: "data.ico", exists: true},
            %{field: "data.ico_valid", value: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # Beneficial Ownership
  defp beneficial_ownership_requirement do
    Requirement.new(
      id: "ZKB-BO-001",
      name: "Beneficial Ownership Structure",
      description: "Identify and document beneficial ownership structure",
      category: "Beneficial Ownership",
      priority: :critical,
      references: ["AML Act Section 4", "AMLD4 Article 3"],
      controls: [
        Control.new(
          id: "ZKB-BO-001-C1",
          name: "Ownership Structure Evidence",
          description: "Documentation of ownership chain",
          evidence_types: [:osint_data, :analysis],
          evidence_matchers: [
            %{field: "data.ownership_structure", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB-BO-001-C2",
          name: "UBO Identification",
          description: "Identification of ultimate beneficial owners (>25%)",
          evidence_types: [:osint_data, :analysis],
          evidence_matchers: [
            %{field: "data.beneficial_owners", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # UBO Verification
  defp ubo_verification_requirement do
    Requirement.new(
      id: "ZKB-UBO-001",
      name: "UBO Identity Verification",
      description: "Verify identity of ultimate beneficial owners",
      category: "Beneficial Ownership",
      priority: :high,
      references: ["AML Act Section 9"],
      controls: [
        Control.new(
          id: "ZKB-UBO-001-C1",
          name: "UBO Identity Evidence",
          description: "Evidence of UBO identity verification",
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

  # Sanctions Screening
  defp sanctions_screening_requirement do
    Requirement.new(
      id: "ZKB-SAN-001",
      name: "Sanctions Screening",
      description: "Screen against EU, UN, and OFAC sanctions lists",
      category: "AML/KYC",
      priority: :critical,
      references: ["AML Act Section 6", "EU Sanctions Regulations"],
      controls: [
        Control.new(
          id: "ZKB-SAN-001-C1",
          name: "Sanctions List Check",
          description: "Check against international sanctions lists",
          evidence_types: [:osint_data, :verification],
          evidence_matchers: [
            %{field: "data.sanctions_status", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB-SAN-001-C2",
          name: "EU Sanctions Check",
          description: "Specific EU sanctions list verification",
          evidence_types: [:osint_data],
          evidence_matchers: [
            %{field: "data.eu_sanctions", exists: true}
          ],
          weight: 0.9,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # PEP Screening
  defp pep_screening_requirement do
    Requirement.new(
      id: "ZKB-PEP-001",
      name: "Politically Exposed Person Screening",
      description: "Screen for PEP status of individuals",
      category: "AML/KYC",
      priority: :high,
      references: ["AML Act Section 4(5)", "AMLD4 Article 3(9)"],
      controls: [
        Control.new(
          id: "ZKB-PEP-001-C1",
          name: "PEP Database Check",
          description: "Check against PEP databases",
          evidence_types: [:osint_data, :verification],
          evidence_matchers: [
            %{field: "data.pep_status", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # Adverse Media
  defp adverse_media_requirement do
    Requirement.new(
      id: "ZKB-AM-001",
      name: "Adverse Media Screening",
      description: "Screen for negative news and adverse media coverage",
      category: "AML/KYC",
      priority: :medium,
      references: ["AML Act Section 9(2)"],
      controls: [
        Control.new(
          id: "ZKB-AM-001-C1",
          name: "Media Search Evidence",
          description: "Evidence of adverse media search",
          evidence_types: [:osint_data],
          evidence_matchers: [
            %{field: "agent_id", contains: "osint"}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB-AM-001-C2",
          name: "News Analysis",
          description: "Analysis of news coverage",
          evidence_types: [:analysis],
          evidence_matchers: [
            %{field: "data.news_analysis", exists: true}
          ],
          weight: 0.8,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # Risk Assessment
  defp risk_assessment_requirement do
    Requirement.new(
      id: "ZKB-RA-001",
      name: "Risk Assessment",
      description: "Conduct comprehensive risk assessment",
      category: "Risk Assessment",
      priority: :critical,
      references: ["AML Act Section 7"],
      controls: [
        Control.new(
          id: "ZKB-RA-001-C1",
          name: "Risk Score Calculation",
          description: "Quantified risk score",
          evidence_types: [:analysis, :risk_score],
          evidence_matchers: [
            %{field: "data.risk_score", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        ),
        Control.new(
          id: "ZKB-RA-001-C2",
          name: "Risk Level Assessment",
          description: "Categorized risk level",
          evidence_types: [:analysis],
          evidence_matchers: [
            %{field: "data.risk_level", exists: true}
          ],
          weight: 0.9,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # Country Risk
  defp country_risk_requirement do
    Requirement.new(
      id: "ZKB-CR-001",
      name: "Country Risk Assessment",
      description: "Assess country-specific risk factors",
      category: "Risk Assessment",
      priority: :high,
      references: ["AML Act Section 7(2)", "FATF High-Risk Countries"],
      controls: [
        Control.new(
          id: "ZKB-CR-001-C1",
          name: "Country Risk Check",
          description: "Country risk level determination",
          evidence_types: [:analysis, :osint_data],
          evidence_matchers: [
            %{field: "data.country_risk", exists: true}
          ],
          weight: 1.0,
          automation_level: :fully_automated
        )
      ]
    )
  end

  # Ongoing Monitoring
  defp monitoring_requirement do
    Requirement.new(
      id: "ZKB-MON-001",
      name: "Ongoing Monitoring",
      description: "Establish ongoing monitoring procedures",
      category: "Monitoring",
      priority: :high,
      references: ["AML Act Section 9(4)"],
      controls: [
        Control.new(
          id: "ZKB-MON-001-C1",
          name: "Monitoring Setup Evidence",
          description: "Evidence of monitoring capability",
          evidence_types: [:documentation, :analysis],
          evidence_matchers: [
            %{field: "data.monitoring", exists: true}
          ],
          weight: 1.0,
          automation_level: :semi_automated
        )
      ]
    )
  end
end
