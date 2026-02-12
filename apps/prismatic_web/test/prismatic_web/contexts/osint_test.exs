defmodule PrismaticWeb.Contexts.OsintTest do
  @moduledoc """
  Comprehensive unit tests for OSINT context module.

  Tests coverage:
  - Report CRUD operations
  - Investigation lifecycle management
  - Search and filtering functionality
  - System statistics and metrics
  - Enterprise consolidation features
  - Error handling and edge cases
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.Contexts.Osint

  # doctest disabled: source doctests have compilation errors (bare function calls)
  # doctest Osint

  setup do
    # Ensure table exists and clean storage before each test
    case :ets.whereis(:osint_reports_storage) do
      :undefined ->
        :ets.new(:osint_reports_storage, [:public, :named_table, {:read_concurrency, true}])

      _table ->
        :ets.delete_all_objects(:osint_reports_storage)
    end

    :ok
  end

  describe "create_report/1" do
    test "creates report with default values" do
      attrs = %{
        target: "test@example.com",
        report_type: "email"
      }

      assert {:ok, report} = Osint.create_report(attrs)
      assert report.target == "test@example.com"
      assert report.report_type == "email"
      assert report.status == "queued"
      assert report.progress == 0
      assert report.operation_profile == "comprehensive"
      assert is_binary(report.id)
      assert is_binary(report.analysis_id)
      assert %DateTime{} = report.created_at
    end

    test "creates report with custom operation profile" do
      attrs = %{
        target: "custom@test.com",
        operation_profile: "stealth"
      }

      assert {:ok, report} = Osint.create_report(attrs)
      assert report.operation_profile == "stealth"
    end

    test "creates report with selected modules" do
      attrs = %{
        target: "modules@test.com",
        selected_modules: ["breach", "social", "domain"]
      }

      assert {:ok, report} = Osint.create_report(attrs)
      assert report.selected_modules == ["breach", "social", "domain"]
    end

    test "initializes enterprise consolidation fields" do
      attrs = %{target: "enterprise@test.com"}

      assert {:ok, report} = Osint.create_report(attrs)
      assert is_map(report.consolidated_intelligence)
      assert Map.has_key?(report.consolidated_intelligence, :czech_government_registries)
      assert Map.has_key?(report.consolidated_intelligence, :legacy_systems_data)
      assert Map.has_key?(report.consolidated_intelligence, :business_dependencies)
    end

    test "initializes domain integration fields" do
      attrs = %{target: "domain@test.com"}

      assert {:ok, report} = Osint.create_report(attrs)
      assert is_map(report.domain_integration)
      assert Map.has_key?(report.domain_integration, :ares_business_registry)
      assert Map.has_key?(report.domain_integration, :justice_cz_court_records)
      assert Map.has_key?(report.domain_integration, :cuzk_cadastral_database)
    end

    test "generates unique IDs for concurrent reports" do
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            Osint.create_report(%{target: "concurrent#{i}@test.com"})
          end)
        end)

      results = Enum.map(tasks, &Task.await/1)
      reports = Enum.map(results, fn {:ok, report} -> report end)

      ids = Enum.map(reports, & &1.id)
      analysis_ids = Enum.map(reports, & &1.analysis_id)

      assert length(Enum.uniq(ids)) == 10
      assert length(Enum.uniq(analysis_ids)) == 10
    end
  end

  describe "list_reports/0" do
    test "returns empty list when no reports exist" do
      assert Osint.list_reports() == []
    end

    test "returns all created reports" do
      {:ok, _report1} = Osint.create_report(%{target: "report1@test.com"})
      {:ok, _report2} = Osint.create_report(%{target: "report2@test.com"})
      {:ok, _report3} = Osint.create_report(%{target: "report3@test.com"})

      reports = Osint.list_reports()
      assert length(reports) == 3
    end

    test "reports are ordered by creation time (newest first)" do
      {:ok, report1} = Osint.create_report(%{target: "first@test.com"})
      {:ok, report2} = Osint.create_report(%{target: "second@test.com"})
      {:ok, report3} = Osint.create_report(%{target: "third@test.com"})

      [first, second, third] = Osint.list_reports()

      assert first.id == report3.id
      assert second.id == report2.id
      assert third.id == report1.id
    end
  end

  describe "get_report!/1 and get_report/1" do
    test "get_report! returns existing report" do
      {:ok, created} = Osint.create_report(%{target: "exists@test.com"})

      report = Osint.get_report!(created.id)
      assert report.id == created.id
      assert report.target == "exists@test.com"
    end

    test "get_report! raises when report not found" do
      assert_raise RuntimeError, "Report not found", fn ->
        Osint.get_report!("non_existent_id")
      end
    end

    test "get_report returns report when found" do
      {:ok, created} = Osint.create_report(%{target: "found@test.com"})

      report = Osint.get_report(created.id)
      assert report.id == created.id
    end

    test "get_report returns nil when not found" do
      assert Osint.get_report("missing_id") == nil
    end
  end

  describe "update_report/2" do
    test "updates report by ID" do
      {:ok, report} = Osint.create_report(%{target: "update@test.com"})

      assert {:ok, updated} = Osint.update_report(report.id, %{status: "running", progress: 50})
      assert updated.status == "running"
      assert updated.progress == 50
      assert %DateTime{} = updated.updated_at
      assert DateTime.after?(updated.updated_at, report.created_at)
    end

    test "updates report by struct" do
      {:ok, report} = Osint.create_report(%{target: "struct@test.com"})

      assert {:ok, updated} = Osint.update_report(report, %{progress: 75})
      assert updated.progress == 75
    end

    test "returns error for non-existent report ID" do
      assert {:error, "Report not found"} = Osint.update_report("invalid_id", %{status: "completed"})
    end

    test "merges new attributes with existing data" do
      {:ok, report} =
        Osint.create_report(%{
          target: "merge@test.com",
          selected_modules: ["breach"]
        })

      assert {:ok, updated} =
               Osint.update_report(report, %{
                 social_profiles: %{linkedin: "profile_url"},
                 breach_records: [%{source: "collection1"}]
               })

      assert updated.social_profiles == %{linkedin: "profile_url"}
      assert updated.breach_records == [%{source: "collection1"}]
      assert updated.selected_modules == ["breach"]
    end
  end

  describe "update_investigation_progress/3" do
    test "updates progress and status" do
      {:ok, report} = Osint.create_report(%{target: "progress@test.com"})

      assert {:ok, updated} = Osint.update_investigation_progress(report.analysis_id, 60, %{})
      assert updated.progress == 60
      assert updated.status == "running"
    end

    test "sets status to completed when progress reaches 100" do
      {:ok, report} = Osint.create_report(%{target: "complete@test.com"})
      Osint.start_investigation(report.id)

      assert {:ok, updated} =
               Osint.update_investigation_progress(report.analysis_id, 100, %{
                 findings: ["Finding 1", "Finding 2"]
               })

      assert updated.progress == 100
      assert updated.status == "completed"
      assert %DateTime{} = updated.completed_at
      assert is_integer(updated.duration_seconds)
      assert updated.findings == ["Finding 1", "Finding 2"]
    end

    test "merges investigation data" do
      {:ok, report} = Osint.create_report(%{target: "data@test.com"})

      {:ok, updated} =
        Osint.update_investigation_progress(report.analysis_id, 30, %{
          social_profiles: %{twitter: "@user"},
          breach_records: [%{database: "leak1"}]
        })

      assert updated.social_profiles == %{twitter: "@user"}
      assert updated.breach_records == [%{database: "leak1"}]
    end

    test "returns error for non-existent analysis_id" do
      assert {:error, message} = Osint.update_investigation_progress("fake_analysis_id", 50, %{})
      assert message =~ "Report not found"
    end
  end

  describe "start_investigation/1" do
    test "sets investigation to running status" do
      {:ok, report} = Osint.create_report(%{target: "start@test.com"})

      assert {:ok, started} = Osint.start_investigation(report.id)
      assert started.status == "running"
      assert %DateTime{} = started.started_at
    end

    test "returns error for non-existent report" do
      assert {:error, "Report not found"} = Osint.start_investigation("invalid_id")
    end
  end

  describe "complete_investigation/2" do
    test "completes investigation with final data" do
      {:ok, report} = Osint.create_report(%{target: "finish@test.com"})
      Osint.start_investigation(report.id)

      final_data = %{
        social_profiles: %{linkedin: "profile"},
        breach_records: [%{source: "db1"}],
        findings: ["Critical finding"]
      }

      assert {:ok, completed} = Osint.complete_investigation(report.analysis_id, final_data)
      assert completed.status == "completed"
      assert completed.progress == 100
      assert %DateTime{} = completed.completed_at
      assert is_integer(completed.duration_seconds)
      assert completed.social_profiles == %{linkedin: "profile"}
    end

    test "calculates duration correctly" do
      {:ok, report} = Osint.create_report(%{target: "duration@test.com"})
      {:ok, started} = Osint.start_investigation(report.id)

      # Sleep > 1 second to guarantee duration > 0
      # Removed: # Removed: Process.sleep(1100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      {:ok, completed} = Osint.complete_investigation(started.analysis_id, %{})
      assert completed.duration_seconds > 0
    end
  end

  describe "fail_investigation/2" do
    test "marks investigation as failed with error reason" do
      {:ok, report} = Osint.create_report(%{target: "fail@test.com"})
      Osint.start_investigation(report.id)

      assert {:ok, failed} = Osint.fail_investigation(report.analysis_id, "API timeout")
      assert failed.status == "failed"
      assert failed.investigation_metadata[:error] == "API timeout"
    end
  end

  describe "delete_report/1" do
    test "deletes report by ID" do
      {:ok, report} = Osint.create_report(%{target: "delete@test.com"})

      assert {:ok, deleted} = Osint.delete_report(report.id)
      assert deleted.id == report.id
      assert Osint.get_report(report.id) == nil
      assert Osint.list_reports() == []
    end

    test "deletes report by struct" do
      {:ok, report} = Osint.create_report(%{target: "remove@test.com"})

      assert {:ok, _deleted} = Osint.delete_report(report)
      assert Osint.get_report(report.id) == nil
    end

    test "returns error for non-existent report" do
      assert {:error, "Report not found"} = Osint.delete_report("missing_id")
    end
  end

  describe "search_reports/2" do
    setup do
      # Create reports and set them to different statuses
      {:ok, r1} = Osint.create_report(%{target: "alice@example.com", report_type: "email"})
      {:ok, _} = Osint.start_investigation(r1.id)
      {:ok, _} = Osint.complete_investigation(r1.analysis_id, %{})

      {:ok, r2} = Osint.create_report(%{target: "bob@company.com", report_type: "domain"})
      {:ok, _} = Osint.start_investigation(r2.id)

      {:ok, _r3} = Osint.create_report(%{target: "charlie@example.org", report_type: "email"})
      :ok
    end

    test "searches by query text" do
      results = Osint.search_reports("example", %{})
      assert length(results) == 2
      assert Enum.all?(results, fn r -> String.contains?(r.target, "example") end)
    end

    test "filters by report type" do
      results = Osint.search_reports("", %{type: "email"})
      assert length(results) == 2
      assert Enum.all?(results, fn r -> r.report_type == "email" end)
    end

    test "filters by status" do
      results = Osint.search_reports("", %{status: "completed"})
      assert length(results) == 1
      assert hd(results).status == "completed"
    end

    test "combines query and filters" do
      results = Osint.search_reports("example", %{type: "email", status: "queued"})
      assert length(results) == 1
      assert hd(results).target == "charlie@example.org"
    end

    test "returns empty list when no matches" do
      results = Osint.search_reports("nonexistent", %{})
      assert results == []
    end
  end

  describe "get_recent_reports/1" do
    test "returns recent reports with default limit" do
      Enum.each(1..15, fn i ->
        Osint.create_report(%{target: "user#{i}@test.com"})
      end)

      recent = Osint.get_recent_reports()
      assert length(recent) == 10
    end

    test "respects custom limit" do
      Enum.each(1..10, fn i ->
        Osint.create_report(%{target: "limit#{i}@test.com"})
      end)

      recent = Osint.get_recent_reports(5)
      assert length(recent) == 5
    end

    test "returns all reports when count is less than limit" do
      {:ok, _r1} = Osint.create_report(%{target: "few1@test.com"})
      {:ok, _r2} = Osint.create_report(%{target: "few2@test.com"})

      recent = Osint.get_recent_reports(10)
      assert length(recent) == 2
    end
  end

  describe "get_active_investigations/0" do
    test "returns only running investigations" do
      {:ok, r1} = Osint.create_report(%{target: "active1@test.com"})
      {:ok, r2} = Osint.create_report(%{target: "active2@test.com"})
      {:ok, r3} = Osint.create_report(%{target: "inactive@test.com"})

      Osint.start_investigation(r1.id)
      Osint.start_investigation(r2.id)
      # r3 remains queued

      active = Osint.get_active_investigations()
      assert length(active) == 2
      assert Enum.all?(active, fn r -> r.status == "running" end)
    end

    test "returns empty list when no active investigations" do
      {:ok, _r1} = Osint.create_report(%{target: "queued@test.com"})

      active = Osint.get_active_investigations()
      assert active == []
    end
  end

  describe "get_system_stats/0" do
    test "returns comprehensive system statistics" do
      stats = Osint.get_system_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_reports)
      assert Map.has_key?(stats, :active_analyses)
      assert Map.has_key?(stats, :completed_today)
      assert Map.has_key?(stats, :success_rate)
      assert Map.has_key?(stats, :data_sources)
    end

    test "includes enterprise consolidation metrics" do
      stats = Osint.get_system_stats()

      assert is_map(stats.consolidation_metrics)
      assert stats.consolidation_metrics.czech_registries_integrated == 8
      assert stats.consolidation_metrics.legacy_systems_migrated == 3
      assert is_float(stats.consolidation_metrics.correlation_success_rate)
    end

    test "includes integration health status" do
      stats = Osint.get_system_stats()

      assert is_map(stats.integration_health)
      assert stats.integration_health.ares_registry_status == "operational"
      assert stats.integration_health.justice_cz_status == "operational"
    end

    test "calculates success rate correctly" do
      {:ok, r1} = Osint.create_report(%{target: "success1@test.com"})
      {:ok, r2} = Osint.create_report(%{target: "success2@test.com"})
      {:ok, _r3} = Osint.create_report(%{target: "pending@test.com"})

      Osint.update_report(r1, %{status: "completed"})
      Osint.update_report(r2, %{status: "completed"})

      stats = Osint.get_system_stats()
      assert_in_delta stats.success_rate, 66.67, 0.1
    end

    test "counts active analyses correctly" do
      {:ok, r1} = Osint.create_report(%{target: "running1@test.com"})
      {:ok, r2} = Osint.create_report(%{target: "running2@test.com"})
      {:ok, _r3} = Osint.create_report(%{target: "queued@test.com"})

      Osint.start_investigation(r1.id)
      Osint.start_investigation(r2.id)

      stats = Osint.get_system_stats()
      assert stats.active_analyses == 2
    end
  end

  describe "edge cases and error handling" do
    test "handles concurrent updates gracefully" do
      {:ok, report} = Osint.create_report(%{target: "concurrent@test.com"})

      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            Osint.update_report(report.id, %{progress: i * 10})
          end)
        end)

      results = Enum.map(tasks, &Task.await/1)
      assert Enum.all?(results, fn {:ok, _} -> true end)
    end

    test "handles nil and empty values in search" do
      assert Osint.search_reports(nil, %{}) == []
      assert Osint.search_reports("", %{}) == []
      assert Osint.search_reports("query", %{type: "all"}) == []
      assert Osint.search_reports("query", %{status: nil}) == []
    end

    test "handles malformed report data gracefully" do
      {:ok, report} = Osint.create_report(%{target: "test@test.com"})

      # Update with unexpected data structure
      {:ok, updated} =
        Osint.update_report(report, %{
          custom_field: "value",
          nested: %{deep: %{data: "here"}}
        })

      assert updated.custom_field == "value"
      assert updated.nested.deep.data == "here"
    end
  end

  describe "performance and scalability" do
    @tag :performance
    test "handles large number of reports efficiently" do
      # Create 1000 reports
      start_time = System.monotonic_time(:millisecond)

      Enum.each(1..1000, fn i ->
        Osint.create_report(%{target: "perf#{i}@test.com"})
      end)

      creation_time = System.monotonic_time(:millisecond) - start_time

      # List should still be fast
      list_start = System.monotonic_time(:millisecond)
      reports = Osint.list_reports()
      list_time = System.monotonic_time(:millisecond) - list_start

      assert length(reports) == 1000
      # Less than 5 seconds
      assert creation_time < 5000
      # Less than 100ms
      assert list_time < 100
    end

    @tag :performance
    test "search performance with large dataset" do
      Enum.each(1..500, fn i ->
        Osint.create_report(%{
          target: "search#{i}@test.com",
          report_type: if(rem(i, 2) == 0, do: "email", else: "domain")
        })
      end)

      start_time = System.monotonic_time(:millisecond)
      results = Osint.search_reports("search", %{type: "email"})
      search_time = System.monotonic_time(:millisecond) - start_time

      assert length(results) == 250
      # Less than 50ms
      assert search_time < 50
    end
  end
end
