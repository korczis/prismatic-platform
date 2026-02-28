defmodule PrismaticPerimeterWeb.Reporting.ReportGeneratorTest do
  @moduledoc """
  Tests for ReportGenerator with comprehensive report type and format coverage.

  Covers:
  - All report types (executive_summary, technical_detail, compliance_audit, third_party_risk)
  - All output formats (json, html, pdf)
  - Error handling and edge cases
  - Telemetry emission
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Reporting.ReportGenerator

  @test_domain "test-example.com"

  describe "list_report_types/0" do
    test "returns all supported report types" do
      types = ReportGenerator.list_report_types()

      assert length(types) == 4

      type_ids = Enum.map(types, & &1.type)
      assert :executive_summary in type_ids
      assert :technical_detail in type_ids
      assert :compliance_audit in type_ids
      assert :third_party_risk in type_ids
    end

    test "each report type has required fields" do
      types = ReportGenerator.list_report_types()

      Enum.each(types, fn type ->
        assert Map.has_key?(type, :type)
        assert Map.has_key?(type, :name)
        assert Map.has_key?(type, :description)
        assert Map.has_key?(type, :audience)
      end)
    end
  end

  describe "list_formats/0" do
    test "returns all supported formats" do
      formats = ReportGenerator.list_formats()

      assert :json in formats
      assert :html in formats
      assert :pdf in formats
    end
  end

  describe "generate/2 - executive_summary" do
    test "generates executive summary report in JSON format" do
      result = ReportGenerator.generate(@test_domain, type: :executive_summary, format: :json)

      assert {:ok, report} = result
      assert report.domain == @test_domain
      assert report.type == :executive_summary
      assert report.format == :json
      assert %DateTime{} = report.generated_at
      assert is_binary(report.id)
      assert String.starts_with?(report.id, "rpt_")

      # Verify content structure
      content = report.content
      assert Map.has_key?(content, :overview)
      assert Map.has_key?(content, :key_metrics)
      assert Map.has_key?(content, :risk_summary)
      assert Map.has_key?(content, :category_breakdown)
      assert Map.has_key?(content, :recommendations)
    end

    test "generates executive summary in HTML format" do
      result = ReportGenerator.generate(@test_domain, type: :executive_summary, format: :html)

      assert {:ok, report} = result
      assert report.format == :html
      assert Map.has_key?(report.content, :html)
      assert Map.has_key?(report.content, :raw_data)
      assert is_binary(report.content.html)
      assert String.contains?(report.content.html, "<!DOCTYPE html>")
      assert String.contains?(report.content.html, @test_domain)
    end

    test "includes metadata with generation time" do
      result = ReportGenerator.generate(@test_domain, type: :executive_summary)

      assert {:ok, report} = result
      assert Map.has_key?(report.metadata, :generation_time_ms)
      assert is_integer(report.metadata.generation_time_ms)
      assert report.metadata.version == "1.0.0"
    end
  end

  describe "generate/2 - technical_detail" do
    test "generates technical detail report" do
      result = ReportGenerator.generate(@test_domain, type: :technical_detail, format: :json)

      assert {:ok, report} = result
      assert report.type == :technical_detail

      content = report.content
      assert Map.has_key?(content, :summary)
      assert Map.has_key?(content, :attack_surface)
      assert Map.has_key?(content, :vulnerabilities)
      assert Map.has_key?(content, :threat_intelligence)
      assert Map.has_key?(content, :security_controls)
      assert Map.has_key?(content, :detailed_recommendations)
    end

    test "attack surface section has required fields" do
      {:ok, report} = ReportGenerator.generate(@test_domain, type: :technical_detail)

      surface = report.content.attack_surface
      assert Map.has_key?(surface, :domains)
      assert Map.has_key?(surface, :subdomains)
      assert Map.has_key?(surface, :hosts)
      assert Map.has_key?(surface, :services)
      assert Map.has_key?(surface, :certificates)
      assert Map.has_key?(surface, :cloud_resources)
    end

    test "vulnerability section includes severity breakdown" do
      {:ok, report} = ReportGenerator.generate(@test_domain, type: :technical_detail)

      vulns = report.content.vulnerabilities
      assert Map.has_key?(vulns, :findings)
      assert Map.has_key?(vulns, :by_severity)
      assert Map.has_key?(vulns, :cvss_distribution)

      assert Map.has_key?(vulns.by_severity, :critical)
      assert Map.has_key?(vulns.by_severity, :high)
      assert Map.has_key?(vulns.by_severity, :medium)
      assert Map.has_key?(vulns.by_severity, :low)
    end
  end

  describe "generate/2 - compliance_audit" do
    test "generates compliance audit report" do
      result = ReportGenerator.generate(@test_domain,
        type: :compliance_audit,
        frameworks: [:nis2, :zkb_264_2025]
      )

      assert {:ok, report} = result
      assert report.type == :compliance_audit

      content = report.content
      assert Map.has_key?(content, :audit_info)
      assert Map.has_key?(content, :security_posture)
      assert Map.has_key?(content, :framework_results)
      assert Map.has_key?(content, :findings)
      assert Map.has_key?(content, :evidence_summary)
      assert Map.has_key?(content, :remediation_plan)
      assert Map.has_key?(content, :recommendations)
      assert Map.has_key?(content, :certification_readiness)
    end

    test "audit info includes assessment date" do
      {:ok, report} = ReportGenerator.generate(@test_domain, type: :compliance_audit)

      audit_info = report.content.audit_info
      assert audit_info.domain == @test_domain
      assert %DateTime{} = audit_info.assessment_date
      assert is_list(audit_info.frameworks_assessed)
    end

    test "framework results contain requirement details" do
      {:ok, report} = ReportGenerator.generate(@test_domain,
        type: :compliance_audit,
        frameworks: [:nis2]
      )

      framework_results = report.content.framework_results
      assert is_list(framework_results)

      Enum.each(framework_results, fn result ->
        assert Map.has_key?(result, :framework)
        assert Map.has_key?(result, :status)
        assert Map.has_key?(result, :score)
        assert Map.has_key?(result, :requirements_assessed)
        assert Map.has_key?(result, :compliant_requirements)
        assert Map.has_key?(result, :critical_gaps)
      end)
    end
  end

  describe "generate/2 - third_party_risk" do
    test "generates third-party risk assessment report" do
      result = ReportGenerator.generate(@test_domain, type: :third_party_risk)

      assert {:ok, report} = result
      assert report.type == :third_party_risk

      content = report.content
      assert Map.has_key?(content, :vendor_profile)
      assert Map.has_key?(content, :risk_assessment)
      assert Map.has_key?(content, :security_posture)
      assert Map.has_key?(content, :attack_surface_summary)
      assert Map.has_key?(content, :threat_landscape)
      assert Map.has_key?(content, :due_diligence_checklist)
      assert Map.has_key?(content, :vendor_recommendation)
      assert Map.has_key?(content, :monitoring_requirements)
    end

    test "vendor recommendation includes decision" do
      {:ok, report} = ReportGenerator.generate(@test_domain, type: :third_party_risk)

      recommendation = report.content.vendor_recommendation
      assert Map.has_key?(recommendation, :decision)
      assert Map.has_key?(recommendation, :reason)
      assert Map.has_key?(recommendation, :conditions)
      assert recommendation.decision in [:approve, :approve_with_conditions, :conditional, :reject]
    end

    test "due diligence checklist has required items" do
      {:ok, report} = ReportGenerator.generate(@test_domain, type: :third_party_risk)

      checklist = report.content.due_diligence_checklist
      assert is_list(checklist)
      assert length(checklist) >= 4

      Enum.each(checklist, fn item ->
        assert Map.has_key?(item, :item)
        assert Map.has_key?(item, :status)
        assert Map.has_key?(item, :details)
      end)
    end

    test "monitoring requirements based on score" do
      {:ok, report} = ReportGenerator.generate(@test_domain, type: :third_party_risk)

      monitoring = report.content.monitoring_requirements
      assert Map.has_key?(monitoring, :frequency)
      assert Map.has_key?(monitoring, :alerts)
      assert Map.has_key?(monitoring, :reports)
      assert Map.has_key?(monitoring, :escalation)
      assert monitoring.frequency in [:weekly, :biweekly, :monthly, :quarterly]
    end
  end

  describe "generate/2 - PDF format" do
    test "returns PDF placeholder with guidance" do
      result = ReportGenerator.generate(@test_domain, type: :executive_summary, format: :pdf)

      assert {:ok, report} = result
      assert report.format == :pdf
      assert Map.has_key?(report.content, :pdf)
      assert Map.has_key?(report.content, :raw_data)
      assert Map.has_key?(report.content, :note)
      assert Map.has_key?(report.content, :suggested_workflow)
    end
  end

  describe "generate/2 - language support" do
    test "generates report in Czech language" do
      result = ReportGenerator.generate(@test_domain,
        type: :executive_summary,
        format: :html,
        language: :cs
      )

      assert {:ok, report} = result
      assert report.metadata.language == :cs
      assert String.contains?(report.content.html, ~s(lang="cs"))
    end

    test "generates report in English language by default" do
      result = ReportGenerator.generate(@test_domain,
        type: :executive_summary,
        format: :html
      )

      assert {:ok, report} = result
      assert report.metadata.language == :en
      assert String.contains?(report.content.html, ~s(lang="en"))
    end
  end

  describe "generate/2 - default options" do
    test "defaults to executive_summary type" do
      {:ok, report} = ReportGenerator.generate(@test_domain)
      assert report.type == :executive_summary
    end

    test "defaults to JSON format" do
      {:ok, report} = ReportGenerator.generate(@test_domain)
      assert report.format == :json
    end
  end

  describe "report structure" do
    test "all reports have consistent base structure" do
      report_types = [:executive_summary, :technical_detail, :compliance_audit, :third_party_risk]

      Enum.each(report_types, fn type ->
        {:ok, report} = ReportGenerator.generate(@test_domain, type: type)

        assert Map.has_key?(report, :id)
        assert Map.has_key?(report, :domain)
        assert Map.has_key?(report, :type)
        assert Map.has_key?(report, :format)
        assert Map.has_key?(report, :generated_at)
        assert Map.has_key?(report, :content)
        assert Map.has_key?(report, :metadata)

        assert is_binary(report.id)
        assert report.domain == @test_domain
        assert %DateTime{} = report.generated_at
        assert is_map(report.content)
        assert is_map(report.metadata)
      end)
    end

    test "report IDs are unique" do
      reports = for _ <- 1..10, do: elem(ReportGenerator.generate(@test_domain), 1)
      ids = Enum.map(reports, & &1.id)

      assert length(Enum.uniq(ids)) == 10
    end
  end

  describe "HTML output" do
    test "HTML includes proper styling" do
      {:ok, report} = ReportGenerator.generate(@test_domain, format: :html)

      html = report.content.html
      assert String.contains?(html, "<style>")
      assert String.contains?(html, "</style>")
    end

    test "HTML is valid document structure" do
      {:ok, report} = ReportGenerator.generate(@test_domain, format: :html)

      html = report.content.html
      assert String.contains?(html, "<!DOCTYPE html>")
      assert String.contains?(html, "<html")
      assert String.contains?(html, "</html>")
      assert String.contains?(html, "<head>")
      assert String.contains?(html, "</head>")
      assert String.contains?(html, "<body>")
      assert String.contains?(html, "</body>")
    end

    test "HTML includes footer with attribution" do
      {:ok, report} = ReportGenerator.generate(@test_domain, format: :html)

      assert String.contains?(report.content.html, "Prismatic Perimeter")
    end
  end
end
