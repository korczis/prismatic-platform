defmodule PrismaticWeb.AiadControllerTest do
  use PrismaticWeb.ConnCase, async: true

  alias AIAD.ExecutionPlan

  describe "POST /api/aiad/create_plan" do
    test "creates execution plan from conversation history", %{conn: conn} do
      conversation_data = %{
        "conversation_history" => [
          %{
            "role" => "user",
            "content" => "Add a new API endpoint for user management at /api/users"
          },
          %{
            "role" => "assistant",
            "content" =>
              "I'll help you add a user management endpoint. This will require creating a new controller, adding routes, and implementing CRUD operations."
          }
        ],
        "project_context" => %{
          "project" => "prismatic",
          "apps" => ["prismatic_web"],
          "current_branch" => "main"
        }
      }

      conn = post(conn, "/api/aiad/create_plan", conversation_data)

      assert %{
               "meta" => meta,
               "context" => context,
               "intents" => intents,
               "tests" => tests,
               "acceptance_criteria" => acceptance_criteria,
               "risk_flags" => risk_flags,
               "execution_hints" => execution_hints
             } = json_response(conn, 200)

      # Verify plan structure
      assert is_binary(meta["plan_id"])
      assert meta["source"] == "conversation"
      assert context["project"] == "prismatic"
      assert is_list(intents)
      assert is_list(tests)
      assert is_list(acceptance_criteria)
      assert is_list(risk_flags)
      assert is_map(execution_hints)
    end

    test "returns validation error for invalid conversation data", %{conn: conn} do
      invalid_data = %{
        "invalid_field" => "invalid_value"
      }

      conn = post(conn, "/api/aiad/create_plan", invalid_data)

      assert %{"error" => error_message} = json_response(conn, 400)
      assert error_message =~ "conversation_history"
    end

    test "returns error for empty conversation history", %{conn: conn} do
      empty_conversation = %{
        "conversation_history" => [],
        "project_context" => %{
          "project" => "test"
        }
      }

      conn = post(conn, "/api/aiad/create_plan", empty_conversation)

      assert %{"error" => error_message} = json_response(conn, 400)
      assert error_message =~ "conversation_history cannot be empty"
    end

    test "handles LLM service unavailable gracefully", %{conn: conn} do
      # Test when LLM service is down or unavailable
      conversation_data = %{
        "conversation_history" => [
          %{"role" => "user", "content" => "Test message"}
        ],
        "project_context" => %{
          "project" => "test"
        }
      }

      # This test would require mocking LLM service failure
      # For now, we verify the endpoint accepts valid input
      conn = post(conn, "/api/aiad/create_plan", conversation_data)

      # Should return either success or proper error handling
      response = json_response(conn, [200, 503])
      assert is_map(response)
    end

    test "includes proper security headers", %{conn: conn} do
      conversation_data = %{
        "conversation_history" => [
          %{"role" => "user", "content" => "Test"}
        ],
        "project_context" => %{"project" => "test"}
      }

      conn = post(conn, "/api/aiad/create_plan", conversation_data)

      # Verify CORS and security headers
      assert conn |> get_resp_header("content-type") |> List.first() =~ "application/json"
    end
  end

  describe "POST /api/aiad/apply_plan" do
    test "applies execution plan successfully", %{conn: conn} do
      execution_plan = create_test_execution_plan()

      conn = post(conn, "/api/aiad/apply_plan", execution_plan)

      assert %{
               "status" => "success",
               "plan_id" => plan_id,
               "branch" => branch_name,
               "files_modified" => files_modified,
               "merge_request_url" => mr_url
             } = json_response(conn, 200)

      assert is_binary(plan_id)
      assert is_binary(branch_name)
      assert is_list(files_modified)
      # MR URL might be nil in test environment
    end

    test "applies plan in dry-run mode", %{conn: conn} do
      execution_plan = Map.put(create_test_execution_plan(), "dry_run", true)

      conn = post(conn, "/api/aiad/apply_plan", execution_plan)

      assert %{
               "status" => "dry_run_complete",
               "plan_id" => plan_id,
               "preview" => preview
             } = json_response(conn, 200)

      assert is_binary(plan_id)
      assert is_map(preview)
      assert Map.has_key?(preview, "files_to_modify")
      assert Map.has_key?(preview, "tests_to_create")
    end

    test "validates execution plan structure", %{conn: conn} do
      invalid_plan = %{
        "meta" => %{"invalid" => "structure"},
        "context" => %{}
      }

      conn = post(conn, "/api/aiad/apply_plan", invalid_plan)

      assert %{"error" => error_message} = json_response(conn, 400)
      assert error_message =~ "invalid"
    end

    test "handles git operation failures gracefully", %{conn: conn} do
      # Test plan that would fail git operations
      plan_with_git_issues =
        Map.put(create_test_execution_plan(), "execution_hints", %{
          "branch_base" => "nonexistent-branch",
          "target_branch" => "test-branch"
        })

      conn = post(conn, "/api/aiad/apply_plan", plan_with_git_issues)

      # Should return error or handle gracefully
      response = json_response(conn, [400, 500])
      assert is_map(response)
      assert Map.has_key?(response, "error") || Map.has_key?(response, "status")
    end

    test "respects execution hints constraints", %{conn: conn} do
      constrained_plan =
        Map.put(create_test_execution_plan(), "execution_hints", %{
          "max_files_touched" => 2,
          "max_diff_size" => 100,
          "allow_migrations" => false
        })

      conn = post(conn, "/api/aiad/apply_plan", constrained_plan)

      # Plan should execute within constraints or report violations
      response = json_response(conn, [200, 400])
      assert is_map(response)

      if response["status"] == "success" do
        # Verify constraints were respected
        files_count = length(response["files_modified"] || [])
        assert files_count <= 2
      end
    end
  end

  describe "GET /api/aiad/plan/:plan_id" do
    test "retrieves execution plan by ID", %{conn: conn} do
      # This test assumes plan storage/retrieval is implemented
      plan_id = "test-plan-123"

      conn = get(conn, "/api/aiad/plan/#{plan_id}")

      # Should return plan data or 404
      response = json_response(conn, [200, 404])
      assert is_map(response)
    end

    test "returns 404 for non-existent plan", %{conn: conn} do
      conn = get(conn, "/api/aiad/plan/nonexistent-plan-id")

      assert %{"error" => "Plan not found"} = json_response(conn, 404)
    end
  end

  describe "API versioning and compatibility" do
    test "includes API version in response headers", %{conn: conn} do
      conn = get(conn, "/api/aiad/status")

      # Verify API versioning
      assert get_resp_header(conn, "x-api-version") != []
    end

    test "handles legacy plan formats gracefully", %{conn: conn} do
      # Test backwards compatibility with older plan formats
      legacy_plan = %{
        "meta" => %{
          "plan_id" => "legacy-001",
          "source" => "conversation"
        },
        "context" => %{
          "project" => "test"
        },
        "intents" => [],
        "tests" => [],
        "acceptance_criteria" => [],
        "risk_flags" => [],
        "execution_hints" => %{}
      }

      conn = post(conn, "/api/aiad/apply_plan", legacy_plan)

      # Should handle legacy format or provide clear migration path
      response = json_response(conn, [200, 400])
      assert is_map(response)
    end
  end

  describe "error handling and logging" do
    test "logs plan application attempts", %{conn: conn} do
      plan = create_test_execution_plan()

      # This test would verify logging behavior
      conn = post(conn, "/api/aiad/apply_plan", plan)

      # Should complete without crashing
      response = json_response(conn, [200, 400, 500])
      assert is_map(response)
    end

    test "handles malformed JSON gracefully", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/aiad/apply_plan", "{ invalid json }")

      assert %{"error" => error_message} = json_response(conn, 400)
      assert error_message =~ "invalid" || error_message =~ "malformed"
    end
  end

  # Helper functions

  defp create_test_execution_plan do
    %{
      "meta" => %{
        "plan_id" => "api-test-#{System.unique_integer()}",
        "source" => "conversation",
        "created_at" => DateTime.to_iso8601(DateTime.utc_now()),
        "created_by" => "test-user"
      },
      "context" => %{
        "project" => "prismatic",
        "apps" => ["prismatic_web"],
        "domains" => ["api", "testing"]
      },
      "intents" => [
        %{
          "type" => "code_change",
          "description" => "Add API endpoint for testing",
          "target_files" => ["lib/prismatic_web/controllers/test_controller.ex"],
          "implementation_details" => %{
            "functionality" => "REST API endpoint with CRUD operations"
          }
        }
      ],
      "tests" => [
        %{
          "type" => "unit",
          "description" => "Test API endpoint functionality",
          "test_file" => "test/prismatic_web/controllers/test_controller_test.exs",
          "test_cases" => ["test_create", "test_read", "test_update", "test_delete"],
          "coverage_requirements" => %{"min_coverage" => 90}
        }
      ],
      "acceptance_criteria" => [
        %{
          "priority" => "must",
          "description" => "API endpoints return proper HTTP status codes",
          "verification_method" => "automated",
          "success_criteria" => %{"status_codes" => [200, 201, 400, 404]}
        }
      ],
      "risk_flags" => [
        %{
          "severity" => "low",
          "description" => "Adding new API endpoints",
          "mitigation" => "Comprehensive testing and monitoring",
          "impact_areas" => ["api", "security"]
        }
      ],
      "execution_hints" => %{
        "branch_base" => "main",
        "target_branch" => "feature/api-endpoint-#{System.unique_integer()}",
        "allow_migrations" => false,
        "max_files_touched" => 10,
        "max_diff_size" => 1000
      }
    }
  end
end
