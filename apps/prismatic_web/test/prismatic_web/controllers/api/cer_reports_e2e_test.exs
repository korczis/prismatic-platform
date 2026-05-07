# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: Whitelisted CER report-type/format atoms validated against fixed enum set.
defmodule PrismaticWeb.API.CerReportsE2ETest do
  @moduledoc """
  Comprehensive End-to-End functional integration tests for CER Reports REST API.

  ARCHER SUPREME E2E Test Suite - Tests complete workflow from generation to download.
  Covers all 6 CER report types and 3 formats for production-grade reliability.

  MYCELIAL PATTERN: Uses centralized test fixtures from PrismaticCer.Test.Fixtures
  """
  # async: true due to file system operations
  use PrismaticWeb.ConnCase, async: true
  # MYCELIAL: Centralized test data
  use PrismaticCer.Test.Fixtures

  alias PrismaticCer.Reporting

  @moduletag :e2e
  @moduletag :integration

  # Use well-known ICO from centralized fixtures
  @test_ico @well_known_ico
  @test_entity_name @well_known_company_name

  # All 6 CER report types from CLAUDE.md
  @report_types [
    :cer_annual,
    :nis2_incident,
    :due_diligence,
    :employee_screening,
    :risk_assessment,
    :monitoring_summary
  ]

  # All 3 supported formats
  @formats [:html, :pdf, :json]

  setup %{conn: conn} do
    # Setup API authentication
    conn = put_req_header(conn, "x-api-key", "test-api-key-123")

    # Ensure clean state - remove any test reports
    cleanup_test_reports()

    {:ok, conn: conn}
  end

  describe "CER Reports Complete E2E Workflow" do
    test "complete workflow: generate → list → get → download → delete", %{conn: conn} do
      # === PHASE 1: GENERATE REPORTS ===

      # Generate reports for all 6 types in all 3 formats (18 reports total)
      generated_reports =
        for report_type <- @report_types,
            format <- @formats do
          params = %{
            ico: @test_ico,
            type: report_type,
            format: format,
            period_start: "2025-01-01",
            period_end: "2025-12-31",
            include_evidence: true
          }

          conn_resp = post(conn, ~p"/api/cer/reports", params)

          assert %{"id" => report_id} = json_response(conn_resp, 200)
          assert String.starts_with?(report_id, "RPT-")
          assert String.length(report_id) >= 5

          # Verify report was generated with correct metadata
          assert %{
                   "id" => ^report_id,
                   "entity_id" => @test_ico,
                   "type" => type_str,
                   "format" => format_str,
                   "status" => "completed"
                 } = json_response(conn_resp, 200)

          assert String.to_atom(type_str) == report_type
          assert String.to_atom(format_str) == format

          {report_type, format, report_id}
        end

      assert length(generated_reports) == 18

      # === PHASE 2: LIST REPORTS ===

      # List all reports for the ICO
      conn_resp = get(conn, ~p"/api/cer/reports?ico=#{@test_ico}")

      assert %{
               "reports" => reports,
               "total" => total,
               "page" => 1
             } = json_response(conn_resp, 200)

      # May have more if previous tests left data
      assert total >= 18
      assert length(reports) >= 18

      # Verify each generated report appears in the list
      generated_ids = Enum.map(generated_reports, fn {_, _, id} -> id end)
      listed_ids = Enum.map(reports, & &1["id"])

      for generated_id <- generated_ids do
        assert generated_id in listed_ids, "Generated report #{generated_id} not found in list"
      end

      # Test filtering by type
      conn_resp = get(conn, ~p"/api/cer/reports?ico=#{@test_ico}&type=cer_annual")
      assert %{"reports" => annual_reports} = json_response(conn_resp, 200)
      # 3 formats
      assert length(annual_reports) == 3

      for report <- annual_reports do
        assert report["type"] == "cer_annual"
        assert report["entity_id"] == @test_ico
      end

      # Test pagination
      conn_resp = get(conn, ~p"/api/cer/reports?ico=#{@test_ico}&limit=5&page=1")
      assert %{"reports" => page1_reports} = json_response(conn_resp, 200)
      assert length(page1_reports) == 5

      conn_resp = get(conn, ~p"/api/cer/reports?ico=#{@test_ico}&limit=5&page=2")
      assert %{"reports" => page2_reports} = json_response(conn_resp, 200)
      assert length(page2_reports) == 5

      # Verify no overlap between pages
      page1_ids = Enum.map(page1_reports, & &1["id"])
      page2_ids = Enum.map(page2_reports, & &1["id"])
      # No overlap
      assert length(page1_ids -- page2_ids) == 5

      # === PHASE 3: GET SPECIFIC REPORTS ===

      for {report_type, format, report_id} <- generated_reports do
        conn_resp = get(conn, ~p"/api/cer/reports/#{report_id}")

        assert %{
                 "id" => ^report_id,
                 "entity_id" => @test_ico,
                 "type" => type_str,
                 "format" => format_str,
                 "status" => "completed",
                 "generated_at" => generated_at,
                 "path" => path
               } = json_response(conn_resp, 200)

        assert String.to_atom(type_str) == report_type
        assert String.to_atom(format_str) == format
        assert is_binary(generated_at)
        assert is_binary(path)
        assert File.exists?(path)
      end

      # === PHASE 4: CHECK REPORT STATUS ===

      {_, _, sample_report_id} = hd(generated_reports)
      conn_resp = get(conn, ~p"/api/cer/reports/#{sample_report_id}/status")

      assert %{
               "id" => ^sample_report_id,
               "status" => "completed",
               "progress" => 100,
               "estimated_completion" => nil,
               "error" => nil
             } = json_response(conn_resp, 200)

      # === PHASE 5: DOWNLOAD REPORTS ===

      for {report_type, format, report_id} <- Enum.take(generated_reports, 6) do
        # Test downloading in the same format
        conn_resp = get(conn, ~p"/api/cer/reports/#{report_id}/download/#{format}")

        assert conn_resp.status == 200

        # Verify content type
        expected_content_type =
          case format do
            :html -> "text/html"
            :pdf -> "application/pdf"
            :json -> "application/json"
          end

        assert [^expected_content_type] = get_resp_header(conn_resp, "content-type")

        # Verify content disposition (attachment)
        content_disposition = get_resp_header(conn_resp, "content-disposition")
        assert content_disposition != []
        assert hd(content_disposition) =~ "attachment"
        assert hd(content_disposition) =~ "filename=\"#{report_id}.#{format}\""

        # Verify content is not empty
        assert byte_size(conn_resp.resp_body) > 0

        # For JSON format, verify it's valid JSON
        if format == :json do
          assert {:ok, _} = Jason.decode(conn_resp.resp_body)
        end

        # For HTML format, verify it contains expected elements
        if format == :html do
          assert conn_resp.resp_body =~ "<!DOCTYPE html>"
          assert conn_resp.resp_body =~ @test_ico
        end
      end

      # === PHASE 6: DELETE REPORTS ===

      # Delete half of the reports and verify
      {reports_to_delete, reports_to_keep} = Enum.split(generated_reports, 9)

      for {_, _, report_id} <- reports_to_delete do
        conn_resp = delete(conn, ~p"/api/cer/reports/#{report_id}")

        assert %{
                 "id" => ^report_id,
                 "deleted" => true,
                 "deleted_at" => deleted_at
               } = json_response(conn_resp, 200)

        assert is_binary(deleted_at)

        # Verify report is no longer accessible
        conn_resp = get(conn, ~p"/api/cer/reports/#{report_id}")
        assert response(conn_resp, 404)

        # Verify download also fails
        conn_resp = get(conn, ~p"/api/cer/reports/#{report_id}/download/html")
        assert response(conn_resp, 404)
      end

      # Verify remaining reports are still accessible
      for {_, _, report_id} <- reports_to_keep do
        conn_resp = get(conn, ~p"/api/cer/reports/#{report_id}")
        assert json_response(conn_resp, 200)
      end

      # Verify list reflects deletions
      conn_resp = get(conn, ~p"/api/cer/reports?ico=#{@test_ico}")
      assert %{"reports" => final_reports} = json_response(conn_resp, 200)

      final_ids = Enum.map(final_reports, & &1["id"])
      kept_ids = Enum.map(reports_to_keep, fn {_, _, id} -> id end)
      deleted_ids = Enum.map(reports_to_delete, fn {_, _, id} -> id end)

      for kept_id <- kept_ids do
        assert kept_id in final_ids, "Kept report #{kept_id} should still be in list"
      end

      for deleted_id <- deleted_ids do
        refute deleted_id in final_ids, "Deleted report #{deleted_id} should not be in list"
      end
    end

    test "error handling and edge cases", %{conn: conn} do
      # Test non-existent report
      conn_resp = get(conn, ~p"/api/cer/reports/RPT-nonexistent")
      assert response(conn_resp, 404)

      # Test invalid report type
      params = %{
        ico: @test_ico,
        type: "invalid_type",
        format: "html"
      }

      conn_resp = post(conn, ~p"/api/cer/reports", params)
      assert response(conn_resp, 400)

      # Test invalid format
      params = %{
        ico: @test_ico,
        type: "cer_annual",
        format: "invalid_format"
      }

      conn_resp = post(conn, ~p"/api/cer/reports", params)
      assert response(conn_resp, 400)

      # Test missing required params
      conn_resp = post(conn, ~p"/api/cer/reports", %{})
      assert response(conn_resp, 400)

      # Test download of non-existent format
      # First create a report
      params = %{
        ico: @test_ico,
        type: "cer_annual",
        format: "html"
      }

      conn_resp = post(conn, ~p"/api/cer/reports", params)
      assert %{"id" => report_id} = json_response(conn_resp, 200)

      # Try to download in PDF format (not generated)
      conn_resp = get(conn, ~p"/api/cer/reports/#{report_id}/download/pdf")
      # Format not available
      assert response(conn_resp, 400)

      # Clean up
      delete(conn, ~p"/api/cer/reports/#{report_id}")
    end

    test "concurrent report generation and access", %{conn: conn} do
      # Test concurrent generation of multiple reports
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            # Different ICO for each task
            ico = "#{@test_ico}#{i}"

            params = %{
              ico: ico,
              type: "cer_annual",
              format: "html"
            }

            conn_resp = post(conn, ~p"/api/cer/reports", params)
            assert %{"id" => report_id} = json_response(conn_resp, 200)

            # Immediately try to access the generated report
            conn_resp = get(conn, ~p"/api/cer/reports/#{report_id}")
            assert json_response(conn_resp, 200)

            report_id
          end)
        end

      # 30 second timeout
      report_ids = Task.await_many(tasks, 30_000)

      assert length(report_ids) == 5
      assert Enum.all?(report_ids, &String.starts_with?(&1, "RPT-"))

      # Verify all reports are unique
      assert length(Enum.uniq(report_ids)) == 5

      # Clean up
      for report_id <- report_ids do
        delete(conn, ~p"/api/cer/reports/#{report_id}")
      end
    end
  end

  describe "Report Type-Specific Content Validation" do
    for report_type <- @report_types do
      test "#{report_type} report contains expected content", %{conn: conn} do
        params = %{
          ico: @test_ico,
          type: unquote(report_type),
          format: "json"
        }

        conn_resp = post(conn, ~p"/api/cer/reports", params)
        assert %{"id" => report_id} = json_response(conn_resp, 200)

        # Download and verify content
        conn_resp = get(conn, ~p"/api/cer/reports/#{report_id}/download/json")
        assert conn_resp.status == 200

        assert {:ok, report_data} = Jason.decode(conn_resp.resp_body)

        # Common fields for all report types
        assert Map.has_key?(report_data, "entity")
        assert Map.has_key?(report_data, "generated_at")
        assert Map.has_key?(report_data, "report_type")
        assert report_data["report_type"] == to_string(unquote(report_type))

        # Type-specific content validation
        case unquote(report_type) do
          :cer_annual ->
            assert Map.has_key?(report_data, "compliance_summary")
            assert Map.has_key?(report_data, "legal_basis")
            assert Map.has_key?(report_data, "period")

          :nis2_incident ->
            assert Map.has_key?(report_data, "incident_details")
            assert Map.has_key?(report_data, "impact_assessment")

          :due_diligence ->
            assert Map.has_key?(report_data, "vetting_results")
            assert Map.has_key?(report_data, "risk_assessment")

          :employee_screening ->
            assert Map.has_key?(report_data, "screening_results")
            assert Map.has_key?(report_data, "background_check")

          :risk_assessment ->
            assert Map.has_key?(report_data, "risk_score")
            assert Map.has_key?(report_data, "risk_factors")

          :monitoring_summary ->
            assert Map.has_key?(report_data, "monitoring_period")
            assert Map.has_key?(report_data, "alerts_summary")
        end

        # Clean up
        delete(conn, ~p"/api/cer/reports/#{report_id}")
      end
    end
  end

  # Helper functions

  defp cleanup_test_reports do
    # Remove any test report files
    test_reports_dir = Path.join([File.cwd!(), "priv", "reports", @test_ico])

    if File.exists?(test_reports_dir) do
      File.rm_rf!(test_reports_dir)
    end

    # Clear cache
    PrismaticCer.Cache.del(:cer_cache, "reports:#{@test_ico}")
  end
end
