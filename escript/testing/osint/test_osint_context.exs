#!/usr/bin/env elixir

# Test the OSINT context directly
Code.append_path("apps/prismatic_web/_build/dev/lib/prismatic_web/ebin")
Code.append_path("apps/prismatic_web/lib")

IO.puts("=== Testing OSINT Context Directly ===")

try do
  # Load the OSINT context
  Code.ensure_loaded(PrismaticWeb.Contexts.Osint)
  IO.puts("✅ OSINT context loaded successfully")

  # Test creating a report
  test_email = "korczis@gmail.com"
  IO.puts("Creating OSINT report for: #{test_email}")

  attrs = %{
    target: test_email,
    report_type: "email",
    operation_profile: "comprehensive",
    selected_modules: ["social_media", "reputation", "breach_databases"]
  }

  case PrismaticWeb.Contexts.Osint.create_report(attrs) do
    {:ok, report} ->
      IO.puts("✅ Report created successfully!")
      IO.puts("Report ID: #{report.id}")
      IO.puts("Analysis ID: #{report.analysis_id}")
      IO.puts("Target: #{report.target}")
      IO.puts("Status: #{report.status}")
      IO.puts("Progress: #{report.progress}%")

      # Test listing reports
      reports = PrismaticWeb.Contexts.Osint.list_reports()
      IO.puts("✅ Total reports in storage: #{length(reports)}")

      # Test retrieving the report
      retrieved_report = PrismaticWeb.Contexts.Osint.get_report(report.id)
      if retrieved_report do
        IO.puts("✅ Report retrieved successfully")
      else
        IO.puts("❌ Failed to retrieve report")
      end

      # Test updating progress
      case PrismaticWeb.Contexts.Osint.update_investigation_progress(report.analysis_id, 25, %{
        social_profiles: %{linkedin: "found", twitter: "not_found"},
        progress_message: "Found LinkedIn profile, checking Twitter..."
      }) do
        {:ok, updated_report} ->
          IO.puts("✅ Progress updated to #{updated_report.progress}%")
        error ->
          IO.puts("❌ Failed to update progress: #{inspect(error)}")
      end

      # Test completing investigation
      case PrismaticWeb.Contexts.Osint.complete_investigation(report.analysis_id, %{
        social_profiles: %{
          linkedin: "https://linkedin.com/in/korczis",
          twitter: "https://twitter.com/korczis",
          github: "https://github.com/korczis"
        },
        breach_records: %{
          found: true,
          count: 2,
          services: ["LinkedIn", "Twitter"]
        },
        domain_info: %{
          domain: "gmail.com",
          registrar: "Google Inc.",
          country: "US"
        },
        findings: [
          "Professional software engineer profile found",
          "Active on multiple social platforms",
          "Some breach records detected - recommend password changes"
        ]
      }) do
        {:ok, completed_report} ->
          IO.puts("✅ Investigation completed successfully!")
          IO.puts("Final status: #{completed_report.status}")
          IO.puts("Progress: #{completed_report.progress}%")
          IO.puts("Findings: #{length(completed_report.findings)} items found")
        error ->
          IO.puts("❌ Failed to complete investigation: #{inspect(error)}")
      end

    {:error, reason} ->
      IO.puts("❌ Failed to create report: #{reason}")
  end

rescue
  e ->
    IO.puts("❌ Error testing OSINT context: #{inspect(e)}")
end

IO.puts("\n=== Test Complete ===")