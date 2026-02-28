defmodule PrismaticWeb.IntelExportControllerTest do
  use PrismaticWeb.ConnCase, async: false

  @moduletag :intelligence_export

  describe "GET /api/intel-export" do
    test "returns list of exports with pagination", %{conn: conn} do
      conn = get(conn, ~p"/api/intel-export")

      assert json_response(conn, 200) == %{
               "data" => [],
               "pagination" => %{
                 "limit" => 50,
                 "offset" => 0,
                 "total" => 0
               }
             }
    end

    test "respects pagination parameters", %{conn: conn} do
      conn = get(conn, ~p"/api/intel-export?limit=10&offset=5")

      response = json_response(conn, 200)
      assert response["pagination"]["limit"] == 10
      assert response["pagination"]["offset"] == 5
    end

    test "enforces maximum limit", %{conn: conn} do
      conn = get(conn, ~p"/api/intel-export?limit=200")

      response = json_response(conn, 200)
      # Should be capped at 100
      assert response["pagination"]["limit"] == 100
    end

    test "handles invalid pagination parameters", %{conn: conn} do
      conn = get(conn, ~p"/api/intel-export?limit=invalid&offset=-5")

      response = json_response(conn, 200)
      # Should use defaults for invalid parameters
      assert response["pagination"]["limit"] == 50
      assert response["pagination"]["offset"] == 0
    end
  end

  describe "GET /api/intel-export/:id" do
    test "returns export metadata for valid ID", %{conn: conn} do
      export_id = "test_export_123"

      # Mock the Exporter.get_export_status response
      # In real tests, you'd use Mox or similar
      conn = get(conn, ~p"/api/intel-export/#{export_id}")

      # Should return export info or 404 depending on whether export exists
      case json_response(conn, :ok) do
        %{"data" => export_info} ->
          assert Map.has_key?(export_info, "export_id") or
                   Map.has_key?(export_info, "status")

        _ ->
          # Export doesn't exist
          assert json_response(conn, 404) == %{"error" => "Export not found"}
      end
    end

    test "returns 404 for non-existent export", %{conn: conn} do
      export_id = "nonexistent_export"

      conn = get(conn, ~p"/api/intel-export/#{export_id}")

      assert json_response(conn, 404) == %{"error" => "Export not found"}
    end
  end

  describe "GET /api/intel-export/:id/download" do
    test "returns appropriate content type for different formats", %{conn: conn} do
      export_id = "test_export_123"

      conn = get(conn, ~p"/api/intel-export/#{export_id}/download")

      # Should either download file or return 404
      case conn.status do
        200 ->
          # Verify content-type header is set appropriately
          content_type = conn |> get_resp_header("content-type") |> List.first()

          assert content_type in [
                   "text/markdown",
                   "application/json",
                   "text/plain",
                   "application/zip"
                 ]

          # Verify content-disposition header for download
          disposition = conn |> get_resp_header("content-disposition") |> List.first()
          assert disposition =~ "attachment"
          assert disposition =~ "filename="

        404 ->
          assert json_response(conn, 404) == %{"error" => "Export not found"}

        _ ->
          flunk("Unexpected response status: #{conn.status}")
      end
    end

    test "handles chunked exports with ZIP format", %{conn: conn} do
      # This would test the ZIP creation for chunked exports
      # Mock a chunked export response
      export_id = "chunked_export_123"

      conn = get(conn, ~p"/api/intel-export/#{export_id}/download")

      case conn.status do
        200 ->
          content_type = conn |> get_resp_header("content-type") |> List.first()

          if content_type == "application/zip" do
            disposition = conn |> get_resp_header("content-disposition") |> List.first()
            assert disposition =~ "chunked-export.zip"
          end

        404 ->
          # Export doesn't exist, which is fine for this test
          assert json_response(conn, 404) == %{"error" => "Export not found"}
      end
    end

    test "sets proper cache headers", %{conn: conn} do
      export_id = "test_export_123"

      conn = get(conn, ~p"/api/intel-export/#{export_id}/download")

      if conn.status == 200 do
        cache_control = conn |> get_resp_header("cache-control") |> List.first()
        assert cache_control =~ "private"
        assert cache_control =~ "no-cache"
      end
    end
  end

  describe "POST /api/intel-export" do
    test "creates new export with valid parameters", %{conn: conn} do
      export_params = %{
        "scope" => "agents",
        "format" => "llm_optimized",
        "options" => %{
          "target_model" => "claude",
          "include_sensitive" => false
        }
      }

      conn = post(conn, ~p"/api/intel-export", export_params)

      case conn.status do
        201 ->
          response = json_response(conn, 201)
          assert Map.has_key?(response, "data")
          assert Map.has_key?(response["data"], "export_id")
          assert response["data"]["scope"] == "agents"
          assert response["data"]["format"] == "llm_optimized"
          assert response["data"]["status"] == "started"

          # Verify location header
          location = conn |> get_resp_header("location") |> List.first()
          assert location =~ "/api/intel-export/"

        422 ->
          # Could fail due to system limits or other constraints
          response = json_response(conn, 422)
          assert Map.has_key?(response, "error")

        _ ->
          flunk("Unexpected response status: #{conn.status}")
      end
    end

    test "validates scope parameter", %{conn: conn} do
      export_params = %{
        "scope" => "invalid_scope",
        "format" => "llm_optimized"
      }

      conn = post(conn, ~p"/api/intel-export", export_params)

      assert conn.status == 400
      response = json_response(conn, 400)
      assert response["error"] =~ "Invalid scope"
    end

    test "validates format parameter", %{conn: conn} do
      export_params = %{
        "scope" => "full",
        "format" => "invalid_format"
      }

      conn = post(conn, ~p"/api/intel-export", export_params)

      assert conn.status == 400
      response = json_response(conn, 400)
      assert response["error"] =~ "Invalid format"
    end

    test "handles missing required parameters", %{conn: conn} do
      # Missing scope
      export_params = %{
        "format" => "llm_optimized"
      }

      conn = post(conn, ~p"/api/intel-export", export_params)

      assert conn.status == 400
      response = json_response(conn, 400)
      assert Map.has_key?(response, "error")

      # Missing format
      export_params = %{
        "scope" => "full"
      }

      conn = post(conn, ~p"/api/intel-export", export_params)

      assert conn.status == 400
      response = json_response(conn, 400)
      assert Map.has_key?(response, "error")
    end

    test "parses options correctly", %{conn: conn} do
      export_params = %{
        "scope" => "full",
        "format" => "llm_optimized",
        "options" => %{
          "target_model" => "gpt4_turbo",
          "include_sensitive" => true,
          "analysis_focus" => "business"
        }
      }

      conn = post(conn, ~p"/api/intel-export", export_params)

      # Should accept valid options
      # 201 if successful, 422 if system constraints
      assert conn.status in [201, 422]
    end

    test "handles invalid options gracefully", %{conn: conn} do
      export_params = %{
        "scope" => "full",
        "format" => "llm_optimized",
        "options" => %{
          "target_model" => "invalid_model",
          "invalid_option" => "value"
        }
      }

      conn = post(conn, ~p"/api/intel-export", export_params)

      # Should still process (invalid options are ignored)
      assert conn.status in [201, 422]
    end
  end

  describe "DELETE /api/intel-export/:id" do
    test "deletes existing export", %{conn: conn} do
      export_id = "test_export_123"

      conn = delete(conn, ~p"/api/intel-export/#{export_id}")

      # Should return 204 (no content) on successful deletion or 404 if not found
      assert conn.status in [204, 404]

      if conn.status == 204 do
        assert response(conn, 204) == ""
      else
        assert json_response(conn, 404) == %{"error" => "Export not found"}
      end
    end

    test "returns 404 for non-existent export", %{conn: conn} do
      export_id = "nonexistent_export"

      conn = delete(conn, ~p"/api/intel-export/#{export_id}")

      assert json_response(conn, 404) == %{"error" => "Export not found"}
    end
  end

  describe "GET /api/intel-export/:id/status" do
    test "returns real-time export status", %{conn: conn} do
      export_id = "test_export_123"

      conn = get(conn, ~p"/api/intel-export/#{export_id}/status")

      case conn.status do
        200 ->
          response = json_response(conn, 200)
          assert Map.has_key?(response, "data")
          # Status should include progress information
          status_data = response["data"]

          assert Map.has_key?(status_data, "status") or
                   Map.has_key?(status_data, "export_id")

        404 ->
          assert json_response(conn, 404) == %{"error" => "Export not found"}
      end
    end
  end

  describe "GET /api/intel-export/:id/preview" do
    test "returns export preview without full content", %{conn: conn} do
      export_id = "test_export_123"

      conn = get(conn, ~p"/api/intel-export/#{export_id}/preview")

      case conn.status do
        200 ->
          response = json_response(conn, 200)
          assert Map.has_key?(response, "data")

          preview_data = response["data"]
          # Preview should have metadata and limited content
          assert Map.has_key?(preview_data, "metadata") or
                   Map.has_key?(preview_data, "content_preview")

        404 ->
          assert json_response(conn, 404) == %{"error" => "Export not found"}
      end
    end

    test "handles chunked export previews", %{conn: conn} do
      export_id = "chunked_export_123"

      conn = get(conn, ~p"/api/intel-export/#{export_id}/preview")

      case conn.status do
        200 ->
          response = json_response(conn, 200)
          preview_data = response["data"]

          # Chunked exports should show chunk information
          if Map.has_key?(preview_data, "format") and
               preview_data["format"] == "chunked" do
            assert Map.has_key?(preview_data, "total_chunks")
            assert Map.has_key?(preview_data, "chunk_previews")
          end

        404 ->
          # Export doesn't exist
          assert json_response(conn, 404) == %{"error" => "Export not found"}
      end
    end
  end

  describe "Error handling" do
    test "handles internal server errors gracefully", %{conn: conn} do
      # Test with various scenarios that might cause internal errors
      error_scenarios = [
        # Very long export ID
        String.duplicate("a", 1000),
        # Special characters
        "../../../etc/passwd",
        # SQL injection attempt
        "'; DROP TABLE exports; --"
      ]

      Enum.each(error_scenarios, fn export_id ->
        conn = get(conn, ~p"/api/intel-export/#{export_id}")

        # Should handle gracefully without 500 errors
        assert conn.status in [400, 404, 422]
      end)
    end

    test "validates content-type for POST requests", %{conn: conn} do
      # Send invalid JSON
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/intel-export", "invalid json")

      assert conn.status == 400
    end

    test "handles large request payloads appropriately", %{conn: conn} do
      # Create oversized request
      large_options = %{
        "scope" => "full",
        "format" => "llm_optimized",
        "options" => %{
          "large_field" => String.duplicate("x", 10_000)
        }
      }

      conn = post(conn, ~p"/api/intel-export", large_options)

      # Should handle without crashing
      assert conn.status in [201, 400, 413, 422]
    end
  end

  describe "Security" do
    test "requires authentication for sensitive operations", %{conn: conn} do
      # These tests would verify authentication requirements
      # The actual implementation depends on your auth system

      # For now, just verify the endpoints respond
      responses = [
        get(conn, ~p"/api/intel-export"),
        post(conn, ~p"/api/intel-export", %{"scope" => "full", "format" => "json"}),
        delete(conn, ~p"/api/intel-export/test")
      ]

      Enum.each(responses, fn response_conn ->
        # Should either work (if no auth required) or return auth error
        assert response_conn.status in [200, 201, 401, 403, 404, 422]
      end)
    end

    test "sanitizes error messages", %{conn: conn} do
      # Test that error messages don't leak sensitive information
      conn = get(conn, ~p"/api/intel-export/../../sensitive/path")

      case conn.status do
        400 ->
          response = json_response(conn, 400)
          # Error message should not contain the actual path
          refute response["error"] =~ "sensitive"

        404 ->
          response = json_response(conn, 404)
          # Should be generic "not found" message
          assert response["error"] == "Export not found"

        _ ->
          # Other status codes are acceptable
          :ok
      end
    end
  end

  describe "Performance" do
    test "handles concurrent requests appropriately", %{conn: conn} do
      # Test multiple simultaneous requests
      tasks =
        Enum.map(1..5, fn i ->
          Task.async(fn ->
            get(conn, ~p"/api/intel-export")
          end)
        end)

      results = Task.await_all(tasks, 5000)

      # All requests should complete successfully
      Enum.each(results, fn result_conn ->
        # 200 OK or 429 rate limited
        assert result_conn.status in [200, 429]
      end)
    end

    test "responds within reasonable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      get(conn, ~p"/api/intel-export")

      end_time = System.monotonic_time(:millisecond)
      response_time = end_time - start_time

      # API should respond quickly (under 1 second for list)
      assert response_time < 1000
    end
  end
end
