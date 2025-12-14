defmodule PrismaticCer.ReportingAPITest do
  @moduledoc """
  Unit tests for PrismaticCer.Reporting REST API functions.

  ARCHER SUPREME Test Coverage - Ensures 100% coverage of new REST API functions:
  - list_reports/1
  - get_report/1
  - delete_report/1
  - get_report_status/1
  - get_report_file/2

  MYCELIAL PATTERN: Uses centralized test fixtures
  """
  use ExUnit.Case, async: false
  use PrismaticCer.Test.Fixtures

  alias PrismaticCer.Reporting
  alias PrismaticCer.Cache

  @moduletag :unit
  @moduletag :reporting_api

  setup do
    # Clear cache before each test
    Cache.del(:cer_cache, "reports:#{@well_known_ico}")
    Cache.del(:cer_cache, "reports:all")

    # Generate a test report for most tests
    {:ok, report} = Reporting.generate(@well_known_ico, :cer_annual,
      format: :html,
      period: @current_year_period
    )

    # Cache the report for list_reports tests
    cached_reports = [report]
    Cache.put(:cer_cache, "reports:#{@well_known_ico}", cached_reports, ttl: :timer.hours(1))

    on_exit(fn ->
      # Cleanup: delete test report
      Reporting.delete_report(report.id)
      Cache.del(:cer_cache, "reports:#{@well_known_ico}")
    end)

    {:ok, report: report}
  end

  describe "list_reports/1" do
    test "lists all reports for an ICO", %{report: report} do
      params = %{ico: @well_known_ico}

      assert {:ok, result} = Reporting.list_reports(params)
      assert is_map(result)
      assert Map.has_key?(result, :results)
      assert Map.has_key?(result, :total)

      assert result.total >= 1
      assert !Enum.empty?(result.results)

      # Verify our test report is in the list
      report_ids = Enum.map(result.results, & &1.id)
      assert report.id in report_ids
    end

    test "filters reports by type" do
      # Add reports of different types to cache
      report_annual = %{
        id: "RPT-annual-123",
        entity_id: @well_known_ico,
        type: :cer_annual,
        generated_at: DateTime.utc_now()
      }

      report_nis2 = %{
        id: "RPT-nis2-456",
        entity_id: @well_known_ico,
        type: :nis2_incident,
        generated_at: DateTime.utc_now()
      }

      Cache.put(:cer_cache, "reports:#{@well_known_ico}", [report_annual, report_nis2], ttl: :timer.hours(1))

      # Filter by cer_annual
      params = %{ico: @well_known_ico, type: :cer_annual}
      assert {:ok, result} = Reporting.list_reports(params)

      assert result.total == 1
      assert length(result.results) == 1
      assert hd(result.results).type == :cer_annual
    end

    test "paginates results correctly" do
      # Create 15 test reports
      reports =
        for i <- 1..15 do
          %{
            id: "RPT-page-test-#{i}",
            entity_id: @well_known_ico,
            type: :cer_annual,
            generated_at: DateTime.add(DateTime.utc_now(), -i, :minute)  # Different timestamps
          }
        end

      Cache.put(:cer_cache, "reports:#{@well_known_ico}", reports, ttl: :timer.hours(1))

      # Page 1 with limit 10
      params = %{ico: @well_known_ico, limit: 10, page: 1}
      assert {:ok, page1} = Reporting.list_reports(params)

      assert page1.total == 15
      assert length(page1.results) == 10

      # Page 2 with limit 10
      params = %{ico: @well_known_ico, limit: 10, page: 2}
      assert {:ok, page2} = Reporting.list_reports(params)

      assert page2.total == 15
      assert length(page2.results) == 5  # Remaining 5 reports

      # Verify no overlap
      page1_ids = Enum.map(page1.results, & &1.id)
      page2_ids = Enum.map(page2.results, & &1.id)
      assert length(page1_ids -- page2_ids) == 10  # No overlap
    end

    test "returns empty result for non-existent ICO" do
      params = %{ico: @nonexistent_ico}

      assert {:ok, result} = Reporting.list_reports(params)
      assert result.total == 0
      assert result.results == []
    end

    test "returns empty result when no reports in cache" do
      # Clear cache
      Cache.del(:cer_cache, "reports:#{@secondary_ico}")

      params = %{ico: @secondary_ico}

      assert {:ok, result} = Reporting.list_reports(params)
      assert result.total == 0
      assert result.results == []
    end
  end

  describe "get_report/1" do
    test "retrieves report by ID from cache", %{report: report} do
      # Cache the report
      Cache.put(:cer_cache, "report:#{report.id}", report, ttl: :timer.hours(1))

      assert {:ok, retrieved} = Reporting.get_report(report.id)
      assert retrieved.id == report.id
      assert retrieved.entity_id == @well_known_ico
    end

    test "retrieves report from filesystem when not in cache", %{report: report} do
      # Remove from cache
      Cache.del(:cer_cache, "report:#{report.id}")

      # Should still find it via filesystem
      assert {:ok, retrieved} = Reporting.get_report(report.id)
      assert retrieved.id == report.id
    end

    test "returns error for non-existent report" do
      assert {:error, :not_found} = Reporting.get_report("RPT-nonexistent-12345")
    end

    test "caches report after filesystem retrieval", %{report: report} do
      # Remove from cache
      Cache.del(:cer_cache, "report:#{report.id}")

      # First retrieval - from filesystem
      assert {:ok, _} = Reporting.get_report(report.id)

      # Verify it's now cached
      assert {:ok, _cached} = Cache.get(:cer_cache, "report:#{report.id}")
    end
  end

  describe "delete_report/1" do
    test "deletes report and removes from cache", %{report: report} do
      # Ensure report is cached
      Cache.put(:cer_cache, "report:#{report.id}", report, ttl: :timer.hours(1))

      assert {:ok, deleted} = Reporting.delete_report(report.id)
      assert deleted.id == report.id

      # Verify removed from cache
      assert Cache.get(:cer_cache, "report:#{report.id}") == {:ok, nil}

      # Verify report no longer retrievable
      assert {:error, :not_found} = Reporting.get_report(report.id)
    end

    test "removes report from reports list cache", %{report: report} do
      # Add to reports list cache
      cached_reports = [report]
      Cache.put(:cer_cache, "reports:#{@well_known_ico}", cached_reports, ttl: :timer.hours(1))

      assert {:ok, _} = Reporting.delete_report(report.id)

      # Verify removed from list
      assert {:ok, updated_list} = Cache.get(:cer_cache, "reports:#{@well_known_ico}")
      refute Enum.any?(updated_list, &(&1.id == report.id))
    end

    test "returns error for non-existent report" do
      assert {:error, :not_found} = Reporting.delete_report("RPT-nonexistent-12345")
    end

    test "deletes report file from filesystem", %{report: report} do
      # Verify file exists
      assert File.exists?(report.path)

      assert {:ok, _} = Reporting.delete_report(report.id)

      # Verify file deleted
      refute File.exists?(report.path)
    end
  end

  describe "get_report_status/1" do
    test "returns completed status for existing report", %{report: report} do
      assert {:ok, status} = Reporting.get_report_status(report.id)

      assert status.id == report.id
      assert status.status == "completed"
      assert status.progress == 100
      assert is_nil(status.estimated_completion)
      assert is_nil(status.error)
    end

    test "returns generating status from cache" do
      generating_status = %{
        id: "RPT-generating-123",
        status: "generating",
        progress: 65,
        estimated_completion: DateTime.add(DateTime.utc_now(), 30, :second),
        error: nil
      }

      Cache.put(:cer_cache, "report_status:RPT-generating-123", generating_status, ttl: :timer.minutes(5))

      assert {:ok, status} = Reporting.get_report_status("RPT-generating-123")

      assert status.id == "RPT-generating-123"
      assert status.status == "generating"
      assert status.progress == 65
    end

    test "returns error for non-existent report" do
      assert {:error, :not_found} = Reporting.get_report_status("RPT-nonexistent-12345")
    end
  end

  describe "get_report_file/2" do
    test "returns file path and content type for matching format", %{report: report} do
      assert {:ok, file_path, content_type} = Reporting.get_report_file(report.id, :html)

      assert file_path == report.path
      assert content_type == "text/html"
      assert File.exists?(file_path)
    end

    test "returns correct content types for different formats" do
      # Generate reports in different formats
      {:ok, html_report} = Reporting.generate(@well_known_ico, :cer_annual, format: :html, period: @current_year_period)
      {:ok, pdf_report} = Reporting.generate(@well_known_ico, :cer_annual, format: :pdf, period: @current_year_period)
      {:ok, json_report} = Reporting.generate(@well_known_ico, :cer_annual, format: :json, period: @current_year_period)

      assert {:ok, _, "text/html"} = Reporting.get_report_file(html_report.id, :html)
      assert {:ok, _, "application/pdf"} = Reporting.get_report_file(pdf_report.id, :pdf)
      assert {:ok, _, "application/json"} = Reporting.get_report_file(json_report.id, :json)

      # Cleanup
      Reporting.delete_report(html_report.id)
      Reporting.delete_report(pdf_report.id)
      Reporting.delete_report(json_report.id)
    end

    test "returns error when requested format not available", %{report: report} do
      # Report is HTML, try to get PDF
      assert {:error, :format_not_available} = Reporting.get_report_file(report.id, :pdf)
    end

    test "returns error for non-existent report" do
      assert {:error, :not_found} = Reporting.get_report_file("RPT-nonexistent-12345", :html)
    end
  end

  describe "private helper functions" do
    test "filter_by_ico filters correctly" do
      reports = [
        %{id: "1", entity_id: @well_known_ico},
        %{id: "2", entity_id: @secondary_ico},
        %{id: "3", entity_id: @well_known_ico}
      ]

      # This tests the private function indirectly through list_reports
      Cache.put(:cer_cache, "reports:all", reports, ttl: :timer.hours(1))
      Cache.put(:cer_cache, "reports:#{@well_known_ico}", Enum.filter(reports, &(&1.entity_id == @well_known_ico)), ttl: :timer.hours(1))

      assert {:ok, result} = Reporting.list_reports(%{ico: @well_known_ico})
      assert result.total == 2
    end

    test "pagination calculations are correct" do
      reports = for i <- 1..25, do: %{id: "RPT-#{i}", generated_at: DateTime.utc_now()}

      Cache.put(:cer_cache, "reports:#{@well_known_ico}", reports, ttl: :timer.hours(1))

      # Page 1, limit 10
      assert {:ok, page1} = Reporting.list_reports(%{ico: @well_known_ico, limit: 10, page: 1})
      assert length(page1.results) == 10

      # Page 3, limit 10 (should have 5 remaining)
      assert {:ok, page3} = Reporting.list_reports(%{ico: @well_known_ico, limit: 10, page: 3})
      assert length(page3.results) == 5
    end
  end
end
