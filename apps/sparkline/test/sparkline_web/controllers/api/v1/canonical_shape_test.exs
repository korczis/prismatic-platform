defmodule SparklineWeb.Api.V1.CanonicalShapeTest do
  @moduledoc """
  CRITICAL CONTRACT TEST: Verifies identical response shape for all analysis states.
  The canonical structure must be IDENTICAL whether analysis is processing, completed, or failed.
  Only values within fields should differ, NOT the structure itself.
  """

  use SparklineWeb.ConnCase
  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures
  alias Sparkline.Analysis

  @canonical_required_keys [
    "meta",
    "analysis",
    "analysis_traits",
    "platform_intelligence",
    "interpretation",
    "counterfactuals",
    "counterfactuals_all",
    "explanations",
    "debug_available"
  ]

  @meta_required_keys [
    "engine_version",
    "request_id",
    "deterministic",
    "timestamp",
    "processing_time_ms",
    "input_type",
    "vision_analyzed",
    "vision",
    "warnings",
    "counterfactuals_total"
  ]

  @analysis_required_keys [
    "score",
    "confidence",
    "uncertainty",
    "decision",
    "decision_label",
    "epistemic_status"
  ]

  @platform_intelligence_required_keys [
    "platform",
    "optimal_platform",
    "decision_gates_available",
    "platform_gates_mode",
    "decision_gates_summary",
    "decision_gates",
    "platform_scores",
    "cross_posting_strategy"
  ]

  @interpretation_required_keys [
    "summary",
    "headline",
    "what_is_happening",
    "why_this_limits",
    "context",
    "recommendations"
  ]

  @explanations_required_keys [
    "why",
    "assumptions",
    "limits"
  ]

  setup do
    # Create test user and workspace
    user = user_fixture()
    workspace = workspace_fixture(user)

    # Create API key for workspace
    {:ok, _api_key_record, raw_key} =
      Sparkline.Auth.create_api_key(workspace.id, %{
        "name" => "test-key",
        "created_by_id" => user.id
      })

    # Setup auth header
    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{raw_key}")
      |> put_req_header("content-type", "application/json")

    {:ok, conn: conn, workspace: workspace}
  end

  describe "POST /api/v1/analyze canonical shape" do
    test "returns canonical skeleton immediately", %{conn: conn} do
      # Submit analysis request
      response =
        conn
        |> post(~p"/api/v1/analyze", %{
          "content" => "Test content for shape verification",
          "platform" => "x"
        })
        |> json_response(202)

      # Verify canonical structure
      assert_canonical_shape(response, "POST create response")

      # Verify status is in meta
      assert response["meta"]["status"] in ["pending", "processing"]
    end
  end

  describe "GET /api/v1/analyses/:id canonical shape consistency" do
    test "processing state has identical shape to completed", %{conn: conn, workspace: workspace} do
      # Create analyses in different states
      {:ok, processing_analysis} = create_test_analysis(workspace.id, "processing")
      {:ok, completed_analysis} = create_test_analysis_with_result(workspace.id)
      {:ok, failed_analysis} = create_test_analysis(workspace.id, "failed")

      # Get processing response
      processing_response =
        conn
        |> get(~p"/api/v1/analyses/#{processing_analysis.id}")
        |> json_response(202)

      # Get completed response
      completed_response =
        conn
        |> get(~p"/api/v1/analyses/#{completed_analysis.id}")
        |> json_response(200)

      # Get failed response
      failed_response =
        conn
        |> get(~p"/api/v1/analyses/#{failed_analysis.id}")
        |> json_response(202)

      # All three MUST have identical shape
      assert_canonical_shape(processing_response, "processing state")
      assert_canonical_shape(completed_response, "completed state")
      assert_canonical_shape(failed_response, "failed state")

      # Verify the keys are EXACTLY the same
      assert Map.keys(processing_response) == Map.keys(completed_response)
      assert Map.keys(processing_response) == Map.keys(failed_response)
      assert Map.keys(completed_response) == Map.keys(failed_response)

      # Deep verify structure consistency
      assert_deep_structure_match(
        processing_response,
        completed_response,
        "processing vs completed"
      )

      assert_deep_structure_match(processing_response, failed_response, "processing vs failed")
      assert_deep_structure_match(completed_response, failed_response, "completed vs failed")
    end

    test "status differentiation happens via values not structure", %{
      conn: conn,
      workspace: workspace
    } do
      # Create analyses in different states
      {:ok, processing} = create_test_analysis(workspace.id, "processing")
      {:ok, completed} = create_test_analysis_with_result(workspace.id)
      {:ok, failed} = create_test_analysis(workspace.id, "failed")

      # Get all responses
      processing_resp = conn |> get(~p"/api/v1/analyses/#{processing.id}") |> json_response(202)
      completed_resp = conn |> get(~p"/api/v1/analyses/#{completed.id}") |> json_response(200)
      failed_resp = conn |> get(~p"/api/v1/analyses/#{failed.id}") |> json_response(202)

      # Status should be in meta
      assert processing_resp["meta"]["status"] == "processing"
      # Completed doesn't need status
      assert completed_resp["meta"]["status"] == nil
      assert failed_resp["meta"]["status"] == "failed"

      # Epistemic status should reflect state
      assert processing_resp["analysis"]["epistemic_status"] == "processing"

      assert completed_resp["analysis"]["epistemic_status"] in [
               "moderate_confidence",
               "high_confidence",
               "low_confidence",
               "insufficient_signal"
             ]

      assert failed_resp["analysis"]["epistemic_status"] == "failed"

      # Warnings should differ
      assert Enum.any?(
               processing_resp["meta"]["warnings"],
               &(&1["code"] == "analysis_processing")
             )

      assert Enum.any?(failed_resp["meta"]["warnings"], &(&1["code"] == "analysis_failed"))
    end
  end

  # Helper functions

  defp assert_canonical_shape(response, context) do
    # Check all required top-level keys
    for key <- @canonical_required_keys do
      assert Map.has_key?(response, key),
             "#{context}: Missing required canonical key '#{key}'. Keys present: #{inspect(Map.keys(response))}"
    end

    # Check meta structure
    assert is_map(response["meta"]), "#{context}: meta must be a map"

    for key <- @meta_required_keys do
      assert Map.has_key?(response["meta"], key),
             "#{context}: meta missing required key '#{key}'"
    end

    # Check analysis structure
    assert is_map(response["analysis"]), "#{context}: analysis must be a map"

    for key <- @analysis_required_keys do
      assert Map.has_key?(response["analysis"], key),
             "#{context}: analysis missing required key '#{key}'"
    end

    # Check platform_intelligence structure
    assert is_map(response["platform_intelligence"]),
           "#{context}: platform_intelligence must be a map"

    for key <- @platform_intelligence_required_keys do
      assert Map.has_key?(response["platform_intelligence"], key),
             "#{context}: platform_intelligence missing required key '#{key}'"
    end

    # Check interpretation structure
    assert is_map(response["interpretation"]), "#{context}: interpretation must be a map"

    for key <- @interpretation_required_keys do
      assert Map.has_key?(response["interpretation"], key),
             "#{context}: interpretation missing required key '#{key}'"
    end

    # Check explanations structure
    assert is_map(response["explanations"]), "#{context}: explanations must be a map"

    for key <- @explanations_required_keys do
      assert Map.has_key?(response["explanations"], key),
             "#{context}: explanations missing required key '#{key}'"
    end

    # Check arrays
    assert is_list(response["counterfactuals"]), "#{context}: counterfactuals must be a list"

    assert is_list(response["counterfactuals_all"]),
           "#{context}: counterfactuals_all must be a list"

    # Check boolean
    assert is_boolean(response["debug_available"]),
           "#{context}: debug_available must be a boolean"
  end

  defp assert_deep_structure_match(response1, response2, context) do
    # Recursively check that structure is identical (keys match)
    # Values can differ, but shape must be identical
    assert_keys_match(response1, response2, context, [])
  end

  defp assert_keys_match(val1, val2, context, path) when is_map(val1) and is_map(val2) do
    keys1 = Map.keys(val1) |> Enum.sort()
    keys2 = Map.keys(val2) |> Enum.sort()

    path_str = if path == [], do: "root", else: Enum.join(path, ".")

    assert keys1 == keys2,
           "#{context}: Key mismatch at #{path_str}. Keys1: #{inspect(keys1)}, Keys2: #{inspect(keys2)}"

    # Recursively check nested maps
    for key <- keys1 do
      new_path = path ++ [key]
      assert_keys_match(val1[key], val2[key], context, new_path)
    end
  end

  defp assert_keys_match(val1, val2, _context, _path) when is_list(val1) and is_list(val2) do
    # Lists are fine, values can differ
    :ok
  end

  defp assert_keys_match(_val1, _val2, _context, _path) do
    # Scalars are fine, values can differ
    :ok
  end

  defp create_test_analysis(workspace_id, status) do
    {:ok, analysis} =
      Analysis.create_analysis(%{
        "workspace_id" => workspace_id,
        "input_content" => "Test content",
        "input_type" => "text",
        "analysis_type" => "core",
        "input_metadata" => %{"platform" => "x"}
      })

    # Update status if needed
    if status != "pending" do
      Analysis.update_analysis(analysis, %{
        status: status,
        error_message: if(status == "failed", do: "Test failure", else: nil),
        error_details: if(status == "failed", do: %{"reason" => "test"}, else: nil)
      })
    else
      {:ok, analysis}
    end
  end

  defp create_test_analysis_with_result(workspace_id) do
    # First create the analysis
    {:ok, analysis} =
      Analysis.create_analysis(%{
        "workspace_id" => workspace_id,
        "input_content" => "Test content for completion",
        "input_type" => "text",
        "analysis_type" => "core",
        "input_metadata" => %{"platform" => "x"}
      })

    # Create with canonical result from ResponseFormatter
    canonical_result = %{
      "meta" => %{
        "engine_version" => "1.3.0",
        "request_id" => Ecto.UUID.generate(),
        "deterministic" => true,
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
        "processing_time_ms" => 1250,
        "input_type" => "text",
        "vision_analyzed" => false,
        "warnings" => [],
        "counterfactuals_total" => 2
      },
      "analysis" => %{
        "score" => 0.75,
        "confidence" => 0.75,
        "uncertainty" => 0.25,
        "decision" => "post",
        "decision_label" => "Post",
        "epistemic_status" => "moderate_confidence"
      },
      "analysis_traits" => %{
        "virality_scores" => %{
          "viral_potential" => 0.65
        }
      },
      "platform_intelligence" => %{
        "platform" => "x",
        "optimal_platform" => "x",
        "decision_gates_available" => true,
        "platform_gates_mode" => "decision_gates",
        "decision_gates_summary" => %{
          "best_platform" => "x",
          "best_platform_probability" => 0.78
        },
        "decision_gates" => %{
          "x" => %{"gate_pass_probability" => 0.78}
        },
        "platform_scores" => %{"x" => 0.78},
        "cross_posting_strategy" => %{
          "primary_platform" => "x",
          "secondary_platforms" => [],
          "recommended_order" => ["x"]
        }
      },
      "interpretation" => %{
        "summary" => "Strong content",
        "headline" => "Post Recommended",
        "what_is_happening" => "Content is engaging",
        "why_this_limits" => nil,
        "context" => "Good timing",
        "recommendations" => []
      },
      "counterfactuals" => [
        %{
          "change" => "add emoji",
          "delta" => 0.1,
          "explanation" => "Could improve by 10%",
          "confidence" => 0.7
        },
        %{
          "change" => "add hashtags",
          "delta" => 0.15,
          "explanation" => "Could improve by 15%",
          "confidence" => 0.65
        }
      ],
      "counterfactuals_all" => [
        %{
          "change" => "add emoji",
          "delta" => 0.1,
          "explanation" => "Could improve by 10%",
          "confidence" => 0.7
        },
        %{
          "change" => "add hashtags",
          "delta" => 0.15,
          "explanation" => "Could improve by 15%",
          "confidence" => 0.65
        }
      ],
      "explanations" => %{
        "why" => ["High engagement potential"],
        "assumptions" => ["General audience"],
        "limits" => ["Text only analysis"]
      },
      "debug_available" => true
    }

    # Update the analysis with the result
    Analysis.update_analysis(analysis, %{
      status: "completed",
      result_data: canonical_result,
      confidence_score: 0.75,
      processing_time_ms: 1250,
      completed_at: DateTime.utc_now()
    })
  end
end
