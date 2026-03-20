# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Compliance.Framework do
  @moduledoc """
  Compliance Framework Service for External Attack Surface Management.

  Provides comprehensive compliance assessment capabilities for:
  - NIS2 Directive (EU 2022/2555) - Network and Information Security
  - ZKB 264/2025 Sb. (Czech Cybersecurity Act) - Czech NIS2 transposition

  ## Features

  - Complete framework requirements mapping
  - Control effectiveness assessment
  - Evidence collection for audit
  - Gap identification with remediation guidance
  - NUKIB compliance support for Czech entities

  ## Example

      {:ok, assessment} = Framework.assess("example.com", :nis2) # REAL:DOCTEST_OK - documentation/test example
      {:ok, gap_report} = Framework.identify_gaps(assessment)
      {:ok, evidence} = Framework.collect_evidence("example.com", :zkb_264_2025) # REAL:DOCTEST_OK - documentation/test example
  """

  require Logger

  alias PrismaticPerimeterWeb.AttackSurface
  alias PrismaticPerimeterWeb.Risk.UnifiedScorer

  # ============================================================================
  # Types
  # ============================================================================

  @type framework_id :: :nis2 | :zkb_264_2025
  @type compliance_status :: :compliant | :partial | :non_compliant | :not_assessed
  @type control_effectiveness :: :effective | :partially_effective | :ineffective | :not_implemented

  @type framework_assessment :: %{
          framework_id: framework_id(),
          framework_name: String.t(),
          version: String.t(),
          assessed_at: DateTime.t(),
          domain: String.t(),
          overall_score: float(),
          overall_status: compliance_status(),
          requirements: [requirement_assessment()],
          control_summary: control_summary(),
          gaps: [compliance_gap()],
          evidence_summary: evidence_summary(),
          metadata: map()
        }

  @type requirement_assessment :: %{
          id: String.t(),
          name: String.t(),
          category: String.t(),
          article_reference: String.t(),
          status: compliance_status(),
          score: float(),
          controls: [control_assessment()],
          evidence: [map()],
          gaps: [String.t()],
          remediation_guidance: String.t() | nil
        }

  @type control_assessment :: %{
          id: String.t(),
          name: String.t(),
          effectiveness: control_effectiveness(),
          evidence_count: non_neg_integer(),
          automation_level: atom(),
          findings: [String.t()]
        }

  @type control_summary :: %{
          total: non_neg_integer(),
          effective: non_neg_integer(),
          partially_effective: non_neg_integer(),
          ineffective: non_neg_integer(),
          not_implemented: non_neg_integer()
        }

  @type compliance_gap :: %{
          id: String.t(),
          requirement_id: String.t(),
          requirement_name: String.t(),
          severity: atom(),
          description: String.t(),
          impact: String.t(),
          remediation: String.t(),
          estimated_effort: atom(),
          deadline: Date.t() | nil
        }

  @type evidence_summary :: %{
          total_items: non_neg_integer(),
          by_type: map(),
          by_source: map(),
          coverage_percentage: float()
        }

  # ============================================================================
  # NIS2 Requirements Mapping (EU Directive 2022/2555)
  # ============================================================================

  @nis2_requirements [
    %{
      id: "NIS2-RM",
      name: "Risk Management Measures",
      category: "Risk Management",
      article: "Article 21(2)(a)",
      description: "Policies on risk analysis and information system security",
      controls: [
        %{id: "NIS2-RM-C1", name: "Risk Assessment Process", weight: 1.0},
        %{id: "NIS2-RM-C2", name: "Risk Treatment Plan", weight: 0.9},
        %{id: "NIS2-RM-C3", name: "Risk Register Maintenance", weight: 0.8}
      ],
      external_indicators: [:vulnerability_scan, :risk_score, :threat_intelligence]
    },
    %{
      id: "NIS2-IH",
      name: "Incident Handling",
      category: "Incident Management",
      article: "Article 21(2)(b)",
      description: "Incident handling procedures and capabilities",
      controls: [
        %{id: "NIS2-IH-C1", name: "Incident Detection", weight: 1.0},
        %{id: "NIS2-IH-C2", name: "Incident Response Procedures", weight: 0.9},
        %{id: "NIS2-IH-C3", name: "Incident Communication", weight: 0.8}
      ],
      external_indicators: [:breach_detection, :security_monitoring]
    },
    %{
      id: "NIS2-BC",
      name: "Business Continuity",
      category: "Business Continuity",
      article: "Article 21(2)(c)",
      description: "Business continuity, backup management, disaster recovery",
      controls: [
        %{id: "NIS2-BC-C1", name: "Business Continuity Plan", weight: 1.0},
        %{id: "NIS2-BC-C2", name: "Backup Systems", weight: 0.9},
        %{id: "NIS2-BC-C3", name: "Disaster Recovery", weight: 0.9}
      ],
      external_indicators: [:redundancy_check, :backup_verification]
    },
    %{
      id: "NIS2-SC",
      name: "Supply Chain Security",
      category: "Supply Chain",
      article: "Article 21(2)(d)",
      description: "Supply chain security and supplier relationship management",
      controls: [
        %{id: "NIS2-SC-C1", name: "Supplier Assessment", weight: 1.0},
        %{id: "NIS2-SC-C2", name: "Third Party Monitoring", weight: 0.9},
        %{id: "NIS2-SC-C3", name: "Contractual Security", weight: 0.8}
      ],
      external_indicators: [:supplier_risk_score, :third_party_exposure]
    },
    %{
      id: "NIS2-NS",
      name: "Network Security",
      category: "Technical Security",
      article: "Article 21(2)(e)",
      description: "Security in network and information systems acquisition",
      controls: [
        %{id: "NIS2-NS-C1", name: "Network Segmentation", weight: 1.0},
        %{id: "NIS2-NS-C2", name: "Firewall Configuration", weight: 0.9},
        %{id: "NIS2-NS-C3", name: "Secure Protocols", weight: 0.9}
      ],
      external_indicators: [:open_ports, :service_exposure, :protocol_analysis]
    },
    %{
      id: "NIS2-VM",
      name: "Vulnerability Management",
      category: "Vulnerability Management",
      article: "Article 21(2)(f)",
      description: "Vulnerability handling and disclosure policies",
      controls: [
        %{id: "NIS2-VM-C1", name: "Vulnerability Scanning", weight: 1.0},
        %{id: "NIS2-VM-C2", name: "Patch Management", weight: 0.9},
        %{id: "NIS2-VM-C3", name: "Vulnerability Disclosure", weight: 0.8}
      ],
      external_indicators: [:cve_exposure, :patch_status, :vulnerability_count]
    },
    %{
      id: "NIS2-SA",
      name: "Security Assessment",
      category: "Security Assessment",
      article: "Article 21(2)(g)",
      description: "Policies to assess cybersecurity effectiveness",
      controls: [
        %{id: "NIS2-SA-C1", name: "Security Metrics", weight: 1.0},
        %{id: "NIS2-SA-C2", name: "Penetration Testing", weight: 0.9},
        %{id: "NIS2-SA-C3", name: "Security Audits", weight: 0.9}
      ],
      external_indicators: [:security_rating, :assessment_history]
    },
    %{
      id: "NIS2-CR",
      name: "Cryptography",
      category: "Technical Security",
      article: "Article 21(2)(h)",
      description: "Policies on cryptography and encryption",
      controls: [
        %{id: "NIS2-CR-C1", name: "Encryption Standards", weight: 1.0},
        %{id: "NIS2-CR-C2", name: "Key Management", weight: 0.9},
        %{id: "NIS2-CR-C3", name: "TLS Configuration", weight: 0.9}
      ],
      external_indicators: [:tls_version, :cipher_strength, :certificate_validity]
    },
    %{
      id: "NIS2-AC",
      name: "Access Control",
      category: "Access Control",
      article: "Article 21(2)(i)",
      description: "Human resources security and access control policies",
      controls: [
        %{id: "NIS2-AC-C1", name: "Identity Verification", weight: 1.0},
        %{id: "NIS2-AC-C2", name: "Privileged Access Management", weight: 0.9},
        %{id: "NIS2-AC-C3", name: "MFA Implementation", weight: 0.9}
      ],
      external_indicators: [:exposed_admin, :authentication_weakness]
    },
    %{
      id: "NIS2-AM",
      name: "Asset Management",
      category: "Asset Management",
      article: "Article 21(2)(i)",
      description: "Asset management and classification",
      controls: [
        %{id: "NIS2-AM-C1", name: "Asset Inventory", weight: 1.0},
        %{id: "NIS2-AM-C2", name: "Asset Classification", weight: 0.9},
        %{id: "NIS2-AM-C3", name: "Shadow IT Detection", weight: 0.8}
      ],
      external_indicators: [:domain_inventory, :certificate_inventory, :cloud_assets]
    },
    %{
      id: "NIS2-IR",
      name: "Incident Reporting",
      category: "Incident Reporting",
      article: "Article 23",
      description: "Notification obligations for significant incidents",
      controls: [
        %{id: "NIS2-IR-C1", name: "Incident Classification", weight: 1.0},
        %{id: "NIS2-IR-C2", name: "Reporting Procedures", weight: 0.9},
        %{id: "NIS2-IR-C3", name: "Authority Notification", weight: 0.9}
      ],
      external_indicators: [:incident_history, :breach_detection]
    }
  ]

  # ============================================================================
  # ZKB 264/2025 Sb. Requirements Mapping (Czech Cybersecurity Act)
  # ============================================================================

  @zkb_requirements [
    %{
      id: "ZKB264-AM",
      name: "Asset Identification and Management",
      category: "Asset Management",
      section: "Section 7",
      nis2_mapping: "NIS2-AM",
      description: "Comprehensive inventory of information systems and assets",
      controls: [
        %{id: "ZKB264-AM-C1", name: "Asset Inventory", weight: 1.0},
        %{id: "ZKB264-AM-C2", name: "Asset Classification", weight: 0.9},
        %{id: "ZKB264-AM-C3", name: "Cloud Asset Discovery", weight: 0.8}
      ],
      external_indicators: [:domain_inventory, :host_inventory, :cloud_resources],
      nukib_specific: true
    },
    %{
      id: "ZKB264-RM",
      name: "Cybersecurity Risk Management",
      category: "Risk Management",
      section: "Section 8",
      nis2_mapping: "NIS2-RM",
      description: "Technical and organizational risk management measures",
      controls: [
        %{id: "ZKB264-RM-C1", name: "Risk Assessment (NUKIB)", weight: 1.0},
        %{id: "ZKB264-RM-C2", name: "Risk Score Calculation", weight: 0.9},
        %{id: "ZKB264-RM-C3", name: "Risk Treatment Plan", weight: 0.8}
      ],
      external_indicators: [:risk_score, :vulnerability_assessment],
      nukib_specific: true
    },
    %{
      id: "ZKB264-SC",
      name: "Supply Chain Security",
      category: "Supply Chain",
      section: "Section 9",
      nis2_mapping: "NIS2-SC",
      description: "Supplier security assessment and monitoring",
      controls: [
        %{id: "ZKB264-SC-C1", name: "Supplier Assessment", weight: 1.0},
        %{id: "ZKB264-SC-C2", name: "ICO Registry Verification", weight: 0.9},
        %{id: "ZKB264-SC-C3", name: "Supplier Monitoring", weight: 0.8}
      ],
      external_indicators: [:supplier_risk, :ico_verification],
      nukib_specific: true
    },
    %{
      id: "ZKB264-BC",
      name: "Business Continuity Management",
      category: "Business Continuity",
      section: "Section 10",
      nis2_mapping: "NIS2-BC",
      description: "Business continuity and disaster recovery",
      controls: [
        %{id: "ZKB264-BC-C1", name: "Business Continuity Plan", weight: 1.0},
        %{id: "ZKB264-BC-C2", name: "Backup Verification", weight: 0.9}
      ],
      external_indicators: [:backup_status, :redundancy_check],
      nukib_specific: false
    },
    %{
      id: "ZKB264-IR",
      name: "Incident Reporting (NUKIB)",
      category: "Incident Reporting",
      section: "Section 11",
      nis2_mapping: "NIS2-IR",
      description: "NUKIB incident notification obligations",
      controls: [
        %{id: "ZKB264-IR-C1", name: "Incident Detection", weight: 1.0},
        %{id: "ZKB264-IR-C2", name: "Incident Response", weight: 0.9},
        %{id: "ZKB264-IR-C3", name: "NUKIB Reporting Channel", weight: 0.9}
      ],
      external_indicators: [:breach_detection, :incident_history],
      nukib_specific: true
    },
    %{
      id: "ZKB264-TR",
      name: "Cybersecurity Training",
      category: "Training",
      section: "Section 13",
      nis2_mapping: "NIS2-AT",
      description: "Security awareness training for management and staff",
      controls: [
        %{id: "ZKB264-TR-C1", name: "Training Program", weight: 1.0},
        %{id: "ZKB264-TR-C2", name: "Management Training", weight: 0.9}
      ],
      external_indicators: [],
      nukib_specific: false
    },
    %{
      id: "ZKB264-AC",
      name: "Access Control",
      category: "Access Control",
      section: "Section 14",
      nis2_mapping: "NIS2-AC",
      description: "Identity verification and access control",
      controls: [
        %{id: "ZKB264-AC-C1", name: "Identity Verification", weight: 1.0},
        %{id: "ZKB264-AC-C2", name: "MFA Implementation", weight: 0.9}
      ],
      external_indicators: [:authentication_weakness, :exposed_admin],
      nukib_specific: false
    },
    %{
      id: "ZKB264-EN",
      name: "Cryptography and Encryption",
      category: "Encryption",
      section: "Section 15",
      nis2_mapping: "NIS2-CR",
      description: "Cryptographic protection policies",
      controls: [
        %{id: "ZKB264-EN-C1", name: "TLS/SSL Configuration", weight: 1.0},
        %{id: "ZKB264-EN-C2", name: "Certificate Management", weight: 0.9}
      ],
      external_indicators: [:tls_version, :certificate_validity, :cipher_strength],
      nukib_specific: false
    },
    %{
      id: "ZKB264-VM",
      name: "Vulnerability Management",
      category: "Vulnerability Management",
      section: "Section 16",
      nis2_mapping: "NIS2-VM",
      description: "Vulnerability handling and disclosure",
      controls: [
        %{id: "ZKB264-VM-C1", name: "Vulnerability Assessment", weight: 1.0},
        %{id: "ZKB264-VM-C2", name: "CVE Tracking", weight: 0.9},
        %{id: "ZKB264-VM-C3", name: "Patch Management", weight: 0.8}
      ],
      external_indicators: [:cve_exposure, :vulnerability_count, :patch_status],
      nukib_specific: false
    },
    %{
      id: "ZKB264-AU",
      name: "Compliance Auditing",
      category: "Auditing",
      section: "Section 17",
      nis2_mapping: "NIS2-SA",
      description: "Regular compliance audits and security assessments",
      controls: [
        %{id: "ZKB264-AU-C1", name: "Security Assessment", weight: 1.0},
        %{id: "ZKB264-AU-C2", name: "Audit Trail", weight: 0.9},
        %{id: "ZKB264-AU-C3", name: "NUKIB Compliance", weight: 0.9}
      ],
      external_indicators: [:security_rating, :assessment_history],
      nukib_specific: true
    }
  ]

  # Compliance thresholds
  @compliant_threshold 0.85
  @partial_threshold 0.50

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Returns the list of supported compliance frameworks.
  """
  @spec list_frameworks() :: [framework_id()]
  def list_frameworks do
    [:nis2, :zkb_264_2025]
  end

  @doc """
  Returns the framework definition for the given framework ID.
  """
  @spec get_framework(framework_id()) :: {:ok, map()} | {:error, :unknown_framework}
  def get_framework(:nis2) do
    {:ok,
     %{
       id: :nis2,
       name: "NIS2 Directive",
       full_name: "Directive (EU) 2022/2555",
       version: "2.0.0",
       authority: "European Union",
       effective_date: ~D[2024-10-17],
       jurisdiction: "European Union",
       requirements: @nis2_requirements,
       requirement_count: length(@nis2_requirements),
       control_count: Enum.sum(Enum.map(@nis2_requirements, fn r -> length(r.controls) end)),
       penalties: %{
         essential: "10,000,000 EUR or 2% annual turnover",
         important: "7,000,000 EUR or 1.4% annual turnover"
       }
     }}
  end

  def get_framework(:zkb_264_2025) do
    {:ok,
     %{
       id: :zkb_264_2025,
       name: "ZKB 264/2025 Sb.",
       full_name: "Zakon c. 264/2025 Sb., o kyberneticke bezpecnosti",
       version: "1.0.0",
       authority: "Czech Republic (NUKIB)",
       effective_date: ~D[2025-01-01],
       jurisdiction: "Czech Republic",
       eu_directive: "Directive (EU) 2022/2555",
       regulator: "NUKIB (National Cyber and Information Security Agency)",
       requirements: @zkb_requirements,
       requirement_count: length(@zkb_requirements),
       control_count: Enum.sum(Enum.map(@zkb_requirements, fn r -> length(r.controls) end)),
       penalties: %{
         essential: "10,000,000 EUR or 2% annual turnover",
         important: "7,000,000 EUR or 1.4% annual turnover"
       },
       nukib_reporting: %{
         initial_notification: "24 hours",
         full_report: "72 hours",
         final_report: "1 month"
       }
     }}
  end

  def get_framework(_), do: {:error, :unknown_framework}

  @doc """
  Assesses compliance for a domain against a specific framework.

  ## Options

  - `:include_evidence` - Include detailed evidence. Default: true
  - `:include_gaps` - Include gap analysis. Default: true

  ## Examples

      {:ok, assessment} = Framework.assess("example.com", :nis2) # REAL:DOCTEST_OK - documentation/test example
      {:ok, assessment} = Framework.assess("example.com", :zkb_264_2025, include_evidence: false) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec assess(String.t(), framework_id(), keyword()) ::
          {:ok, framework_assessment()} | {:error, term()}
  def assess(domain, framework_id, opts \\ []) do
    include_evidence = Keyword.get(opts, :include_evidence, true)
    include_gaps = Keyword.get(opts, :include_gaps, true)

    with {:ok, framework} <- get_framework(framework_id),
         {:ok, surface} <- get_attack_surface(domain),
         {:ok, risk_data} <- get_risk_data(domain) do
      requirements = assess_requirements(framework.requirements, surface, risk_data)
      overall_score = calculate_overall_score(requirements)
      overall_status = score_to_status(overall_score)
      control_summary = summarize_controls(requirements)

      gaps =
        if include_gaps do
          identify_gaps(requirements, framework_id)
        else
          []
        end

      evidence_summary =
        if include_evidence do
          summarize_evidence(requirements)
        else
          %{total_items: 0, by_type: %{}, by_source: %{}, coverage_percentage: 0.0}
        end

      assessment = %{
        framework_id: framework_id,
        framework_name: framework.name,
        version: framework.version,
        assessed_at: DateTime.utc_now(),
        domain: domain,
        overall_score: Float.round(overall_score, 2),
        overall_status: overall_status,
        requirements: requirements,
        control_summary: control_summary,
        gaps: gaps,
        evidence_summary: evidence_summary,
        metadata: %{
          authority: framework.authority,
          jurisdiction: framework.jurisdiction,
          penalties: framework.penalties
        }
      }

      emit_telemetry(:framework_assessed, %{
        domain: domain,
        framework: framework_id,
        score: overall_score,
        status: overall_status
      })

      {:ok, assessment}
    end
  end

  @doc """
  Identifies compliance gaps for an assessment.
  """
  @spec identify_gaps(framework_assessment() | [requirement_assessment()], framework_id()) ::
          [compliance_gap()]
  def identify_gaps(%{requirements: requirements} = _assessment, framework_id) do
    identify_gaps(requirements, framework_id)
  end

  def identify_gaps(requirements, framework_id) when is_list(requirements) do
    requirements
    |> Enum.filter(fn r -> r.status in [:non_compliant, :partial] end)
    |> Enum.flat_map(fn req ->
      req.gaps
      |> Enum.with_index()
      |> Enum.map(fn {gap_desc, idx} ->
        %{
          id: "GAP-#{req.id}-#{idx + 1}",
          requirement_id: req.id,
          requirement_name: req.name,
          severity: gap_severity(req.status, req.category),
          description: gap_desc,
          impact: gap_impact(req.category, framework_id),
          remediation: req.remediation_guidance || default_remediation(req.id),
          estimated_effort: estimate_effort(req.category),
          deadline: calculate_deadline(gap_severity(req.status, req.category), framework_id)
        }
      end)
    end)
    |> Enum.sort_by(fn g -> severity_order(g.severity) end)
  end

  @doc """
  Collects audit evidence for a domain and framework.
  """
  @spec collect_evidence(String.t(), framework_id(), keyword()) ::
          {:ok, [map()]} | {:error, term()}
  def collect_evidence(domain, framework_id, opts \\ []) do
    with {:ok, framework} <- get_framework(framework_id),
         {:ok, surface} <- get_attack_surface(domain),
         {:ok, risk_data} <- get_risk_data(domain) do
      evidence =
        framework.requirements
        |> Enum.flat_map(fn req ->
          collect_requirement_evidence(req, surface, risk_data, opts)
        end)
        |> Enum.map(fn ev ->
          Map.merge(ev, %{
            collected_at: DateTime.utc_now(),
            framework: framework_id,
            domain: domain
          })
        end)

      {:ok, evidence}
    end
  end

  @doc """
  Assesses control effectiveness for a specific requirement.
  """
  @spec assess_control_effectiveness(String.t(), framework_id()) ::
          {:ok, [control_assessment()]} | {:error, term()}
  def assess_control_effectiveness(requirement_id, framework_id) do
    with {:ok, framework} <- get_framework(framework_id) do
      case Enum.find(framework.requirements, fn r -> r.id == requirement_id end) do
        nil ->
          {:error, :requirement_not_found}

        requirement ->
          controls =
            Enum.map(requirement.controls, fn control ->
              %{
                id: control.id,
                name: control.name,
                effectiveness: :not_implemented,
                evidence_count: 0,
                automation_level: :manual,
                findings: []
              }
            end)

          {:ok, controls}
      end
    end
  end

  @doc """
  Returns NIS2 to ZKB mapping for cross-framework compliance.
  """
  @spec get_nis2_zkb_mapping() :: [map()]
  def get_nis2_zkb_mapping do
    @zkb_requirements
    |> Enum.map(fn zkb_req ->
      nis2_req = Enum.find(@nis2_requirements, fn r -> r.id == zkb_req.nis2_mapping end)

      %{
        zkb_id: zkb_req.id,
        zkb_name: zkb_req.name,
        zkb_section: zkb_req.section,
        nis2_id: zkb_req.nis2_mapping,
        nis2_name: if(nis2_req, do: nis2_req.name, else: nil),
        nis2_article: if(nis2_req, do: nis2_req.article, else: nil),
        nukib_specific: zkb_req.nukib_specific
      }
    end)
  end

  @doc """
  Gets NUKIB-specific requirements for Czech compliance.
  """
  @spec get_nukib_requirements() :: [map()]
  def get_nukib_requirements do
    @zkb_requirements
    |> Enum.filter(fn r -> r.nukib_specific end)
  end

  # ============================================================================
  # Private Functions - Assessment
  # ============================================================================

  defp get_attack_surface(domain) do
    case AttackSurface.Monitor.get_current(domain) do
      {:ok, surface} -> {:ok, surface}
      {:error, :not_monitored} -> AttackSurface.Monitor.discover(domain)
      error -> error
    end
  end

  defp get_risk_data(domain) do
    case UnifiedScorer.assess(domain) do
      {:ok, risk} -> {:ok, risk}
      {:error, _} -> {:ok, %{score: 0.5, grade: :C, factors: []}}
    end
  end

  defp assess_requirements(requirements, surface, risk_data) do
    Enum.map(requirements, fn req ->
      assess_requirement(req, surface, risk_data)
    end)
  end

  defp assess_requirement(req, surface, risk_data) do
    controls = assess_controls(req.controls, surface, risk_data, req.external_indicators)
    evidence = extract_evidence(req.external_indicators, surface, risk_data)
    score = calculate_requirement_score(controls)
    status = score_to_status(score)
    gaps = identify_requirement_gaps(req, controls, status)

    article_ref =
      case req do
        %{article: article} -> article
        %{section: section} -> section
        _ -> "N/A"
      end

    %{
      id: req.id,
      name: req.name,
      category: req.category,
      article_reference: article_ref,
      status: status,
      score: Float.round(score, 2),
      controls: controls,
      evidence: evidence,
      gaps: gaps,
      remediation_guidance: get_remediation_guidance(req.id, status)
    }
  end

  defp assess_controls(controls, surface, risk_data, indicators) do
    Enum.map(controls, fn control ->
      {effectiveness, evidence_count, findings} =
        evaluate_control(control, surface, risk_data, indicators)

      %{
        id: control.id,
        name: control.name,
        effectiveness: effectiveness,
        evidence_count: evidence_count,
        automation_level: determine_automation_level(control, indicators),
        findings: findings
      }
    end)
  end

  defp evaluate_control(control, surface, risk_data, indicators) do
    evidence_items = collect_control_evidence(control, surface, risk_data, indicators)
    evidence_count = length(evidence_items)
    findings = analyze_control_findings(control, evidence_items)

    effectiveness =
      cond do
        evidence_count >= 2 and length(findings) == 0 -> :effective
        evidence_count >= 1 -> :partially_effective
        true -> :not_implemented
      end

    {effectiveness, evidence_count, findings}
  end

  defp collect_control_evidence(_control, surface, risk_data, indicators) do
    evidence = []

    evidence =
      if :vulnerability_scan in indicators do
        case Map.get(surface, :vulnerabilities) do
          vulns when is_list(vulns) and vulns != [] ->
            [%{type: :vulnerability_scan, data: vulns} | evidence]

          _ ->
            evidence
        end
      else
        evidence
      end

    evidence =
      if :risk_score in indicators do
        case Map.get(risk_data, :score) do
          score when is_number(score) ->
            [%{type: :risk_score, data: %{score: score}} | evidence]

          _ ->
            evidence
        end
      else
        evidence
      end

    evidence =
      if :domain_inventory in indicators do
        case get_in(surface, [:assets, :domains]) do
          domains when is_list(domains) and domains != [] ->
            [%{type: :domain_inventory, data: domains} | evidence]

          _ ->
            evidence
        end
      else
        evidence
      end

    evidence =
      if :certificate_validity in indicators or :certificate_inventory in indicators do
        case get_in(surface, [:assets, :certificates]) do
          certs when is_list(certs) and certs != [] ->
            [%{type: :certificate_inventory, data: certs} | evidence]

          _ ->
            evidence
        end
      else
        evidence
      end

    evidence
  end

  defp analyze_control_findings(_control, evidence_items) do
    findings = []

    findings =
      case Enum.find(evidence_items, fn e -> e.type == :vulnerability_scan end) do
        %{data: vulns} when is_list(vulns) ->
          critical = Enum.count(vulns, fn v -> Map.get(v, :cvss, 0) >= 9.0 end)

          if critical > 0 do
            ["#{critical} critical vulnerabilities detected" | findings]
          else
            findings
          end

        _ ->
          findings
      end

    findings
  end

  defp determine_automation_level(_control, indicators) do
    cond do
      Enum.any?(indicators, fn i ->
        i in [:vulnerability_scan, :risk_score, :domain_inventory, :certificate_validity]
      end) ->
        :fully_automated

      Enum.any?(indicators, fn i -> i in [:breach_detection, :security_monitoring] end) ->
        :semi_automated

      true ->
        :manual
    end
  end

  defp extract_evidence(indicators, surface, risk_data) do
    Enum.flat_map(indicators, fn indicator ->
      extract_indicator_evidence(indicator, surface, risk_data)
    end)
  end

  defp extract_indicator_evidence(:vulnerability_scan, surface, _risk_data) do
    case Map.get(surface, :vulnerabilities) do
      vulns when is_list(vulns) and vulns != [] ->
        [
          %{
            type: :vulnerability_scan,
            source: :attack_surface,
            data: %{count: length(vulns), critical: count_critical_vulns(vulns)},
            confidence: 0.9
          }
        ]

      _ ->
        []
    end
  end

  defp extract_indicator_evidence(:risk_score, _surface, risk_data) do
    case Map.get(risk_data, :score) do
      score when is_number(score) ->
        [
          %{
            type: :risk_score,
            source: :unified_scorer,
            data: %{score: score, grade: Map.get(risk_data, :grade)},
            confidence: 0.85
          }
        ]

      _ ->
        []
    end
  end

  defp extract_indicator_evidence(:domain_inventory, surface, _risk_data) do
    domains = get_in(surface, [:assets, :domains]) || []
    subdomains = get_in(surface, [:assets, :subdomains]) || []
    all_domains = domains ++ subdomains

    if all_domains != [] do
      [
        %{
          type: :asset_inventory,
          source: :attack_surface,
          data: %{domain_count: length(all_domains)},
          confidence: 0.95
        }
      ]
    else
      []
    end
  end

  defp extract_indicator_evidence(:certificate_validity, surface, _risk_data) do
    case get_in(surface, [:assets, :certificates]) do
      certs when is_list(certs) and certs != [] ->
        valid_count = Enum.count(certs, fn c -> cert_valid?(c) end)

        [
          %{
            type: :certificate_check,
            source: :attack_surface,
            data: %{total: length(certs), valid: valid_count},
            confidence: 0.95
          }
        ]

      _ ->
        []
    end
  end

  defp extract_indicator_evidence(_indicator, _surface, _risk_data), do: []

  defp cert_valid?(%{expiration: exp}) when is_struct(exp, Date) do
    Date.compare(exp, Date.utc_today()) == :gt
  end

  defp cert_valid?(_), do: false

  defp count_critical_vulns(vulns) do
    Enum.count(vulns, fn v -> Map.get(v, :cvss, 0) >= 9.0 end)
  end

  defp identify_requirement_gaps(req, controls, status) do
    base_gaps =
      case status do
        :non_compliant ->
          ["Requirement #{req.id} is non-compliant - immediate action required"]

        :partial ->
          ["Requirement #{req.id} is partially compliant - improvements needed"]

        _ ->
          []
      end

    control_gaps =
      controls
      |> Enum.filter(fn c -> c.effectiveness in [:not_implemented, :ineffective] end)
      |> Enum.map(fn c -> "Control #{c.id} (#{c.name}) not implemented or ineffective" end)

    finding_gaps =
      controls
      |> Enum.flat_map(fn c -> c.findings end)

    base_gaps ++ control_gaps ++ finding_gaps
  end

  # ============================================================================
  # Private Functions - Scoring
  # ============================================================================

  defp calculate_overall_score(requirements) do
    case requirements do
      [] ->
        0.0

      reqs ->
        total_weight =
          Enum.sum(Enum.map(reqs, fn r -> category_weight(r.category) end))

        weighted_sum =
          Enum.sum(
            Enum.map(reqs, fn r ->
              r.score * category_weight(r.category)
            end)
          )

        if total_weight > 0, do: weighted_sum / total_weight, else: 0.0
    end
  end

  defp calculate_requirement_score(controls) do
    case controls do
      [] ->
        0.0

      ctrls ->
        effective_count =
          Enum.count(ctrls, fn c -> c.effectiveness == :effective end)

        partial_count =
          Enum.count(ctrls, fn c -> c.effectiveness == :partially_effective end)

        total = length(ctrls)

        if total > 0 do
          (effective_count * 1.0 + partial_count * 0.5) / total
        else
          0.0
        end
    end
  end

  defp category_weight("Risk Management"), do: 1.5
  defp category_weight("Incident Management"), do: 1.3
  defp category_weight("Incident Reporting"), do: 1.3
  defp category_weight("Technical Security"), do: 1.2
  defp category_weight("Vulnerability Management"), do: 1.2
  defp category_weight("Access Control"), do: 1.1
  defp category_weight(_), do: 1.0

  defp score_to_status(score) when score >= @compliant_threshold, do: :compliant
  defp score_to_status(score) when score >= @partial_threshold, do: :partial
  defp score_to_status(_), do: :non_compliant

  # ============================================================================
  # Private Functions - Gaps and Remediation
  # ============================================================================

  defp gap_severity(:non_compliant, category) when category in ["Risk Management", "Incident Management", "Incident Reporting"] do
    :critical
  end

  defp gap_severity(:non_compliant, _), do: :high
  defp gap_severity(:partial, category) when category in ["Risk Management", "Incident Management"] do
    :high
  end

  defp gap_severity(:partial, _), do: :medium
  defp gap_severity(_, _), do: :low

  defp severity_order(:critical), do: 0
  defp severity_order(:high), do: 1
  defp severity_order(:medium), do: 2
  defp severity_order(:low), do: 3
  defp severity_order(_), do: 4

  defp gap_impact("Risk Management", :nis2), do: "Potential regulatory penalties under NIS2 Article 34 (up to 10M EUR)"
  defp gap_impact("Risk Management", :zkb_264_2025), do: "NUKIB enforcement action possible (up to 10M EUR)"
  defp gap_impact("Incident Reporting", :nis2), do: "Failure to notify may result in additional penalties"
  defp gap_impact("Incident Reporting", :zkb_264_2025), do: "NUKIB notification deadline breach (24h initial)"
  defp gap_impact("Vulnerability Management", _), do: "Increased attack surface and exploitation risk"
  defp gap_impact("Access Control", _), do: "Unauthorized access and data breach risk"
  defp gap_impact(_, _), do: "Compliance gap affecting overall security posture"

  defp estimate_effort("Risk Management"), do: :high
  defp estimate_effort("Incident Management"), do: :high
  defp estimate_effort("Business Continuity"), do: :high
  defp estimate_effort("Technical Security"), do: :medium
  defp estimate_effort("Vulnerability Management"), do: :medium
  defp estimate_effort("Access Control"), do: :medium
  defp estimate_effort(_), do: :low

  defp calculate_deadline(:critical, :zkb_264_2025), do: Date.add(Date.utc_today(), 30)
  defp calculate_deadline(:critical, _), do: Date.add(Date.utc_today(), 30)
  defp calculate_deadline(:high, :zkb_264_2025), do: Date.add(Date.utc_today(), 45)
  defp calculate_deadline(:high, _), do: Date.add(Date.utc_today(), 60)
  defp calculate_deadline(:medium, _), do: Date.add(Date.utc_today(), 90)
  defp calculate_deadline(_, _), do: nil

  defp get_remediation_guidance(req_id, :compliant), do: "Requirement #{req_id} is compliant - maintain current controls"

  defp get_remediation_guidance(req_id, _status) do
    default_remediation(req_id)
  end

  defp default_remediation("NIS2-RM" <> _), do: "Implement formal risk assessment process per ISO 27005 or similar methodology"
  defp default_remediation("NIS2-IH" <> _), do: "Establish incident response plan with defined procedures and test regularly"
  defp default_remediation("NIS2-BC" <> _), do: "Develop business continuity and disaster recovery plans per ISO 22301"
  defp default_remediation("NIS2-SC" <> _), do: "Assess supplier security posture and establish contractual security requirements"
  defp default_remediation("NIS2-NS" <> _), do: "Review and secure network infrastructure, implement segmentation"
  defp default_remediation("NIS2-VM" <> _), do: "Implement vulnerability management program with regular scanning and patching"
  defp default_remediation("NIS2-SA" <> _), do: "Conduct regular security assessments and penetration testing"
  defp default_remediation("NIS2-CR" <> _), do: "Implement encryption standards and proper TLS configuration"
  defp default_remediation("NIS2-AC" <> _), do: "Implement role-based access control and multi-factor authentication"
  defp default_remediation("NIS2-AM" <> _), do: "Maintain comprehensive asset inventory with classification"
  defp default_remediation("NIS2-IR" <> _), do: "Establish incident reporting procedures per NIS2 Article 23 requirements"
  defp default_remediation("ZKB264-AM" <> _), do: "Maintain asset inventory per NUKIB guidelines"
  defp default_remediation("ZKB264-RM" <> _), do: "Conduct risk assessment per NUKIB methodology"
  defp default_remediation("ZKB264-SC" <> _), do: "Verify suppliers through Czech registry (ICO) and assess security"
  defp default_remediation("ZKB264-IR" <> _), do: "Configure NUKIB incident reporting channel (24h initial, 72h full)"
  defp default_remediation("ZKB264-VM" <> _), do: "Implement vulnerability scanning and patch management"
  defp default_remediation("ZKB264-AU" <> _), do: "Conduct compliance audits per Section 17 requirements"
  defp default_remediation(_), do: "Address control gaps and implement required security measures"

  # ============================================================================
  # Private Functions - Summaries
  # ============================================================================

  defp summarize_controls(requirements) do
    all_controls = Enum.flat_map(requirements, fn r -> r.controls end)

    %{
      total: length(all_controls),
      effective: Enum.count(all_controls, fn c -> c.effectiveness == :effective end),
      partially_effective: Enum.count(all_controls, fn c -> c.effectiveness == :partially_effective end),
      ineffective: Enum.count(all_controls, fn c -> c.effectiveness == :ineffective end),
      not_implemented: Enum.count(all_controls, fn c -> c.effectiveness == :not_implemented end)
    }
  end

  defp summarize_evidence(requirements) do
    all_evidence = Enum.flat_map(requirements, fn r -> r.evidence end)

    by_type =
      all_evidence
      |> Enum.group_by(fn e -> e.type end)
      |> Enum.map(fn {type, items} -> {type, length(items)} end)
      |> Enum.into(%{})

    by_source =
      all_evidence
      |> Enum.group_by(fn e -> Map.get(e, :source, :unknown) end)
      |> Enum.map(fn {source, items} -> {source, length(items)} end)
      |> Enum.into(%{})

    total_reqs = length(requirements)
    reqs_with_evidence = Enum.count(requirements, fn r -> r.evidence != [] end)

    coverage =
      if total_reqs > 0 do
        Float.round(reqs_with_evidence / total_reqs * 100, 1)
      else
        0.0
      end

    %{
      total_items: length(all_evidence),
      by_type: by_type,
      by_source: by_source,
      coverage_percentage: coverage
    }
  end

  defp collect_requirement_evidence(req, surface, risk_data, _opts) do
    req.external_indicators
    |> Enum.flat_map(fn indicator ->
      case extract_indicator_evidence(indicator, surface, risk_data) do
        [] ->
          []

        items ->
          Enum.map(items, fn item ->
            Map.merge(item, %{
              requirement_id: req.id,
              requirement_name: req.name,
              category: req.category
            })
          end)
      end
    end)
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_perimeter, :compliance, :framework, event],
      %{count: 1},
      metadata
    )
  end
end
