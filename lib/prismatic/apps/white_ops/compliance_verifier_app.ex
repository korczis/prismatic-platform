defmodule Prismatic.Apps.WhiteOps.ComplianceVerifierApp do
  @moduledoc """
  Compliance Verifier Application for White Ops Society.

  Verifies compliance with legal, regulatory, and ethical standards
  across various jurisdictions and frameworks.
  """

  use Prismatic.Apps.Behaviour,
    app_id: "white_ops_compliance_verifier",
    society: :white_ops

  @impl true
  def metadata do
    %{
      name: "Compliance Verifier",
      description: "Verify compliance with legal and regulatory requirements",
      category: :compliance,
      icon: "hero-shield-check",
      version: "1.0.0",
      author: "White Ops Society",
      tags: ["compliance", "regulatory", "gdpr", "legal", "audit"]
    }
  end

  @impl true
  def list_prompts do
    [
      %{
        id: "gdpr_compliance",
        name: "GDPR Compliance Check",
        description: "Verify compliance with EU General Data Protection Regulation",
        template: """
        GDPR Compliance Assessment for: <%= organization %>

        Assessment scope:
        <%= for area <- assessment_areas do %>
        - <%= area %>
        <% end %>

        Data processing activities:
        - Personal data types: <%= Enum.join(data_types, ", ") %>
        - Processing purposes: <%= Enum.join(purposes, ", ") %>
        - Data subjects: <%= Enum.join(data_subjects, ", ") %>

        Compliance requirements to verify:
        - Lawful basis for processing
        - Data subject rights implementation
        - Privacy by design measures
        - Data protection impact assessment
        - Cross-border transfer mechanisms
        - Breach notification procedures
        - Record keeping obligations

        Assessment depth: <%= assessment_depth %>
        Include recommendations: <%= if include_recommendations, do: "Yes", else: "No" %>
        """,
        parameters: [
          %{
            name: "organization",
            type: :string,
            required: true,
            default: nil,
            description: "Organization name to assess",
            validation: %{min_length: 3, max_length: 200}
          },
          %{
            name: "assessment_areas",
            type: :list,
            required: false,
            default: ["data_collection", "processing", "storage", "transfers", "security"],
            description: "Areas to assess for compliance",
            validation: %{min_items: 1, max_items: 10}
          },
          %{
            name: "data_types",
            type: :list,
            required: false,
            default: ["name", "email", "phone", "address"],
            description: "Types of personal data processed",
            validation: %{min_items: 1, max_items: 20}
          },
          %{
            name: "purposes",
            type: :list,
            required: false,
            default: ["service_delivery", "marketing", "analytics"],
            description: "Processing purposes",
            validation: %{min_items: 1, max_items: 10}
          },
          %{
            name: "data_subjects",
            type: :list,
            required: false,
            default: ["customers", "employees", "prospects"],
            description: "Categories of data subjects",
            validation: %{min_items: 1, max_items: 10}
          },
          %{
            name: "assessment_depth",
            type: :string,
            required: false,
            default: "standard",
            description: "Depth of compliance assessment",
            validation: %{enum: ["basic", "standard", "comprehensive", "audit_grade"]}
          },
          %{
            name: "include_recommendations",
            type: :boolean,
            required: false,
            default: true,
            description: "Include remediation recommendations",
            validation: %{}
          }
        ],
        examples: [
          %{
            organization: "Example Corp",
            assessment_areas: ["data_collection", "processing", "security"],
            data_types: ["name", "email", "location"],
            assessment_depth: "comprehensive"
          }
        ]
      },
      %{
        id: "multi_regulation",
        name: "Multi-Regulation Compliance",
        description: "Check compliance across multiple regulatory frameworks",
        template: """
        Multi-Regulation Compliance Assessment

        Organization: <%= organization %>
        Jurisdictions: <%= Enum.join(jurisdictions, ", ") %>

        Regulatory frameworks to assess:
        <%= for framework <- frameworks do %>
        - <%= framework %>: <%= framework_description(framework) %>
        <% end %>

        Assessment parameters:
        - Industry sector: <%= industry %>
        - Organization size: <%= organization_size %>
        - Data processing scope: <%= data_scope %>
        - Cross-border operations: <%= if cross_border, do: "Yes", else: "No" %>

        Compliance checks:
        1. Data protection regulations
        2. Industry-specific requirements
        3. Security standards
        4. Reporting obligations
        5. Audit requirements

        Output format:
        - Executive summary
        - Framework-by-framework analysis
        - Compliance gaps
        - Risk assessment
        - Remediation roadmap
        """,
        parameters: [
          %{
            name: "organization",
            type: :string,
            required: true,
            default: nil,
            description: "Organization to assess",
            validation: %{min_length: 3, max_length: 200}
          },
          %{
            name: "jurisdictions",
            type: :list,
            required: true,
            default: ["EU", "US", "UK"],
            description: "Jurisdictions to consider",
            validation: %{min_items: 1, max_items: 20}
          },
          %{
            name: "frameworks",
            type: :list,
            required: false,
            default: ["GDPR", "CCPA", "HIPAA", "SOX", "PCI-DSS"],
            description: "Regulatory frameworks to assess",
            validation: %{min_items: 1, max_items: 15}
          },
          %{
            name: "industry",
            type: :string,
            required: true,
            default: "technology",
            description: "Industry sector",
            validation: %{enum: ["technology", "finance", "healthcare", "retail", "manufacturing", "other"]}
          },
          %{
            name: "organization_size",
            type: :string,
            required: false,
            default: "medium",
            description: "Organization size",
            validation: %{enum: ["small", "medium", "large", "enterprise"]}
          },
          %{
            name: "data_scope",
            type: :string,
            required: false,
            default: "moderate",
            description: "Scope of data processing",
            validation: %{enum: ["minimal", "moderate", "extensive", "massive"]}
          },
          %{
            name: "cross_border",
            type: :boolean,
            required: false,
            default: true,
            description: "Cross-border data transfers",
            validation: %{}
          }
        ],
        examples: [
          %{
            organization: "Global Tech Inc",
            jurisdictions: ["EU", "US", "UK", "Japan"],
            frameworks: ["GDPR", "CCPA", "APPI"],
            industry: "technology"
          }
        ]
      },
      %{
        id: "audit_readiness",
        name: "Audit Readiness Assessment",
        description: "Evaluate readiness for compliance audits",
        template: """
        Audit Readiness Assessment

        Organization: <%= organization %>
        Audit type: <%= audit_type %>
        Expected audit date: <%= audit_date %>

        Documentation review:
        <%= for doc_type <- documentation_types do %>
        - <%= doc_type %>
        <% end %>

        Process areas to evaluate:
        <%= for process <- process_areas do %>
        - <%= process %>
        <% end %>

        Assessment criteria:
        - Documentation completeness
        - Process maturity
        - Control effectiveness
        - Evidence availability
        - Staff preparedness
        - System readiness

        Risk areas:
        - High-risk findings potential
        - Documentation gaps
        - Process weaknesses
        - Control deficiencies

        Deliverables:
        - Readiness score
        - Gap analysis
        - Remediation timeline
        - Mock audit results
        """,
        parameters: [
          %{
            name: "organization",
            type: :string,
            required: true,
            default: nil,
            description: "Organization to assess",
            validation: %{min_length: 3, max_length: 200}
          },
          %{
            name: "audit_type",
            type: :string,
            required: true,
            default: "compliance",
            description: "Type of audit",
            validation: %{enum: ["compliance", "financial", "security", "quality", "integrated"]}
          },
          %{
            name: "audit_date",
            type: :string,
            required: false,
            default: "3_months",
            description: "Expected audit timeframe",
            validation: %{enum: ["1_month", "3_months", "6_months", "1_year"]}
          },
          %{
            name: "documentation_types",
            type: :list,
            required: false,
            default: ["policies", "procedures", "records", "contracts", "assessments"],
            description: "Documentation types to review",
            validation: %{min_items: 1, max_items: 15}
          },
          %{
            name: "process_areas",
            type: :list,
            required: false,
            default: ["data_governance", "access_control", "incident_response", "vendor_management"],
            description: "Process areas to evaluate",
            validation: %{min_items: 1, max_items: 20}
          }
        ],
        examples: [
          %{
            organization: "FinTech Solutions",
            audit_type: "compliance",
            audit_date: "3_months",
            process_areas: ["data_governance", "security_controls"]
          }
        ]
      }
    ]
  end

  @impl true
  def get_prompt(prompt_id) do
    prompt = Enum.find(list_prompts(), &(&1.id == prompt_id))

    if prompt do
      {:ok, prompt}
    else
      {:error, :not_found}
    end
  end

  @impl true
  def execute("gdpr_compliance", params) do
    organization = params["organization"]
    assessment_areas = params["assessment_areas"] || ["data_collection", "processing", "storage", "transfers", "security"]
    assessment_depth = params["assessment_depth"] || "standard"

    # Simulate GDPR compliance assessment
    result = %{
      organization: organization,
      assessment_type: "GDPR Compliance",
      assessment_date: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      overall_compliance_score: calculate_compliance_score(assessment_depth),
      area_scores: assess_compliance_areas(assessment_areas),
      findings: generate_gdpr_findings(assessment_areas, assessment_depth),
      data_subject_rights: assess_data_subject_rights(),
      technical_measures: assess_technical_measures(),
      organizational_measures: assess_organizational_measures(),
      recommendations: generate_gdpr_recommendations(assessment_areas),
      risk_level: calculate_risk_level(assessment_depth),
      next_steps: generate_next_steps()
    }

    {:ok, result}
  end

  def execute("multi_regulation", params) do
    organization = params["organization"]
    frameworks = params["frameworks"] || ["GDPR", "CCPA", "HIPAA", "SOX", "PCI-DSS"]
    jurisdictions = params["jurisdictions"] || ["EU", "US", "UK"]

    # Simulate multi-regulation compliance assessment
    result = %{
      organization: organization,
      assessment_type: "Multi-Regulation Compliance",
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      jurisdictions_covered: jurisdictions,
      framework_results: assess_multiple_frameworks(frameworks),
      cross_framework_analysis: analyze_cross_framework_requirements(),
      compliance_matrix: generate_compliance_matrix(frameworks, jurisdictions),
      gap_analysis: identify_compliance_gaps(frameworks),
      risk_assessment: perform_risk_assessment(frameworks),
      remediation_roadmap: create_remediation_roadmap(),
      estimated_effort: calculate_remediation_effort(frameworks),
      priority_actions: identify_priority_actions()
    }

    {:ok, result}
  end

  def execute("audit_readiness", params) do
    organization = params["organization"]
    audit_type = params["audit_type"] || "compliance"
    documentation_types = params["documentation_types"] || ["policies", "procedures", "records"]
    process_areas = params["process_areas"] || ["data_governance", "access_control"]

    # Simulate audit readiness assessment
    result = %{
      organization: organization,
      audit_type: audit_type,
      assessment_date: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      overall_readiness_score: calculate_readiness_score(),
      documentation_status: assess_documentation(documentation_types),
      process_maturity: assess_process_maturity(process_areas),
      control_effectiveness: evaluate_control_effectiveness(),
      evidence_availability: check_evidence_availability(),
      staff_preparedness: assess_staff_readiness(),
      identified_gaps: identify_audit_gaps(documentation_types, process_areas),
      risk_areas: identify_risk_areas(audit_type),
      remediation_timeline: generate_remediation_timeline(),
      mock_audit_findings: simulate_mock_audit(audit_type)
    }

    {:ok, result}
  end

  def execute(_prompt_id, _params) do
    {:error, :prompt_not_found}
  end

  @impl true
  def render_result(%{overall_compliance_score: _} = result) do
    %{
      type: :markdown,
      content: format_gdpr_compliance_report(result),
      metadata: %{
        format: "gdpr_compliance_report",
        compliance_level: determine_compliance_level(result.overall_compliance_score),
        exportable: true
      }
    }
  end

  def render_result(%{framework_results: _} = result) do
    %{
      type: :json,
      content: result,
      metadata: %{
        format: "multi_regulation_report",
        charts: ["compliance_matrix", "gap_analysis", "risk_heatmap"]
      }
    }
  end

  def render_result(%{overall_readiness_score: _} = result) do
    %{
      type: :markdown,
      content: format_audit_readiness_report(result),
      metadata: %{
        format: "audit_readiness_report",
        readiness_level: determine_readiness_level(result.overall_readiness_score),
        exportable: true
      }
    }
  end

  # Private helper functions

  defp calculate_compliance_score(depth) do
    base_score = case depth do
      "basic" -> 85
      "standard" -> 75
      "comprehensive" -> 70
      "audit_grade" -> 65
    end

    base_score + :rand.uniform(15)
  end

  defp assess_compliance_areas(areas) do
    Map.new(areas, fn area ->
      {area, %{
        score: 60 + :rand.uniform(40),
        status: Enum.random([:compliant, :partially_compliant, :non_compliant]),
        findings_count: :rand.uniform(5)
      }}
    end)
  end

  defp generate_gdpr_findings(areas, depth) do
    num_findings = case depth do
      "basic" -> 3
      "standard" -> 5
      "comprehensive" -> 8
      "audit_grade" -> 12
    end

    Enum.map(1..num_findings, fn i ->
      %{
        id: "GDPR-#{String.pad_leading(to_string(i), 3, "0")}",
        area: Enum.random(areas),
        severity: Enum.random([:low, :medium, :high, :critical]),
        title: generate_finding_title(i),
        description: "Detailed description of compliance finding",
        article_reference: "Article #{5 + :rand.uniform(80)}",
        remediation_required: true
      }
    end)
  end

  defp assess_data_subject_rights do
    rights = ["access", "rectification", "erasure", "portability", "objection", "automated_decision"]

    Map.new(rights, fn right ->
      {right, %{
        implemented: :rand.uniform() > 0.2,
        process_defined: true,
        response_time_days: 15 + :rand.uniform(15)
      }}
    end)
  end

  defp assess_technical_measures do
    %{
      encryption: %{status: :implemented, strength: "AES-256"},
      pseudonymization: %{status: :partial, coverage: "75%"},
      access_controls: %{status: :implemented, type: "RBAC"},
      audit_logging: %{status: :implemented, retention: "12 months"},
      backup_recovery: %{status: :implemented, rto: "4 hours", rpo: "1 hour"}
    }
  end

  defp assess_organizational_measures do
    %{
      dpo_appointed: true,
      privacy_training: %{conducted: true, frequency: "annual", completion_rate: "92%"},
      data_inventory: %{maintained: true, last_updated: Date.add(Date.utc_today(), -30)},
      vendor_assessments: %{conducted: true, coverage: "85%"},
      incident_response: %{plan_exists: true, tested: true, last_test: Date.add(Date.utc_today(), -90)}
    }
  end

  defp generate_gdpr_recommendations(areas) do
    base_recommendations = [
      "Implement automated data subject request handling",
      "Enhance data retention policy enforcement",
      "Conduct quarterly privacy impact assessments",
      "Improve third-party data processor agreements"
    ]

    area_specific = Enum.flat_map(areas, fn
      "data_collection" -> ["Implement granular consent management"]
      "processing" -> ["Document all processing activities"]
      "security" -> ["Enhance encryption for data at rest"]
      "transfers" -> ["Review standard contractual clauses"]
      _ -> []
    end)

    base_recommendations ++ area_specific
  end

  defp calculate_risk_level(depth) do
    risk_score = case depth do
      "audit_grade" -> :rand.uniform(40)
      "comprehensive" -> 20 + :rand.uniform(30)
      _ -> 30 + :rand.uniform(40)
    end

    cond do
      risk_score < 25 -> :low
      risk_score < 50 -> :medium
      risk_score < 75 -> :high
      true -> :critical
    end
  end

  defp generate_next_steps do
    [
      "Address critical findings within 30 days",
      "Schedule follow-up assessment in 6 months",
      "Implement recommended technical controls",
      "Conduct staff training on identified gaps",
      "Update documentation and procedures"
    ]
  end

  defp assess_multiple_frameworks(frameworks) do
    Map.new(frameworks, fn framework ->
      {framework, %{
        compliance_score: 60 + :rand.uniform(40),
        requirements_met: 15 + :rand.uniform(10),
        requirements_total: 25 + :rand.uniform(10),
        critical_gaps: :rand.uniform(3),
        implementation_status: Enum.random([:compliant, :in_progress, :planned, :not_started])
      }}
    end)
  end

  defp analyze_cross_framework_requirements do
    %{
      common_requirements: [
        "Data inventory and mapping",
        "Access control implementation",
        "Incident response procedures",
        "Data retention policies"
      ],
      conflicting_requirements: [
        %{frameworks: ["GDPR", "CCPA"], issue: "Definition of personal information"},
        %{frameworks: ["HIPAA", "GDPR"], issue: "Data retention periods"}
      ],
      synergies: [
        %{frameworks: ["SOX", "PCI-DSS"], benefit: "Financial data controls"},
        %{frameworks: ["GDPR", "CCPA"], benefit: "Privacy rights implementation"}
      ]
    }
  end

  defp generate_compliance_matrix(frameworks, jurisdictions) do
    Enum.map(frameworks, fn framework ->
      %{
        framework: framework,
        jurisdictions: Map.new(jurisdictions, fn jurisdiction ->
          {jurisdiction, %{
            applicable: :rand.uniform() > 0.3,
            compliance_level: Enum.random([:full, :partial, :none])
          }}
        end)
      }
    end)
  end

  defp identify_compliance_gaps(frameworks) do
    Enum.flat_map(frameworks, fn framework ->
      num_gaps = :rand.uniform(5)
      Enum.map(1..num_gaps, fn i ->
        %{
          framework: framework,
          gap_id: "#{framework}-GAP-#{i}",
          description: "Compliance gap in #{framework} requirements",
          severity: Enum.random([:low, :medium, :high]),
          effort_days: 5 + :rand.uniform(20)
        }
      end)
    end)
  end

  defp perform_risk_assessment(frameworks) do
    %{
      overall_risk: Enum.random([:low, :medium, :high, :critical]),
      framework_risks: Map.new(frameworks, fn framework ->
        {framework, %{
          inherent_risk: Enum.random([:low, :medium, :high]),
          residual_risk: Enum.random([:low, :medium, :high]),
          control_effectiveness: 60 + :rand.uniform(40)
        }}
      end),
      top_risks: [
        "Non-compliance penalties",
        "Data breach liability",
        "Operational disruption",
        "Reputational damage"
      ]
    }
  end

  defp create_remediation_roadmap do
    phases = ["immediate", "short_term", "medium_term", "long_term"]

    Map.new(phases, fn phase ->
      {phase, %{
        duration: phase_duration(phase),
        actions: generate_phase_actions(phase),
        resources_required: :rand.uniform(5),
        estimated_cost: 10000 + :rand.uniform(90000)
      }}
    end)
  end

  defp phase_duration("immediate"), do: "0-30 days"
  defp phase_duration("short_term"), do: "1-3 months"
  defp phase_duration("medium_term"), do: "3-6 months"
  defp phase_duration("long_term"), do: "6-12 months"

  defp generate_phase_actions("immediate") do
    ["Address critical findings", "Implement quick wins", "Secure necessary resources"]
  end
  defp generate_phase_actions("short_term") do
    ["Deploy technical controls", "Update procedures", "Conduct training"]
  end
  defp generate_phase_actions("medium_term") do
    ["Implement systemic changes", "Enhance monitoring", "Automate compliance"]
  end
  defp generate_phase_actions("long_term") do
    ["Mature compliance program", "Continuous improvement", "Advanced automation"]
  end

  defp calculate_remediation_effort(frameworks) do
    base_effort = length(frameworks) * 50
    complexity_factor = 1 + (:rand.uniform() * 0.5)

    %{
      total_person_days: round(base_effort * complexity_factor),
      by_framework: Map.new(frameworks, fn framework ->
        {framework, 20 + :rand.uniform(80)}
      end)
    }
  end

  defp identify_priority_actions do
    [
      %{action: "Appoint Data Protection Officer", priority: 1, timeline: "Immediate"},
      %{action: "Implement consent management", priority: 2, timeline: "30 days"},
      %{action: "Deploy encryption solutions", priority: 3, timeline: "60 days"},
      %{action: "Establish audit trails", priority: 4, timeline: "90 days"},
      %{action: "Train staff on compliance", priority: 5, timeline: "Ongoing"}
    ]
  end

  defp assess_documentation(doc_types) do
    Map.new(doc_types, fn doc_type ->
      {doc_type, %{
        exists: :rand.uniform() > 0.2,
        current: :rand.uniform() > 0.3,
        complete: :rand.uniform() > 0.4,
        last_reviewed: Date.add(Date.utc_today(), -:rand.uniform(365))
      }}
    end)
  end

  defp assess_process_maturity(process_areas) do
    maturity_levels = [:initial, :managed, :defined, :quantified, :optimizing]

    Map.new(process_areas, fn area ->
      {area, %{
        current_level: Enum.random(maturity_levels),
        target_level: :defined,
        gaps: generate_maturity_gaps()
      }}
    end)
  end

  defp generate_maturity_gaps do
    [
      "Lack of formal procedures",
      "Inconsistent implementation",
      "Limited monitoring",
      "No continuous improvement"
    ] |> Enum.take(:rand.uniform(3))
  end

  defp evaluate_control_effectiveness do
    %{
      preventive_controls: 70 + :rand.uniform(30),
      detective_controls: 65 + :rand.uniform(35),
      corrective_controls: 60 + :rand.uniform(40),
      overall_effectiveness: 68 + :rand.uniform(32)
    }
  end

  defp check_evidence_availability do
    %{
      policy_documentation: 85 + :rand.uniform(15),
      procedure_records: 75 + :rand.uniform(25),
      audit_trails: 70 + :rand.uniform(30),
      compliance_artifacts: 65 + :rand.uniform(35)
    }
  end

  defp assess_staff_readiness do
    %{
      awareness_level: Enum.random([:low, :medium, :high]),
      training_completion: 60 + :rand.uniform(40),
      role_understanding: 70 + :rand.uniform(30),
      audit_experience: :rand.uniform() > 0.5
    }
  end

  defp identify_audit_gaps(doc_types, process_areas) do
    doc_gaps = Enum.map(doc_types, fn doc ->
      %{type: :documentation, area: doc, description: "Missing or outdated #{doc}"}
    end) |> Enum.take(:rand.uniform(3))

    process_gaps = Enum.map(process_areas, fn area ->
      %{type: :process, area: area, description: "Process maturity gap in #{area}"}
    end) |> Enum.take(:rand.uniform(3))

    doc_gaps ++ process_gaps
  end

  defp identify_risk_areas(audit_type) do
    base_risks = [
      %{area: "Documentation", risk_level: :high, impact: "Audit findings"},
      %{area: "Process compliance", risk_level: :medium, impact: "Non-conformities"},
      %{area: "Evidence availability", risk_level: :medium, impact: "Unable to demonstrate compliance"}
    ]

    type_specific_risks = case audit_type do
      "financial" -> [%{area: "Financial controls", risk_level: :high, impact: "Material weakness"}]
      "security" -> [%{area: "Access controls", risk_level: :high, impact: "Security vulnerabilities"}]
      _ -> []
    end

    base_risks ++ type_specific_risks
  end

  defp generate_remediation_timeline do
    [
      %{week: 1, activities: ["Document review and updates", "Staff briefings"]},
      %{week: 2, activities: ["Process improvements", "Evidence collection"]},
      %{week: 3, activities: ["Control testing", "Gap remediation"]},
      %{week: 4, activities: ["Mock audit preparation", "Final reviews"]}
    ]
  end

  defp simulate_mock_audit(audit_type) do
    finding_count = 3 + :rand.uniform(7)

    Enum.map(1..finding_count, fn i ->
      %{
        finding_id: "MOCK-#{audit_type |> String.upcase()}-#{i}",
        severity: Enum.random([:low, :medium, :high, :critical]),
        category: Enum.random(["Documentation", "Process", "Control", "Evidence"]),
        description: "Mock audit finding requiring attention",
        remediation_effort: "#{:rand.uniform(5)} days"
      }
    end)
  end

  defp calculate_readiness_score do
    65 + :rand.uniform(35)
  end

  defp generate_finding_title(index) do
    titles = [
      "Incomplete data processing records",
      "Missing consent documentation",
      "Inadequate data retention procedures",
      "Third-party processor agreements need update",
      "Data breach notification process gaps",
      "Insufficient technical security measures",
      "Privacy notice transparency issues",
      "Cross-border transfer mechanisms",
      "Data subject request handling delays",
      "Limited privacy by design implementation"
    ]

    Enum.at(titles, rem(index - 1, length(titles)))
  end

  defp framework_description("GDPR"), do: "EU General Data Protection Regulation"
  defp framework_description("CCPA"), do: "California Consumer Privacy Act"
  defp framework_description("HIPAA"), do: "Health Insurance Portability and Accountability Act"
  defp framework_description("SOX"), do: "Sarbanes-Oxley Act"
  defp framework_description("PCI-DSS"), do: "Payment Card Industry Data Security Standard"
  defp framework_description(framework), do: framework

  defp format_gdpr_compliance_report(result) do
    """
    # GDPR Compliance Assessment Report

    **Organization**: #{result.organization}
    **Assessment Date**: #{result.assessment_date}
    **Overall Compliance Score**: #{result.overall_compliance_score}%
    **Risk Level**: #{result.risk_level}

    ## Executive Summary

    This assessment evaluates GDPR compliance across key regulatory requirements.
    The organization shows #{determine_compliance_level(result.overall_compliance_score)} compliance
    with #{length(result.findings)} findings requiring attention.

    ## Area Assessment

    #{format_area_scores(result.area_scores)}

    ## Key Findings

    #{format_findings(result.findings)}

    ## Data Subject Rights Implementation

    #{format_data_subject_rights(result.data_subject_rights)}

    ## Technical Measures

    #{format_technical_measures(result.technical_measures)}

    ## Recommendations

    #{result.recommendations |> Enum.map(fn r -> "- #{r}" end) |> Enum.join("\n")}

    ## Next Steps

    #{result.next_steps |> Enum.map(fn s -> "1. #{s}" end) |> Enum.join("\n")}
    """
  end

  defp format_area_scores(area_scores) do
    area_scores
    |> Enum.map(fn {area, data} ->
      "### #{String.capitalize(area)}
      - Score: #{data.score}%
      - Status: #{data.status}
      - Findings: #{data.findings_count}"
    end)
    |> Enum.join("\n\n")
  end

  defp format_findings(findings) do
    findings
    |> Enum.map(fn finding ->
      "### #{finding.id}: #{finding.title}
      - **Severity**: #{finding.severity}
      - **Area**: #{finding.area}
      - **Reference**: #{finding.article_reference}
      - **Description**: #{finding.description}"
    end)
    |> Enum.join("\n\n")
  end

  defp format_data_subject_rights(rights) do
    rights
    |> Enum.map(fn {right, data} ->
      "- **#{String.capitalize(to_string(right))}**: #{if data.implemented, do: "Implemented", else: "Not Implemented"}"
    end)
    |> Enum.join("\n")
  end

  defp format_technical_measures(measures) do
    """
    - **Encryption**: #{measures.encryption.status} (#{measures.encryption.strength})
    - **Pseudonymization**: #{measures.pseudonymization.status} (#{measures.pseudonymization.coverage} coverage)
    - **Access Controls**: #{measures.access_controls.status} (#{measures.access_controls.type})
    - **Audit Logging**: #{measures.audit_logging.status} (#{measures.audit_logging.retention} retention)
    - **Backup/Recovery**: #{measures.backup_recovery.status} (RTO: #{measures.backup_recovery.rto}, RPO: #{measures.backup_recovery.rpo})
    """
  end

  defp determine_compliance_level(score) when score >= 90, do: "excellent"
  defp determine_compliance_level(score) when score >= 75, do: "good"
  defp determine_compliance_level(score) when score >= 60, do: "acceptable"
  defp determine_compliance_level(_score), do: "needs improvement"

  defp determine_readiness_level(score) when score >= 90, do: "fully ready"
  defp determine_readiness_level(score) when score >= 75, do: "mostly ready"
  defp determine_readiness_level(score) when score >= 60, do: "partially ready"
  defp determine_readiness_level(_score), do: "not ready"

  defp format_audit_readiness_report(result) do
    """
    # Audit Readiness Assessment Report

    **Organization**: #{result.organization}
    **Audit Type**: #{result.audit_type}
    **Assessment Date**: #{result.assessment_date}
    **Overall Readiness Score**: #{result.overall_readiness_score}%
    **Readiness Level**: #{determine_readiness_level(result.overall_readiness_score)}

    ## Executive Summary

    This assessment evaluates audit readiness for #{result.audit_type} audit.
    The organization demonstrates #{determine_readiness_level(result.overall_readiness_score)} readiness.

    ## Next Steps

    Review identified gaps and implement recommended improvements before audit date.
    """
  end
end
