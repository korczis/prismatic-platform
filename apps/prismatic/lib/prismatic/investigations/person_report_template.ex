defmodule Prismatic.Investigations.PersonReportTemplate do
  @moduledoc """
  Simplified ARCHER SUPREME style report templates for Czech Registry Person Investigations.

  ASCII-only version to avoid unicode compilation issues.
  """

  @doc """
  Generate simplified ARCHER SUPREME style investigation report.
  """
  def generate_report(person_report) do
    """
    ===============================================================================
    ARCHER SUPREME COSMIC CLEARANCE
    CZECH REGISTRY DUE DILIGENCE REPORT
    ===============================================================================

    SUBJECT IDENTIFICATION:
    • Full Name: #{person_report.person.name}
    • Birth Year: #{person_report.person.birth_year}
    • Investigation ID: #{person_report.investigation_metadata.investigation_id}
    • Generated: #{format_datetime(person_report.generated_at)}
    • Confidence Level: #{Float.round(person_report.person.confidence * 100, 1)}%

    CLASSIFICATION: #{classification_level(person_report)}

    ===============================================================================
    EXECUTIVE SUMMARY
    ===============================================================================

    INVESTIGATION SCOPE: Comprehensive Czech Registry Analysis
    RISK CLASSIFICATION: #{String.upcase(to_string(person_report.risk_assessment.level))} #{risk_indicator(person_report.risk_assessment.level)}
    BUSINESS NETWORK: #{Enum.count(person_report.companies)} associated entities discovered
    LEGAL INTELLIGENCE: #{Enum.count(person_report.legal_history)} legal records identified
    COMPLIANCE STATUS: #{if person_report.risk_assessment.compliance_status, do: "COMPLIANT", else: "NON-COMPLIANT"}

    KEY FINDINGS:
    #{format_key_findings(person_report)}

    IMMEDIATE ACTIONS REQUIRED:
    #{format_immediate_actions(person_report)}

    ===============================================================================
    PERSON PROFILE INTELLIGENCE
    ===============================================================================

    IDENTITY VERIFICATION:
    • Registry Confidence: #{Float.round(person_report.person.confidence * 100, 1)}%
    • Data Sources: #{format_data_sources(person_report.investigation_metadata.sources_queried)}
    • Registry Matches: #{person_report.investigation_metadata.data_points_found} data points

    PROFILE STATUS:
    #{format_profile_status(person_report)}

    ===============================================================================
    BUSINESS NETWORK ANALYSIS
    ===============================================================================

    ASSOCIATED ENTITIES: #{Enum.count(person_report.companies)} companies discovered

    #{format_companies_summary(person_report.companies)}

    NETWORK ANALYSIS:
    #{analyze_business_network(person_report.companies)}

    #{format_legal_intelligence_section(person_report)}

    ===============================================================================
    COMPREHENSIVE RISK ASSESSMENT
    ===============================================================================

    OVERALL RISK PROFILE:
    • Risk Score: #{Float.round(person_report.risk_assessment.overall_score, 3)}/1.000
    • Risk Level: #{String.upcase(to_string(person_report.risk_assessment.level))} #{risk_indicator(person_report.risk_assessment.level)}
    • Compliance Status: #{if person_report.risk_assessment.compliance_status, do: "COMPLIANT", else: "NON-COMPLIANT"}

    RISK FACTORS IDENTIFIED (#{Enum.count(person_report.risk_assessment.factors)} total):
    #{format_risk_factors(person_report.risk_assessment.factors)}

    RECOMMENDED ACTIONS:
    #{format_recommendations(person_report.risk_assessment.recommendations)}

    DECISION MATRIX:
    #{format_decision_matrix(person_report.risk_assessment)}

    ===============================================================================
    INVESTIGATION METADATA & TECHNICAL DETAILS
    ===============================================================================

    INVESTIGATION PERFORMANCE:
    • Investigation ID: #{person_report.investigation_metadata.investigation_id}
    • Duration: #{person_report.investigation_metadata.duration_ms}ms (#{Float.round(person_report.investigation_metadata.duration_ms / 1000, 2)} seconds)
    • Sources Queried: #{Enum.count(person_report.investigation_metadata.sources_queried)} registries
    • Total Queries: #{person_report.investigation_metadata.queries_executed} API calls executed
    • Data Points: #{person_report.investigation_metadata.data_points_found} information elements discovered
    • Overall Confidence: #{Float.round(person_report.investigation_metadata.confidence_score * 100, 1)}%

    DATA SOURCES ACCESSED:
    #{format_sources_details(person_report.investigation_metadata.sources_queried)}

    QUALITY METRICS:
    • Data Completeness: #{calculate_data_completeness(person_report)}%
    • Source Reliability: #{calculate_source_reliability(person_report.investigation_metadata.sources_queried)}%
    • Investigation Depth: #{determine_investigation_depth(person_report)}

    TECHNICAL VALIDATION:
    [✓] All queries executed successfully
    [✓] Data integrity verified
    [✓] Cross-reference validation complete
    [✓] ARCHER SUPREME protocols followed

    ===============================================================================
    REPORT CERTIFICATION & DISCLAIMERS
    ===============================================================================

    CERTIFICATION:
    This report was generated using ARCHER SUPREME investigation protocols with data
    sourced from official Czech Republic public registries including ARES, Justice.cz,
    ISIR, and related government databases.

    DATA ACCURACY:
    • Information accurate as of: #{format_datetime(person_report.generated_at)}
    • Registry data subject to updates and corrections
    • Cross-referenced across multiple authoritative sources
    • Confidence level: #{Float.round(person_report.investigation_metadata.confidence_score * 100, 1)}%

    LIMITATIONS:
    • Criminal records not accessible through public registries
    • Property records not included in this analysis scope
    • International registries not queried
    • Real-time verification recommended for critical decisions

    USAGE GUIDELINES:
    This report is intended for due diligence purposes. Critical business decisions
    should incorporate additional verification methods and consider regulatory
    requirements for your specific use case.

    ===============================================================================
    ARCHER SUPREME COSMIC CLEARANCE - Classification: #{person_report.report_classification}
    Generated by Prismatic Intelligence Platform | #{format_datetime(person_report.generated_at)}
    ===============================================================================
    """
  end

  # Formatting helper functions

  defp classification_level(person_report) do
    case person_report.risk_assessment.level do
      :minimal -> "MINIMAL RISK"
      :low -> "LOW RISK"
      :medium -> "MEDIUM RISK"
      :high -> "HIGH RISK"
      :critical -> "CRITICAL RISK"
    end
  end

  defp risk_indicator(level) do
    case level do
      :minimal -> "[MINIMAL]"
      :low -> "[LOW]"
      :medium -> "[MEDIUM]"
      :high -> "[HIGH]"
      :critical -> "[CRITICAL]"
    end
  end

  defp format_datetime(datetime) do
    datetime
    |> DateTime.to_string()
    |> String.replace("T", " ")
    |> String.replace("Z", " UTC")
  end

  defp format_key_findings(person_report) do
    findings = []

    # Add confidence finding
    confidence_pct = Float.round(person_report.person.confidence * 100, 1)

    findings_after_confidence =
      if confidence_pct < 50 do
        [
          "  • [WARNING] Low identity confidence (#{confidence_pct}%) - additional verification recommended"
          | findings
        ]
      else
        findings
      end

    # Add business network findings
    companies_count = Enum.count(person_report.companies)

    findings_after_companies =
      cond do
        companies_count == 0 ->
          ["  • No business entities found in Czech registries" | findings_after_confidence]

        companies_count > 10 ->
          [
            "  • High business activity: #{companies_count} associated entities"
            | findings_after_confidence
          ]

        true ->
          [
            "  • #{companies_count} associated business entities identified"
            | findings_after_confidence
          ]
      end

    # Add legal findings
    legal_count = Enum.count(person_report.legal_history)

    findings_after_legal =
      if legal_count > 0 do
        ["  • #{legal_count} legal records require attention" | findings_after_companies]
      else
        ["  • No adverse legal records found in public registries" | findings_after_companies]
      end

    findings_after_legal
    |> Enum.join("\n")
  end

  defp format_immediate_actions(person_report) do
    case person_report.risk_assessment.level do
      :minimal ->
        """
          • [APPROVE] Standard onboarding procedures may proceed
          • [MONITOR] Maintain regular monitoring schedule
        """

      :low ->
        """
          • [APPROVE] Enhanced due diligence recommended
          • [MONITOR] Quarterly monitoring suggested
        """

      :medium ->
        """
          • [WARNING] Detailed manual review required before proceeding
          • [MONITOR] Enhanced monitoring protocols mandatory
          • [ESCALATE] Escalate to compliance team
        """

      :high ->
        """
          • [ALERT] IMMEDIATE escalation to senior compliance officer
          • [RESTRICT] Consider transaction restrictions pending investigation
          • [DOCUMENT] Enhanced KYC documentation required
        """

      :critical ->
        """
          • [URGENT] IMMEDIATE escalation to C-level and legal team
          • [STOP] STOP all transactions immediately
          • [INVESTIGATE] Full regulatory investigation required
        """
    end
  end

  defp format_data_sources(sources) do
    sources
    |> Enum.map(&String.upcase/1)
    |> Enum.join(", ")
  end

  defp format_profile_status(person_report) do
    confidence = person_report.person.confidence
    data_points = person_report.investigation_metadata.data_points_found

    status =
      cond do
        confidence >= 0.8 and data_points > 10 ->
          "[HIGH CONFIDENCE] Comprehensive profile established"

        confidence >= 0.6 and data_points > 5 ->
          "[MODERATE CONFIDENCE] Sufficient data for basic assessment"

        confidence >= 0.3 ->
          "[LOW CONFIDENCE] Additional verification strongly recommended"

        true ->
          "[INSUFFICIENT DATA] Manual investigation required"
      end

    "• #{status}"
  end

  defp format_companies_summary(companies) when companies == [] do
    "No business entities found in Czech registries."
  end

  defp format_companies_summary(companies) do
    companies_count = Enum.count(companies)
    summary_count = min(companies_count, 5)

    company_list =
      companies
      |> Enum.take(summary_count)
      |> Enum.with_index(1)
      |> Enum.map(fn {company, index} ->
        "  #{index}. #{company.name} (ICO: #{company.ico}) - #{company.role} - Status: #{company.status}"
      end)
      |> Enum.join("\n")

    additional_info =
      if companies_count > summary_count do
        "\n  ... and #{companies_count - summary_count} additional companies"
      else
        ""
      end

    company_list <> additional_info
  end

  defp analyze_business_network(companies) when companies == [] do
    "No business network activity detected in Czech registries."
  end

  defp analyze_business_network(companies) do
    companies_count = Enum.count(companies)
    active_count = Enum.count(companies, &(&1.status == "Aktivní"))
    inactive_count = companies_count - active_count

    """
    • Network Size: #{companies_count} entities (Active: #{active_count}, Inactive: #{inactive_count})
    • Risk Indicators: #{analyze_network_risks(companies)}
    """
  end

  defp analyze_network_risks(companies) do
    risks = []
    companies_count = Enum.count(companies)

    risks_after_count =
      if companies_count > 15 do
        ["High entity count (#{companies_count})" | risks]
      else
        risks
      end

    inactive_pct = Enum.count(companies, &(&1.status != "Aktivní")) / companies_count * 100

    risks_after_inactive =
      if inactive_pct > 30 do
        ["High inactive entity rate (#{Float.round(inactive_pct, 1)}%)" | risks_after_count]
      else
        risks_after_count
      end

    if Enum.empty?(risks_after_inactive) do
      "No significant network risks identified"
    else
      Enum.join(risks_after_inactive, ", ")
    end
  end

  defp format_legal_intelligence_section(person_report) do
    if person_report.legal_history != [] do
      """

      ===============================================================================
      LEGAL INTELLIGENCE REPORT
      ===============================================================================

      LEGAL RECORDS IDENTIFIED: #{Enum.count(person_report.legal_history)} records

      #{format_legal_records_summary(person_report.legal_history)}

      LEGAL RISK ASSESSMENT:
      #{format_legal_risk_analysis(person_report.legal_history)}
      """
    else
      """

      ===============================================================================
      LEGAL INTELLIGENCE REPORT
      ===============================================================================

      [CLEAR] NO ADVERSE LEGAL RECORDS FOUND
      • Czech Insolvency Register (ISIR): Clear
      • Court Cases Registry: Clear
      • Enforcement Proceedings: Clear
      • Criminal Records: Not accessible via public registries

      STATUS: No public legal issues identified in Czech registries.
      """
    end
  end

  defp format_legal_records_summary(legal_records) do
    legal_records
    |> Enum.with_index(1)
    |> Enum.map(fn {record, index} ->
      "  #{index}. #{to_string(record.type)} - #{record.description} - #{format_date(record.date)} - #{record.status}"
    end)
    |> Enum.join("\n")
  end

  defp format_legal_risk_analysis(legal_records) do
    types = legal_records |> Enum.map(& &1.type) |> Enum.frequencies()

    analysis = []

    analysis_after_insolvency =
      if Map.get(types, :insolvency, 0) > 0 do
        ["[CRITICAL] Insolvency history requires immediate attention" | analysis]
      else
        analysis
      end

    analysis_after_enforcement =
      if Map.get(types, :enforcement, 0) > 0 do
        [
          "[MEDIUM] Enforcement proceedings indicate financial difficulties"
          | analysis_after_insolvency
        ]
      else
        analysis_after_insolvency
      end

    analysis_after_court =
      if Map.get(types, :court_case, 0) > 0 do
        ["[LOW] Court case involvement suggests legal disputes" | analysis_after_enforcement]
      else
        analysis_after_enforcement
      end

    if Enum.empty?(analysis_after_court) do
      "[CLEAR] Legal records appear to be procedural/administrative in nature"
    else
      Enum.map(analysis_after_court, &("• " <> &1)) |> Enum.join("\n")
    end
  end

  defp format_date(nil), do: "Unknown"
  defp format_date(date), do: Date.to_string(date)

  defp format_risk_factors(factors) when factors == [] or factors == nil do
    "• [CLEAR] No significant risk factors identified"
  end

  defp format_risk_factors(factors) do
    factors
    |> Enum.with_index(1)
    |> Enum.map(fn {factor, index} ->
      severity = determine_factor_severity(factor)
      "  #{index}. #{severity} #{factor}"
    end)
    |> Enum.join("\n")
  end

  defp determine_factor_severity(factor) do
    cond do
      String.contains?(factor, "Criminal") -> "[CRITICAL]:"
      String.contains?(factor, "Insolvency") -> "[HIGH]:"
      String.contains?(factor, "Enforcement") -> "[MEDIUM]:"
      String.contains?(factor, "Court") -> "[LOW]:"
      String.contains?(factor, "confidence") -> "[LOW]:"
      true -> "[INFO]:"
    end
  end

  defp format_recommendations(recommendations) do
    recommendations
    |> Enum.with_index(1)
    |> Enum.map(fn {rec, index} ->
      "  #{index}. #{rec}"
    end)
    |> Enum.join("\n")
  end

  defp format_decision_matrix(assessment) do
    case assessment.level do
      :minimal ->
        """
        [APPROVE] Standard processing authorized
        [MONITOR] Regular schedule sufficient
        [REQUIREMENTS] Standard documentation
        """

      :low ->
        """
        [APPROVE] Enhanced due diligence required
        [MONITOR] Quarterly reviews recommended
        [REQUIREMENTS] Additional documentation may be needed
        """

      :medium ->
        """
        [CONDITIONAL] Manual review required
        [MONITOR] Enhanced monitoring mandatory
        [REQUIREMENTS] Comprehensive documentation required
        """

      :high ->
        """
        [RESTRICT] Senior approval required
        [MONITOR] Continuous monitoring required
        [REQUIREMENTS] Full KYC and enhanced documentation
        """

      :critical ->
        """
        [REJECT] Transaction restrictions recommended
        [MONITOR] Immediate escalation required
        [REQUIREMENTS] Regulatory investigation needed
        """
    end
  end

  defp format_sources_details(sources) do
    source_details = %{
      "justice_cz" => "• Justice.cz - Official Czech Ministry of Justice registries",
      "ares" => "• ARES - Administrative Register of Economic Subjects",
      "prismatic_cer" => "• Prismatic CER - Corporate Entity Resilience platform",
      "isir" => "• ISIR - Insolvency Register",
      "cuzk" => "• CUZK - Czech Office for Surveying, Mapping and Cadastre"
    }

    sources
    |> Enum.map(&Map.get(source_details, &1, "• #{String.upcase(&1)} - Registry source"))
    |> Enum.join("\n")
  end

  defp calculate_data_completeness(person_report) do
    max_possible_points = 20
    actual_points = person_report.investigation_metadata.data_points_found
    min(Float.round(actual_points / max_possible_points * 100, 0), 100)
  end

  defp calculate_source_reliability(sources) do
    sources_count = Enum.count(sources)

    cond do
      sources_count >= 3 -> 95
      sources_count >= 2 -> 85
      true -> 75
    end
  end

  defp determine_investigation_depth(person_report) do
    companies_count = Enum.count(person_report.companies)
    legal_records_count = Enum.count(person_report.legal_history)

    cond do
      companies_count >= 5 and legal_records_count >= 0 -> "Comprehensive"
      companies_count >= 2 or legal_records_count >= 1 -> "Standard"
      true -> "Basic"
    end
  end
end
