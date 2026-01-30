defmodule Sparkline.Perimeter.Compliance.ZKBMapper do
  @moduledoc """
  Maps EASM findings to Czech ZKB (Zákon o kybernetické bezpečnosti) regulatory requirements.
  Implements bilingual support and NIS2 directive compliance reporting.
  """

  @zkb_requirements %{
    # §85: Incident detection and response
    "85" => %{
      title_cs: "Detekce a reakce na incidenty",
      title_en: "Incident detection and response",
      requirements: [
        %{
          id: "85.1",
          cs: "Detekční schopnosti musí pokrývat celý perimetr organizace",
          en: "Detection capabilities must cover entire organizational perimeter",
          severity_threshold: :high,
          finding_types: [:intrusion_detection, :anomaly, :compromise_indicator]
        },
        %{
          id: "85.2",
          cs: "Čas reakce na incident musí být dokumentován a měřen",
          en: "Incident response time must be documented and measured",
          severity_threshold: :critical,
          finding_types: [:active_threat, :data_breach]
        }
      ]
    },
    # §86: Security measures implementation
    "86" => %{
      title_cs: "Implementace bezpečnostních opatření",
      title_en: "Security measures implementation",
      requirements: [
        %{
          id: "86.1",
          cs: "Technická bezpečnostní opatření musí být přiměřená riziku",
          en: "Technical security measures must be proportional to risk",
          severity_threshold: :medium,
          finding_types: [:configuration_issue, :missing_security_control]
        },
        %{
          id: "86.2",
          cs: "Pravidelné hodnocení účinnosti bezpečnostních opatření",
          en: "Regular assessment of security measure effectiveness",
          severity_threshold: :medium,
          finding_types: [:outdated_system, :unpatched_vulnerability]
        }
      ]
    },
    # §87: Risk management
    "87" => %{
      title_cs: "Řízení rizik",
      title_en: "Risk management",
      requirements: [
        %{
          id: "87.1",
          cs: "Identifikace a hodnocení rizik kybernetické bezpečnosti",
          en: "Identification and assessment of cybersecurity risks",
          severity_threshold: :low,
          finding_types: [:vulnerability, :exposure, :misconfiguration]
        },
        %{
          id: "87.2",
          cs: "Dokumentovaný proces řízení rizik",
          en: "Documented risk management process",
          severity_threshold: :medium,
          finding_types: [:risk_assessment_gap, :control_deficiency]
        }
      ]
    },
    # §88: Supply chain security
    "88" => %{
      title_cs: "Bezpečnost dodavatelského řetězce",
      title_en: "Supply chain security",
      requirements: [
        %{
          id: "88.1",
          cs: "Hodnocení rizik třetích stran a dodavatelů",
          en: "Third-party and supplier risk assessment",
          severity_threshold: :medium,
          finding_types: [:third_party_vulnerability, :supply_chain_risk]
        },
        %{
          id: "88.2",
          cs: "Smluvní zajištění kybernetické bezpečnosti",
          en: "Contractual cybersecurity assurance",
          severity_threshold: :low,
          finding_types: [:vendor_compliance_gap]
        }
      ]
    },
    # §89: Vulnerability management
    "89" => %{
      title_cs: "Správa zranitelností",
      title_en: "Vulnerability management",
      requirements: [
        %{
          id: "89.1",
          cs: "Pravidelné skenování a identifikace zranitelností",
          en: "Regular vulnerability scanning and identification",
          severity_threshold: :medium,
          finding_types: [:vulnerability, :cve_exposure]
        },
        %{
          id: "89.2",
          cs: "Časově omezená náprava kritických zranitelností",
          en: "Time-bound remediation of critical vulnerabilities",
          severity_threshold: :critical,
          finding_types: [:critical_vulnerability, :zero_day]
        },
        %{
          id: "89.3",
          cs: "Evidence procesu řízení patchů",
          en: "Evidence of patch management process",
          severity_threshold: :medium,
          finding_types: [:missing_patches, :outdated_software]
        }
      ]
    },
    # §90: Security monitoring
    "90" => %{
      title_cs: "Bezpečnostní monitoring",
      title_en: "Security monitoring",
      requirements: [
        %{
          id: "90.1",
          cs: "Kontinuální monitoring bezpečnostních událostí",
          en: "Continuous security event monitoring",
          severity_threshold: :medium,
          finding_types: [:monitoring_gap, :logging_deficiency]
        },
        %{
          id: "90.2",
          cs: "Centralizované vyhodnocování bezpečnostních logů",
          en: "Centralized security log evaluation",
          severity_threshold: :medium,
          finding_types: [:log_aggregation_issue, :siem_gap]
        }
      ]
    },
    # §91: Business continuity
    "91" => %{
      title_cs: "Kontinuita činností",
      title_en: "Business continuity",
      requirements: [
        %{
          id: "91.1",
          cs: "Plán kontinuity pro kritické systémy",
          en: "Continuity plan for critical systems",
          severity_threshold: :high,
          finding_types: [:backup_failure, :recovery_gap]
        },
        %{
          id: "91.2",
          cs: "Pravidelné testování obnovy",
          en: "Regular recovery testing",
          severity_threshold: :medium,
          finding_types: [:untested_recovery, :rto_violation]
        }
      ]
    },
    # §92: Incident reporting
    "92" => %{
      title_cs: "Hlášení incidentů",
      title_en: "Incident reporting",
      requirements: [
        %{
          id: "92.1",
          cs: "Povinné hlášení závažných incidentů NÚKIB",
          en: "Mandatory reporting of serious incidents to NÚKIB",
          severity_threshold: :critical,
          finding_types: [:data_breach, :ransomware, :apt_activity]
        },
        %{
          id: "92.2",
          cs: "Dodržení časových lhůt pro hlášení (bez zbytečného odkladu)",
          en: "Compliance with reporting deadlines (without undue delay)",
          severity_threshold: :critical,
          finding_types: [:reportable_incident]
        }
      ]
    }
  }

  @doc """
  Maps a finding to relevant ZKB requirements.
  Returns a list of applicable paragraphs with compliance assessment.
  """
  def map_finding_to_zkb(finding) do
    applicable_requirements = []

    Enum.each(@zkb_requirements, fn {paragraph, section} ->
      Enum.each(section.requirements, fn requirement ->
        if finding_matches_requirement?(finding, requirement) do
          applicable_requirements ++ [{paragraph, requirement}]
        end
      end)
    end)

    build_compliance_assessment(finding, applicable_requirements)
  end

  @doc """
  Generates a comprehensive ZKB compliance report for all findings.
  """
  def generate_compliance_report(findings, options \\ []) do
    language = Keyword.get(options, :language, :cs)
    include_nis2 = Keyword.get(options, :include_nis2, true)

    compliance_map =
      Enum.reduce(findings, %{}, fn finding, acc ->
        assessment = map_finding_to_zkb(finding)

        Enum.reduce(assessment.applicable_paragraphs, acc, fn {paragraph, _}, inner_acc ->
          Map.update(inner_acc, paragraph, [finding], &(&1 ++ [finding]))
        end)
      end)

    report = %{
      metadata: %{
        generated_at: DateTime.utc_now(),
        regulation: "Zákon č. 181/2014 Sb., o kybernetické bezpečnosti",
        total_findings: length(findings),
        language: language
      },
      executive_summary: build_executive_summary(compliance_map, language),
      compliance_by_paragraph: build_paragraph_analysis(compliance_map, language),
      gap_analysis: perform_gap_analysis(compliance_map),
      remediation_roadmap: build_remediation_roadmap(compliance_map, findings),
      risk_matrix: build_risk_matrix(findings),
      evidence_chain: build_evidence_chain(findings)
    }

    if include_nis2 do
      Map.put(report, :nis2_mapping, map_to_nis2(compliance_map))
    else
      report
    end
  end

  @doc """
  Performs gap analysis against ZKB requirements.
  """
  def perform_gap_analysis(findings) do
    compliance_map =
      Enum.reduce(findings, %{}, fn finding, acc ->
        assessment = map_finding_to_zkb(finding)

        Enum.reduce(assessment.applicable_paragraphs, acc, fn {paragraph, requirement},
                                                              inner_acc ->
          Map.update(
            inner_acc,
            paragraph,
            %{
              findings: [finding],
              requirements: [requirement]
            },
            fn existing ->
              %{
                existing
                | findings: existing.findings ++ [finding],
                  requirements: Enum.uniq(existing.requirements ++ [requirement])
              }
            end
          )
        end)
      end)

    gaps =
      Enum.map(@zkb_requirements, fn {paragraph, section} ->
        found_requirements =
          Map.get(compliance_map, paragraph, %{requirements: []})
          |> Map.get(:requirements, [])
          |> Enum.map(& &1.id)

        all_requirement_ids = Enum.map(section.requirements, & &1.id)
        missing_requirements = all_requirement_ids -- found_requirements

        coverage_percentage =
          if length(all_requirement_ids) > 0 do
            length(found_requirements) / length(all_requirement_ids) * 100
          else
            100.0
          end

        %{
          paragraph: paragraph,
          title_cs: section.title_cs,
          title_en: section.title_en,
          total_requirements: length(all_requirement_ids),
          covered_requirements: length(found_requirements),
          missing_requirements: missing_requirements,
          coverage_percentage: Float.round(coverage_percentage, 2),
          compliance_status: determine_compliance_status(coverage_percentage)
        }
      end)

    %{
      overall_compliance: calculate_overall_compliance(gaps),
      paragraph_gaps: gaps,
      critical_gaps: Enum.filter(gaps, &(&1.compliance_status == :non_compliant)),
      recommendations: generate_gap_recommendations(gaps)
    }
  end

  @doc """
  Maps ZKB requirements to NIS2 directive articles.
  """
  def map_to_nis2(compliance_map) do
    nis2_mapping = %{
      # Incident handling and reporting
      "Article 20" => ["85", "92"],
      # Risk management and technical measures
      "Article 21" => ["86", "89", "90"],
      # Supply chain security
      "Article 22" => ["88"],
      # Business continuity
      "Article 23" => ["91"],
      # Risk assessment
      "Article 24" => ["87"]
    }

    Enum.map(nis2_mapping, fn {article, zkb_paragraphs} ->
      findings =
        Enum.flat_map(zkb_paragraphs, fn paragraph ->
          Map.get(compliance_map, paragraph, [])
        end)

      %{
        article: article,
        zkb_paragraphs: zkb_paragraphs,
        finding_count: length(findings),
        severity_distribution: calculate_severity_distribution(findings)
      }
    end)
  end

  # Private functions

  defp finding_matches_requirement?(finding, requirement) do
    severity_matches =
      severity_meets_threshold?(
        finding.severity,
        requirement.severity_threshold
      )

    type_matches = finding.type in requirement.finding_types

    severity_matches and type_matches
  end

  defp severity_meets_threshold?(severity, threshold) do
    severity_levels = [:low, :medium, :high, :critical]
    threshold_index = Enum.find_index(severity_levels, &(&1 == threshold))
    severity_index = Enum.find_index(severity_levels, &(&1 == severity))

    severity_index >= threshold_index
  end

  defp build_compliance_assessment(finding, applicable_requirements) do
    %{
      finding_id: finding.id,
      applicable_paragraphs: applicable_requirements,
      compliance_impact: calculate_compliance_impact(finding),
      required_actions: determine_required_actions(finding, applicable_requirements),
      reporting_required: requires_nukib_reporting?(finding),
      timeline: determine_remediation_timeline(finding.severity)
    }
  end

  defp calculate_compliance_impact(finding) do
    case finding.severity do
      :critical -> :major_non_compliance
      :high -> :significant_non_compliance
      :medium -> :minor_non_compliance
      :low -> :observation
      _ -> :informational
    end
  end

  defp determine_required_actions(finding, _requirements) do
    base_actions = [
      "Document finding in risk register",
      "Assess business impact",
      "Implement compensating controls if immediate fix not possible"
    ]

    severity_actions =
      case finding.severity do
        :critical ->
          [
            "Immediate escalation to management",
            "Emergency response team activation",
            "Consider NÚKIB notification"
          ]

        :high ->
          [
            "Prioritize for immediate remediation",
            "Management notification within 24 hours"
          ]

        :medium ->
          [
            "Schedule remediation within 30 days",
            "Include in monthly compliance report"
          ]

        _ ->
          []
      end

    base_actions ++ severity_actions
  end

  defp requires_nukib_reporting?(finding) do
    reportable_types = [
      :data_breach,
      :ransomware,
      :apt_activity,
      :critical_infrastructure_compromise
    ]

    finding.type in reportable_types and finding.severity in [:critical, :high]
  end

  defp determine_remediation_timeline(severity) do
    case severity do
      :critical -> "Immediately (within 24 hours)"
      :high -> "Within 7 days"
      :medium -> "Within 30 days"
      :low -> "Within 90 days"
      _ -> "Next review cycle"
    end
  end

  defp build_executive_summary(compliance_map, language) do
    total_paragraphs = map_size(@zkb_requirements)
    covered_paragraphs = map_size(compliance_map)

    summary =
      if language == :cs do
        """
        Shrnutí souladu s požadavky ZKB:
        - Pokryto #{covered_paragraphs} z #{total_paragraphs} paragrafů
        - Celkové hodnocení: #{overall_rating(compliance_map)}
        - Kritické nálezy vyžadující okamžitou pozornost: #{count_critical_findings(compliance_map)}
        """
      else
        """
        ZKB Compliance Summary:
        - Covered #{covered_paragraphs} of #{total_paragraphs} paragraphs
        - Overall rating: #{overall_rating(compliance_map)}
        - Critical findings requiring immediate attention: #{count_critical_findings(compliance_map)}
        """
      end

    %{
      text: summary,
      metrics: %{
        total_paragraphs: total_paragraphs,
        covered_paragraphs: covered_paragraphs,
        coverage_percentage: covered_paragraphs / total_paragraphs * 100
      }
    }
  end

  defp build_paragraph_analysis(compliance_map, language) do
    Enum.map(@zkb_requirements, fn {paragraph, section} ->
      findings = Map.get(compliance_map, paragraph, [])

      %{
        paragraph: "§#{paragraph}",
        title: if(language == :cs, do: section.title_cs, else: section.title_en),
        finding_count: length(findings),
        severity_breakdown: calculate_severity_distribution(findings),
        compliance_status: determine_paragraph_compliance(findings),
        key_findings: Enum.take(findings, 3)
      }
    end)
  end

  defp build_remediation_roadmap(_compliance_map, findings) do
    priorities = Enum.group_by(findings, & &1.severity)

    %{
      immediate: Map.get(priorities, :critical, []),
      short_term: Map.get(priorities, :high, []),
      medium_term: Map.get(priorities, :medium, []),
      long_term: Map.get(priorities, :low, []),
      estimated_effort: estimate_total_effort(findings),
      resource_requirements: determine_resource_needs(findings)
    }
  end

  defp build_risk_matrix(findings) do
    matrix =
      Enum.reduce(findings, %{}, fn finding, acc ->
        key = {finding.likelihood, finding.impact}
        Map.update(acc, key, [finding], &(&1 ++ [finding]))
      end)

    %{
      matrix: matrix,
      high_risk_count: count_high_risk_items(matrix),
      risk_distribution: calculate_risk_distribution(matrix)
    }
  end

  defp build_evidence_chain(findings) do
    Enum.map(findings, fn finding ->
      %{
        finding_id: finding.id,
        evidence_type: finding.evidence_type,
        collection_timestamp: finding.discovered_at,
        hash: generate_evidence_hash(finding),
        chain_of_custody: finding.metadata[:chain_of_custody] || []
      }
    end)
  end

  defp overall_rating(_compliance_map) do
    # Implementation would calculate overall rating based on findings
    "Částečný soulad / Partial Compliance"
  end

  defp count_critical_findings(compliance_map) do
    compliance_map
    |> Map.values()
    |> List.flatten()
    |> Enum.count(&(&1.severity == :critical))
  end

  defp calculate_severity_distribution(findings) do
    Enum.reduce(findings, %{critical: 0, high: 0, medium: 0, low: 0}, fn finding, acc ->
      Map.update(acc, finding.severity, 1, &(&1 + 1))
    end)
  end

  defp determine_paragraph_compliance(findings) do
    cond do
      Enum.any?(findings, &(&1.severity == :critical)) -> :non_compliant
      Enum.any?(findings, &(&1.severity == :high)) -> :partial_compliance
      Enum.any?(findings, &(&1.severity == :medium)) -> :minor_issues
      true -> :compliant
    end
  end

  defp determine_compliance_status(coverage_percentage) do
    cond do
      coverage_percentage >= 90 -> :compliant
      coverage_percentage >= 70 -> :partial_compliance
      coverage_percentage >= 50 -> :significant_gaps
      true -> :non_compliant
    end
  end

  defp calculate_overall_compliance(gaps) do
    total_requirements = Enum.reduce(gaps, 0, &(&1.total_requirements + &2))
    covered_requirements = Enum.reduce(gaps, 0, &(&1.covered_requirements + &2))

    if total_requirements > 0 do
      Float.round(covered_requirements / total_requirements * 100, 2)
    else
      100.0
    end
  end

  defp generate_gap_recommendations(gaps) do
    gaps
    |> Enum.filter(&(&1.coverage_percentage < 100))
    |> Enum.map(fn gap ->
      %{
        paragraph: gap.paragraph,
        priority: determine_gap_priority(gap),
        recommendations: generate_specific_recommendations(gap)
      }
    end)
  end

  defp determine_gap_priority(gap) do
    cond do
      gap.coverage_percentage < 30 -> :critical
      gap.coverage_percentage < 60 -> :high
      gap.coverage_percentage < 80 -> :medium
      true -> :low
    end
  end

  defp generate_specific_recommendations(gap) do
    base_recommendations = [
      "Review and update security controls",
      "Conduct targeted vulnerability assessment",
      "Document compliance measures"
    ]

    if gap.coverage_percentage < 50 do
      base_recommendations ++
        [
          "Immediate management review required",
          "Consider external security assessment",
          "Develop remediation project plan"
        ]
    else
      base_recommendations
    end
  end

  defp estimate_total_effort(findings) do
    hours =
      Enum.reduce(findings, 0, fn finding, acc ->
        effort =
          case finding.severity do
            :critical -> 40
            :high -> 20
            :medium -> 10
            :low -> 5
            _ -> 2
          end

        acc + effort
      end)

    %{
      total_hours: hours,
      team_weeks: Float.round(hours / 40, 1),
      # Assuming €150/hour
      estimated_cost: hours * 150
    }
  end

  defp determine_resource_needs(findings) do
    %{
      security_engineers: ceil(length(findings) / 20),
      compliance_officers: 1,
      project_manager: if(length(findings) > 50, do: 1, else: 0),
      external_consultants:
        if(Enum.any?(findings, &(&1.severity == :critical)), do: true, else: false)
    }
  end

  defp count_high_risk_items(matrix) do
    matrix
    |> Enum.filter(fn {{likelihood, impact}, _} ->
      (likelihood == :high and impact in [:high, :critical]) or
        (likelihood in [:high, :critical] and impact == :high)
    end)
    |> Enum.reduce(0, fn {_, findings}, acc -> acc + length(findings) end)
  end

  defp calculate_risk_distribution(matrix) do
    Enum.reduce(matrix, %{}, fn {{likelihood, impact}, findings}, acc ->
      risk_level = calculate_risk_level(likelihood, impact)
      Map.update(acc, risk_level, length(findings), &(&1 + length(findings)))
    end)
  end

  defp calculate_risk_level(likelihood, impact) do
    score = likelihood_score(likelihood) * impact_score(impact)

    cond do
      score >= 16 -> :critical
      score >= 9 -> :high
      score >= 4 -> :medium
      true -> :low
    end
  end

  defp likelihood_score(:critical), do: 5
  defp likelihood_score(:high), do: 4
  defp likelihood_score(:medium), do: 3
  defp likelihood_score(:low), do: 2
  defp likelihood_score(_), do: 1

  defp impact_score(:critical), do: 5
  defp impact_score(:high), do: 4
  defp impact_score(:medium), do: 3
  defp impact_score(:low), do: 2
  defp impact_score(_), do: 1

  defp generate_evidence_hash(finding) do
    content = "#{finding.id}|#{finding.discovered_at}|#{finding.type}|#{finding.severity}"
    :crypto.hash(:sha256, content) |> Base.encode16()
  end
end
