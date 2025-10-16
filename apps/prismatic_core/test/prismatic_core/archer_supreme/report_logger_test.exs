defmodule PrismaticCore.ArcherSupreme.ReportLoggerTest do
  use ExUnit.Case, async: false

  alias PrismaticCore.ArcherSupreme.ReportLogger
  alias PrismaticCore.ArcherSupreme.ReportTypes

  @report_dir Path.expand("../../../../../reports/archer_supreme", __DIR__)
  @strategic_report Path.join(@report_dir, "strategic_report.md")
  @operational_report Path.join(@report_dir, "operational_report.md")
  @health_compliance_report Path.join(@report_dir, "health_compliance_report.md")

  setup do
    # Clean up any existing reports before each test
    File.rm_rf!(@report_dir)
    :ok
  end

  describe "log_action/2 and to_markdown/2" do
    test "logs and generates markdown for strategic report" do
      params = %{title: "Mission Alpha", summary: "Success", actions: ["Recon", "Extract"]}
      assert :ok = ReportLogger.log_action(:strategic, params)

      assert File.exists?(@strategic_report)
      {:ok, content} = File.read(@strategic_report)
      assert content =~ "# Strategic Report"
      assert content =~ "## Mission Alpha"
      assert content =~ "**Summary:** Success"
      assert content =~ "- Recon"
      assert content =~ "- Extract"

      # to_markdown direct
      {:ok, md} = ReportLogger.to_markdown(:strategic, params)
      assert md =~ "# Strategic Report"
      assert md =~ "## Mission Alpha"
    end

    test "logs and generates markdown for operational report" do
      params = %{title: "Ops Night", incidents: ["Breach", "Patch"], status: "Stable"}
      assert :ok = ReportLogger.log_action(:operational, params)

      assert File.exists?(@operational_report)
      {:ok, content} = File.read(@operational_report)
      assert content =~ "# Operational Report"
      assert content =~ "## Ops Night"
      assert content =~ "**Status:** Stable"
      assert content =~ "- Breach"
      assert content =~ "- Patch"

      {:ok, md} = ReportLogger.to_markdown(:operational, params)
      assert md =~ "# Operational Report"
      assert md =~ "## Ops Night"
    end

    test "logs and generates markdown for health compliance report" do
      params = %{title: "Audit Q4", compliance: "Full", notes: ["Checked", "Passed"]}
      assert :ok = ReportLogger.log_action(:health_compliance, params)

      assert File.exists?(@health_compliance_report)
      {:ok, content} = File.read(@health_compliance_report)
      assert content =~ "# Health Compliance Report"
      assert content =~ "## Audit Q4"
      assert content =~ "**Compliance:** Full"
      assert content =~ "- Checked"
      assert content =~ "- Passed"

      {:ok, md} = ReportLogger.to_markdown(:health_compliance, params)
      assert md =~ "# Health Compliance Report"
      assert md =~ "## Audit Q4"
    end

    test "returns error for invalid report type" do
      assert {:error, :invalid_report_type} = ReportLogger.log_action(:unknown, %{})
      assert {:error, :invalid_report_data} = ReportLogger.to_markdown(:strategic, %{})
    end

    test "returns error for invalid report data" do
      assert {:error, :invalid_report_data} = ReportLogger.to_markdown(:operational, %{foo: "bar"})
    end
  end

  describe "report_path/1" do
    test "returns correct report paths" do
      assert ReportLogger.report_path(:strategic) == @strategic_report
      assert ReportLogger.report_path(:operational) == @operational_report
      assert ReportLogger.report_path(:health_compliance) == @health_compliance_report
    end
  end
end
