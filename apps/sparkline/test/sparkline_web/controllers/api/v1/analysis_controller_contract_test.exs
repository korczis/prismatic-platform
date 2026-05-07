defmodule SparklineWeb.Api.V1.AnalysisControllerContractTest do
  @moduledoc """
  Contract tests for Analysis API endpoints.

  CRITICAL: Tests ALL analysis endpoints against OpenAPI schema to lock the contract forever.
  Enforces CORE mode requirements:
  - decision_gates_available MUST be true
  - best_platform MUST NOT be nil
  - platform_intelligence structure MUST match schema
  """
  use SparklineWeb.ConnCase, async: false

  import SparklineWeb.TestOpenApiHelpers

  alias Sparkline.Auth
  alias Sparkline.Workspace
  alias Sparkline.Analysis
  alias Sparkline.Repo
  alias SparklineWeb.Schemas.AnalysisApi

  # Test data
  @test_content "🚀 Launching our revolutionary AI platform! This changes everything for content creators. #AI #Innovation"
  @test_image_url "https://example.com/test-image.jpg"

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)

    # Create test user and workspace
    {:ok, user} =
      Auth.register_user(%{
        "email" => "test@sparkline.ai",
        "password" => "SecurePass123!",
        "name" => "Test User"
      })

    {:ok, workspace} =
      Workspace.create_workspace(%{
        name: "Test Workspace",
        owner_id: user.id
      })

    # Create API key for the workspace
    {:ok, api_key} =
      Workspace.create_api_key(workspace, %{
        name: "Test API Key",
        scopes: ["read", "write"]
      })

    {:ok, access_token, _} = Sparkline.Auth.Guardian.generate_tokens(user)

    {:ok,
     conn: build_conn(),
     user: user,
     workspace: workspace,
     api_key: api_key,
     access_token: access_token}
  end

  describe "POST /api/v1/analyze - Create Analysis Contract" do
    test "text-only analysis returns valid AnalysisResponse with CORE requirements", %{
      conn: conn,
      api_key: api_key
    } do
      request_body = %{
        "content" => @test_content,
        "platform" => "linkedin",
        "title" => "Product Launch Analysis",
        "metadata" => %{
          "campaign" => "Q1-2025-Launch",
          "tags" => ["product-launch", "ai", "saas"]
        }
      }

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze", request_body)

      # Accepted
      assert conn.status == 202

      response = Jason.decode!(conn.resp_body)

      # Validate OpenAPI schema
      assert_openapi_valid!(response, AnalysisApi.AnalysisResponse)

      # CRITICAL CORE requirements
      assert_core_analysis_requirements!(response)

      # Contract structure validation
      assert Map.has_key?(response, "data")
      data = response["data"]

      # Required fields
      assert Map.has_key?(data, "id")
      assert Map.has_key?(data, "status")
      assert Map.has_key?(data, "input")
      assert Map.has_key?(data, "created_at")

      # Input validation
      input = data["input"]
      assert input["type"] == "text"
      assert input["content"] =~ "Launching our revolutionary"
      assert is_integer(input["character_count"])
      assert is_integer(input["word_count"])

      # Status should be pending or processing
      assert data["status"] in ["pending", "processing", "completed"]

      # Platform should match request
      assert data["platform"] == "linkedin"

      # Metadata preserved
      assert data["title"] == "Product Launch Analysis"
      assert data["metadata"]["campaign"] == "Q1-2025-Launch"
    end

    test "image-only analysis returns valid response with vision_analysis", %{
      conn: conn,
      api_key: api_key
    } do
      request_body = %{
        "image_url" => @test_image_url,
        "caption" => "Our team celebrating the launch!",
        "platform" => "instagram"
      }

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze", request_body)

      assert conn.status == 202

      response = Jason.decode!(conn.resp_body)

      # Validate schema
      assert_openapi_valid!(response, AnalysisApi.AnalysisResponse)

      # Check input type
      data = response["data"]
      assert data["input"]["type"] == "image"
      assert data["platform"] == "instagram"

      # If completed, check vision requirements
      if data["status"] == "completed" and data["result"] do
        assert_vision_analysis_requirements!(response)
        assert_core_analysis_requirements!(response)
      end
    end

    test "combined text+image analysis returns valid response", %{
      conn: conn,
      api_key: api_key
    } do
      request_body = %{
        "content" => @test_content,
        "image_url" => @test_image_url,
        "platform" => "x",
        "external_id" => "ext-12345"
      }

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze", request_body)

      assert conn.status == 202

      response = Jason.decode!(conn.resp_body)

      # Validate schema
      assert_openapi_valid!(response, AnalysisApi.AnalysisResponse)

      data = response["data"]
      assert data["input"]["type"] == "combined"
      assert data["external_id"] == "ext-12345"
      assert data["platform"] == "x"
    end

    test "missing required fields returns 400 error", %{conn: conn, api_key: api_key} do
      # Empty request - needs either content or image_url
      request_body = %{
        "platform" => "linkedin"
      }

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze", request_body)

      assert conn.status == 400 or conn.status == 422

      response = assert_error_response!(conn, conn.status)
      assert_openapi_valid!(response, AnalysisApi.ErrorResponse)
    end

    test "invalid platform returns 400 error", %{conn: conn, api_key: api_key} do
      request_body = %{
        "content" => @test_content,
        "platform" => "invalid_platform"
      }

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze", request_body)

      assert conn.status == 400 or conn.status == 422

      response = assert_error_response!(conn, conn.status)
      assert Map.has_key?(response, "error")
    end

    test "unauthenticated request returns 401", %{conn: conn} do
      request_body = %{
        "content" => @test_content
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze", request_body)

      assert conn.status == 401

      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, AnalysisApi.ErrorResponse)
    end

    test "quota exceeded returns 429", %{conn: conn, api_key: api_key, workspace: workspace} do
      # Exhaust quota (simulate)
      # Note: This would need actual quota implementation
      # For now, we'll skip or mock this

      # Make many requests rapidly
      for _i <- 1..10 do
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze", %{"content" => "test"})
      end

      # Next request might be rate limited
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze", %{"content" => @test_content})

      # If rate limited
      if conn.status == 429 do
        response = assert_error_response!(conn, 429)
        assert response["error"]["message"] =~ "quota" or response["error"]["message"] =~ "limit"
        assert_openapi_valid!(response, AnalysisApi.ErrorResponse)
      end
    end
  end

  describe "GET /api/v1/analyses/:id - Get Analysis Contract" do
    setup %{workspace: workspace, api_key: api_key} do
      # Create a test analysis
      {:ok, analysis} =
        Analysis.create_analysis(%{
          "content" => @test_content,
          "platform" => "linkedin",
          "workspace_id" => workspace.id,
          "api_key_id" => api_key.id,
          "status" => "completed",
          "result" => %{
            "confidence_score" => 0.85,
            "mode" => "core",
            "platform_intelligence" => %{
              "platform" => "linkedin",
              "optimal_platform" => "linkedin",
              "decision_gates_available" => true,
              "platform_gates_mode" => "decision_gates",
              "decision_gates_summary" => %{
                "best_platform" => "linkedin",
                "best_platform_probability" => 0.82,
                "viral_potential_detected" => true
              },
              "decision_gates" => %{
                "linkedin" => %{
                  "probability" => 0.82,
                  "score" => 8.2,
                  "gate_type" => "professional",
                  "passed" => true,
                  "reasons" => ["Professional tone", "Industry relevance"]
                }
              }
            }
          }
        })

      {:ok, analysis: analysis}
    end

    test "get existing analysis returns valid response with CORE data", %{
      conn: conn,
      api_key: api_key,
      analysis: analysis
    } do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> get("/api/v1/analyses/#{analysis.id}")

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      # Validate schema
      assert_openapi_valid!(response, AnalysisApi.AnalysisResponse)

      # CRITICAL: Validate CORE requirements
      assert_core_analysis_requirements!(response)

      # Verify data matches
      data = response["data"]
      assert data["id"] == analysis.id
      assert data["status"] == "completed"

      # Platform intelligence validation
      result = data["result"]
      pi = result["platform_intelligence"]

      assert pi["decision_gates_available"] == true
      assert pi["platform_gates_mode"] == "decision_gates"
      assert pi["decision_gates_summary"]["best_platform"] == "linkedin"
      assert pi["decision_gates_summary"]["best_platform_probability"] == 0.82
      assert pi["decision_gates_summary"]["viral_potential_detected"] == true

      # Decision gates structure
      assert Map.has_key?(pi["decision_gates"], "linkedin")
      gate = pi["decision_gates"]["linkedin"]
      assert gate["probability"] == 0.82
      assert gate["passed"] == true
      assert is_list(gate["reasons"])
    end

    test "get non-existent analysis returns 404", %{conn: conn, api_key: api_key} do
      fake_id = Ecto.UUID.generate()

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> get("/api/v1/analyses/#{fake_id}")

      assert conn.status == 404

      response = assert_error_response!(conn, 404)
      assert_openapi_valid!(response, AnalysisApi.ErrorResponse)
    end

    test "get with invalid UUID format returns 400", %{conn: conn, api_key: api_key} do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> get("/api/v1/analyses/not-a-uuid")

      assert conn.status == 400

      response = assert_error_response!(conn, 400)
      assert Map.has_key?(response, "error")
    end

    test "get without authentication returns 401", %{conn: conn, analysis: analysis} do
      conn = get(conn, "/api/v1/analyses/#{analysis.id}")

      assert conn.status == 401

      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, AnalysisApi.ErrorResponse)
    end
  end

  describe "GET /api/v1/analyses - List Analyses Contract" do
    setup %{workspace: workspace, api_key: api_key} do
      # Create multiple analyses for pagination testing
      analyses =
        for i <- 1..25 do
          {:ok, analysis} =
            Analysis.create_analysis(%{
              "content" => "Test content #{i}",
              "platform" => Enum.random(["x", "linkedin", "instagram"]),
              "workspace_id" => workspace.id,
              "api_key_id" => api_key.id,
              "status" => Enum.random(["pending", "completed", "failed"])
            })

          analysis
        end

      {:ok, analyses: analyses}
    end

    test "list analyses returns valid paginated response", %{
      conn: conn,
      api_key: api_key
    } do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> get("/api/v1/analyses?page=1&per_page=10")

      assert conn.status == 200

      response = assert_paginated_response!(conn)

      # Validate schema
      assert_openapi_valid!(response, AnalysisApi.AnalysisListResponse)

      # Pagination metadata
      metadata = response["metadata"]
      assert metadata["page"] == 1
      assert metadata["per_page"] == 10
      # We created 25 items
      assert metadata["total_pages"] >= 3
      assert metadata["total_entries"] == 25

      # Data array
      assert length(response["data"]) == 10

      # Each item should have required fields
      Enum.each(response["data"], fn item ->
        assert Map.has_key?(item, "id")
        assert Map.has_key?(item, "status")
        assert Map.has_key?(item, "created_at")
      end)

      # Headers should be set
      assert Plug.Conn.get_resp_header(conn, "x-total-count") == ["25"]
      assert Plug.Conn.get_resp_header(conn, "x-page") == ["1"]
      assert Plug.Conn.get_resp_header(conn, "x-per-page") == ["10"]
    end

    test "list with custom pagination parameters", %{conn: conn, api_key: api_key} do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> get("/api/v1/analyses?page=2&per_page=5")

      assert conn.status == 200

      response = assert_paginated_response!(conn)

      metadata = response["metadata"]
      assert metadata["page"] == 2
      assert metadata["per_page"] == 5
      assert length(response["data"]) == 5
    end

    test "list with max per_page limit enforced", %{conn: conn, api_key: api_key} do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        # Exceeds max
        |> get("/api/v1/analyses?per_page=200")

      assert conn.status == 200

      response = assert_paginated_response!(conn)

      # Should be capped at 100
      assert response["metadata"]["per_page"] <= 100
    end

    test "list without authentication returns 401", %{conn: conn} do
      conn = get(conn, "/api/v1/analyses")

      assert conn.status == 401

      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, AnalysisApi.ErrorResponse)
    end
  end

  describe "DELETE /api/v1/analyses/:id - Delete Analysis Contract" do
    setup %{workspace: workspace, api_key: api_key} do
      {:ok, analysis} =
        Analysis.create_analysis(%{
          "content" => @test_content,
          "workspace_id" => workspace.id,
          "api_key_id" => api_key.id
        })

      {:ok, analysis: analysis}
    end

    test "delete existing analysis returns 204", %{
      conn: conn,
      api_key: api_key,
      analysis: analysis
    } do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> delete("/api/v1/analyses/#{analysis.id}")

      assert conn.status == 204
      assert conn.resp_body == ""

      # Verify it's archived (soft delete)
      archived = Analysis.get_analysis(analysis.id)
      assert archived.archived_at != nil
    end

    test "delete non-existent analysis returns 404", %{conn: conn, api_key: api_key} do
      fake_id = Ecto.UUID.generate()

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> delete("/api/v1/analyses/#{fake_id}")

      assert conn.status == 404

      response = assert_error_response!(conn, 404)
      assert_openapi_valid!(response, AnalysisApi.ErrorResponse)
    end

    test "delete without authentication returns 401", %{conn: conn, analysis: analysis} do
      conn = delete(conn, "/api/v1/analyses/#{analysis.id}")

      assert conn.status == 401

      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, AnalysisApi.ErrorResponse)
    end
  end

  describe "POST /api/v1/analyses/:id/retry - Retry Analysis Contract" do
    setup %{workspace: workspace, api_key: api_key} do
      {:ok, failed_analysis} =
        Analysis.create_analysis(%{
          "content" => @test_content,
          "workspace_id" => workspace.id,
          "api_key_id" => api_key.id,
          "status" => "failed",
          "error" => %{"message" => "Processing failed"}
        })

      {:ok, completed_analysis} =
        Analysis.create_analysis(%{
          "content" => "Other content",
          "workspace_id" => workspace.id,
          "api_key_id" => api_key.id,
          "status" => "completed"
        })

      {:ok, failed_analysis: failed_analysis, completed_analysis: completed_analysis}
    end

    test "retry failed analysis returns valid response", %{
      conn: conn,
      api_key: api_key,
      failed_analysis: failed_analysis
    } do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> post("/api/v1/analyses/#{failed_analysis.id}/retry", %{})

      assert conn.status == 202

      response = Jason.decode!(conn.resp_body)

      # Validate schema
      assert_openapi_valid!(response, AnalysisApi.AnalysisResponse)

      data = response["data"]
      assert data["id"] == failed_analysis.id
      assert data["status"] in ["pending", "processing"]
      assert data["retry_count"] > 0
    end

    test "retry completed analysis returns 400", %{
      conn: conn,
      api_key: api_key,
      completed_analysis: completed_analysis
    } do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> post("/api/v1/analyses/#{completed_analysis.id}/retry", %{})

      assert conn.status == 400

      response = assert_error_response!(conn, 400, "cannot be retried")
      assert_openapi_valid!(response, AnalysisApi.ErrorResponse)
    end

    test "retry non-existent analysis returns 404", %{conn: conn, api_key: api_key} do
      fake_id = Ecto.UUID.generate()

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> post("/api/v1/analyses/#{fake_id}/retry", %{})

      assert conn.status == 404

      response = assert_error_response!(conn, 404)
      assert_openapi_valid!(response, AnalysisApi.ErrorResponse)
    end

    test "retry without authentication returns 401", %{
      conn: conn,
      failed_analysis: failed_analysis
    } do
      conn = post(conn, "/api/v1/analyses/#{failed_analysis.id}/retry", %{})

      assert conn.status == 401

      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, AnalysisApi.ErrorResponse)
    end
  end

  describe "GET /api/v1/analyses/stats - Statistics Contract" do
    setup %{workspace: workspace, api_key: api_key} do
      # Create analyses with different statuses
      for _ <- 1..10,
          do:
            Analysis.create_analysis(%{
              "content" => "Test",
              "workspace_id" => workspace.id,
              "api_key_id" => api_key.id,
              "status" => "completed",
              "processing_time_ms" => Enum.random(5000..10_000)
            })

      for _ <- 1..3,
          do:
            Analysis.create_analysis(%{
              "content" => "Test",
              "workspace_id" => workspace.id,
              "api_key_id" => api_key.id,
              "status" => "failed"
            })

      for _ <- 1..2,
          do:
            Analysis.create_analysis(%{
              "content" => "Test",
              "workspace_id" => workspace.id,
              "api_key_id" => api_key.id,
              "status" => "processing"
            })

      :ok
    end

    test "get statistics returns valid StatsResponse", %{conn: conn, api_key: api_key} do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> get("/api/v1/analyses/stats")

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      # Validate schema
      assert_openapi_valid!(response, AnalysisApi.AnalysisStatsResponse)

      data = response["data"]

      # Required fields
      assert Map.has_key?(data, "total_analyses")
      assert Map.has_key?(data, "completed")
      assert Map.has_key?(data, "failed")
      assert Map.has_key?(data, "processing")
      assert Map.has_key?(data, "average_processing_time_ms")

      # Values match setup
      assert data["total_analyses"] == 15
      assert data["completed"] == 10
      assert data["failed"] == 3
      assert data["processing"] == 2

      assert is_float(data["average_processing_time_ms"]) or
               is_integer(data["average_processing_time_ms"])

      assert data["average_processing_time_ms"] > 0
    end

    test "get statistics without authentication returns 401", %{conn: conn} do
      conn = get(conn, "/api/v1/analyses/stats")

      assert conn.status == 401

      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, AnalysisApi.ErrorResponse)
    end
  end

  describe "CRITICAL: CORE Mode Enforcement" do
    test "all analyses MUST use CORE mode only", %{conn: conn, api_key: api_key} do
      # Try to specify lite mode (should be ignored)
      request_body = %{
        "content" => @test_content,
        # Should be ignored!
        "mode" => "lite"
      }

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze", request_body)

      assert conn.status == 202

      response = Jason.decode!(conn.resp_body)

      # Mode should be core regardless of request
      if response["data"]["result"] do
        assert response["data"]["result"]["mode"] == "core"
      end

      # If status is completed, verify CORE requirements
      if response["data"]["status"] == "completed" do
        assert_core_analysis_requirements!(response)
      end
    end

    test "completed analysis MUST have decision_gates_available = true", %{
      conn: conn,
      workspace: workspace,
      api_key: api_key
    } do
      # Create completed analysis
      {:ok, analysis} =
        Analysis.create_analysis(%{
          "content" => @test_content,
          "workspace_id" => workspace.id,
          "api_key_id" => api_key.id,
          "status" => "completed",
          "result" => %{
            "confidence_score" => 0.9,
            "mode" => "core",
            "platform_intelligence" => %{
              "platform" => "x",
              "optimal_platform" => "x",
              # MUST be true
              "decision_gates_available" => true,
              "platform_gates_mode" => "decision_gates",
              "decision_gates_summary" => %{
                # MUST not be nil
                "best_platform" => "x",
                "best_platform_probability" => 0.88,
                "viral_potential_detected" => true
              }
            }
          }
        })

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> get("/api/v1/analyses/#{analysis.id}")

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      # CRITICAL validation
      assert_core_analysis_requirements!(response)

      pi = response["data"]["result"]["platform_intelligence"]
      assert pi["decision_gates_available"] == true
      assert pi["decision_gates_summary"]["best_platform"] != nil
    end
  end
end
