defmodule PrismaticCore.ArcherSupreme.CliBridgeTest do
  use ExUnit.Case, async: false

  alias PrismaticCore.ArcherSupreme.CliBridge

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

    test "falls back to strategic for invalid type" do
      # The safe_cli_command_atom with default returns :strategic for unknown types
      # This ensures the system is resilient to invalid input
      args = ["log", "unknown", "title=Test", "summary=Test", "actions=[Action1]"]
      output = capture_io(fn -> CliBridge.main(args) end)
      # Should fall back to strategic and succeed (safe default behavior)
      assert output =~ "Report logged and updated successfully."
      assert File.exists?(@strategic_report)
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
    # Private functions are tested indirectly through the public main/1 interface
    # These tests verify behavior through the CLI interface

    test "parse_type handles valid types via main/1" do
      # Test strategic type parsing
      output = capture_io(fn -> CliBridge.main(["report-path", "strategic"]) end)
      assert output =~ "strategic_report.md"

      # Test operational type parsing
      output = capture_io(fn -> CliBridge.main(["report-path", "operational"]) end)
      assert output =~ "operational_report.md"

      # Test health_compliance type parsing
      output = capture_io(fn -> CliBridge.main(["report-path", "health_compliance"]) end)
      assert output =~ "health_compliance_report.md"
    end

    test "parse_params handles key=val pairs via log command" do
      args = [
        "log", "strategic",
        "title=ParseTest",
        "summary=ParseSummary",
        "actions=[ParseAction1,ParseAction2]"
      ]

      output = capture_io(fn -> CliBridge.main(args) end)
      assert output =~ "Report logged and updated successfully."

      # Verify the params were parsed correctly by checking the report content
      {:ok, content} = File.read(@strategic_report)
      assert content =~ "ParseTest"
      assert content =~ "ParseSummary"
      assert content =~ "- ParseAction1"
      assert content =~ "- ParseAction2"
    end

    test "parse_value handles list syntax via log command" do
      args = [
        "log", "strategic",
        "title=ListTest",
        "summary=ListSummary",
        "actions=[Item1,Item2,Item3]"
      ]

      output = capture_io(fn -> CliBridge.main(args) end)
      assert output =~ "Report logged and updated successfully."

      {:ok, content} = File.read(@strategic_report)
      assert content =~ "- Item1"
      assert content =~ "- Item2"
      assert content =~ "- Item3"
    end
  end

  defp capture_io(fun) do
    ExUnit.CaptureIO.capture_io(fun)
  end
end
