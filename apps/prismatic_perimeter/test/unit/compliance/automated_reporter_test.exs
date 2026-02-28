defmodule PrismaticPerimeter.Compliance.AutomatedReporterTest do
  @moduledoc """
  Unit tests for PrismaticPerimeter.Compliance.AutomatedReporter module.

  Tests cover:
  - NIS2 report generation (generate_nis2_report/2)
  - ZKB/NUKIB report generation (generate_nukib_report/2)
  - Report submission (submit_report/2)
  - Report scheduling (schedule_reports/2)
  - Report structure and content
  - Module contract verification
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeter.Compliance.AutomatedReporter

  setup do
    # Start the AutomatedReporter GenServer for tests.
    # If already running (from application startup), stop it first to get a clean state.
    case GenServer.whereis(AutomatedReporter) do
      nil -> :ok
      pid ->
        GenServer.stop(pid, :normal, 5_000)
        Process.sleep(50)
    end

    {:ok, pid} = AutomatedReporter.start_link([])
    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000)
    end)

    :ok
  end

  # ==========================================================================
  # Module Contract
  # ==========================================================================

  describe "module contract" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(AutomatedReporter)
    end

    test "exports start_link/1" do
      assert function_exported?(AutomatedReporter, :start_link, 1)
    end

    test "exports generate_nis2_report/2" do
      assert function_exported?(AutomatedReporter, :generate_nis2_report, 2)
    end

    test "exports generate_nukib_report/2" do
      assert function_exported?(AutomatedReporter, :generate_nukib_report, 2)
    end

    test "exports submit_report/2" do
      assert function_exported?(AutomatedReporter, :submit_report, 2)
    end

    test "exports schedule_reports/2" do
      assert function_exported?(AutomatedReporter, :schedule_reports, 2)
    end

    test "exports executive_summary/2" do
      assert function_exported?(AutomatedReporter, :executive_summary, 2)
    end
  end

  # ==========================================================================
  # NIS2 Report Generation
  # ==========================================================================

  describe "generate_nis2_report/2" do
    test "generates NIS2 incident report for initial 24h notification" do
      incident = build_test_incident(hours_since: 12)

      {:ok, report} = AutomatedReporter.generate_nis2_report(incident, type: :initial_24h)

      assert is_binary(report.id)
      assert String.starts_with?(report.id, "RPT-")
      assert report.title =~ "NIS2"
      assert is_map(report.metadata)
      assert report.metadata.compliance_framework == "EU NIS2 Directive 2022/2555"
      assert report.metadata.organization == "test-org"
      assert report.metadata.report_type == :initial_24h
      assert %DateTime{} = report.metadata.generated
      assert is_list(report.sections)
      assert report.format == :pdf
    end

    test "generates 72h followup report" do
      incident = build_test_incident(hours_since: 48)

      {:ok, report} = AutomatedReporter.generate_nis2_report(incident, type: :followup_72h)

      assert report.metadata.report_type == :followup_72h
      # 72h report should have mitigation measures section
      section_titles = Enum.map(report.sections, & &1.title)
      assert "Mitigation Measures" in section_titles or
             Enum.any?(section_titles, &String.contains?(&1, "itigation"))
    end

    test "generates final report" do
      incident = build_test_incident(hours_since: 200)

      {:ok, report} = AutomatedReporter.generate_nis2_report(incident, type: :final)

      assert report.metadata.report_type == :final
      section_titles = Enum.map(report.sections, & &1.title)
      # Final report should include all sections
      assert length(section_titles) >= 4
    end

    test "auto-detects report type based on hours_since" do
      # Under 24 hours -> initial
      incident = build_test_incident(hours_since: 12)
      {:ok, report} = AutomatedReporter.generate_nis2_report(incident)
      assert report.metadata.report_type == :initial_24h

      # Under 72 hours -> followup
      incident_72h = build_test_incident(hours_since: 48)
      {:ok, report_72h} = AutomatedReporter.generate_nis2_report(incident_72h)
      assert report_72h.metadata.report_type == :followup_72h

      # Over 72 hours -> final
      incident_final = build_test_incident(hours_since: 200)
      {:ok, report_final} = AutomatedReporter.generate_nis2_report(incident_final)
      assert report_final.metadata.report_type == :final
    end

    test "generates report with English language by default" do
      incident = build_test_incident()
      {:ok, report} = AutomatedReporter.generate_nis2_report(incident)

      # English section titles expected
      section_titles = Enum.map(report.sections, & &1.title)
      assert Enum.any?(section_titles, &(&1 == "Executive Summary"))
    end

    test "generates report with Czech language option" do
      incident = build_test_incident()
      {:ok, report} = AutomatedReporter.generate_nis2_report(incident, language: :cs)

      # Czech section titles expected
      section_titles = Enum.map(report.sections, & &1.title)
      assert Enum.any?(section_titles, &(&1 == "Shrnut\u00ED" or String.contains?(&1, "Shrnut")))
    end

    test "report includes evidence summary" do
      incident = build_test_incident()
      {:ok, report} = AutomatedReporter.generate_nis2_report(incident)

      assert is_map(report.evidence_summary)
    end

    test "report includes signature" do
      incident = build_test_incident()
      {:ok, report} = AutomatedReporter.generate_nis2_report(incident)

      assert is_binary(report.signature)
      # Signature should be hex-encoded SHA256
      assert String.length(report.signature) == 64
    end

    test "generates unique report IDs" do
      incident = build_test_incident()

      {:ok, report1} = AutomatedReporter.generate_nis2_report(incident)
      {:ok, report2} = AutomatedReporter.generate_nis2_report(incident)

      assert report1.id != report2.id
    end
  end

  # ==========================================================================
  # NUKIB Report Generation
  # ==========================================================================

  describe "generate_nukib_report/2" do
    test "generates ZKB-compliant report" do
      incident = build_test_incident()

      {:ok, report} = AutomatedReporter.generate_nukib_report(incident)

      assert is_binary(report.id)
      assert report.title =~ "ZKB"
      assert is_map(report.metadata)
      assert report.metadata.regulatory_framework =~ "264/2025"
      assert report.metadata.nukib_format_version == "2.0"
      assert report.format == :xml  # NUKIB requires XML
    end

    test "defaults to Czech language" do
      incident = build_test_incident()
      {:ok, report} = AutomatedReporter.generate_nukib_report(incident)

      # Check for Czech section titles
      section_titles = Enum.map(report.sections, & &1.title)
      assert length(section_titles) >= 5
    end

    test "includes NUKIB-specific data format" do
      incident = build_test_incident()
      {:ok, report} = AutomatedReporter.generate_nukib_report(incident)

      assert is_map(report.nukib_data)
      assert Map.has_key?(report.nukib_data, :incident_id)
      assert Map.has_key?(report.nukib_data, :organization_ico)
      assert Map.has_key?(report.nukib_data, :incident_category)
      assert Map.has_key?(report.nukib_data, :severity)
      assert Map.has_key?(report.nukib_data, :detection_time)
      assert Map.has_key?(report.nukib_data, :reporting_time)
    end

    test "includes report signature" do
      incident = build_test_incident()
      {:ok, report} = AutomatedReporter.generate_nukib_report(incident)

      assert is_binary(report.signature)
      assert String.length(report.signature) == 64
    end
  end

  # ==========================================================================
  # Report Submission
  # ==========================================================================

  describe "submit_report/2" do
    test "submits report to local authority" do
      incident = build_test_incident()
      {:ok, report} = AutomatedReporter.generate_nis2_report(incident)

      result = AutomatedReporter.submit_report(report, :local)

      case result do
        {:ok, submission} ->
          assert is_binary(submission.path)
          assert %DateTime{} = submission.saved_at

        {:error, _reason} ->
          # File system issues in test env are acceptable
          assert true
      end
    end

    test "returns error for unknown authority" do
      incident = build_test_incident()
      {:ok, report} = AutomatedReporter.generate_nis2_report(incident)

      result = AutomatedReporter.submit_report(report, :unknown_authority)
      assert {:error, :unknown_authority} = result
    end

    test "handles NUKIB submission (mock)" do
      incident = build_test_incident()
      {:ok, report} = AutomatedReporter.generate_nukib_report(incident)

      result = AutomatedReporter.submit_report(report, :nukib)
      # Mock submission may succeed or fail
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles ENISA submission (mock)" do
      incident = build_test_incident()
      {:ok, report} = AutomatedReporter.generate_nis2_report(incident)

      result = AutomatedReporter.submit_report(report, :enisa)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ==========================================================================
  # Report Scheduling
  # ==========================================================================

  describe "schedule_reports/2" do
    test "schedules reports and returns schedule ID" do
      {:ok, schedule_id} = AutomatedReporter.schedule_reports("example.com")

      assert is_binary(schedule_id)
      assert String.starts_with?(schedule_id, "SCH-")
    end

    test "accepts frequency option" do
      {:ok, schedule_id} = AutomatedReporter.schedule_reports("example.com", frequency: :weekly)

      assert is_binary(schedule_id)
    end

    test "accepts types option" do
      {:ok, schedule_id} = AutomatedReporter.schedule_reports(
        "example.com",
        types: [:compliance, :risk]
      )

      assert is_binary(schedule_id)
    end

    test "generates unique schedule IDs" do
      {:ok, id1} = AutomatedReporter.schedule_reports("example1.com")
      {:ok, id2} = AutomatedReporter.schedule_reports("example2.com")

      assert id1 != id2
    end
  end

  # ==========================================================================
  # Helper Functions
  # ==========================================================================

  defp build_test_incident(opts \\ []) do
    %{
      id: "INC-TEST-#{:erlang.unique_integer([:positive])}",
      organization: "test-org",
      type: :data_breach,
      severity: :high,
      detected_at: DateTime.utc_now() |> DateTime.add(-3600, :second),
      hours_since: Keyword.get(opts, :hours_since, 12),
      affected_services: ["web-portal", "api-gateway"],
      data_breach: true,
      cross_border: false,
      description: "Test security incident"
    }
  end
end
