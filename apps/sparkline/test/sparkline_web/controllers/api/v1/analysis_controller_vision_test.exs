defmodule SparklineWeb.Api.V1.AnalysisControllerVisionTest do
  use SparklineWeb.ConnCase, async: false

  import Mox

  setup :verify_on_exit!

  describe "POST /api/v1/analyze with vision" do
    test "accepts image_url parameter", %{conn: conn} do
      # Mock successful vision analysis
      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:ok,
         %{
           text: "Sample chart text",
           confidence: 0.85,
           cost: Decimal.new("0.02")
         }}
      end)

      expect(Sparkline.Vision.Providers.Mock, :vision_analysis, fn _url, _text, _opts ->
        {:ok,
         %{
           analysis: %{
             visual_elements: ["chart", "graph"],
             visual_authority_score: 0.75,
             truth_laundering_indicators: [],
             data_visualization_quality: 0.80
           },
           cost: Decimal.new("0.08")
         }}
      end)

      conn =
        post(conn, ~p"/api/v1/analyze", %{
          "content" => "Analysis of market trends",
          "image_url" => "https://example.com/chart.png"
        })

      response = json_response(conn, 200)
      assert response["status"] == "success"
      assert Map.has_key?(response["data"], "vision_analysis")
    end

    test "returns vision analysis results with correct structure", %{conn: conn} do
      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:ok,
         %{
           text: "Revenue: $1.2M\nGrowth: 45%",
           confidence: 0.92,
           cost: Decimal.new("0.02")
         }}
      end)

      expect(Sparkline.Vision.Providers.Mock, :vision_analysis, fn _url, _text, _opts ->
        {:ok,
         %{
           analysis: %{
             visual_elements: ["bar chart", "trend line"],
             visual_authority_score: 0.88,
             truth_laundering_indicators: [],
             data_visualization_quality: 0.90
           },
           cost: Decimal.new("0.08")
         }}
      end)

      conn =
        post(conn, ~p"/api/v1/analyze", %{
          "content" => "Financial report analysis",
          "image_url" => "https://example.com/financial_chart.png",
          "base_confidence" => 0.75
        })

      response = json_response(conn, 200)

      assert response["status"] == "success"

      vision_data = response["data"]["vision_analysis"]
      assert vision_data != nil

      # Check perception data
      assert vision_data["perception"]["ocr_text"] == "Revenue: $1.2M\nGrowth: 45%"
      assert vision_data["perception"]["ocr_confidence"] == 0.92
      assert vision_data["perception"]["visual_elements"] == ["bar chart", "trend line"]
      assert vision_data["perception"]["visual_authority"] == 0.88

      # Check confidence data
      assert vision_data["confidence"]["base"] == 0.75
      assert vision_data["confidence"]["final"] <= 0.75

      # Check cost data
      assert vision_data["cost"]["total"] == "0.10"
      assert vision_data["cost"]["ocr"] == "0.02"
      assert vision_data["cost"]["vision"] == "0.08"

      # Check truth laundering
      assert vision_data["truth_laundering"]["indicators"] == []
      assert vision_data["truth_laundering"]["detected"] == false
    end

    test "respects cost limits", %{conn: conn} do
      # First call should succeed within budget
      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:ok,
         %{
           text: "Within budget",
           confidence: 0.80,
           # High cost
           cost: Decimal.new("0.25")
         }}
      end)

      # Vision analysis should be skipped due to budget
      expect(Sparkline.Vision.Providers.Mock, :vision_analysis, 0, fn _url, _text, _opts ->
        {:ok,
         %{
           analysis: %{
             visual_elements: [],
             visual_authority_score: 0.0,
             truth_laundering_indicators: [],
             data_visualization_quality: 0.0
           },
           cost: Decimal.new("0.10")
         }}
      end)

      conn =
        post(conn, ~p"/api/v1/analyze", %{
          "content" => "Budget test",
          "image_url" => "https://example.com/expensive.png",
          "max_cost" => 0.30
        })

      response = json_response(conn, 200)
      assert response["status"] == "success"

      vision_data = response["data"]["vision_analysis"]
      assert vision_data["cost"]["budget_enforced"] == true
      assert String.to_float(vision_data["cost"]["total"]) <= 0.30
    end

    test "handles missing image_url gracefully", %{conn: conn} do
      conn =
        post(conn, ~p"/api/v1/analyze", %{
          "content" => "Analysis without image"
        })

      response = json_response(conn, 200)
      assert response["status"] == "success"
      assert response["data"]["vision_analysis"] == nil
    end

    test "validates image_url format", %{conn: conn} do
      conn =
        post(conn, ~p"/api/v1/analyze", %{
          "content" => "Analysis with invalid URL",
          "image_url" => "not_a_valid_url"
        })

      response = json_response(conn, 400)
      assert response["status"] == "error"
      assert response["error"] =~ "Invalid image URL"
    end

    test "handles vision provider errors", %{conn: conn} do
      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:error, %{reason: "Service unavailable", code: 503}}
      end)

      conn =
        post(conn, ~p"/api/v1/analyze", %{
          "content" => "Analysis with provider error",
          "image_url" => "https://example.com/error.png"
        })

      response = json_response(conn, 200)
      assert response["status"] == "success"
      assert response["data"]["vision_analysis"] == nil
      assert response["data"]["vision_error"] =~ "Service unavailable"
    end

    test "includes vision results in weak signals", %{conn: conn} do
      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:ok,
         %{
           text: "Unprecedented growth pattern detected",
           confidence: 0.88,
           cost: Decimal.new("0.02")
         }}
      end)

      expect(Sparkline.Vision.Providers.Mock, :vision_analysis, fn _url, _text, _opts ->
        {:ok,
         %{
           analysis: %{
             visual_elements: ["exponential curve", "anomaly marker"],
             visual_authority_score: 0.82,
             truth_laundering_indicators: [],
             data_visualization_quality: 0.85
           },
           cost: Decimal.new("0.08")
         }}
      end)

      conn =
        post(conn, ~p"/api/v1/analyze", %{
          "content" => "Market anomaly analysis",
          "image_url" => "https://example.com/anomaly.png"
        })

      response = json_response(conn, 200)
      assert response["status"] == "success"

      # Check if visual elements contribute to weak signals
      weak_signals = response["data"]["weak_signals"]
      assert is_list(weak_signals)

      # Visual anomalies should be included in weak signal detection
      visual_signals =
        Enum.filter(weak_signals, fn signal ->
          signal["source"] == "vision_analysis"
        end)

      assert length(visual_signals) > 0
    end

    test "supports different vision providers via parameter", %{conn: conn} do
      # Test with Anthropic provider
      expect(Sparkline.Vision.Providers.Anthropic, :analyze, fn _url, _opts ->
        {:ok,
         %{
           text: "Anthropic OCR result",
           confidence: 0.90,
           visual_analysis: %{
             elements: ["claude vision"],
             authority: 0.85
           },
           cost: Decimal.new("0.12")
         }}
      end)

      conn =
        post(conn, ~p"/api/v1/analyze", %{
          "content" => "Provider test",
          "image_url" => "https://example.com/test.png",
          "vision_provider" => "anthropic"
        })

      response = json_response(conn, 200)
      assert response["status"] == "success"
      assert response["data"]["vision_analysis"]["provider"] == "anthropic"
    end

    test "returns processing time metrics", %{conn: conn} do
      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        # Simulate some processing time
        :timer.sleep(10)

        {:ok,
         %{
           text: "Timed analysis",
           confidence: 0.85,
           cost: Decimal.new("0.02")
         }}
      end)

      expect(Sparkline.Vision.Providers.Mock, :vision_analysis, fn _url, _text, _opts ->
        :timer.sleep(15)

        {:ok,
         %{
           analysis: %{
             visual_elements: ["chart"],
             visual_authority_score: 0.75,
             truth_laundering_indicators: [],
             data_visualization_quality: 0.80
           },
           cost: Decimal.new("0.08")
         }}
      end)

      conn =
        post(conn, ~p"/api/v1/analyze", %{
          "content" => "Performance test",
          "image_url" => "https://example.com/perf.png"
        })

      response = json_response(conn, 200)
      assert response["status"] == "success"

      metrics = response["data"]["metrics"]
      assert metrics["vision_processing_ms"] != nil
      # At least the sleep time
      assert metrics["vision_processing_ms"] >= 25
    end

    test "handles large image URLs gracefully", %{conn: conn} do
      # Create a very long but valid URL
      base_url = "https://example.com/"
      # 2000 character path
      long_path = String.duplicate("a", 2000)
      image_url = base_url <> long_path <> ".png"

      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:ok,
         %{
           text: "Large URL handled",
           confidence: 0.80,
           cost: Decimal.new("0.02")
         }}
      end)

      expect(Sparkline.Vision.Providers.Mock, :vision_analysis, fn _url, _text, _opts ->
        {:ok,
         %{
           analysis: %{
             visual_elements: ["test"],
             visual_authority_score: 0.70,
             truth_laundering_indicators: [],
             data_visualization_quality: 0.75
           },
           cost: Decimal.new("0.08")
         }}
      end)

      conn =
        post(conn, ~p"/api/v1/analyze", %{
          "content" => "Large URL test",
          "image_url" => image_url
        })

      response = json_response(conn, 200)
      assert response["status"] == "success"
    end

    test "includes hallucination guard results when triggered", %{conn: conn} do
      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:ok,
         %{
           text: "S0m3 p00rly r3c0gn1z3d t3xt",
           # Low confidence triggers guard
           confidence: 0.45,
           cost: Decimal.new("0.02")
         }}
      end)

      expect(Sparkline.Vision.Providers.Mock, :vision_analysis, fn _url, _text, _opts ->
        {:ok,
         %{
           analysis: %{
             visual_elements: ["blurry image"],
             visual_authority_score: 0.35,
             truth_laundering_indicators: [],
             data_visualization_quality: 0.30
           },
           cost: Decimal.new("0.08")
         }}
      end)

      conn =
        post(conn, ~p"/api/v1/analyze", %{
          "content" => "Low quality image test",
          "image_url" => "https://example.com/blurry.png"
        })

      response = json_response(conn, 200)
      assert response["status"] == "success"

      vision_data = response["data"]["vision_analysis"]
      assert vision_data["hallucination_guard"]["triggered"] == true
      assert vision_data["hallucination_guard"]["confidence_threshold"] == 0.70
      assert length(vision_data["hallucination_guard"]["marked_sections"]) > 0
      assert vision_data["perception"]["ocr_text"] =~ "[UNREADABLE]"
    end
  end

  describe "GET /api/v1/analyze/:id with vision results" do
    test "retrieves analysis with vision data", %{conn: conn} do
      # Create an analysis with vision
      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:ok,
         %{
           text: "Stored analysis",
           confidence: 0.85,
           cost: Decimal.new("0.02")
         }}
      end)

      expect(Sparkline.Vision.Providers.Mock, :vision_analysis, fn _url, _text, _opts ->
        {:ok,
         %{
           analysis: %{
             visual_elements: ["saved chart"],
             visual_authority_score: 0.80,
             truth_laundering_indicators: [],
             data_visualization_quality: 0.82
           },
           cost: Decimal.new("0.08")
         }}
      end)

      # First create the analysis
      create_conn =
        post(conn, ~p"/api/v1/analyze", %{
          "content" => "To be retrieved",
          "image_url" => "https://example.com/retrieve.png"
        })

      create_response = json_response(create_conn, 200)
      analysis_id = create_response["data"]["id"]

      # Now retrieve it
      get_conn = get(conn, ~p"/api/v1/analyze/#{analysis_id}")
      get_response = json_response(get_conn, 200)

      assert get_response["status"] == "success"
      assert get_response["data"]["vision_analysis"] != nil

      assert get_response["data"]["vision_analysis"]["perception"]["ocr_text"] ==
               "Stored analysis"
    end
  end
end
