defmodule PrismaticCore.ArcherSupreme.CliBridgeTest do
  use ExUnit.Case, async: false

  alias PrismaticCore.ArcherSupreme.CliBridge
  alias PrismaticCore.ArcherSupreme.ReportLogger

  @report_dir Path.expand("../../../../../reports/archer_supreme", __DIR__)
  @strategic_report Path.join(@report_dir, "strategic_report.md")
  @operational_report Path.join(@report_dir, "operational_report.md")
  @health_compliance_report Path.join(@report_dir, "health_compliance_report.md")

  setup do
    File.rm_rf!(@report_dir)
    :ok
  end

  describe "main/1 CLI argument handling" do
    test "logs a strategic report via CLI" do
      args = [
        "log", "strategic",
        "title=CLI Strategic",
        "summary=CLI Summary",
        "actions=[Action1,Action2]"
      ]
      assert capture_io(fn -> CliBridge.main(args) end) =~ "Report logged and updated successfully."
      assert File.exists?(@strategic_report)
      {:ok, content} = File.read(@strategic_report)
      assert content =~ "CLI Strategic"
      assert content =~ "- Action1"
      assert content =~ "- Action2"
    end

    test "logs an operational report via CLI" do
      args = [
        "log", "operational",
        "title=CLI Ops",
        "incidents=[Incident1,Incident2]",
        "status=Up"
      ]
      assert capture_io(fn -> CliBridge.main(args) end) =~ "Report logged and updated successfully."
      assert File.exists?(@operational_report)
      {:ok, content} = File.read(@operational_report)
      assert content =~ "CLI Ops"
      assert content =~ "- Incident1"
      assert content =~ "- Incident2"
    end

    test "logs a health compliance report via CLI" do
      args = [
        "log", "health_compliance",
        "title=CLI Health",
        "compliance=Partial",
        "notes=[Note1,Note2]"
      ]
      assert capture_io(fn -> CliBridge.main(args) end) =~ "Report logged and updated successfully."
      assert File.exists?(@health_compliance_report)
      {:ok, content} = File.read(@health_compliance_report)
      assert content =~ "CLI Health"
      assert content =~ "- Note1"
      assert content =~ "- Note2"
    end

    test "returns error for invalid type" do
      args = ["log", "unknown", "foo=bar"]
      assert capture_io(fn -> CliBridge.main(args) end) =~ "Error: :invalid_report_type"
    end

    test "prints usage for invalid args" do
      assert capture_io(fn -> CliBridge.main(["foo"]) end) =~ "Usage:"
    end

    test "prints report path for each type" do
      assert capture_io(fn -> CliBridge.main(["report-path", "strategic"]) end) =~ @strategic_report
      assert capture_io(fn -> CliBridge.main(["report-path", "operational"]) end) =~ @operational_report
      assert capture_io(fn -> CliBridge.main(["report-path", "health_compliance"]) end) =~ @health_compliance_report
    end
  end

  describe "parse_type/1 and parse_params/1" do
    test "parse_type returns correct atoms" do
      assert CliBridge.send(:parse_type, ["strategic"]) == :strategic
      assert CliBridge.send(:parse_type, ["operational"]) == :operational
      assert CliBridge.send(:parse_type, ["health_compliance"]) == :health_compliance
      assert CliBridge.send(:parse_type, ["custom"]) == :custom
    end

    test "parse_params parses key=val and lists" do
      params = ["title=Test", "actions=[A,B,C]", "summary=Sum"]
      result = CliBridge.send(:parse_params, [params])
      assert result["title"] == "Test"
      assert result["summary"] == "Sum"
      assert result["actions"] == ["A", "B", "C"]
    end

    test "parse_value parses lists and strings" do
      assert CliBridge.send(:parse_value, ["[A,B]"]) == ["A", "B"]
      assert CliBridge.send(:parse_value, ["foo"]) == "foo"
    end
  end

  defp capture_io(fun) do
    ExUnit.CaptureIO.capture_io(fun)
  end
end
