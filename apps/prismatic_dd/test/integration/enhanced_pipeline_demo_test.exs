defmodule PrismaticDd.Integration.EnhancedPipelineDemoTest do
  @moduledoc """
  Comprehensive demonstration of the enhanced DD investigation pipeline.

  Shows automation improvements vs. the manual work done in the REDACTED case (2026-03).
  Demonstrates:
  1. Enhanced CaseStore with auto-subdirectory creation and person-specific templates
  2. Investigation planning with InvestigationWorkflow module
  3. Structured finding generation with FindingRecord
  4. Automated report generation with ReportGenerator
  5. Network relationship mapping automation

  Test subject: REDACTED, born 1980, Prague (fictional)
  """

  use ExUnit.Case

  alias PrismaticDd.InvestigationWorkflow
  alias PrismaticDd.InvestigationWorkflow.FindingRecord
  alias PrismaticDd.InvestigationWorkflow.ReportGenerator
  alias PrismaticWeb.DD.CaseStore

  @test_subject "REDACTED"
  @test_region "Prague"
  @test_birth_year 1980
  @test_country "CZ"

  setup do
    # Clean up any existing test case
    {:ok, cases} = CaseStore.list_cases()
    test_cases = Enum.filter(cases, &String.contains?(&1.name, "Enhanced Pipeline Demo"))
    Enum.each(test_cases, &CaseStore.delete_case(&1.id))

    :ok
  end

  test "complete enhanced DD pipeline demonstration" do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("DD INVESTIGATION PIPELINE DEMO - #{@test_subject}")
    IO.puts("Demonstrating automation vs. manual REDACTED investigation")
    IO.puts(String.duplicate("=", 80))

    # Step 1: Enhanced Case Creation with Auto-Templates
    IO.puts("\n1️⃣  ENHANCED CASE CREATION")
    IO.puts("   ✨ Auto-subdirectory creation (findings/, reports/, evidence/, network/)")
    IO.puts("   ✨ Person-specific CLAUDE.md templates")
    IO.puts("   ✨ Initial investigation plan auto-generation")

    case_attrs = %{
      name: "Enhanced Pipeline Demo - #{@test_subject}",
      subject: @test_subject,
      subject_type: "person",
      investigation_scope: %{
        location: @test_region,
        birth_year: @test_birth_year,
        country: @test_country
      },
      tags: ["demo", "enhanced", "automation"]
    }

    {:ok, case_metadata} = CaseStore.create_case(case_attrs)
    IO.puts("   ✅ Case created: #{case_metadata.id}")

    # Verify enhanced directory structure
    case_dir = Path.join(CaseStore.cases_dir(), case_metadata.id)
    expected_dirs = ["findings", "reports", "evidence", "network"]

    Enum.each(expected_dirs, fn dir ->
      dir_path = Path.join(case_dir, dir)
      assert File.dir?(dir_path), "Expected directory #{dir} to be created"
      IO.puts("   ✅ Created subdirectory: #{dir}/")
    end)

    # Verify person-specific CLAUDE.md template
    {:ok, case_data} = CaseStore.get_case(case_metadata.id)
    assert String.contains?(case_data.claude, "natural person")
    assert String.contains?(case_data.claude, "Czech Business Registry (ARES)")
    assert String.contains?(case_data.claude, @test_region)
    assert String.contains?(case_data.claude, "#{@test_birth_year}")
    IO.puts("   ✅ Person-specific CLAUDE.md template generated")

    # Step 2: Automated Investigation Planning
    IO.puts("\n2️⃣  AUTOMATED INVESTIGATION PLANNING")
    IO.puts("   ✨ Smart source selection based on entity type and region")
    IO.puts("   ✨ Phase-based execution planning")
    IO.puts("   ✨ Duration estimation")

    {:ok, plan} =
      InvestigationWorkflow.plan(
        @test_subject,
        :person,
        country: @test_country,
        region: @test_region,
        birth_year: @test_birth_year,
        expand_network: true
      )

    IO.puts("   ✅ Sources identified: #{length(plan.sources)}")
    IO.puts("   ✅ Phases planned: #{length(plan.phases)}")
    IO.puts("   ✅ Estimated duration: #{plan.estimated_duration_s}s")

    # Verify Czech person sources are included
    source_ids = Enum.map(plan.sources, & &1.id)
    assert "ares" in source_ids
    assert "justice_cz" in source_ids
    assert "isir" in source_ids
    assert "rzp" in source_ids
    assert "eu_sanctions" in source_ids

    # Generate and save investigation plan
    plan_markdown = InvestigationWorkflow.plan_to_markdown(plan)
    plan_filename = "#{Date.to_iso8601(Date.utc_today())}-investigation-plan.md"
    :ok = CaseStore.save_report(case_metadata.id, plan_filename, plan_markdown)
    IO.puts("   ✅ Investigation plan saved: reports/#{plan_filename}")

    # Step 3: Mock Structured Finding Generation
    IO.puts("\n3️⃣  STRUCTURED FINDING GENERATION")
    IO.puts("   ✨ Structured FindingRecord format vs. manual markdown")
    IO.puts("   ✨ Standardized status handling (CLEAN/HIT/BLOCKED/ERROR)")
    IO.puts("   ✨ Source-specific finding files")

    # Generate mock findings to demonstrate the structure
    mock_findings = generate_mock_findings(@test_subject, @test_region)

    mock_findings
    |> Enum.with_index(1)
    |> Enum.each(fn {finding, idx} ->
      finding_content = ReportGenerator.generate_finding_report(finding)

      finding_filename =
        "#{Date.to_iso8601(Date.utc_today())}-#{String.pad_leading("#{idx}", 2, "0")}-#{finding.source_id}.md"

      :ok = CaseStore.save_finding(case_metadata.id, finding_filename, finding_content)

      status_emoji =
        case finding.status do
          :clean -> "🟢"
          :hit -> "🔴"
          :blocked -> "🟡"
          :error -> "⚠️"
        end

      IO.puts("   #{status_emoji} #{finding.source_name}: #{finding.status |> Atom.to_string() |> String.upcase()}")
      IO.puts("      └─ findings/#{finding_filename}")
    end)

    # Save structured findings as JSON for programmatic access
    findings_data = Enum.map(mock_findings, &FindingRecord.to_map/1)
    :ok = CaseStore.save_findings_json(case_metadata.id, findings_data)
    IO.puts("   ✅ Structured JSON data saved: findings/findings.json")

    # Step 4: Automated Report Generation
    IO.puts("\n4️⃣  AUTOMATED REPORT GENERATION")
    IO.puts("   ✨ Multi-source comprehensive report generation")
    IO.puts("   ✨ Risk assessment matrix automation")
    IO.puts("   ✨ Network relationship diagram generation")

    # Generate comprehensive report
    comprehensive_report =
      ReportGenerator.generate_comprehensive_report(
        @test_subject,
        case_metadata.id,
        :person,
        mock_findings,
        region: @test_region,
        birth_year: @test_birth_year
      )

    comprehensive_filename = "#{Date.to_iso8601(Date.utc_today())}-comprehensive-osint-report.md"
    :ok = CaseStore.save_report(case_metadata.id, comprehensive_filename, comprehensive_report)
    IO.puts("   ✅ Comprehensive report: reports/#{comprehensive_filename}")

    # Generate mock network entities and relationships
    {mock_entities, mock_relationships} = generate_mock_network(@test_subject)

    # Generate network diagram
    network_diagram =
      ReportGenerator.generate_network_diagram(
        @test_subject,
        :person,
        mock_entities,
        mock_relationships
      )

    network_filename = "#{Date.to_iso8601(Date.utc_today())}-network-relationships.md"
    :ok = CaseStore.save_network(case_metadata.id, network_filename, network_diagram)
    IO.puts("   ✅ Network diagram: network/#{network_filename}")

    # Step 5: Automation Impact Analysis
    IO.puts("\n5️⃣  AUTOMATION IMPACT ANALYSIS")
    IO.puts("   📊 Comparing manual vs. automated workflow")

    # List all generated files
    {:ok, findings_files} = CaseStore.list_findings(case_metadata.id)
    {:ok, report_files} = CaseStore.list_reports(case_metadata.id)

    # +1 for network
    total_files = length(findings_files) + length(report_files) + 1

    IO.puts("   📈 Files automatically generated: #{total_files}")
    IO.puts("      ├─ findings/: #{length(findings_files)} files")
    IO.puts("      ├─ reports/: #{length(report_files)} files")
    IO.puts("      └─ network/: 1 file")

    # Manual vs automated comparison
    # 4 hours for manual REDACTED investigation
    manual_time_estimate = 240
    # Convert to minutes
    automated_time_estimate = plan.estimated_duration_s / 60
    time_savings = manual_time_estimate - automated_time_estimate
    efficiency_gain = (time_savings / manual_time_estimate * 100) |> Float.round(1)

    IO.puts("   ⏱️  Manual investigation time (REDACTED): #{manual_time_estimate} minutes")
    IO.puts("   ⚡ Automated pipeline estimate: #{automated_time_estimate |> Float.round(1)} minutes")
    IO.puts("   💰 Time savings: #{time_savings |> Float.round(1)} minutes (#{efficiency_gain}% improvement)")

    # Quality improvements
    IO.puts("   🎯 Quality improvements:")
    IO.puts("      ✅ Consistent structured format across all findings")
    IO.puts("      ✅ No manual transcription errors")
    IO.puts("      ✅ Automated risk aggregation and scoring")
    IO.puts("      ✅ Standardized network relationship mapping")
    IO.puts("      ✅ Audit trail with JSON data for programmatic access")

    # Step 6: Advanced Features Demonstration
    IO.puts("\n6️⃣  ADVANCED FEATURES")
    IO.puts("   🔧 Enhanced capabilities vs. manual investigation")

    # Risk aggregation
    overall_risk = FindingRecord.aggregate_risk(mock_findings)
    IO.puts("   🎯 Automatic risk aggregation: #{overall_risk |> Atom.to_string() |> String.upcase()}")

    # Source statistics
    completed_sources = Enum.count(mock_findings, &(&1.status in [:clean, :hit]))
    blocked_sources = Enum.count(mock_findings, &(&1.status == :blocked))

    IO.puts("   📊 Source completion stats:")
    IO.puts("      ├─ Completed: #{completed_sources}/#{length(mock_findings)}")
    IO.puts("      ├─ Blocked (manual needed): #{blocked_sources}")
    IO.puts("      └─ Success rate: #{(completed_sources / length(mock_findings) * 100) |> Float.round(1)}%")

    # Network analysis preview
    IO.puts("   🕸️  Network analysis:")
    IO.puts("      ├─ Entities discovered: #{length(mock_entities)}")
    IO.puts("      ├─ Relationships mapped: #{length(mock_relationships)}")

    IO.puts(
      "      └─ Relationship types: #{mock_relationships |> Enum.map(&Map.get(&1, :label)) |> Enum.uniq() |> Enum.join(", ")}"
    )

    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("✅ ENHANCED PIPELINE DEMONSTRATION COMPLETE")
    IO.puts("   Case ID: #{case_metadata.id}")
    IO.puts("   Total automation time: #{(automated_time_estimate * 60) |> round()} seconds")
    IO.puts("   Files generated: #{total_files}")
    IO.puts("   Efficiency gain: #{efficiency_gain}%")
    IO.puts(String.duplicate("=", 80))

    # Assertions to ensure everything worked
    assert File.dir?(Path.join([CaseStore.cases_dir(), case_metadata.id, "findings"]))
    assert File.dir?(Path.join([CaseStore.cases_dir(), case_metadata.id, "reports"]))
    assert File.dir?(Path.join([CaseStore.cases_dir(), case_metadata.id, "network"]))
    assert findings_files != []
    assert report_files != []
    assert overall_risk in [:clean, :low, :medium, :high, :critical]
  end

  # Helper: Generate realistic mock findings
  defp generate_mock_findings(subject_name, region) do
    now = DateTime.utc_now()

    [
      # ARES - Business Registry (HIT with business found)
      FindingRecord.hit(
        "ares",
        "ARES (Business Registry)",
        "Business Registry",
        "#{subject_name}, #{region}",
        [
          %{
            ico: "12345678",
            name: "Novak IT Solutions s.r.o.",
            legal_form: "s.r.o.",
            address: "Hlavní 123, Praha",
            role: "jednatel",
            since: "2015-03-15"
          }
        ]
      )
      |> Map.put(:risk_level, :medium)
      |> Map.put(:duration_ms, 1234)
      |> Map.put(:queried_at, now),

      # Justice.cz - Commercial Register (CLEAN)
      FindingRecord.clean(
        "justice_cz",
        "Justice.cz (Commercial Register)",
        "Commercial Register",
        subject_name
      )
      |> Map.put(:duration_ms, 892)
      |> Map.put(:queried_at, DateTime.add(now, 5, :second)),

      # ISIR - Insolvency Registry (CLEAN)
      FindingRecord.clean(
        "isir",
        "ISIR (Insolvency Registry)",
        "Insolvency Registry",
        "#{subject_name}, #{@test_birth_year}"
      )
      |> Map.put(:duration_ms, 567)
      |> Map.put(:queried_at, DateTime.add(now, 10, :second)),

      # RZP - Trade License Registry (HIT with licenses)
      FindingRecord.hit(
        "rzp",
        "RZP (Trade License Registry)",
        "Trade License Registry",
        subject_name,
        [
          %{
            license_number: "TL789456",
            activity: "Činnost účetních poradců",
            status: "active",
            valid_from: "2018-06-01"
          }
        ]
      )
      |> Map.put(:risk_level, :low)
      |> Map.put(:duration_ms, 1456)
      |> Map.put(:queried_at, DateTime.add(now, 15, :second)),

      # Hlidac Statu - Government Watch (CLEAN)
      FindingRecord.clean(
        "hlidac_statu",
        "Hlidac Statu (Government Watch)",
        "Government Watch",
        "#{subject_name}, 12345678"
      )
      |> Map.put(:duration_ms, 2134)
      |> Map.put(:queried_at, DateTime.add(now, 20, :second)),

      # EU Sanctions (CLEAN)
      FindingRecord.clean(
        "eu_sanctions",
        "EU Sanctions List",
        "Sanctions",
        subject_name
      )
      |> Map.put(:duration_ms, 345)
      |> Map.put(:queried_at, DateTime.add(now, 25, :second)),

      # OFAC SDN (CLEAN)
      FindingRecord.clean(
        "ofac_sdn",
        "OFAC SDN List",
        "Sanctions",
        subject_name
      )
      |> Map.put(:duration_ms, 423)
      |> Map.put(:queried_at, DateTime.add(now, 30, :second)),

      # CUZK - Land Registry (BLOCKED - CAPTCHA)
      FindingRecord.blocked(
        "cuzk",
        "CUZK (Land Registry)",
        "Land Registry",
        subject_name,
        "CAPTCHA protection - requires manual verification"
      )
      |> Map.put(:duration_ms, 156)
      |> Map.put(:queried_at, DateTime.add(now, 35, :second))
    ]
  end

  # Helper: Generate mock network entities and relationships
  defp generate_mock_network(subject_name) do
    entities = [
      %{
        type: :company,
        name: "Novak IT Solutions s.r.o.",
        relationship: "director",
        confidence: "HIGH",
        extra: "IČO: 12345678"
      },
      %{
        type: :person,
        name: "Jana Novakova",
        relationship: "co-owner",
        confidence: "MEDIUM",
        extra: "50% shares"
      },
      %{
        type: :company,
        name: "Tech Consulting Praha s.r.o.",
        relationship: "client",
        confidence: "LOW",
        extra: "contractor"
      }
    ]

    relationships = [
      %{
        from: "SUBJECT",
        to: "E1",
        label: "director/owner",
        confirmed: true
      },
      %{
        from: "SUBJECT",
        to: "E2",
        label: "business partner",
        confirmed: true
      },
      %{
        from: "E1",
        to: "E3",
        label: "service provider",
        confirmed: false
      }
    ]

    {entities, relationships}
  end
end
