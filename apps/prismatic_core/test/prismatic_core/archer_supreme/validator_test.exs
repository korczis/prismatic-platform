defmodule PrismaticCore.ArcherSupreme.ValidatorTest do
  use ExUnit.Case, async: false

  alias PrismaticCore.ArcherSupreme.{ReportLogger, Validator}

  @report_dir Path.expand("../../../../../reports/archer_supreme", __DIR__)
  @strategic_report Path.join(@report_dir, "strategic_report.md")
  @operational_report Path.join(@report_dir, "operational_report.md")
  @health_compliance_report Path.join(@report_dir, "health_compliance_report.md")

  setup do
    File.rm_rf!(@report_dir)
    File.mkdir_p!(@report_dir)
    :ok
  end

  describe "validate/1" do
    test "returns :ok for valid strategic report" do
      params = %{title: "Mission", summary: "Done", actions: ["A"]}
      :ok = ReportLogger.log_action(:strategic, params)
      assert :ok = Validator.validate(:strategic)
    end

    test "returns error if file does not exist" do
      assert {:error, _} = Validator.validate(:strategic)
    end

    test "returns error for invalid markdown content (strategic)" do
      File.write!(@strategic_report, "INVALID CONTENT")
      assert {:error, :invalid_strategic_report_markdown} = Validator.validate(:strategic)
    end

    test "returns :ok for valid operational report" do
      params = %{title: "Ops", incidents: ["B"], status: "Stable"}
      :ok = ReportLogger.log_action(:operational, params)
      assert :ok = Validator.validate(:operational)
    end

    test "returns error for invalid markdown content (operational)" do
      File.write!(@operational_report, "BAD")
      assert {:error, :invalid_operational_report_markdown} = Validator.validate(:operational)
    end

    test "returns :ok for valid health compliance report" do
      params = %{title: "Audit", compliance: "Full", notes: ["Checked"]}
      :ok = ReportLogger.log_action(:health_compliance, params)
      assert :ok = Validator.validate(:health_compliance)
    end

    test "returns error for invalid markdown content (health_compliance)" do
      File.write!(@health_compliance_report, "NOPE")
      assert {:error, :invalid_health_compliance_report_markdown} = Validator.validate(:health_compliance)
    end
  end
end
