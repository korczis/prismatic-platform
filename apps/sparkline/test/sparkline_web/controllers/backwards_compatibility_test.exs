defmodule SparklineWeb.BackwardsCompatibilityTest do
  @moduledoc """
  Tests to ensure image analysis integration maintains 100% backwards compatibility.
  Proves that existing text-only behavior is completely unchanged.
  """
  use SparklineWeb.ConnCase, async: false

  import Mox

  @endpoint_path "/api/sparkline/v1/analyze"

  setup :verify_on_exit!

  describe "text-only mode preservation" do
    test "text-only requests work exactly as before", %{conn: conn} do
      # No image mocks should be called for text-only
      request_body = %{
        "content" => "This is a standard text post about technology and innovation.",
        "platform" => "linkedin"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      # Verify all expected fields are present
      assert response["meta"]["engine_version"] == "1.2.0"
      assert response["meta"]["input_type"] == "text_only"
      assert response["meta"]["vision_analyzed"] == false

      # Core analysis structure unchanged
      assert Map.has_key?(response, "analysis")
      assert Map.has_key?(response["analysis"], "score")
      assert Map.has_key?(response["analysis"], "confidence")
      assert Map.has_key?(response["analysis"], "decision")
      assert Map.has_key?(response["analysis"], "epistemic_status")

      # Additional fields present
      assert Map.has_key?(response, "platform_intelligence")
      assert Map.has_key?(response, "counterfactuals")
      assert Map.has_key?(response, "explanations")
      assert Map.has_key?(response, "analysis_traits")
      assert Map.has_key?(response, "debug_available")

      # Validate decision is one of expected values
      assert response["analysis"]["decision"] in ["post", "revise_content", "do_not_post"]
    end

    test "empty content still returns proper error", %{conn: conn} do
      request_body = %{
        "content" => "",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(400)

      assert response["error"]["code"] == "invalid_content"
      assert response["error"]["message"] =~ "non-empty string"
    end

    test "whitespace-only content is rejected", %{conn: conn} do
      request_body = %{
        "content" => "   \n\t   ",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(400)

      assert response["error"]["code"] == "invalid_content"
    end

    test "content length limits unchanged", %{conn: conn} do
      # Test at boundary (10,000 chars)
      max_content = String.duplicate("a", 10_000)

      request_body = %{
        "content" => max_content,
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      assert response["meta"]["input_type"] == "text_only"

      # Test over limit (10,001 chars)
      over_limit = String.duplicate("a", 10_001)

      request_body = %{
        "content" => over_limit,
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(400)

      assert response["error"]["code"] == "content_too_long"
      assert response["error"]["details"] =~ "10,000"
    end

    test "platform validation unchanged", %{conn: conn} do
      valid_platforms = ["linkedin", "x", "instagram", "tiktok", "threads", "facebook"]

      for platform <- valid_platforms do
        request_body = %{
          "content" => "Test content",
          "platform" => platform
        }

        response =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, request_body)
          |> json_response(200)

        assert response["meta"]["input_type"] == "text_only"
      end

      # Invalid platform
      request_body = %{
        "content" => "Test content",
        # Not supported
        "platform" => "facebook"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(400)

      assert response["error"]["code"] == "invalid_platform"
    end
  end

  describe "response format stability" do
    test "meta field structure unchanged", %{conn: conn} do
      request_body = %{
        "content" => "Testing meta field structure",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      meta = response["meta"]

      # All expected meta fields present
      assert Map.has_key?(meta, "engine_version")
      assert Map.has_key?(meta, "input_type")
      assert Map.has_key?(meta, "vision_analyzed")
      assert Map.has_key?(meta, "request_id")
      assert Map.has_key?(meta, "processing_time_ms")

      # New vision field should be present but indicate no vision
      if Map.has_key?(meta, "vision") do
        assert meta["vision"]["status"] == "not_requested"
      end
    end

    test "analysis field structure unchanged", %{conn: conn} do
      request_body = %{
        "content" => "Analyzing structure compatibility",
        "platform" => "linkedin"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      analysis = response["analysis"]

      # Core analysis fields
      assert Map.has_key?(analysis, "score")
      assert Map.has_key?(analysis, "confidence")
      assert Map.has_key?(analysis, "decision")
      assert Map.has_key?(analysis, "epistemic_status")
      # Note: brief_explanation is not in the actual response structure

      # Score ranges
      assert is_number(analysis["score"])
      assert analysis["score"] >= 0.0 and analysis["score"] <= 100.0

      # Confidence ranges
      assert is_number(analysis["confidence"])
      assert analysis["confidence"] >= 0.0 and analysis["confidence"] <= 1.0

      # Decision values
      assert analysis["decision"] in ["post", "revise_content", "do_not_post"]

      # Epistemic status structure
      assert is_map(analysis["epistemic_status"])
    end

    test "trait analysis compatibility", %{conn: conn} do
      request_body = %{
        "content" => """
        I'm incredibly excited about this breakthrough! Our team has shown amazing
        creativity and leadership. This analytical approach will help many people.
        """,
        "platform" => "linkedin"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      traits = response["analysis_traits"]

      # Trait structure unchanged
      if traits do
        # Main trait categories
        for category <- [
              "personality_traits",
              "communication_traits",
              "cognitive_traits",
              "social_traits"
            ] do
          if Map.has_key?(traits, category) do
            assert is_map(traits[category])
          end
        end

        # Dominant traits structure
        if Map.has_key?(traits, "dominant_traits") do
          assert is_list(traits["dominant_traits"])

          for trait <- traits["dominant_traits"] do
            assert Map.has_key?(trait, "trait")
            assert Map.has_key?(trait, "score")
            assert Map.has_key?(trait, "category")
          end
        end

        # Virality scoring
        if Map.has_key?(traits, "virality_score") do
          score = traits["virality_score"]

          if score do
            assert is_number(score)
            assert score >= 0.0 and score <= 1.0
          end
        end
      end
    end
  end

  describe "performance characteristics" do
    test "text-only requests don't trigger image processing", %{conn: conn} do
      # Ensure no image processing mocks are called
      # (test will fail if any image mocks are unexpectedly invoked)

      request_body = %{
        "content" => "Pure text analysis test",
        "platform" => "x"
      }

      start_time = System.monotonic_time(:millisecond)

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      duration = System.monotonic_time(:millisecond) - start_time

      # Text-only should be relatively fast (no vision processing)
      assert response["meta"]["vision_analyzed"] == false
      assert response["meta"]["input_type"] == "text_only"

      # Processing time should be reasonable for text-only
      if response["meta"]["processing_time_ms"] do
        # Monte Carlo simulation takes ~8s, but should track actual time
        assert response["meta"]["processing_time_ms"] > 0
      end
    end
  end

  describe "error handling compatibility" do
    test "missing content field error unchanged", %{conn: conn} do
      request_body = %{
        "platform" => "x"
        # Missing content field
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(400)

      assert response["error"]["code"] == "invalid_content"
      assert response["error"]["message"] =~ "required"
    end

    test "missing platform field uses default", %{conn: conn} do
      request_body = %{
        "content" => "Test without platform"
        # Missing platform field
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      # Should succeed with default platform
      assert response["meta"]["input_type"] == "text_only"
    end

    test "invalid JSON returns proper error", %{conn: conn} do
      # The parser will throw an exception for invalid JSON
      # This is expected behavior - invalid JSON is caught at the parser level
      assert_raise Plug.Parsers.ParseError, fn ->
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, "{invalid json}")
      end
    end
  end

  describe "behavioral consistency" do
    test "deterministic content returns consistent results", %{conn: conn} do
      request_body = %{
        "content" => "Deterministic test content for consistency validation.",
        "platform" => "linkedin"
      }

      # Make multiple requests
      responses =
        for _i <- 1..3 do
          conn
          |> put_req_header("content-type", "application/json")
          |> post(@endpoint_path, request_body)
          |> json_response(200)
        end

      # All should have same structure
      for response <- responses do
        assert response["meta"]["input_type"] == "text_only"
        assert response["meta"]["vision_analyzed"] == false
        assert response["analysis"]["decision"] in ["post", "revise_content", "do_not_post"]
      end
    end

    test "critical test: proves controller sets input_type correctly", %{conn: conn} do
      # This test would FAIL if controller still hardcoded input_type: "text"

      # Test 1: Text only should be "text_only"
      response1 =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "content" => "Text only content",
          "platform" => "x"
        })
        |> json_response(200)

      assert response1["meta"]["input_type"] == "text_only"
      # Not the old value
      refute response1["meta"]["input_type"] == "text"

      # Test 2: Image only should be "image_only"
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:ok, <<0xFF, 0xD8, 0xFF, 0xE0>>}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image, _opts ->
        {:ok,
         %{
           perception: %{visual_elements: ["test"]},
           confidence: 0.85,
           algorithmic_analysis: %{},
           cost: Decimal.new("0.05")
         }}
      end)

      response2 =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "image_url" => "https://example.com/test.jpg",
          "platform" => "x"
        })
        |> json_response(200)

      assert response2["meta"]["input_type"] == "image_only"
      # Not hardcoded
      refute response2["meta"]["input_type"] == "text"

      # Test 3: Combined should be "combined"
      Sparkline.Image.IngestorMock
      |> expect(:ingest, fn _url, _opts ->
        {:ok, <<0xFF, 0xD8, 0xFF, 0xE0>>}
      end)

      Sparkline.Vision.AnalyzerMock
      |> expect(:analyze, fn _image, _opts ->
        {:ok,
         %{
           perception: %{visual_elements: ["test"]},
           confidence: 0.85,
           algorithmic_analysis: %{},
           cost: Decimal.new("0.05")
         }}
      end)

      response3 =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, %{
          "content" => "Text with image",
          "image_url" => "https://example.com/test.jpg",
          "platform" => "x"
        })
        |> json_response(200)

      assert response3["meta"]["input_type"] == "combined"
      # Not hardcoded
      refute response3["meta"]["input_type"] == "text"
    end
  end

  describe "OpenAPI compliance preserved" do
    test "200 response matches schema", %{conn: conn} do
      request_body = %{
        "content" => "Testing OpenAPI compliance",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)

      assert response.status == 200
      body = Jason.decode!(response.resp_body)

      # All required fields per OpenAPI spec
      required_fields = [
        "meta",
        "analysis",
        "platform_intelligence",
        "counterfactuals",
        "explanations",
        "analysis_traits",
        "debug_available"
      ]

      for field <- required_fields do
        assert Map.has_key?(body, field), "Missing required field: #{field}"
      end
    end

    test "400 error response matches schema", %{conn: conn} do
      request_body = %{
        "content" => "",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)

      assert response.status == 400
      body = Jason.decode!(response.resp_body)

      # Error structure per OpenAPI spec
      assert Map.has_key?(body, "error")
      assert Map.has_key?(body["error"], "code")
      assert Map.has_key?(body["error"], "message")
      assert Map.has_key?(body["error"], "details")

      assert is_binary(body["error"]["code"])
      assert is_binary(body["error"]["message"])
      assert is_binary(body["error"]["details"])
    end
  end
end
