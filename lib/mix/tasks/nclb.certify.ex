defmodule Mix.Tasks.Nclb.Certify do
  @shortdoc "NCLB platform certification and compliance validation"

  @moduledoc """
  NCLB (No Claim Left Behind) Platform Certification.

  Provides comprehensive NCLB compliance certification ensuring all platform
  claims are evidence-based and validates complete doctrine compliance.

  ## Usage

      mix nclb.certify                     # Complete certification process
      mix nclb.certify --claim CLAIM_ID    # Validate specific claim
      mix nclb.certify --status            # Current certification status
      mix nclb.certify --report            # Generate certification report
      mix nclb.certify --json              # JSON output for automation

  ## Certification Process
  - Comprehensive claim discovery and validation
  - Evidence-to-claim ratio assessment
  - Cross-system integration compliance
  - Automated compliance scoring
  - Certification report generation
  """

  use Mix.Task

  require Logger

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start", [])

    {opts, _args, _invalid} =
      OptionParser.parse(args,
        switches: [
          claim: :string,
          status: :boolean,
          report: :boolean,
          json: :boolean,
          verbose: :boolean
        ],
        aliases: [
          c: :claim,
          s: :status,
          r: :report,
          j: :json,
          v: :verbose
        ]
      )

    if opts[:json] do
      run_json_certification(opts)
    else
      run_formatted_certification(opts)
    end
  end

  defp run_json_certification(opts) do
    case perform_certification_task(opts) do
      {:ok, results} ->
        Mix.shell().info(Jason.encode!(results, pretty: true))

      {:error, reason} ->
        error_result = %{error: "NCLB certification failed", reason: inspect(reason)}
        Mix.shell().info(Jason.encode!(error_result, pretty: true))
        System.halt(1)
    end
  end

  defp run_formatted_certification(opts) do
    Mix.shell().info("🏆 NCLB PLATFORM CERTIFICATION")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("⚡ No Claim Left Behind - Evidence-based platform validation")
    Mix.shell().info("")

    cond do
      opts[:claim] ->
        run_claim_validation(opts[:claim])

      opts[:status] ->
        run_status_check()

      opts[:report] ->
        run_report_generation()

      true ->
        run_complete_certification(opts[:verbose])
    end
  end

  defp perform_certification_task(opts) do
    cond do
      opts[:claim] ->
        Prismatic.NclbComplianceCertifier.validate_claim(opts[:claim])

      opts[:status] ->
        Prismatic.NclbComplianceCertifier.get_certification_status()

      opts[:report] ->
        Prismatic.NclbComplianceCertifier.generate_certification_report()

      true ->
        Prismatic.NclbComplianceCertifier.run_compliance_certification()
    end
  end

  defp run_claim_validation(claim_id) do
    Mix.shell().info("🔍 Claim Validation: #{claim_id}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    case Prismatic.NclbComplianceCertifier.validate_claim(claim_id) do
      {:ok, validation_result} ->
        show_claim_validation_result(validation_result)

      {:error, reason} ->
        Mix.shell().error("❌ Claim validation failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_status_check do
    Mix.shell().info("📊 NCLB Certification Status")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    case Prismatic.NclbComplianceCertifier.get_certification_status() do
      {:ok, status} ->
        show_certification_status(status)

      {:error, reason} ->
        Mix.shell().error("❌ Status check failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_report_generation do
    Mix.shell().info("📋 NCLB Certification Report")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    case Prismatic.NclbComplianceCertifier.generate_certification_report() do
      {:ok, report} ->
        show_certification_report(report)

      {:error, reason} ->
        Mix.shell().error("❌ Report generation failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_complete_certification(verbose) do
    Mix.shell().info("🔍 Running comprehensive NCLB compliance certification...")
    Mix.shell().info("")

    case Prismatic.NclbComplianceCertifier.run_compliance_certification() do
      {:ok, certification_results} ->
        show_complete_certification_results(certification_results, verbose)

        # Determine exit code based on certification results
        case certification_results.compliance_level do
          :certified ->
            Mix.shell().info("")
            Mix.shell().info("🏆 ✅ NCLB CERTIFICATION: PASSED")
            Mix.shell().info("   Platform fully complies with No Claim Left Behind doctrine")

          :provisional ->
            Mix.shell().info("")
            Mix.shell().info("🏅 ⚠️  NCLB CERTIFICATION: PROVISIONAL")
            Mix.shell().info("   Platform substantially complies but has minor gaps")

          :non_compliant ->
            Mix.shell().error("")
            Mix.shell().error("❌ NCLB CERTIFICATION: FAILED")
            Mix.shell().error("   Platform does not meet NCLB compliance requirements")
            System.halt(1)

          _ ->
            Mix.shell().error("")
            Mix.shell().error("❓ NCLB CERTIFICATION: UNKNOWN")
            Mix.shell().error("   Unable to determine compliance status")
            System.halt(1)
        end

      {:error, reason} ->
        Mix.shell().error("❌ NCLB certification failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp show_claim_validation_result(validation_result) do
    claim_status_symbol =
      case validation_result.claim_status do
        :verified -> "✅"
        :partial -> "⚠️"
        :unsubstantiated -> "❌"
        :contradicted -> "🚫"
        :unknown -> "❓"
      end

    Mix.shell().info("   #{claim_status_symbol} Status: #{String.upcase(to_string(validation_result.claim_status))}")
    Mix.shell().info("   Evidence Ratio: #{Float.round(validation_result.evidence_ratio * 100, 1)}%")
    Mix.shell().info("   Supporting Evidence: #{length(validation_result.supporting_evidence)}")

    if Map.has_key?(validation_result, :claim) do
      Mix.shell().info("")
      Mix.shell().info("   📝 CLAIM DETAILS:")
      Mix.shell().info("     Category: #{validation_result.claim.category}")
      Mix.shell().info("     Claimed By: #{validation_result.claim.claimed_by}")
      Mix.shell().info("     Priority: #{validation_result.claim.priority}")
      Mix.shell().info("     Text: #{validation_result.claim.claim_text}")
    end

    if validation_result.supporting_evidence != [] do
      Mix.shell().info("")
      Mix.shell().info("   📊 SUPPORTING EVIDENCE:")

      Enum.each(validation_result.supporting_evidence, fn evidence ->
        Mix.shell().info("     • #{evidence.evidence_id} (#{evidence.evidence_type})")
        Mix.shell().info("       Source: #{evidence.source_system}")
        Mix.shell().info("       Confidence: #{Float.round(evidence.confidence_level * 100, 1)}%")
      end)
    end

    if Map.has_key?(validation_result, :evidence_validations) and validation_result.evidence_validations != [] do
      Mix.shell().info("")
      Mix.shell().info("   🔍 EVIDENCE VALIDATION RESULTS:")

      Enum.each(validation_result.evidence_validations, fn ev_validation ->
        validation_symbol = if ev_validation.evidence_valid, do: "✅", else: "❌"
        Mix.shell().info("     #{validation_symbol} #{ev_validation.evidence_id}")
        Mix.shell().info("        Score: #{Float.round(ev_validation.validation_score * 100, 1)}%")

        if Map.has_key?(ev_validation, :validation_issues) and ev_validation.validation_issues != [] do
          Enum.each(ev_validation.validation_issues, fn issue ->
            Mix.shell().info("        Issue: #{issue}")
          end)
        end
      end)
    end

    if validation_result.evidence_gaps != [] do
      Mix.shell().info("")
      Mix.shell().info("   ⚠️  EVIDENCE GAPS:")

      Enum.each(validation_result.evidence_gaps, fn gap ->
        Mix.shell().info("     • #{gap}")
      end)
    end
  end

  defp show_certification_status(status) do
    level_symbol =
      case status.compliance_level do
        :certified -> "🏆"
        :provisional -> "🏅"
        :non_compliant -> "❌"
        :unknown -> "❓"
      end

    eligible_symbol = if status.certification_eligible, do: "✅", else: "❌"

    Mix.shell().info("   #{level_symbol} Compliance Level: #{String.upcase(to_string(status.compliance_level))}")
    Mix.shell().info("   Overall Compliance Score: #{Float.round(status.overall_compliance_score * 100, 1)}%")
    Mix.shell().info("   Total Claims: #{status.total_claims}")
    Mix.shell().info("   Verified Claims: #{status.verified_claims}")

    Mix.shell().info(
      "   #{eligible_symbol} Certification Eligible: #{if(status.certification_eligible, do: "YES", else: "NO")}"
    )

    if status.certification_count > 0 do
      Mix.shell().info("   Certification Count: #{status.certification_count}")
      Mix.shell().info("   Last Certification: #{format_datetime(status.last_certification)}")
    else
      Mix.shell().info("   📝 No certifications completed yet")
    end
  end

  defp show_certification_report(report) do
    if Map.has_key?(report, :error) do
      Mix.shell().error("   ❌ #{report.error}")

      if Map.has_key?(report, :recommendation) do
        Mix.shell().info("   💡 #{report.recommendation}")
      end
    else
      show_certification_report_details(report)
    end
  end

  defp show_certification_report_details(report) do
    # Certification Summary
    Mix.shell().info("   📊 CERTIFICATION SUMMARY")
    summary = report.certification_summary

    level_symbol =
      case summary.compliance_level do
        :certified -> "🏆"
        :provisional -> "🏅"
        :non_compliant -> "❌"
        :unknown -> "❓"
      end

    Mix.shell().info("     #{level_symbol} Compliance Level: #{String.upcase(to_string(summary.compliance_level))}")
    Mix.shell().info("     Overall Score: #{summary.overall_compliance_score}%")
    Mix.shell().info("     Certification Eligible: #{if(summary.certification_eligible, do: "YES", else: "NO")}")
    Mix.shell().info("")

    # Claim Analysis
    Mix.shell().info("   📋 CLAIM ANALYSIS")
    claim_analysis = report.claim_analysis
    Mix.shell().info("     Total Claims: #{claim_analysis.total_claims}")

    Mix.shell().info(
      "     Verified Claims: #{claim_analysis.verified_claims} (#{claim_analysis.verification_percentage}%)"
    )

    Mix.shell().info("     Unsubstantiated Claims: #{claim_analysis.unsubstantiated_claims}")
    Mix.shell().info("     Evidence Ratio: #{claim_analysis.evidence_ratio}%")
    Mix.shell().info("")

    # Integration Status
    Mix.shell().info("   🔗 INTEGRATION STATUS")
    integration = report.integration_status
    integration_symbol = if integration.integration_compliant, do: "✅", else: "❌"

    Mix.shell().info(
      "     #{integration_symbol} Integration Compliant: #{if(integration.integration_compliant, do: "YES", else: "NO")}"
    )

    Mix.shell().info("     Integration Score: #{integration.integration_score}%")

    if integration.critical_issues != [] do
      Mix.shell().info("     Critical Issues: #{length(integration.critical_issues)}")

      Enum.each(integration.critical_issues, fn issue ->
        Mix.shell().info("       • #{issue}")
      end)
    end

    Mix.shell().info("")

    # Evidence Assessment
    Mix.shell().info("   📊 EVIDENCE ASSESSMENT")
    evidence = report.evidence_assessment
    Mix.shell().info("     Overall Evidence Quality: #{evidence.overall_evidence_quality}%")
    Mix.shell().info("     Total Evidence Sources: #{evidence.total_evidence_sources}")
    Mix.shell().info("     High Quality Sources: #{evidence.high_quality_sources}")
    Mix.shell().info("")

    # Recommendations
    if report.certification_recommendations != [] do
      Mix.shell().info("   💡 CERTIFICATION RECOMMENDATIONS")

      Enum.with_index(report.certification_recommendations, 1)
      |> Enum.each(fn {recommendation, index} ->
        Mix.shell().info("     #{index}. #{recommendation}")
      end)

      Mix.shell().info("")
    end

    # Detailed Claim Validations (top issues)
    if report.detailed_claim_validations != [] do
      problematic_claims =
        Enum.filter(report.detailed_claim_validations, fn validation ->
          validation.claim_status != :verified
        end)

      if problematic_claims != [] do
        Mix.shell().info("   ⚠️  CLAIMS REQUIRING ATTENTION")
        # Show top 5 issues
        Enum.take(problematic_claims, 5)
        |> Enum.each(fn validation ->
          status_symbol =
            case validation.claim_status do
              :partial -> "⚠️"
              :unsubstantiated -> "❌"
              :contradicted -> "🚫"
              _ -> "❓"
            end

          Mix.shell().info("     #{status_symbol} #{validation.claim_id}")
          Mix.shell().info("        Status: #{String.upcase(to_string(validation.claim_status))}")
          Mix.shell().info("        Evidence: #{validation.evidence_ratio}%")

          if validation.evidence_gaps != [] do
            Mix.shell().info("        Top Gap: #{hd(validation.evidence_gaps)}")
          end
        end)

        if length(problematic_claims) > 5 do
          Mix.shell().info("     ... and #{length(problematic_claims) - 5} more issues")
        end
      end
    end
  end

  defp show_complete_certification_results(results, verbose) do
    # Overall Certification Status
    show_overall_certification_status(results)
    Mix.shell().info("")

    # Compliance Metrics Summary
    Mix.shell().info("📊 COMPLIANCE METRICS")
    show_compliance_metrics(results.compliance_metrics)
    Mix.shell().info("")

    # Certification Assessment
    Mix.shell().info("🎯 CERTIFICATION ASSESSMENT")
    show_certification_assessment(results.certification_assessment)
    Mix.shell().info("")

    # Integration Compliance
    Mix.shell().info("🔗 INTEGRATION COMPLIANCE")
    show_integration_compliance(results.integration_compliance)
    Mix.shell().info("")

    # Evidence Quality
    Mix.shell().info("📊 EVIDENCE QUALITY")
    show_evidence_quality(results.evidence_quality)
    Mix.shell().info("")

    # Recommendations
    if results.certification_recommendations != [] do
      Mix.shell().info("💡 CERTIFICATION RECOMMENDATIONS")
      show_certification_recommendations(results.certification_recommendations)
      Mix.shell().info("")
    end

    # Detailed Information (if verbose)
    if verbose do
      show_detailed_certification_information(results)
    end
  end

  defp show_overall_certification_status(results) do
    level_symbol =
      case results.compliance_level do
        :certified -> "🏆"
        :provisional -> "🏅"
        :non_compliant -> "❌"
        :unknown -> "❓"
      end

    Mix.shell().info("🎯 OVERALL CERTIFICATION STATUS")
    Mix.shell().info("   #{level_symbol} Compliance Level: #{String.upcase(to_string(results.compliance_level))}")
    Mix.shell().info("   Overall Compliance Score: #{Float.round(results.overall_compliance_score * 100, 1)}%")
    Mix.shell().info("   Total Claims: #{results.total_claims}")

    Mix.shell().info(
      "   Verified Claims: #{results.verified_claims} (#{Float.round(results.verified_claims / results.total_claims * 100, 1)}%)"
    )

    eligible_symbol = if results.certification_assessment.certification_eligible, do: "✅", else: "❌"

    Mix.shell().info(
      "   #{eligible_symbol} Certification Eligible: #{if(results.certification_assessment.certification_eligible, do: "YES", else: "NO")}"
    )
  end

  defp show_compliance_metrics(metrics) do
    Mix.shell().info("   Total Claims: #{metrics.total_claims}")
    Mix.shell().info("   🟢 Verified: #{metrics.verified_claims}")
    Mix.shell().info("   🟡 Partial: #{metrics.partial_claims}")
    Mix.shell().info("   🔴 Unsubstantiated: #{metrics.unsubstantiated_claims}")
    Mix.shell().info("   🚫 Contradicted: #{metrics.contradicted_claims}")
    Mix.shell().info("   Evidence Ratio: #{Float.round(metrics.overall_evidence_ratio * 100, 1)}%")
    Mix.shell().info("   Verification Percentage: #{Float.round(metrics.verification_percentage, 1)}%")
    Mix.shell().info("   Compliance Score: #{Float.round(metrics.compliance_score * 100, 1)}%")
  end

  defp show_certification_assessment(assessment) do
    eligible_symbol = if assessment.certification_eligible, do: "✅", else: "❌"

    Mix.shell().info(
      "   #{eligible_symbol} Certification Eligible: #{if(assessment.certification_eligible, do: "YES", else: "NO")}"
    )

    Mix.shell().info("")
    Mix.shell().info("   📋 ELIGIBILITY CRITERIA:")
    criteria = assessment.eligibility_criteria
    current = assessment.current_metrics

    # Compliance Score Criterion
    compliance_symbol = if current.compliance_score >= criteria.minimum_compliance_score, do: "✅", else: "❌"

    Mix.shell().info(
      "     #{compliance_symbol} Compliance Score: #{Float.round(current.compliance_score * 100, 1)}% (min: #{Float.round(criteria.minimum_compliance_score * 100, 1)}%)"
    )

    # Evidence Ratio Criterion
    evidence_symbol = if current.evidence_ratio >= criteria.minimum_evidence_ratio, do: "✅", else: "❌"

    Mix.shell().info(
      "     #{evidence_symbol} Evidence Ratio: #{Float.round(current.evidence_ratio * 100, 1)}% (min: #{Float.round(criteria.minimum_evidence_ratio * 100, 1)}%)"
    )

    # Unsubstantiated Ratio Criterion
    unsubstantiated_symbol =
      if current.unsubstantiated_ratio <= criteria.maximum_unsubstantiated_ratio, do: "✅", else: "❌"

    Mix.shell().info(
      "     #{unsubstantiated_symbol} Unsubstantiated Ratio: #{Float.round(current.unsubstantiated_ratio * 100, 1)}% (max: #{Float.round(criteria.maximum_unsubstantiated_ratio * 100, 1)}%)"
    )

    if assessment.certification_gaps != [] do
      Mix.shell().info("")
      Mix.shell().info("   ⚠️  CERTIFICATION GAPS:")

      Enum.each(assessment.certification_gaps, fn gap ->
        Mix.shell().info("     • #{gap}")
      end)
    end
  end

  defp show_integration_compliance(integration) do
    compliant_symbol = if integration.integration_compliant, do: "✅", else: "❌"

    Mix.shell().info(
      "   #{compliant_symbol} Integration Compliant: #{if(integration.integration_compliant, do: "YES", else: "NO")}"
    )

    Mix.shell().info("   Integration Score: #{Float.round(integration.integration_score * 100, 1)}%")

    if Map.has_key?(integration, :system_integration_evidence) do
      evidence = integration.system_integration_evidence
      Mix.shell().info("")
      Mix.shell().info("   📊 INTEGRATION EVIDENCE:")
      Mix.shell().info("     Systems Validated: #{evidence.systems_validated}")
      Mix.shell().info("     Integrations Validated: #{evidence.integrations_validated}")
      Mix.shell().info("     Dependencies Validated: #{evidence.dependencies_validated}")
      Mix.shell().info("     Evidence Sources Validated: #{evidence.evidence_sources_validated}")
    end

    if integration.critical_issues != [] do
      Mix.shell().info("")
      Mix.shell().info("   🚨 CRITICAL INTEGRATION ISSUES:")

      Enum.each(integration.critical_issues, fn issue ->
        Mix.shell().info("     • #{issue}")
      end)
    end
  end

  defp show_evidence_quality(evidence_quality) do
    Mix.shell().info("   Overall Evidence Quality: #{Float.round(evidence_quality.overall_evidence_quality * 100, 1)}%")
    Mix.shell().info("   Total Evidence Sources: #{evidence_quality.total_evidence_sources}")
    Mix.shell().info("   High Quality Sources: #{evidence_quality.high_quality_sources}")

    if evidence_quality.evidence_type_assessments != [] do
      Mix.shell().info("")
      Mix.shell().info("   📊 EVIDENCE TYPE BREAKDOWN:")

      Enum.each(evidence_quality.evidence_type_assessments, fn assessment ->
        quality_symbol = if assessment.quality_score > 0.8, do: "🟢", else: "🟡"
        Mix.shell().info("     #{quality_symbol} #{String.upcase(to_string(assessment.evidence_type))}")
        Mix.shell().info("        Count: #{assessment.evidence_count}")
        Mix.shell().info("        Avg Confidence: #{Float.round(assessment.average_confidence * 100, 1)}%")
        Mix.shell().info("        Quality Score: #{Float.round(assessment.quality_score * 100, 1)}%")
      end)
    end
  end

  defp show_certification_recommendations(recommendations) do
    Enum.with_index(recommendations, 1)
    |> Enum.each(fn {recommendation, index} ->
      Mix.shell().info("   #{index}. #{recommendation}")
    end)
  end

  defp show_detailed_certification_information(results) do
    Mix.shell().info("📋 DETAILED CERTIFICATION INFORMATION")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    # Show problematic claims
    problematic_claims =
      Enum.filter(results.claim_validations, fn validation ->
        validation.claim_status != :verified
      end)

    if problematic_claims != [] do
      Mix.shell().info("   ⚠️  CLAIMS REQUIRING ATTENTION (#{length(problematic_claims)}):")

      Enum.each(problematic_claims, fn validation ->
        status_symbol =
          case validation.claim_status do
            :partial -> "⚠️"
            :unsubstantiated -> "❌"
            :contradicted -> "🚫"
            _ -> "❓"
          end

        Mix.shell().info("     #{status_symbol} #{validation.claim_id}")
        Mix.shell().info("        Category: #{validation.claim.category}")
        Mix.shell().info("        Status: #{String.upcase(to_string(validation.claim_status))}")
        Mix.shell().info("        Evidence Ratio: #{Float.round(validation.evidence_ratio * 100, 1)}%")
        Mix.shell().info("        Supporting Evidence: #{length(validation.supporting_evidence)}")

        if validation.evidence_gaps != [] do
          Mix.shell().info("        Top Gaps: #{Enum.take(validation.evidence_gaps, 2) |> Enum.join(", ")}")
        end

        Mix.shell().info("")
      end)
    end

    # Show successful claims summary
    verified_claims =
      Enum.filter(results.claim_validations, fn validation ->
        validation.claim_status == :verified
      end)

    if verified_claims != [] do
      Mix.shell().info("   ✅ VERIFIED CLAIMS (#{length(verified_claims)}):")

      Enum.each(verified_claims, fn validation ->
        Mix.shell().info("     • #{validation.claim_id} (#{Float.round(validation.evidence_ratio * 100, 1)}% evidence)")
      end)

      Mix.shell().info("")
    end
  end

  defp format_datetime(nil), do: "Never"

  defp format_datetime(%DateTime{} = dt) do
    DateTime.to_iso8601(dt) |> String.slice(0, 19) |> String.replace("T", " ")
  end

  defp format_datetime(_), do: "Invalid"
end
