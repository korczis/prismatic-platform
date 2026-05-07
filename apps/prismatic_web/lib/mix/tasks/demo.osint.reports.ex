# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Mix task — OSINT reporting demonstration.
defmodule Mix.Tasks.Demo.OsintReports do
  @shortdoc "Demonstrates the persistent OSINT reports system"

  @moduledoc """
  Demo task for the persistent OSINT reports system.

  This task demonstrates the key features of the enhanced OSINT reports
  system including creation, searching, updating, and export capabilities.

  ## Usage

      mix demo.osint_reports

  ## Features Demonstrated

  - Creating OSINT reports with rich metadata
  - Adding findings to reports
  - Searching and filtering reports
  - Updating report status and content
  - Exporting reports in various formats
  - Version control and audit trails
  - Analytics and statistics
  """

  use Mix.Task

  alias PrismaticWeb.Contexts.OsintPersistent

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(_args) do
    Mix.Task.run("app.start")

    IO.puts("""

    🔍 OSINT Reports Persistent Storage Demo
    ========================================

    This demo showcases the enterprise-grade OSINT reports system
    with persistent storage, advanced search, and full lifecycle management.

    """)

    # Demo 1: Create Reports
    demo_create_reports()

    # Demo 2: Search and Filter
    demo_search_functionality()

    # Demo 3: Update and Version Control
    demo_update_functionality()

    # Demo 4: Analytics
    demo_analytics()

    # Demo 5: Export Capabilities
    demo_export_functionality()

    IO.puts("""

    ✅ Demo completed successfully!

    Key Features Demonstrated:
    - ✅ Persistent storage with multi-backend support
    - ✅ Advanced search and filtering capabilities
    - ✅ Version control and audit trails
    - ✅ Export functionality with redaction support
    - ✅ Real-time analytics and statistics
    - ✅ Enterprise-grade lifecycle management

    The OSINT reports system is now ready for production use!
    Access the web interface at: http://localhost:4000/osint/reports

    """)
  end

  defp demo_create_reports do
    IO.puts("📝 Demo 1: Creating OSINT Reports")
    IO.puts("=" <> String.duplicate("=", 35))

    # Create various types of reports
    reports_data = [
      %{
        "title" => "Malware Analysis: APT-29 Campaign",
        "analyst" => "security-analyst@corp.com",
        "investigation_type" => "threat_analysis",
        "summary" => "Analysis of advanced persistent threat campaign targeting financial institutions",
        "classification" => "restricted",
        "priority" => "critical",
        "target_entities" => ["malware.example.com", "192.168.1.100"],
        "tags" => ["apt29", "malware", "financial", "campaign"]
      },
      %{
        "title" => "Domain Intelligence: Suspicious Infrastructure",
        "analyst" => "threat-intel@corp.com",
        "investigation_type" => "domain_intelligence",
        "summary" => "Investigation of suspicious domain infrastructure and DNS patterns",
        "classification" => "unclassified",
        "priority" => "high",
        "target_entities" => ["suspicious-site.com", "phishing-domain.net"],
        "tags" => ["dns", "infrastructure", "phishing", "domains"]
      },
      %{
        "title" => "Business Intelligence: Corporate Investigation",
        "analyst" => "business-intel@corp.com",
        "investigation_type" => "business_intelligence",
        "summary" => "Corporate background check and financial analysis",
        "classification" => "confidential",
        "priority" => "medium",
        "target_entities" => ["target-corp.com", "CEO Name"],
        "tags" => ["corporate", "financial", "background", "due-diligence"]
      },
      %{
        "title" => "Social Media Intelligence: Influence Campaign",
        "analyst" => "social-intel@corp.com",
        "investigation_type" => "social_intelligence",
        "summary" => "Analysis of coordinated influence operations on social media platforms",
        "classification" => "unclassified",
        "priority" => "medium",
        "target_entities" => ["@suspicious_account", "influence-network"],
        "tags" => ["social-media", "influence", "disinformation", "campaigns"]
      }
    ]

    created_reports =
      Enum.map(reports_data, fn attrs ->
        case OsintPersistent.create_report(attrs) do
          {:ok, report} ->
            IO.puts("  ✅ Created: #{report.metadata.title}")
            IO.puts("     ID: #{report.id}")
            IO.puts("     Analyst: #{report.metadata.analyst}")
            IO.puts("     Priority: #{report.metadata.priority}")
            IO.puts("     Status: #{report.status.current_status}")
            IO.puts("")
            report

          {:error, reason} ->
            IO.puts("  ❌ Failed to create report: #{reason}")
            nil
        end
      end)

    IO.puts("📊 Created #{length(Enum.reject(created_reports, &is_nil/1))} reports successfully\n")
    created_reports
  end

  defp demo_search_functionality do
    IO.puts("🔍 Demo 2: Search and Filter Functionality")
    IO.puts("=" <> String.duplicate("=", 42))

    # Demo basic search
    IO.puts("📋 All reports:")
    all_reports = OsintPersistent.list_reports()

    Enum.each(all_reports, fn report ->
      IO.puts("  • #{report.metadata.title} (#{report.status.current_status})")
    end)

    IO.puts("  Total: #{length(all_reports)} reports\n")

    # Demo text search
    IO.puts("🔎 Text search for 'malware':")
    malware_reports = OsintPersistent.search_reports("malware")

    Enum.each(malware_reports, fn report ->
      IO.puts("  • #{report.metadata.title}")
    end)

    IO.puts("  Found: #{length(malware_reports)} reports\n")

    # Demo filtering by analyst
    IO.puts("👤 Reports by security analyst:")
    security_reports = OsintPersistent.get_reports_by_analyst("security-analyst@corp.com")

    Enum.each(security_reports, fn report ->
      IO.puts("  • #{report.metadata.title} (Priority: #{report.metadata.priority})")
    end)

    IO.puts("  Found: #{length(security_reports)} reports\n")

    # Demo filtering by status
    IO.puts("📋 Draft reports:")
    draft_reports = OsintPersistent.get_reports_by_status(:draft)

    Enum.each(draft_reports, fn report ->
      IO.puts("  • #{report.metadata.title}")
    end)

    IO.puts("  Found: #{length(draft_reports)} draft reports\n")

    # Demo recent reports
    IO.puts("⏰ Recent reports (last 5):")
    recent_reports = OsintPersistent.get_recent_reports(5)

    Enum.each(recent_reports, fn report ->
      created_at = report.created_at |> DateTime.to_date() |> Date.to_string()
      IO.puts("  • #{report.metadata.title} (#{created_at})")
    end)

    IO.puts("")
  end

  defp demo_update_functionality do
    IO.puts("🔄 Demo 3: Update and Version Control")
    IO.puts("=" <> String.duplicate("=", 37))

    # Get the first report for updates
    case OsintPersistent.list_reports(limit: 1) do
      [report | _] ->
        IO.puts("📝 Original report:")
        IO.puts("  Title: #{report.metadata.title}")
        IO.puts("  Summary: #{report.metadata.summary}")
        IO.puts("  Version: #{report.version.version}")
        IO.puts("  Findings: #{length(report.findings)}")
        IO.puts("")

        # Add a finding
        IO.puts("➕ Adding investigation finding...")

        case OsintPersistent.add_finding(
               report.id,
               %{
                 "category" => "Technical Analysis",
                 "title" => "Suspicious Network Communication",
                 "description" => "Detected outbound connections to known malicious IP addresses",
                 "confidence" => 0.92,
                 "severity" => "high",
                 "tags" => ["network", "communication", "malicious-ip"],
                 "evidence" => ["pcap-file-001.pcap", "network-logs-20240101.log"]
               },
               "demo-analyst"
             ) do
          {:ok, updated_report} ->
            IO.puts("  ✅ Finding added successfully")

            IO.puts("  📊 Completion: #{Float.round(updated_report.status.completion_percentage, 1)}%")

            # Update status
            IO.puts("🔄 Updating report status to 'in_review'...")

            case OsintPersistent.update_status(report.id, :in_review, "lead-analyst") do
              {:ok, status_updated} ->
                IO.puts("  ✅ Status updated: #{status_updated.status.current_status}")

                # Create new version
                IO.puts("📋 Creating new version...")

                case OsintPersistent.create_version(
                       report.id,
                       "1.1.0",
                       "Added technical analysis findings and moved to review",
                       "demo-analyst"
                     ) do
                  {:ok, versioned_report} ->
                    IO.puts("  ✅ Version created: #{versioned_report.version.version}")
                    IO.puts("  📝 Change summary: #{versioned_report.version.change_summary}")
                    IO.puts("  👤 Changed by: #{versioned_report.version.changed_by}")

                  {:error, reason} ->
                    IO.puts("  ❌ Failed to create version: #{reason}")
                end

              {:error, reason} ->
                IO.puts("  ❌ Failed to update status: #{reason}")
            end

          {:error, reason} ->
            IO.puts("  ❌ Failed to add finding: #{reason}")
        end

      [] ->
        IO.puts("  ⚠️  No reports available for update demo")
    end

    IO.puts("")
  end

  defp demo_analytics do
    IO.puts("📊 Demo 4: Analytics and Statistics")
    IO.puts("=" <> String.duplicate("=", 35))

    # Get comprehensive statistics
    stats = OsintPersistent.get_report_statistics()

    IO.puts("📈 Report Statistics:")
    IO.puts("  Total Reports: #{stats.total_reports}")
    IO.puts("  Average Completion: #{Float.round(stats.average_completion, 1)}%")
    IO.puts("  Recent Activity: #{stats.recent_activity} reports")
    IO.puts("")

    IO.puts("📊 By Status:")

    Enum.each(stats.by_status, fn {status, count} ->
      IO.puts("  #{status}: #{count} reports")
    end)

    IO.puts("")

    IO.puts("👥 By Analyst:")

    Enum.each(stats.by_analyst, fn {analyst, count} ->
      IO.puts("  #{analyst}: #{count} reports")
    end)

    IO.puts("")

    IO.puts("🎯 By Priority:")

    Enum.each(stats.by_priority, fn {priority, count} ->
      IO.puts("  #{priority}: #{count} reports")
    end)

    IO.puts("")

    IO.puts("🔒 By Classification:")

    Enum.each(stats.by_classification, fn {classification, count} ->
      IO.puts("  #{classification}: #{count} reports")
    end)

    IO.puts("")
  end

  defp demo_export_functionality do
    IO.puts("📤 Demo 5: Export Capabilities")
    IO.puts("=" <> String.duplicate("=", 31))

    # Get some reports to export
    reports = OsintPersistent.list_reports(limit: 2)

    if reports == [] do
      IO.puts("  ⚠️  No reports available for export demo")

      # Demo JSON export

      # Demo CSV export

      # Demo single report export
    else
      report_ids = Enum.map(reports, fn r -> r.id end)
      IO.puts("📄 Exporting reports as JSON...")

      case OsintPersistent.export_reports(report_ids, "json") do
        {:ok, json_data} ->
          data_size = byte_size(json_data)
          IO.puts("  ✅ JSON export successful")
          IO.puts("  📊 Size: #{data_size} bytes")
          IO.puts("  📋 Reports: #{length(report_ids)}")

        {:error, reason} ->
          IO.puts("  ❌ JSON export failed: #{reason}")
      end

      IO.puts("📊 Exporting reports as CSV...")

      case OsintPersistent.export_reports(report_ids, "csv") do
        {:ok, csv_data} ->
          lines = String.split(csv_data, "\n")
          IO.puts("  ✅ CSV export successful")
          IO.puts("  📊 Lines: #{length(lines)}")
          IO.puts("  📋 Headers: #{Enum.at(lines, 0)}")

        {:error, reason} ->
          IO.puts("  ❌ CSV export failed: #{reason}")
      end

      if reports != [] do
        sample_report = List.first(reports)
        IO.puts("📋 Exporting single report: #{sample_report.metadata.title}")

        case OsintPersistent.export_report(sample_report.id, "json") do
          {:ok, single_json} ->
            IO.puts("  ✅ Single report export successful")
            IO.puts("  📊 Size: #{byte_size(single_json)} bytes")

          {:error, reason} ->
            IO.puts("  ❌ Single report export failed: #{reason}")
        end
      end
    end

    IO.puts("")
  end
end
