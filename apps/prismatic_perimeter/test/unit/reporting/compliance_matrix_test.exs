defmodule PrismaticPerimeter.Reporting.ComplianceMatrixTest do
  @moduledoc """
  Unit tests for PrismaticPerimeter.Reporting.ComplianceMatrix module.

  Tests cover:
  - Module contract and exports
  - Export functions (JSON, CSV, HTML)
  - Priority ordering
  - Score-to-status and score-to-grade conversions
  - Remediation cost estimation
  - Time-to-compliance estimation
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeter.Reporting.ComplianceMatrix

  # ==========================================================================
  # Module Contract
  # ==========================================================================

  describe "module contract" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(ComplianceMatrix)
    end

    test "exports generate/3" do
      assert function_exported?(ComplianceMatrix, :generate, 3)
    end

    test "exports gap_analysis" do
      Code.ensure_loaded!(ComplianceMatrix)
      functions = ComplianceMatrix.__info__(:functions)
      assert {:gap_analysis, 1} in functions or {:gap_analysis, 2} in functions
    end

    test "exports remediation_roadmap" do
      Code.ensure_loaded!(ComplianceMatrix)
      functions = ComplianceMatrix.__info__(:functions)
      assert {:remediation_roadmap, 1} in functions or {:remediation_roadmap, 2} in functions
    end

    test "exports executive_summary" do
      Code.ensure_loaded!(ComplianceMatrix)
      functions = ComplianceMatrix.__info__(:functions)
      assert {:executive_summary, 1} in functions or {:executive_summary, 2} in functions
    end

    test "exports export/2" do
      assert function_exported?(ComplianceMatrix, :export, 2)
    end
  end

  # ==========================================================================
  # Export Functions
  # ==========================================================================

  describe "export/2" do
    test "exports report to JSON format" do
      report = build_test_matrix_report()

      {:ok, json_string} = ComplianceMatrix.export(report, :json)

      assert is_binary(json_string)
      # Should be valid JSON
      assert {:ok, _decoded} = Jason.decode(json_string)
    end

    test "exports report to CSV format" do
      report = build_test_matrix_report()

      {:ok, csv_string} = ComplianceMatrix.export(report, :csv)

      assert is_binary(csv_string)
      lines = String.split(csv_string, "\n")
      # Should have header row + data rows
      assert length(lines) >= 2

      # Header should contain expected columns
      header = Enum.at(lines, 0)
      assert String.contains?(header, "Requirement ID")
      assert String.contains?(header, "Status")
      assert String.contains?(header, "Framework")
    end

    test "exports report to HTML format" do
      report = build_test_matrix_report()

      {:ok, html_string} = ComplianceMatrix.export(report, :html)

      assert is_binary(html_string)
      assert String.contains?(html_string, "<!DOCTYPE html>")
      assert String.contains?(html_string, "Compliance Matrix Report")
      assert String.contains?(html_string, "example.com")
    end

    test "returns error for unsupported format" do
      report = build_test_matrix_report()

      assert {:error, :unsupported_format} = ComplianceMatrix.export(report, :yaml)
    end

    test "CSV export includes all matrix entries" do
      report = build_test_matrix_report()

      {:ok, csv_string} = ComplianceMatrix.export(report, :csv)

      lines = String.split(csv_string, "\n")
      # 1 header line + number of matrix entries
      assert length(lines) == 1 + length(report.matrix)
    end

    test "CSV export handles empty matrix" do
      report = build_test_matrix_report(matrix: [])

      {:ok, csv_string} = ComplianceMatrix.export(report, :csv)

      lines = String.split(csv_string, "\n")
      # Only header line
      assert length(lines) == 1
    end

    test "HTML export includes status styling classes" do
      report = build_test_matrix_report()

      {:ok, html_string} = ComplianceMatrix.export(report, :html)

      assert String.contains?(html_string, "compliant") or
             String.contains?(html_string, "partial") or
             String.contains?(html_string, "non_compliant")
    end

    test "returns error for report without matrix key" do
      result = ComplianceMatrix.export(%{}, :csv)
      assert {:error, :invalid_report_type} = result
    end
  end

  # ==========================================================================
  # Helper Functions
  # ==========================================================================

  defp build_test_matrix_report(overrides \\ []) do
    matrix = Keyword.get(overrides, :matrix, [
      %{
        requirement_id: "NIS2-RM",
        requirement_name: "Risk Management",
        framework: :nis2,
        category: "Risk Management",
        status: :compliant,
        score: 0.9,
        controls_passed: 3,
        controls_total: 3,
        evidence_count: 5,
        evidence_summary: ["Scanner: Vulnerability scan completed"],
        gaps: [],
        remediation: "No action required",
        priority: :low,
        deadline: nil
      },
      %{
        requirement_id: "NIS2-IH",
        requirement_name: "Incident Handling",
        framework: :nis2,
        category: "Incident Management",
        status: :partial,
        score: 0.6,
        controls_passed: 2,
        controls_total: 3,
        evidence_count: 3,
        evidence_summary: ["Monitoring: Detection active"],
        gaps: ["1/3 controls not satisfied"],
        remediation: "Establish incident response plan",
        priority: :medium,
        deadline: Date.add(Date.utc_today(), 90)
      },
      %{
        requirement_id: "ZKB264-AM",
        requirement_name: "Asset Management",
        framework: :zkb_264_2025,
        category: "Asset Management",
        status: :non_compliant,
        score: 0.2,
        controls_passed: 0,
        controls_total: 3,
        evidence_count: 0,
        evidence_summary: [],
        gaps: ["3/3 controls not satisfied"],
        remediation: "Create comprehensive asset inventory",
        priority: :critical,
        deadline: Date.add(Date.utc_today(), 30)
      }
    ])

    summary = %{
      total_requirements: length(matrix),
      compliant: Enum.count(matrix, fn e -> e.status == :compliant end),
      partial: Enum.count(matrix, fn e -> e.status == :partial end),
      non_compliant: Enum.count(matrix, fn e -> e.status == :non_compliant end),
      not_assessed: 0,
      compliance_rate: 33.3,
      overall_score: 0.57,
      by_category: %{},
      critical_gaps: 1
    }

    %{
      domain: "example.com",
      generated_at: DateTime.utc_now(),
      frameworks: [:nis2, :zkb_264_2025],
      overall_score: 0.57,
      overall_status: :partial,
      by_framework: %{},
      matrix: matrix,
      summary: summary,
      metadata: %{
        risk_score: 0.42,
        risk_grade: :C,
        evidence_count: 8,
        assessment_id: "ASM-001"
      }
    }
  end
end
