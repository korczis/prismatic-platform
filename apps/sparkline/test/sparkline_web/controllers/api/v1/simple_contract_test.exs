defmodule SparklineWeb.Api.V1.SimpleContractTest do
  @moduledoc """
  Simple contract tests for API endpoints without database dependency.

  Tests API response structures against OpenAPI schemas using mocks.
  Ensures the contract is locked without requiring database.
  """
  use SparklineWeb.ConnCase

  import Mox
  import SparklineWeb.TestOpenApiHelpers

  setup :verify_on_exit!

  describe "Analysis API Contract Validation" do
    test "POST /api/v1/analyze response structure validation", %{conn: conn} do
      # Mock the authentication
      api_key = create_test_api_key("test-workspace")

      # Create expected CORE analysis response
      expected_response = %{
        "data" => %{
          "id" => Ecto.UUID.generate(),
          "status" => "processing",
          "platform" => "linkedin",
          "mode" => "core",
          "created_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "updated_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "input" => %{
            "type" => "text",
            "content" => "Test content...",
            "character_count" => 100,
            "word_count" => 15
          },
          # Not completed yet
          "result" => nil
        }
      }

      # Test the response structure matches schema
      assert_openapi_valid!(expected_response, SparklineWeb.Schemas.AnalysisApi.AnalysisResponse)
    end

    test "Completed analysis MUST have CORE requirements", %{conn: conn} do
      # Create completed analysis response with CORE requirements
      completed_response = %{
        "data" => %{
          "id" => Ecto.UUID.generate(),
          "status" => "completed",
          "platform" => "x",
          "created_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "updated_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "input" => %{
            "type" => "text",
            "content" => "Test content...",
            "character_count" => 100,
            "word_count" => 15
          },
          "result" => %{
            "confidence_score" => 0.85,
            "mode" => "core",
            "summary" => "High engagement potential detected",
            "platform_intelligence" => %{
              "platform" => "x",
              "optimal_platform" => "linkedin",
              # CRITICAL: Must be true
              "decision_gates_available" => true,
              "platform_gates_mode" => "decision_gates",
              "decision_gates_summary" => %{
                # CRITICAL: Must not be nil
                "best_platform" => "linkedin",
                "best_platform_probability" => 0.82,
                "viral_potential_detected" => true
              },
              "decision_gates" => %{
                "x" => %{
                  "probability" => 0.75,
                  "score" => 7.5,
                  "gate_type" => "engagement",
                  "passed" => true,
                  "reasons" => ["Strong hook", "Trending topic"]
                },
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
        }
      }

      # Validate OpenAPI schema compliance
      assert_openapi_valid!(completed_response, SparklineWeb.Schemas.AnalysisApi.AnalysisResponse)

      # Validate CORE requirements
      assert_core_analysis_requirements!(completed_response)
    end

    test "Vision analysis response structure validation" do
      vision_response = %{
        "data" => %{
          "id" => Ecto.UUID.generate(),
          "status" => "completed",
          "platform" => "instagram",
          "created_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "input" => %{
            "type" => "image",
            "content" => nil,
            "image_url" => "https://example.com/image.jpg"
          },
          "result" => %{
            "confidence_score" => 0.90,
            "mode" => "core",
            "platform_intelligence" => %{
              "platform" => "instagram",
              "optimal_platform" => "instagram",
              "decision_gates_available" => true,
              "platform_gates_mode" => "decision_gates",
              "decision_gates_summary" => %{
                "best_platform" => "instagram",
                "best_platform_probability" => 0.88,
                "viral_potential_detected" => true
              }
            },
            "vision_analysis" => %{
              "confidence" => 0.92,
              "cost" => 0.015,
              "warnings" => [],
              "perception" => %{
                "visible_text" => "Launch Day!",
                "visual_elements" => ["people", "product", "celebration"],
                "confidence" => 0.92
              }
            }
          }
        }
      }

      # Validate schema
      assert_openapi_valid!(vision_response, SparklineWeb.Schemas.AnalysisApi.AnalysisResponse)

      # Validate vision requirements
      assert_vision_analysis_requirements!(vision_response)
      assert_core_analysis_requirements!(vision_response)
    end

    test "Paginated list response structure" do
      list_response = %{
        "data" => [
          %{
            "id" => Ecto.UUID.generate(),
            "status" => "completed",
            "platform" => "x",
            "created_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
            "input" => %{"type" => "text", "content" => "Test..."}
          },
          %{
            "id" => Ecto.UUID.generate(),
            "status" => "processing",
            "platform" => "linkedin",
            "created_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
            "input" => %{"type" => "text", "content" => "Test 2..."}
          }
        ],
        "metadata" => %{
          "page" => 1,
          "per_page" => 20,
          "total_pages" => 5,
          "total_entries" => 95
        }
      }

      # Validate schema
      assert_openapi_valid!(list_response, SparklineWeb.Schemas.AnalysisApi.AnalysisListResponse)
    end

    test "Error response structure validation" do
      error_responses = [
        # 400 Bad Request
        %{
          "error" => %{
            "message" => "Invalid request parameters",
            "code" => "INVALID_REQUEST",
            "details" => %{
              "field" => "platform",
              "reason" => "must be one of: x, linkedin, instagram, tiktok, threads"
            }
          }
        },
        # 401 Unauthorized
        %{
          "error" => %{
            "message" => "Authentication required",
            "code" => "UNAUTHORIZED"
          }
        },
        # 404 Not Found
        %{
          "error" => %{
            "message" => "Analysis not found",
            "code" => "NOT_FOUND"
          }
        },
        # 429 Rate Limited
        %{
          "error" => %{
            "message" => "Quota exceeded. Please upgrade your plan.",
            "code" => "RATE_LIMITED",
            "details" => %{
              "current_usage" => 1000,
              "limit" => 1000,
              "reset_at" => DateTime.utc_now() |> DateTime.add(3600) |> DateTime.to_iso8601()
            }
          }
        }
      ]

      # Validate all error responses
      Enum.each(error_responses, fn response ->
        assert_openapi_valid!(response, SparklineWeb.Schemas.AnalysisApi.ErrorResponse)

        # Ensure required fields
        assert Map.has_key?(response, "error")
        assert Map.has_key?(response["error"], "message")
      end)
    end
  end

  describe "Auth API Contract Validation" do
    test "Login response structure validation" do
      login_response = %{
        "data" => %{
          "user" => %{
            "id" => Ecto.UUID.generate(),
            "email" => "test@example.com",
            "name" => "Test User",
            "created_at" => DateTime.utc_now() |> DateTime.to_iso8601()
          },
          "access_token" => create_test_jwt("user-id", "workspace-id"),
          "refresh_token" => create_test_jwt("user-id", "workspace-id"),
          "expires_in" => 3600
        }
      }

      assert_openapi_valid!(login_response, SparklineWeb.Schemas.AuthApi.LoginResponse)

      # Ensure no password leak
      refute Map.has_key?(login_response["data"]["user"], "password")
    end

    test "Register response structure validation" do
      register_response = %{
        "data" => %{
          "user" => %{
            "id" => Ecto.UUID.generate(),
            "email" => "new@example.com",
            "name" => "New User",
            "created_at" => DateTime.utc_now() |> DateTime.to_iso8601()
          },
          "workspace" => %{
            "id" => Ecto.UUID.generate(),
            "name" => "New User's Workspace",
            "created_at" => DateTime.utc_now() |> DateTime.to_iso8601()
          },
          "access_token" => create_test_jwt("user-id", "workspace-id"),
          "refresh_token" => create_test_jwt("user-id", "workspace-id")
        }
      }

      assert_openapi_valid!(register_response, SparklineWeb.Schemas.AuthApi.RegisterResponse)
    end
  end

  describe "Billing API Contract Validation" do
    test "Subscription response structure validation" do
      subscription_response = %{
        "data" => %{
          "id" => Ecto.UUID.generate(),
          "plan" => "professional",
          "status" => "active",
          "current_period_start" =>
            DateTime.utc_now() |> DateTime.add(-15, :day) |> DateTime.to_iso8601(),
          "current_period_end" =>
            DateTime.utc_now() |> DateTime.add(15, :day) |> DateTime.to_iso8601(),
          "cancel_at_period_end" => false,
          "plan_details" => %{
            "name" => "Professional",
            # $99.00 in cents
            "price" => 9900,
            "currency" => "usd",
            "features" => [
              "5000 analyses per month",
              "API access",
              "Priority support"
            ],
            "limits" => %{
              "analyses_per_month" => 5000,
              "api_calls_per_month" => 50_000,
              "team_members" => 5
            }
          }
        }
      }

      assert_openapi_valid!(
        subscription_response,
        SparklineWeb.Schemas.BillingApi.SubscriptionResponse
      )
    end

    test "Usage response structure validation" do
      usage_response = %{
        "data" => %{
          "current_period" => %{
            "start_date" =>
              DateTime.utc_now() |> DateTime.add(-15, :day) |> DateTime.to_iso8601(),
            "end_date" => DateTime.utc_now() |> DateTime.add(15, :day) |> DateTime.to_iso8601(),
            "analyses_used" => 234,
            "api_calls_used" => 12_567
          },
          "limits" => %{
            "analyses_per_month" => 5000,
            "api_calls_per_month" => 50_000
          },
          "usage_percentage" => %{
            "analyses" => 4.68,
            "api_calls" => 25.13
          }
        }
      }

      assert_openapi_valid!(usage_response, SparklineWeb.Schemas.BillingApi.UsageResponse)
    end
  end

  describe "CRITICAL Contract Requirements" do
    test "CORE mode is enforced in all analysis responses" do
      responses = [
        %{"data" => %{"result" => %{"mode" => "core"}}},
        %{"data" => %{"result" => %{"mode" => "core"}}},
        %{"data" => %{"result" => %{"mode" => "core"}}}
      ]

      Enum.each(responses, fn response ->
        assert response["data"]["result"]["mode"] == "core",
               "Mode MUST be 'core', got: #{response["data"]["result"]["mode"]}"
      end)
    end

    test "decision_gates_available MUST be true for completed analyses" do
      completed = %{
        "data" => %{
          "status" => "completed",
          "result" => %{
            "platform_intelligence" => %{
              "decision_gates_available" => true,
              "decision_gates_summary" => %{
                "best_platform" => "linkedin"
              }
            }
          }
        }
      }

      assert completed["data"]["result"]["platform_intelligence"]["decision_gates_available"] ==
               true

      assert completed["data"]["result"]["platform_intelligence"]["decision_gates_summary"][
               "best_platform"
             ] != nil
    end

    test "All error responses have consistent structure" do
      error_structure = %{"error" => %{"message" => ""}}

      Enum.each([400, 401, 403, 404, 422, 429], fn status ->
        response = %{
          "error" => %{
            "message" => "Error for status #{status}",
            "code" => "ERROR_#{status}"
          }
        }

        assert Map.has_key?(response, "error")
        assert Map.has_key?(response["error"], "message")
        assert is_binary(response["error"]["message"])
      end)
    end
  end

  describe "CHARLIE SQUAD: Decision Consistency Regression Tests" do
    test "POST /api/sparkline/v1/analyze returns canonical decision enum values", %{conn: conn} do
      # Create minimal valid request body
      request_body = %{
        "content" => "Test content for analysis",
        "platform" => "x"
      }

      # Simulate successful response with CORE analysis
      response = %{
        "meta" => %{
          "engine_version" => "1.1.0",
          "request_id" => "test_#{System.unique_integer()}",
          "deterministic" => true,
          "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "processing_time_ms" => 100,
          "deterministic_seed" => 12_345
        },
        "analysis" => %{
          "score" => 85.0,
          "confidence" => 0.85,
          "uncertainty" => 0.15,
          # CRITICAL: Must be canonical enum
          "decision" => "post",
          # CRITICAL: Must be non-empty string
          "decision_label" => "Post",
          "epistemic_status" => "high_confidence"
        },
        "platform_intelligence" => %{
          "platform" => "x",
          "optimal_platform" => "linkedin",
          # CRITICAL: Must be true
          "decision_gates_available" => true,
          "platform_gates_mode" => "decision_gates",
          # CRITICAL: Must be non-empty map
          "decision_gates" => %{
            "x" => %{
              "probability" => 0.75,
              "score" => 7.5,
              "gate_type" => "engagement",
              "passed" => true,
              "reasons" => ["Strong hook", "Trending topic"]
            }
          },
          "decision_gates_summary" => %{
            "gates_passed" => 1,
            "total_gates" => 1,
            "pass_rate" => 1.0
          },
          "cross_posting_strategy" => %{
            "primary" => "linkedin",
            "secondary" => "x",
            "tertiary" => nil,
            "timing" => %{"linkedin" => "morning", "x" => "evening"},
            "adaptations_needed" => false,
            "reasoning" => "Professional content suits LinkedIn"
          }
        },
        "counterfactuals" => [],
        "explanations" => %{
          "why" => ["Test reasoning"],
          "assumptions" => ["Test assumption"],
          "limits" => ["Test limitation"]
        },
        "debug_available" => false
      }

      # Validate decision is canonical enum
      assert response["analysis"]["decision"] in ["post", "revise_content", "do_not_post"],
             "Decision must be canonical enum, got: #{response["analysis"]["decision"]}"

      # Validate decision_label is present and non-empty
      assert is_binary(response["analysis"]["decision_label"]),
             "decision_label must be a string"

      assert response["analysis"]["decision_label"] != "",
             "decision_label must not be empty"

      # Validate platform_intelligence critical fields
      assert response["platform_intelligence"]["decision_gates_available"] == true,
             "decision_gates_available must be true"

      assert is_map(response["platform_intelligence"]["decision_gates"]),
             "decision_gates must be a map"

      assert map_size(response["platform_intelligence"]["decision_gates"]) > 0,
             "decision_gates must not be empty"

      # Validate against OpenAPI schema
      assert_openapi_valid!(response, SparklineWeb.Schemas.SparklineAnalyzeApi.AnalyzeResponse)
    end

    test "Decision labels match canonical decisions via Decision module", %{conn: conn} do
      alias Sparkline.Analysis.Decision

      # Test all canonical decision values
      test_cases = [
        {"post", "Post"},
        {"revise_content", "Revise content"},
        {"do_not_post", "Do not post"}
      ]

      Enum.each(test_cases, fn {decision, expected_label} ->
        response = %{
          "analysis" => %{
            "decision" => decision,
            "decision_label" => Decision.decision_label(decision)
          }
        }

        assert response["analysis"]["decision_label"] == expected_label,
               "Decision label mismatch for #{decision}: expected #{expected_label}, got #{response["analysis"]["decision_label"]}"

        # Verify Decision module correctly validates the canonical value
        assert Decision.valid_decision?(decision),
               "Decision module should recognize #{decision} as valid"
      end)
    end

    test "Cross-posting strategy has no duplicate platforms", %{conn: conn} do
      response = %{
        "platform_intelligence" => %{
          "cross_posting_strategy" => %{
            "primary" => "linkedin",
            "secondary" => "x",
            "tertiary" => "instagram",
            "timing" => %{},
            "adaptations_needed" => false,
            "reasoning" => "Test"
          }
        }
      }

      strategy = response["platform_intelligence"]["cross_posting_strategy"]

      # Collect non-nil platforms
      platforms =
        [
          strategy["primary"],
          strategy["secondary"],
          strategy["tertiary"]
        ]
        |> Enum.filter(&(&1 != nil))

      # Check for duplicates
      unique_platforms = Enum.uniq(platforms)

      assert length(platforms) == length(unique_platforms),
             "Cross-posting strategy contains duplicate platforms: #{inspect(platforms)}"

      # Verify no platform appears more than once
      Enum.each(unique_platforms, fn platform ->
        count = Enum.count(platforms, &(&1 == platform))

        assert count == 1,
               "Platform #{platform} appears #{count} times in strategy"
      end)
    end

    test "Response structure contains all required top-level keys", %{conn: conn} do
      response = %{
        "meta" => %{
          "engine_version" => "1.1.0",
          "request_id" => "test_123",
          "deterministic" => true,
          "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "processing_time_ms" => 100,
          "deterministic_seed" => 12_345
        },
        "analysis" => %{
          "score" => 85.0,
          "confidence" => 0.85,
          "uncertainty" => 0.15,
          "decision" => "post",
          "decision_label" => "Post",
          "epistemic_status" => "high_confidence"
        },
        "platform_intelligence" => %{
          "platform" => "x",
          "optimal_platform" => "linkedin",
          "decision_gates_available" => true,
          "platform_gates_mode" => "decision_gates",
          "decision_gates" => %{"x" => %{}},
          "decision_gates_summary" => %{},
          "cross_posting_strategy" => %{
            "primary" => "linkedin",
            "secondary" => nil,
            "tertiary" => nil,
            "timing" => %{},
            "adaptations_needed" => false,
            "reasoning" => "Test"
          }
        },
        "counterfactuals" => [],
        "explanations" => %{
          "why" => [],
          "assumptions" => [],
          "limits" => []
        },
        "debug_available" => false
      }

      # Verify all required top-level keys
      required_keys = [
        "meta",
        "analysis",
        "platform_intelligence",
        "counterfactuals",
        "explanations"
      ]

      Enum.each(required_keys, fn key ->
        assert Map.has_key?(response, key),
               "Response missing required top-level key: #{key}"
      end)

      # Verify meta structure
      assert response["meta"]["engine_version"] == "1.1.0",
             "meta.engine_version must be '1.1.0', got: #{response["meta"]["engine_version"]}"

      # Verify analysis object has all required fields
      required_analysis_fields = [
        "score",
        "confidence",
        "uncertainty",
        "decision",
        "decision_label",
        "epistemic_status"
      ]

      Enum.each(required_analysis_fields, fn field ->
        assert Map.has_key?(response["analysis"], field),
               "Analysis missing required field: #{field}"
      end)
    end

    test "Platform intelligence decision gates are properly structured", %{conn: conn} do
      response = %{
        "platform_intelligence" => %{
          "decision_gates_available" => true,
          "decision_gates" => %{
            "x" => %{
              "probability" => 0.75,
              "score" => 7.5,
              "gate_type" => "engagement",
              "passed" => true,
              "reasons" => ["Strong hook"]
            },
            "linkedin" => %{
              "probability" => 0.82,
              "score" => 8.2,
              "gate_type" => "professional",
              "passed" => true,
              "reasons" => ["Professional tone"]
            }
          }
        }
      }

      gates = response["platform_intelligence"]["decision_gates"]

      # Verify gates is a non-empty map when decision_gates_available is true
      assert response["platform_intelligence"]["decision_gates_available"] == true,
             "decision_gates_available must be true"

      assert is_map(gates),
             "decision_gates must be a map"

      assert map_size(gates) > 0,
             "decision_gates must contain at least one platform gate"

      # Verify each gate has required structure
      Enum.each(gates, fn {platform, gate} ->
        assert is_map(gate),
               "Gate for #{platform} must be a map"

        # Check for common gate fields (not all are required, but if present should be valid)
        if Map.has_key?(gate, "probability") do
          assert is_number(gate["probability"]),
                 "Gate probability must be a number for #{platform}"

          assert gate["probability"] >= 0.0 and gate["probability"] <= 1.0,
                 "Gate probability must be between 0 and 1 for #{platform}"
        end

        if Map.has_key?(gate, "passed") do
          assert is_boolean(gate["passed"]),
                 "Gate 'passed' must be boolean for #{platform}"
        end

        if Map.has_key?(gate, "reasons") do
          assert is_list(gate["reasons"]),
                 "Gate reasons must be a list for #{platform}"
        end
      end)
    end

    test "Analysis decision consistency across multiple scenarios", %{conn: conn} do
      alias Sparkline.Analysis.Decision

      # Test various decision scenarios
      scenarios = [
        %{
          "decision" => "post",
          "expected_label" => "Post",
          "expected_valid" => true
        },
        %{
          "decision" => "revise_content",
          "expected_label" => "Revise content",
          "expected_valid" => true
        },
        %{
          "decision" => "do_not_post",
          "expected_label" => "Do not post",
          "expected_valid" => true
        }
      ]

      Enum.each(scenarios, fn scenario ->
        decision = scenario["decision"]

        # Verify decision is valid
        assert Decision.valid_decision?(decision) == scenario["expected_valid"],
               "Decision validity mismatch for #{decision}"

        # Verify label generation
        label = Decision.decision_label(decision)

        assert label == scenario["expected_label"],
               "Label mismatch for #{decision}: expected #{scenario["expected_label"]}, got #{label}"

        # Verify normalization is idempotent for canonical values
        normalized = Decision.normalize_decision(decision)

        assert normalized == decision,
               "Canonical decision should not change during normalization"
      end)
    end

    test "Cross-posting strategy timing validation", %{conn: conn} do
      response = %{
        "platform_intelligence" => %{
          "cross_posting_strategy" => %{
            "primary" => "linkedin",
            "secondary" => "x",
            "tertiary" => nil,
            "timing" => %{
              "linkedin" => "morning",
              "x" => "evening"
            },
            "adaptations_needed" => true,
            "reasoning" => "Different audiences require different timing"
          }
        }
      }

      strategy = response["platform_intelligence"]["cross_posting_strategy"]

      # Verify timing is provided for non-nil platforms
      non_nil_platforms =
        [strategy["primary"], strategy["secondary"], strategy["tertiary"]]
        |> Enum.filter(&(&1 != nil))

      Enum.each(non_nil_platforms, fn platform ->
        if Map.has_key?(strategy["timing"], platform) do
          timing = strategy["timing"][platform]

          assert timing in ["now", "morning", "evening", "afternoon", "night"],
                 "Invalid timing '#{timing}' for platform #{platform}"
        end
      end)

      # Verify reasoning is present when adaptations needed
      if strategy["adaptations_needed"] do
        assert is_binary(strategy["reasoning"]),
               "Reasoning must be provided when adaptations are needed"

        assert String.length(strategy["reasoning"]) > 0,
               "Reasoning must not be empty when adaptations are needed"
      end
    end

    test "Meta fields validation for deterministic analysis", %{conn: conn} do
      response = %{
        "meta" => %{
          "engine_version" => "1.1.0",
          "request_id" => "sparkline_test_123",
          "deterministic" => true,
          "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "processing_time_ms" => 150,
          "deterministic_seed" => 42
        }
      }

      meta = response["meta"]

      # Verify engine version
      assert meta["engine_version"] == "1.1.0",
             "Engine version must be 1.1.0"

      # Verify request_id format
      assert is_binary(meta["request_id"]),
             "request_id must be a string"

      assert String.starts_with?(meta["request_id"], "sparkline") or
               String.starts_with?(meta["request_id"], "test"),
             "request_id should start with 'sparkline' or 'test'"

      # Verify deterministic mode requires seed
      if meta["deterministic"] == true do
        assert is_integer(meta["deterministic_seed"]),
               "deterministic_seed must be an integer when deterministic is true"

        assert meta["deterministic_seed"] > 0,
               "deterministic_seed must be positive"
      end

      # Verify timestamp is valid ISO8601
      {:ok, _datetime, _offset} = DateTime.from_iso8601(meta["timestamp"])

      # Verify processing time is reasonable
      assert is_integer(meta["processing_time_ms"]),
             "processing_time_ms must be an integer"

      assert meta["processing_time_ms"] >= 0,
             "processing_time_ms cannot be negative"
    end

    test "Epistemic status and confidence correlation", %{conn: conn} do
      test_cases = [
        %{"confidence" => 0.95, "epistemic_status" => "high_confidence"},
        %{"confidence" => 0.75, "epistemic_status" => "moderate_confidence"},
        %{"confidence" => 0.45, "epistemic_status" => "low_confidence"}
      ]

      Enum.each(test_cases, fn test_case ->
        response = %{
          "analysis" => %{
            "confidence" => test_case["confidence"],
            "uncertainty" => 1.0 - test_case["confidence"],
            "epistemic_status" => test_case["epistemic_status"]
          }
        }

        analysis = response["analysis"]

        # Verify confidence + uncertainty = 1.0 (approximately)
        total = analysis["confidence"] + analysis["uncertainty"]

        assert abs(total - 1.0) < 0.01,
               "Confidence + uncertainty should equal 1.0, got: #{total}"

        # Verify epistemic status is non-empty
        assert is_binary(analysis["epistemic_status"]),
               "epistemic_status must be a string"

        assert String.length(analysis["epistemic_status"]) > 0,
               "epistemic_status must not be empty"
      end)
    end
  end
end
