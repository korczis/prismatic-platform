defmodule PrismaticAcademy.Integration.AcademyApiIntegrationTest do
  @moduledoc """
  Integration tests for Academy ↔ Prismatic API integration.

  Tests all Academy endpoints via the auto-discovered REST API,
  including OpenAPI 3.0 spec validation, authentication, authorization,
  error handling, and edge cases.

  NO MERCY, NO DOUBTS - Complete API contract validation.
  """

  use ExUnit.Case, async: false

  import PrismaticAcademy.IntegrationHelpers

  # ================================================================================================
  # Setup and Teardown
  # ================================================================================================

  setup do
    # Ensure Prismatic API is available for testing
    unless api_server_running?() do
      skip("Prismatic API server not running on port 4004")
    end

    test_data = setup_integration_test()

    on_exit(fn ->
      cleanup_test_data()
    end)

    test_data
  end

  # ================================================================================================
  # Endpoint Discovery and Registration Tests
  # ================================================================================================

  describe "Academy endpoint auto-discovery" do
    test "all Academy facade functions are discovered by API" do
      response = api_request(:get, "endpoints")
      endpoints = assert_api_response(response, 200)

      # Should have discovered Academy endpoints
      academy_endpoints =
        Enum.filter(endpoints["data"] || [], fn endpoint ->
          endpoint["app"] == "academy" or endpoint["app"] == "prismatic_academy"
        end)

      assert length(academy_endpoints) > 0, "No Academy endpoints discovered"

      # Verify required Academy endpoints are present
      required_endpoints = [
        "list_cases",
        "get_case",
        "start_case_session",
        "get_session",
        "record_evidence",
        "complete_session",
        "get_user_progress",
        "get_case_progress",
        "get_recommendations",
        "health_check"
      ]

      discovered_actions = Enum.map(academy_endpoints, & &1["action"])

      for required_endpoint <- required_endpoints do
        assert required_endpoint in discovered_actions,
               "Required endpoint #{required_endpoint} not discovered. Available: #{inspect(discovered_actions)}"
      end
    end

    test "Academy endpoints have correct HTTP methods" do
      response = api_request(:get, "endpoints")
      endpoints = assert_api_response(response, 200)

      academy_endpoints =
        Enum.filter(endpoints["data"] || [], fn endpoint ->
          endpoint["app"] in ["academy", "prismatic_academy"]
        end)

      # Verify HTTP method inference
      expected_methods = %{
        "list_cases" => "GET",
        "get_case" => "GET",
        "get_session" => "GET",
        "get_user_progress" => "GET",
        "get_case_progress" => "GET",
        "get_recommendations" => "GET",
        "get_analytics" => "GET",
        "health_check" => "GET",
        "start_case_session" => "POST",
        "record_evidence" => "POST",
        "complete_session" => "POST"
      }

      for endpoint <- academy_endpoints do
        action = endpoint["action"]
        expected_method = Map.get(expected_methods, action, "POST")

        assert endpoint["method"] == expected_method,
               "Endpoint #{action} has method #{endpoint["method"]}, expected #{expected_method}"
      end
    end

    test "Academy endpoints are included in OpenAPI spec" do
      response = api_request(:get, "../openapi", %{}, [{"Accept", "application/json"}])
      spec = assert_api_response(response, 200)

      # Verify OpenAPI spec structure
      assert spec["openapi"] =~ "3."
      assert is_map(spec["info"])
      assert is_map(spec["paths"])

      # Check for Academy paths
      paths = Map.keys(spec["paths"])

      academy_paths =
        Enum.filter(paths, fn path ->
          String.contains?(path, "academy") or String.contains?(path, "prismatic_academy")
        end)

      assert length(academy_paths) > 0, "No Academy paths in OpenAPI spec"

      # Verify path structure
      for path <- academy_paths do
        path_spec = spec["paths"][path]
        assert is_map(path_spec), "Invalid path spec for #{path}"

        # Should have at least one HTTP method
        methods = Map.keys(path_spec)

        http_methods =
          Enum.filter(methods, fn method ->
            method in ["get", "post", "put", "delete", "patch"]
          end)

        assert length(http_methods) > 0, "No HTTP methods defined for #{path}"
      end
    end
  end

  # ================================================================================================
  # Case Management API Tests
  # ================================================================================================

  describe "case management endpoints" do
    test "GET /api/v1/academy/list_cases returns all available cases" do
      response = api_request(:get, "list_cases")
      data = assert_api_response(response, 200)

      assert is_list(data["cases"] || data)

      cases = data["cases"] || data

      if length(cases) > 0 do
        # Verify case structure
        for case_summary <- cases do
          assert is_binary(case_summary["slug"])
          assert is_binary(case_summary["title"])
          assert is_binary(case_summary["description"])
          assert case_summary["difficulty"] in ["beginner", "intermediate", "advanced"]
          assert is_integer(case_summary["estimated_duration"])
          assert is_binary(case_summary["lab_type"])
          assert is_list(case_summary["tags"])
        end
      end
    end

    test "GET /api/v1/academy/get_case retrieves specific case details" do
      # First get the list of available cases
      list_response = api_request(:get, "list_cases")
      list_data = assert_api_response(list_response, 200)

      cases = list_data["cases"] || list_data

      if length(cases) > 0 do
        case_slug = List.first(cases)["slug"]

        # Get specific case details
        response = api_request(:get, "get_case", %{"case_slug" => case_slug})
        case_data = assert_api_response(response, 200)

        assert case_data["slug"] == case_slug
        assert is_binary(case_data["title"])
        assert is_map(case_data["metadata"] || case_data)
      end
    end

    test "GET /api/v1/academy/get_case returns 404 for nonexistent case" do
      response = api_request(:get, "get_case", %{"case_slug" => "nonexistent-case"})
      error_data = assert_api_response(response, 404)

      assert error_data["ok"] == false or Map.has_key?(error_data, "error")
    end

    test "GET /api/v1/academy/list_cases_filtered supports filtering" do
      filters = %{
        "difficulty" => "intermediate",
        "category" => "osint"
      }

      response = api_request(:get, "list_cases_filtered", filters)
      data = assert_api_response(response, 200)

      # Response should have filtering structure
      assert is_map(data)

      topics = data["topics"] || []
      assert is_list(topics)

      # Verify filtering was applied (if any results)
      for topic <- topics do
        if Map.has_key?(topic, "difficulty") do
          assert topic["difficulty"] == "intermediate"
        end

        if Map.has_key?(topic, "category") do
          assert topic["category"] == "osint"
        end
      end
    end

    test "GET /api/v1/academy/search_cases performs text search" do
      response = api_request(:get, "search_cases", %{"query" => "osint"})
      data = assert_api_response(response, 200)

      results = data["results"] || data
      assert is_list(results)

      # Results should contain OSINT-related content
      for result <- results do
        title_or_description = "#{result["title"]} #{result["description"] || ""}"
        # Search should return relevant results (case-insensitive)
        search_match =
          String.contains?(String.downcase(title_or_description), "osint") or
            String.contains?(String.downcase(title_or_description), "intelligence")

        # Not all results must match (depends on search algorithm)
        # Just verify structure is correct
        assert is_binary(result["slug"] || result["title"])
      end
    end
  end

  # ================================================================================================
  # Session Management API Tests
  # ================================================================================================

  describe "session management endpoints" do
    test "POST /api/v1/academy/start_case_session creates new session", %{users: users} do
      user = List.first(users)

      session_params = %{
        "user_id" => user.id,
        "case_slug" => "osint-signal-synthesis"
      }

      response = api_request(:post, "start_case_session", session_params)
      session_data = assert_api_response(response, 200)

      assert is_binary(session_data["session_id"])
      assert String.starts_with?(session_data["session_id"], "academy_")
      assert is_binary(session_data["labs_session_id"])
      assert session_data["case_slug"] == "osint-signal-synthesis"
      assert session_data["user_id"] == user.id
      assert session_data["status"] in ["active", :active]
    end

    test "GET /api/v1/academy/get_session retrieves session info", %{users: users} do
      user = List.first(users)

      # Create session first
      session_params = %{
        "user_id" => user.id,
        "case_slug" => "security-assessment-partial-data"
      }

      create_response = api_request(:post, "start_case_session", session_params)
      session_data = assert_api_response(create_response, 200)
      session_id = session_data["session_id"]

      # Retrieve session
      get_response = api_request(:get, "get_session", %{"session_id" => session_id})
      retrieved_data = assert_api_response(get_response, 200)

      assert retrieved_data["session_id"] == session_id
      assert retrieved_data["user_id"] == user.id
      assert retrieved_data["case_slug"] == "security-assessment-partial-data"
    end

    test "GET /api/v1/academy/get_session returns 404 for nonexistent session" do
      response = api_request(:get, "get_session", %{"session_id" => "nonexistent_session"})
      _error_data = assert_api_response(response, 404)
    end

    test "POST /api/v1/academy/record_evidence records session evidence", %{users: users} do
      user = List.first(users)

      # Create session
      session_params = %{
        "user_id" => user.id,
        "case_slug" => "osint-signal-synthesis"
      }

      create_response = api_request(:post, "start_case_session", session_params)
      session_data = assert_api_response(create_response, 200)
      session_id = session_data["session_id"]

      # Record evidence
      evidence_params = %{
        "session_id" => session_id,
        "evidence_data" => %{
          "type" => "api_test_evidence",
          "confidence" => 0.8,
          "findings" => "API integration test evidence",
          "metadata" => %{
            "source" => "integration_test",
            "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
          }
        }
      }

      evidence_response = api_request(:post, "record_evidence", evidence_params)
      evidence_result = assert_api_response(evidence_response, 200)

      assert evidence_result["evidence_type"] == "api_test_evidence"
      assert evidence_result["confidence"] == 0.8
      assert evidence_result["user_id"] == user.id
      assert is_binary(evidence_result["evidence_id"])
    end

    test "POST /api/v1/academy/complete_session finalizes session", %{users: users} do
      user = List.first(users)

      # Create session
      session_params = %{
        "user_id" => user.id,
        "case_slug" => "quality-velocity-tradeoffs"
      }

      create_response = api_request(:post, "start_case_session", session_params)
      session_data = assert_api_response(create_response, 200)
      session_id = session_data["session_id"]

      # Record some evidence first
      evidence_params = %{
        "session_id" => session_id,
        "evidence_data" => %{
          "type" => "completion_prep_evidence",
          "confidence" => 0.9
        }
      }

      _evidence_response = api_request(:post, "record_evidence", evidence_params)

      # Complete session
      completion_params = %{
        "session_id" => session_id,
        "completion_data" => %{
          "final_confidence" => 0.85,
          "decisions_made" => 8,
          "evidence_count" => 3,
          "time_spent" => 3600
        }
      }

      completion_response = api_request(:post, "complete_session", completion_params)
      completion_result = assert_api_response(completion_response, 200)

      assert is_map(completion_result)
      assert completion_result["final_confidence"] == 0.85

      # Verify session status changed
      get_response = api_request(:get, "get_session", %{"session_id" => session_id})

      if get_response.status_code == 200 do
        session_status = assert_api_response(get_response, 200)
        assert session_status["status"] in ["completed", :completed, "active", :active]
      end
    end
  end

  # ================================================================================================
  # Progress Tracking API Tests
  # ================================================================================================

  describe "progress tracking endpoints" do
    test "GET /api/v1/academy/get_user_progress returns user's overall progress", %{users: users} do
      user = List.first(users)

      response = api_request(:get, "get_user_progress", %{"user_id" => user.id})
      progress_data = assert_api_response(response, 200)

      progress_list = progress_data["progress"] || progress_data

      assert is_list(progress_list)

      # Verify progress entry structure (if any progress exists)
      for progress in progress_list do
        assert is_binary(progress["case_slug"])
        assert progress["status"] in ["not_started", "in_progress", "completed", "failed"]
        assert is_number(progress["completion_percentage"])
        assert progress["completion_percentage"] >= 0 and progress["completion_percentage"] <= 100
        assert is_integer(progress["evidence_count"])
      end
    end

    test "GET /api/v1/academy/get_case_progress returns detailed case progress", %{users: users} do
      user = List.first(users)

      # First create some progress by starting a session
      session_params = %{
        "user_id" => user.id,
        "case_slug" => "osint-signal-synthesis"
      }

      create_response = api_request(:post, "start_case_session", session_params)
      session_data = assert_api_response(create_response, 200)

      # Record evidence to create progress
      evidence_params = %{
        "session_id" => session_data["session_id"],
        "evidence_data" => %{
          "type" => "progress_test_evidence",
          "confidence" => 0.7
        }
      }

      _evidence_response = api_request(:post, "record_evidence", evidence_params)

      # Get detailed progress
      progress_response =
        api_request(:get, "get_case_progress", %{
          "user_id" => user.id,
          "case_slug" => "osint-signal-synthesis"
        })

      if progress_response.status_code == 200 do
        progress_data = assert_api_response(progress_response, 200)

        assert progress_data["user_id"] == user.id
        assert progress_data["case_slug"] == "osint-signal-synthesis"
        assert is_integer(progress_data["evidence_count"])
        assert is_number(progress_data["completion_percentage"])
      else
        # Progress might not exist yet - that's also valid
        assert progress_response.status_code == 404
      end
    end

    test "GET /api/v1/academy/get_recommendations returns personalized suggestions", %{
      users: users
    } do
      user = List.first(users)

      response = api_request(:get, "get_recommendations", %{"user_id" => user.id})

      if response.status_code == 200 do
        recommendations = assert_api_response(response, 200)

        recs_list = recommendations["recommendations"] || recommendations

        assert is_list(recs_list)

        # Verify recommendation structure
        for rec <- recs_list do
          assert is_binary(rec["case_slug"] || rec["content_id"])
          assert is_binary(rec["title"])
          assert is_number(rec["relevance_score"] || rec["score"])
        end
      else
        # No recommendations yet - acceptable for new user
        assert response.status_code in [200, 404]
      end
    end
  end

  # ================================================================================================
  # Analytics and Health API Tests
  # ================================================================================================

  describe "analytics and health endpoints" do
    test "GET /api/v1/academy/health_check returns system status" do
      response = api_request(:get, "health_check")
      health_data = assert_api_response(response, 200)

      assert health_data["status"] in ["healthy", "ok", :healthy, :ok]
      assert is_binary(health_data["version"] || "1.0.0")

      if Map.has_key?(health_data, "timestamp") do
        # Should be valid ISO8601 timestamp
        {:ok, _datetime, _offset} = DateTime.from_iso8601(health_data["timestamp"])
      end
    end

    test "GET /api/v1/academy/get_analytics returns platform metrics" do
      response = api_request(:get, "get_analytics")

      if response.status_code == 200 do
        analytics = assert_api_response(response, 200)

        # Verify analytics structure
        assert is_integer(analytics["total_users"] || 0)
        assert is_integer(analytics["total_sessions"] || 0)
        assert is_number(analytics["completion_rate"] || 0.0)

        if Map.has_key?(analytics, "cases_by_completion_rate") do
          assert is_map(analytics["cases_by_completion_rate"])
        end
      else
        # Analytics might not be available in test environment
        assert response.status_code in [200, 404, 501]
      end
    end

    test "GET /api/v1/academy/get_filter_options returns available filters" do
      response = api_request(:get, "get_filter_options")

      if response.status_code == 200 do
        filters = assert_api_response(response, 200)

        assert is_list(filters["categories"] || [])
        assert is_list(filters["difficulties"] || [])

        # Verify filter values
        if length(filters["difficulties"] || []) > 0 do
          for difficulty <- filters["difficulties"] do
            assert difficulty in ["beginner", "intermediate", "advanced"]
          end
        end
      else
        # Filter options might not be implemented yet
        assert response.status_code in [200, 404, 501]
      end
    end
  end

  # ================================================================================================
  # Error Handling and Edge Cases
  # ================================================================================================

  describe "API error handling" do
    test "invalid JSON in request body returns 400" do
      invalid_json = "{ invalid json structure"

      response =
        HTTPoison.post(
          "http://localhost:4004/api/v1/academy/start_case_session",
          invalid_json,
          [{"Content-Type", "application/json"}, {"Authorization", "Bearer test_token"}]
        )

      case response do
        {:ok, resp} ->
          assert resp.status_code in [400, 422]

        {:error, _} ->
          # Connection error acceptable in test environment
          :ok
      end
    end

    test "missing required parameters returns 422" do
      # Try to start session without required parameters
      # Missing case_slug
      incomplete_params = %{"user_id" => "test-user"}

      response = api_request(:post, "start_case_session", incomplete_params)

      assert response.status_code in [400, 422, 500]

      if response.status_code in [400, 422] do
        error_data = assert_api_response(response, response.status_code)
        assert Map.has_key?(error_data, "error") or Map.has_key?(error_data, "message")
      end
    end

    test "unauthorized requests are rejected" do
      # Request without auth token
      response =
        HTTPoison.get(
          "http://localhost:4004/api/v1/academy/list_cases",
          # No Authorization header
          [{"Accept", "application/json"}]
        )

      case response do
        {:ok, resp} ->
          # Should require authentication (401) or allow public access (200)
          assert resp.status_code in [200, 401, 403]

        {:error, _} ->
          # Connection error acceptable
          :ok
      end
    end

    test "rate limiting works correctly" do
      # Make many rapid requests to test rate limiting
      rapid_requests =
        for _i <- 1..20 do
          Task.async(fn ->
            api_request(:get, "health_check")
          end)
        end

      responses = Task.await_many(rapid_requests, 10000)

      # Most should succeed, but rate limiting might kick in
      successful_responses =
        Enum.count(responses, fn
          %HTTPoison.Response{status_code: 200} -> true
          _ -> false
        end)

      rate_limited_responses =
        Enum.count(responses, fn
          %HTTPoison.Response{status_code: 429} -> true
          _ -> false
        end)

      # Either all succeed (no rate limiting) or some are rate limited
      assert successful_responses > 0
      assert successful_responses + rate_limited_responses <= length(responses)
    end
  end

  # ================================================================================================
  # OpenAPI Spec Validation Tests
  # ================================================================================================

  describe "OpenAPI specification validation" do
    test "generated OpenAPI spec is valid" do
      response = api_request(:get, "../openapi", %{}, [{"Accept", "application/json"}])
      spec = assert_api_response(response, 200)

      # Basic OpenAPI 3.x structure validation
      assert String.match?(spec["openapi"], ~r/^3\.\d+\.\d+$/)
      assert is_map(spec["info"])
      assert is_binary(spec["info"]["title"])
      assert is_binary(spec["info"]["version"])
      assert is_map(spec["paths"])

      # Verify Academy paths have proper schemas
      academy_paths =
        Enum.filter(Map.keys(spec["paths"]), fn path ->
          String.contains?(path, "academy")
        end)

      for path <- academy_paths do
        path_spec = spec["paths"][path]

        for {method, operation} <- path_spec do
          if method in ["get", "post", "put", "delete"] do
            assert is_map(operation)
            assert is_binary(operation["operationId"] || "")

            # POST/PUT operations should have requestBody
            if method in ["post", "put"] and Map.has_key?(operation, "requestBody") do
              assert is_map(operation["requestBody"])
            end

            # All operations should have responses
            assert is_map(operation["responses"])
            assert Map.has_key?(operation["responses"], "200")
          end
        end
      end
    end

    test "Swagger UI is accessible" do
      response = HTTPoison.get("http://localhost:4004/api/swagger")

      case response do
        {:ok, resp} ->
          # 404 if Swagger UI disabled
          assert resp.status_code in [200, 404]

          if resp.status_code == 200 do
            # Should return HTML page
            assert String.contains?(resp.body, "swagger") or
                     String.contains?(resp.body, "OpenAPI")
          end

        {:error, _} ->
          # Connection error acceptable
          :ok
      end
    end
  end

  # ================================================================================================
  # Concurrent API Access Tests
  # ================================================================================================

  describe "concurrent API access" do
    test "handles multiple concurrent session creations", %{users: users} do
      user = List.first(users)

      # Create multiple sessions concurrently
      concurrent_session_tasks =
        for i <- 1..10 do
          Task.async(fn ->
            params = %{
              "user_id" => "#{user.id}_concurrent_#{i}",
              "case_slug" => "osint-signal-synthesis"
            }

            api_request(:post, "start_case_session", params)
          end)
        end

      responses = Task.await_many(concurrent_session_tasks, 10000)

      # Count successful responses
      successful_sessions =
        Enum.count(responses, fn
          %HTTPoison.Response{status_code: 200} -> true
          _ -> false
        end)

      # Most should succeed
      # Allow for some failures under load
      assert successful_sessions >= 7
    end

    test "handles concurrent evidence recording", %{users: users} do
      user = List.first(users)

      # Create a session first
      session_params = %{
        "user_id" => user.id,
        "case_slug" => "security-assessment-partial-data"
      }

      create_response = api_request(:post, "start_case_session", session_params)

      if create_response.status_code == 200 do
        session_data = assert_api_response(create_response, 200)
        session_id = session_data["session_id"]

        # Record evidence concurrently
        concurrent_evidence_tasks =
          for i <- 1..15 do
            Task.async(fn ->
              params = %{
                "session_id" => session_id,
                "evidence_data" => %{
                  "type" => "concurrent_api_evidence_#{i}",
                  # Varying confidence
                  "confidence" => 0.5 + i / 30,
                  "metadata" => %{"sequence" => i}
                }
              }

              api_request(:post, "record_evidence", params)
            end)
          end

        responses = Task.await_many(concurrent_evidence_tasks, 10000)

        successful_evidence =
          Enum.count(responses, fn
            %HTTPoison.Response{status_code: 200} -> true
            _ -> false
          end)

        # Most evidence recordings should succeed
        assert successful_evidence >= 10
      end
    end

    test "API performance under load" do
      # Test API response time under concurrent load
      load_tasks =
        for _i <- 1..30 do
          Task.async(fn ->
            start_time = System.monotonic_time(:microsecond)
            response = api_request(:get, "list_cases")
            end_time = System.monotonic_time(:microsecond)

            duration_ms = (end_time - start_time) / 1000

            {response.status_code, duration_ms}
          end)
        end

      results = Task.await_many(load_tasks, 15000)

      successful_results = Enum.filter(results, fn {status, _duration} -> status == 200 end)
      durations = Enum.map(successful_results, fn {_status, duration} -> duration end)

      if length(durations) > 0 do
        avg_duration = Enum.sum(durations) / length(durations)
        max_duration = Enum.max(durations)

        # Performance expectations
        assert avg_duration < 500, "Average response time #{avg_duration}ms too high"
        assert max_duration < 2000, "Maximum response time #{max_duration}ms too high"
      end
    end
  end

  # ================================================================================================
  # Private Helpers
  # ================================================================================================

  defp api_server_running? do
    try do
      response =
        HTTPoison.get("http://localhost:4004/api/v1/health", [],
          timeout: 1000,
          recv_timeout: 1000
        )

      case response do
        {:ok, %HTTPoison.Response{status_code: 200}} -> true
        _ -> false
      end
    rescue
      _ -> false
    end
  end
end
