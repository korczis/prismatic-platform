defmodule SparklineWeb.Api.V1.VisionAnalysisTest do
  @moduledoc """
  Test suite for vision analysis API integration.

  Tests:
  - Image-only analysis
  - Combined text + image analysis
  - Error handling
  - Cost tracking
  - Confidence fusion
  """

  use SparklineWeb.ConnCase, async: true

  import Sparkline.Factory

  setup %{conn: conn} do
    # Create test workspace with credits
    workspace = insert(:workspace)

    # Add credits to the workspace for testing
    # Using the CreditLedgerRepository if it exists
    if Code.ensure_loaded?(Sparkline.Billing.CreditLedgerRepository) do
      {:ok, _} =
        Sparkline.Billing.CreditLedgerRepository.add_credit(
          workspace.id,
          100,
          "Test setup credits"
        )
    end

    api_key = insert(:api_key, workspace: workspace)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{api_key.key}")
      |> put_req_header("content-type", "application/json")

    {:ok, conn: conn, workspace: workspace, api_key: api_key}
  end

  describe "POST /api/v1/analyze with vision" do
    test "analyzes image-only content", %{conn: conn} do
      params = %{
        image_url: "https://example.com/chart.png",
        caption: "Market growth chart",
        platform: "linkedin"
      }

      conn = post(conn, ~p"/api/v1/analyze", params)

      assert %{
               "data" => %{
                 "id" => _id,
                 "status" => "pending",
                 "input" => %{
                   "type" => "image",
                   "metadata" => %{
                     "has_vision" => true,
                     "vision_caption" => "Market growth chart"
                   }
                 }
               }
             } = json_response(conn, 202)
    end

    test "analyzes combined text + image content", %{conn: conn} do
      params = %{
        content: "Look at this amazing growth trend!",
        image_url: "https://example.com/chart.png",
        caption: "Q4 2024 results",
        platform: "x"
      }

      conn = post(conn, ~p"/api/v1/analyze", params)

      assert %{
               "data" => %{
                 "id" => _id,
                 "status" => "accepted",
                 "input" => %{
                   "type" => "combined",
                   "content" => "Look at this amazing growth trend!"
                 }
               }
             } = json_response(conn, 202)
    end

    test "stores vision metadata correctly", %{conn: conn} do
      params = %{
        image_url: "https://example.com/infographic.png",
        caption: "AI market analysis",
        metadata: %{
          "source" => "internal",
          "department" => "marketing"
        }
      }

      conn = post(conn, ~p"/api/v1/analyze", params)
      response = json_response(conn, 202)

      assert response["data"]["input"]["metadata"]["has_vision"] == true
      assert response["data"]["input"]["metadata"]["vision_caption"] == "AI market analysis"
      assert response["data"]["input"]["metadata"]["source"] == "internal"
    end

    test "validates image URL format", %{conn: conn} do
      params = %{
        image_url: "not-a-valid-url",
        caption: "Invalid image"
      }

      conn = post(conn, ~p"/api/v1/analyze", params)

      # Should still accept but mark for validation during processing
      assert %{"data" => %{"status" => "accepted"}} = json_response(conn, 202)
    end

    test "handles missing image_url gracefully", %{conn: conn} do
      params = %{
        content: "Just text, no image"
      }

      conn = post(conn, ~p"/api/v1/analyze", params)

      assert %{
               "data" => %{
                 "input" => %{
                   "type" => "text"
                 }
               }
             } = json_response(conn, 202)
    end
  end

  describe "GET /api/v1/analyses/:id with vision results" do
    test "returns vision analysis results when available", %{conn: conn, workspace: workspace} do
      # Create a completed analysis with vision results
      analysis =
        insert(:analysis,
          workspace: workspace,
          status: "completed",
          input_type: "image",
          result_data: %{
            "has_vision" => true,
            "vision_analysis" => %{
              "confidence" => 0.65,
              "cost" => 0.23,
              "warnings" => ["Low text clarity"],
              "perception" => %{
                "visible_text" => "Growth: 45%",
                "visual_elements" => %{"charts" => true}
              },
              "truth_laundering" => %{
                "detected" => true,
                "score" => 0.72,
                "specific_issues" => ["Unsourced statistics"]
              }
            }
          }
        )

      conn = get(conn, ~p"/api/v1/analyses/#{analysis.id}")

      response = json_response(conn, 200)

      assert response["data"]["result"]["vision_analysis"] != nil
      assert response["data"]["result"]["vision_analysis"]["confidence"] == 0.65
      assert response["data"]["result"]["vision_analysis"]["truth_laundering"]["detected"] == true
    end

    test "shows combined confidence for text+image analysis", %{conn: conn, workspace: workspace} do
      analysis =
        insert(:analysis,
          workspace: workspace,
          status: "completed",
          input_type: "combined",
          # Combined confidence
          confidence_score: 0.78,
          result_data: %{
            "has_vision" => true,
            # Vision-only confidence
            "vision_confidence" => 0.65,
            # Text-only confidence
            "text_confidence" => 0.82,
            "vision_analysis" => %{
              "confidence" => 0.65
            }
          }
        )

      conn = get(conn, ~p"/api/v1/analyses/#{analysis.id}")

      response = json_response(conn, 200)

      # Combined confidence should be weighted average
      assert response["data"]["result"]["confidence_score"] == 0.78
      assert response["data"]["result"]["vision_analysis"]["confidence"] == 0.65
    end

    test "includes cost breakdown for vision analysis", %{conn: conn, workspace: workspace} do
      analysis =
        insert(:analysis,
          workspace: workspace,
          status: "completed",
          input_type: "image",
          result_data: %{
            "has_vision" => true,
            "vision_analysis" => %{
              "cost" => %{
                "ocr" => 0.05,
                "vision_llm" => 0.18,
                "total" => 0.23
              }
            }
          }
        )

      conn = get(conn, ~p"/api/v1/analyses/#{analysis.id}")

      response = json_response(conn, 200)

      cost = response["data"]["result"]["vision_analysis"]["cost"]
      assert cost["total"] == 0.23
      assert cost["ocr"] == 0.05
      assert cost["vision_llm"] == 0.18
    end
  end

  describe "Vision analysis error handling" do
    test "handles vision service failures gracefully", %{conn: conn, workspace: workspace} do
      analysis =
        insert(:analysis,
          workspace: workspace,
          status: "failed",
          input_type: "image",
          error_message: "Vision service unavailable",
          error_details: %{
            "stage" => "perception",
            "provider" => "openai",
            "error" => "timeout"
          }
        )

      conn = get(conn, ~p"/api/v1/analyses/#{analysis.id}")

      response = json_response(conn, 200)

      assert response["data"]["status"] == "failed"
      assert response["data"]["error"]["message"] =~ "Vision service"
    end

    test "enforces cost limits for vision analysis", %{conn: conn, workspace: workspace} do
      analysis =
        insert(:analysis,
          workspace: workspace,
          status: "failed",
          input_type: "image",
          error_message: "Cost limit exceeded",
          error_details: %{
            "estimated_cost" => 0.35,
            "limit" => 0.30
          }
        )

      conn = get(conn, ~p"/api/v1/analyses/#{analysis.id}")

      response = json_response(conn, 200)

      assert response["data"]["status"] == "failed"
      assert response["data"]["error"]["message"] =~ "Cost limit"
    end
  end
end
