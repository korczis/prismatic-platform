defmodule SparklineWeb.Api.V1.CanonicalResponseTest do
  @moduledoc """
  Test suite to verify canonical JSON response restoration for Lovable integration.

  CRITICAL: Verifies that:
  1. wait=true returns canonical JSON at root level (not nested in result)
  2. format=canonical on GET returns canonical JSON without wrapper
  3. Backward compatibility with wrapper format is maintained
  """

  use SparklineWeb.ConnCase
  import Sparkline.Factory
  alias Sparkline.Analysis
  alias Sparkline.Auth

  @golden_response %{
    "meta" => %{
      "engine_version" => "1.0.0",
      # Will be set to analysis.id
      "request_id" => nil,
      "deterministic" => false,
      # Will be set to analysis.inserted_at
      "timestamp" => nil,
      "processing_time_ms" => 150,
      "counterfactuals_total" => 3
    },
    "analysis" => %{
      "score" => 0.75,
      "confidence" => 0.82,
      "uncertainty" => 0.18,
      "decision" => "post",
      "decision_label" => "Post",
      "epistemic_status" => "high_confidence"
    },
    "analysis_traits" => %{
      "status" => "completed",
      "method" => "advanced_behavioral_ai",
      "insights" => [
        %{"type" => "signal", "content" => "High engagement potential", "confidence" => 0.85}
      ],
      "trait_profile" => %{
        "openness" => 0.72,
        "extraversion" => 0.68
      },
      "virality_scores" => %{
        "viral_potential" => 0.73,
        "subscores" => %{
          "emotional_contagion" => 0.81,
          "social_amplification" => 0.69,
          "content_shareability" => 0.75,
          "engagement_triggers" => 0.67
        },
        "modality_scores" => %{
          "emotional_appeal" => 0.78,
          "curiosity_gap" => 0.65
        }
      }
    },
    "platform_intelligence" => %{
      "platform" => "x",
      "optimal_platform" => "x",
      "decision_gates_available" => true,
      "decision_gates" => %{
        "platforms" => %{
          "x" => %{
            "gate_pass_probability" => 0.78,
            "gate_type" => "engagement",
            "passes_gate" => true,
            "expected_reach_multiplier" => 2.5
          },
          "linkedin" => %{
            "gate_pass_probability" => 0.45,
            "gate_type" => "professional",
            "passes_gate" => false
          }
        },
        "summary" => %{
          "best_platform" => "x",
          "best_platform_probability" => 0.78
        }
      },
      "platform_scores" => %{"x" => 0.78, "linkedin" => 0.45}
    },
    "interpretation" => %{
      "summary" => "High engagement potential content",
      "headline" => "Post during peak hours for maximum reach",
      "recommendations" => ["Add hashtags", "Include visual content"]
    },
    "counterfactuals" => [
      %{
        "description" => "Post during peak hours",
        "predicted_improvement" => 0.24,
        "confidence" => 0.85
      }
    ],
    "explanations" => %{
      "why" => ["Strong emotional appeal"],
      "assumptions" => ["Target audience is active"],
      "limits" => ["Platform algorithm changes"]
    },
    "debug_available" => true
  }

  setup %{conn: conn} do
    # Create test data
    user = insert(:user)
    workspace = insert(:workspace, owner_id: user.id)

    # Add user as member of workspace
    insert(:workspace_member, workspace: workspace, user: user, role: "owner")

    # Create JWT token for user
    {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

    # Create API key for workspace
    {:ok, api_key, raw_key} =
      Auth.create_api_key(workspace.id, %{
        "name" => "Test Key",
        "permissions" => ["sparkline.analyze"]
      })

    jwt_conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> put_req_header("x-workspace-id", workspace.id)
      |> put_req_header("content-type", "application/json")

    api_conn =
      conn
      |> put_req_header("authorization", "Bearer #{raw_key}")
      |> put_req_header("content-type", "application/json")

    {:ok,
     jwt_conn: jwt_conn,
     api_conn: api_conn,
     workspace_id: workspace.id,
     workspace: workspace,
     user: user}
  end

  describe "POST /api/v1/analyze_jwt with wait=true" do
    test "returns canonical JSON at root level when analysis completes", %{jwt_conn: conn} do
      # Mock synchronous analysis completion
      Application.put_env(:sparkline, :analysis_async, false)

      # Make request with wait=true (default)
      conn =
        post(conn, "/api/v1/analyze_jwt", %{
          "content" => "This is amazing viral content!",
          "platform" => "x"
        })

      # Should return 200 OK with canonical JSON
      assert json = json_response(conn, 200)

      # Verify canonical structure at ROOT level (not nested in data/result)
      assert Map.has_key?(json, "meta")
      assert Map.has_key?(json, "analysis")
      assert Map.has_key?(json, "analysis_traits")
      assert Map.has_key?(json, "platform_intelligence")
      assert Map.has_key?(json, "interpretation")
      assert Map.has_key?(json, "counterfactuals")
      assert Map.has_key?(json, "explanations")

      # Verify NO wrapper fields
      refute Map.has_key?(json, "data")
      refute Map.has_key?(json, "result")
      refute Map.has_key?(json, "processing")
      refute Map.has_key?(json, "input")
      refute Map.has_key?(json, "error")
      refute Map.has_key?(json, "id")
      refute Map.has_key?(json, "status")
      refute Map.has_key?(json, "permalink")

      # Verify critical nested fields for Lovable
      assert json["analysis_traits"]["virality_scores"]["viral_potential"]
      assert json["platform_intelligence"]["decision_gates"]
      assert json["platform_intelligence"]["platform_scores"]
    end

    test "returns canonical JSON with explicit wait=true", %{jwt_conn: conn} do
      Application.put_env(:sparkline, :analysis_async, false)

      conn =
        post(conn, "/api/v1/analyze_jwt?wait=true", %{
          "content" => "Test content",
          "platform" => "x"
        })

      json = json_response(conn, 200)

      # Verify canonical at root
      assert json["meta"]["engine_version"]
      assert json["analysis"]["decision"]
      assert json["analysis_traits"]["status"]
      assert json["platform_intelligence"]["optimal_platform"]
    end

    test "returns wrapper when wait=false", %{jwt_conn: conn} do
      conn =
        post(conn, "/api/v1/analyze_jwt?wait=false", %{
          "content" => "Test content",
          "platform" => "x"
        })

      json = json_response(conn, 202)

      # Should return wrapper structure
      assert Map.has_key?(json, "data")
      assert json["data"]["id"]
      assert json["data"]["status"]
      assert json["data"]["permalink"]

      # Should NOT have canonical fields at root
      refute Map.has_key?(json, "meta")
      refute Map.has_key?(json, "analysis")
      refute Map.has_key?(json, "analysis_traits")
    end

    test "respects timeout and returns wrapper on timeout", %{jwt_conn: conn} do
      # Mock slow analysis
      Application.put_env(:sparkline, :analysis_async, true)

      conn =
        post(conn, "/api/v1/analyze_jwt?wait=true&timeout_ms=100", %{
          "content" => "Test content",
          "platform" => "x"
        })

      # Should timeout and return 202 with wrapper
      json = json_response(conn, 202)
      assert json["data"]["id"]
      assert json["data"]["status"] == "processing"
    end
  end

  describe "GET /api/v1/analyses/:id with format=canonical" do
    test "returns canonical JSON without wrapper", %{jwt_conn: conn, workspace_id: workspace_id} do
      # Create completed analysis
      analysis =
        insert(:analysis,
          workspace_id: workspace_id,
          status: "completed",
          result_data: mock_canonical_result()
        )

      conn = get(conn, "/api/v1/analyses/#{analysis.id}?format=canonical")
      json = json_response(conn, 200)

      # Verify canonical at root
      assert Map.has_key?(json, "meta")
      assert Map.has_key?(json, "analysis")
      assert Map.has_key?(json, "analysis_traits")
      assert Map.has_key?(json, "platform_intelligence")

      # No wrapper
      refute Map.has_key?(json, "data")
      refute Map.has_key?(json, "result")
    end

    test "returns wrapper by default for backward compatibility", %{
      jwt_conn: conn,
      workspace_id: workspace_id
    } do
      analysis =
        insert(:analysis,
          workspace_id: workspace_id,
          status: "completed",
          result_data: mock_canonical_result()
        )

      # No format param - should return wrapper
      conn = get(conn, "/api/v1/analyses/#{analysis.id}")
      json = json_response(conn, 200)

      # Should have wrapper structure
      assert Map.has_key?(json, "data")
      assert json["data"]["id"] == analysis.id
      assert json["data"]["result"]
    end

    test "returns wrapper with format=wrapper explicit", %{
      jwt_conn: conn,
      workspace_id: workspace_id
    } do
      analysis =
        insert(:analysis,
          workspace_id: workspace_id,
          status: "completed",
          result_data: mock_canonical_result()
        )

      conn = get(conn, "/api/v1/analyses/#{analysis.id}?format=wrapper")
      json = json_response(conn, 200)

      # Should have wrapper structure
      assert Map.has_key?(json, "data")
      assert json["data"]["result"]
    end
  end

  describe "golden contract validation" do
    test "canonical response matches golden contract structure", %{jwt_conn: conn} do
      Application.put_env(:sparkline, :analysis_async, false)

      conn =
        post(conn, "/api/v1/analyze_jwt?wait=true", %{
          "content" => "Test viral content",
          "platform" => "x"
        })

      json = json_response(conn, 200)

      # Verify all golden contract fields exist
      assert_golden_contract_match(json)
    end
  end

  describe "backward compatibility" do
    test "existing API key endpoints still return wrapper", %{api_conn: conn} do
      conn =
        post(conn, "/api/v1/analyze", %{
          "content" => "Test content"
        })

      json = json_response(conn, 202)

      # Should return traditional wrapper
      assert json["data"]["id"]
      assert json["data"]["permalink"]
      refute Map.has_key?(json, "meta")
    end
  end

  # Helper functions

  defp mock_canonical_result do
    %{
      "meta" => %{
        "engine_version" => "1.0.0",
        "deterministic" => false,
        "counterfactuals_total" => 3
      },
      "analysis" => %{
        "score" => 0.75,
        "confidence" => 0.82,
        "uncertainty" => 0.18,
        "decision" => "post",
        "decision_label" => "Post",
        "epistemic_status" => "high_confidence"
      },
      "analysis_traits" => %{
        "status" => "completed",
        "method" => "advanced_behavioral_ai",
        "virality_scores" => %{
          "viral_potential" => 0.73,
          "subscores" => %{
            "emotional_contagion" => 0.81
          }
        }
      },
      "platform_intelligence" => %{
        "platform" => "x",
        "optimal_platform" => "x",
        "decision_gates_available" => true,
        "decision_gates" => %{
          "platforms" => %{
            "x" => %{"gate_pass_probability" => 0.78}
          }
        }
      },
      "interpretation" => %{
        "summary" => "High engagement potential"
      },
      "counterfactuals" => [
        %{"description" => "Peak hours", "predicted_improvement" => 0.24}
      ],
      "explanations" => %{
        "why" => ["Strong emotional appeal"]
      },
      "debug_available" => true
    }
  end

  defp assert_golden_contract_match(json) do
    # Meta block
    assert json["meta"]["engine_version"]
    assert json["meta"]["request_id"]
    assert json["meta"]["timestamp"]
    assert json["meta"]["processing_time_ms"]

    # Analysis block
    assert is_number(json["analysis"]["score"])
    assert is_number(json["analysis"]["confidence"])
    assert json["analysis"]["decision"] in ["post", "revise_content", "do_not_post"]
    assert json["analysis"]["decision_label"]
    assert json["analysis"]["epistemic_status"]

    # Analysis traits with virality scores
    assert json["analysis_traits"]["status"]
    assert json["analysis_traits"]["method"]
    assert json["analysis_traits"]["virality_scores"]["viral_potential"]
    assert json["analysis_traits"]["virality_scores"]["subscores"]

    # Platform intelligence with decision gates
    assert json["platform_intelligence"]["platform"]
    assert json["platform_intelligence"]["optimal_platform"]
    assert json["platform_intelligence"]["decision_gates_available"]
    assert json["platform_intelligence"]["decision_gates"]
    assert json["platform_intelligence"]["platform_scores"]

    # Other required fields
    assert Map.has_key?(json, "interpretation")
    assert Map.has_key?(json, "counterfactuals")
    assert Map.has_key?(json, "explanations")
    assert json["debug_available"] == true
  end
end
