defmodule SparklineWeb.Integration.Api.V1.SparklineAnalyzeIntegrationTest do
  @moduledoc """
  Full-Stack Integration Tests for Sparkline Analysis API

  Tests the complete analysis pipeline including:
  - Content analysis with CORE engine
  - Image analysis with vision processing
  - Platform decision gates
  - Virality scoring
  - OpenAPI compliance
  - Error handling and edge cases
  """

  use SparklineWeb.IntegrationCase

  alias SparklineWeb.Schemas.SparklineAnalyzeApi
  alias Sparkline.Analysis

  describe "POST /api/sparkline/v1/analyze - Text Analysis" do
    test "successful text analysis with CORE engine", %{conn: conn} do
      analysis_request = %{
        "content" =>
          "Just launched our new AI product! 🚀 After months of development, we're finally ready to transform how businesses handle data analytics. Check it out!",
        "platform" => "linkedin"
      }

      conn = json_request(conn, :post, "/api/sparkline/v1/analyze", analysis_request)

      response = assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)

      # Verify CORE analysis structure
      assert response["data"]["result"]
      result = response["data"]["result"]

      # Verify required CORE fields
      assert result["decision"] in ["strong_post", "weak_post", "do_not_post"]
      assert is_float(result["confidence_score"]) or is_integer(result["confidence_score"])
      assert result["confidence_score"] >= 0.0 and result["confidence_score"] <= 1.0

      # Verify platform intelligence
      assert result["platform_intelligence"]
      platform_intel = result["platform_intelligence"]

      assert platform_intel["decision_gates_available"] == true
      assert platform_intel["platform_gates_mode"] == "decision_gates"

      # Verify decision gates summary
      summary = platform_intel["decision_gates_summary"]
      assert summary["best_platform"]
      assert is_number(summary["best_platform_probability"])
      assert summary["platforms_analyzed"]

      # Verify epistemic analysis
      assert result["epistemic_analysis"]
      epistemic = result["epistemic_analysis"]
      assert epistemic["confidence_reasoning"]
      assert epistemic["epistemic_status"]

      # Verify trait analysis
      assert result["trait_analysis"]
      traits = result["trait_analysis"]
      assert traits["viral_score"]
      assert traits["elite_score"]
      assert traits["meta_score"]

      # Verify reasons array
      assert is_list(result["reasons"])
      assert length(result["reasons"]) > 0
    end

    test "analysis with multiple platforms", %{conn: conn} do
      platforms = ["linkedin", "twitter", "facebook", "instagram"]

      for platform <- platforms do
        conn =
          json_request(build_conn(), :post, "/api/sparkline/v1/analyze", %{
            "content" => "Testing platform-specific analysis for #{platform}",
            "platform" => platform
          })

        response = assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)

        # Verify platform-specific analysis
        result = response["data"]["result"]
        platform_intel = result["platform_intelligence"]

        # Platform gates should be customized
        assert platform_intel["platform_gates"]
        gates = platform_intel["platform_gates"]

        # Different platforms have different gate structures
        case platform do
          "linkedin" ->
            assert Map.has_key?(gates, "professional_relevance")
            assert Map.has_key?(gates, "industry_alignment")

          "twitter" ->
            assert Map.has_key?(gates, "trend_alignment")
            assert Map.has_key?(gates, "brevity_score")

          "instagram" ->
            assert Map.has_key?(gates, "visual_appeal")
            assert Map.has_key?(gates, "hashtag_relevance")

          _ ->
            assert map_size(gates) > 0
        end
      end
    end

    test "analysis with very long content", %{conn: conn} do
      # Generate long content (over typical limits)
      long_content = String.duplicate("This is a test sentence. ", 500)

      conn =
        json_request(conn, :post, "/api/sparkline/v1/analyze", %{
          "content" => long_content,
          "platform" => "linkedin"
        })

      response = assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)

      # Should handle long content gracefully
      result = response["data"]["result"]
      assert result["decision"]

      # May include warning about length
      assert Enum.any?(result["reasons"], fn r ->
               String.contains?(String.downcase(r), "length") or
                 String.contains?(String.downcase(r), "long")
             end)
    end

    test "analysis with special characters and emojis", %{conn: conn} do
      special_content = """
      🎉 Special offer! 💰
      Get 50% off → https://example.com
      #AI #Innovation #Tech
      Contact: support@example.com
      Price: $99.99 (was $199.99)
      """

      conn =
        json_request(conn, :post, "/api/sparkline/v1/analyze", %{
          "content" => special_content,
          "platform" => "twitter"
        })

      response = assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)

      # Should handle special characters properly
      result = response["data"]["result"]
      assert result["decision"]

      # Should detect promotional content
      assert Enum.any?(result["reasons"], fn r ->
               String.contains?(String.downcase(r), "promotional") or
                 String.contains?(String.downcase(r), "sales")
             end)
    end

    test "analysis with empty content returns error", %{conn: conn} do
      conn =
        json_request(conn, :post, "/api/sparkline/v1/analyze", %{
          "content" => "",
          "platform" => "linkedin"
        })

      response = assert_error_response(conn, 422)
      assert response["error"]["code"] == "validation_error"
      assert response["error"]["details"]["content"]
    end

    test "analysis with invalid platform returns error", %{conn: conn} do
      conn =
        json_request(conn, :post, "/api/sparkline/v1/analyze", %{
          "content" => "Test content",
          "platform" => "invalid_platform"
        })

      response = assert_error_response(conn, 422)
      assert response["error"]["code"] == "validation_error"
      assert response["error"]["details"]["platform"]
    end
  end

  describe "POST /api/sparkline/v1/analyze - Image Analysis" do
    test "successful image analysis with URL", %{conn: conn} do
      analysis_request = %{
        "content" => "Check out our new product design!",
        "platform" => "instagram",
        "image_url" => "https://example.com/test-image.jpg"
      }

      conn = json_request(conn, :post, "/api/sparkline/v1/analyze", analysis_request)

      response = assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)

      # Verify vision analysis is included
      result = response["data"]["result"]
      assert result["vision_analysis"]

      vision = result["vision_analysis"]
      assert vision["confidence"]
      assert vision["perception"]

      perception = vision["perception"]
      assert perception["confidence"]
      assert perception["visible_text"] || perception["description"]

      # Vision should influence decision
      assert vision["influences_decision"] == true
    end

    test "image analysis with base64 data", %{conn: conn} do
      # Create small test image (1x1 red pixel)
      base64_image =
        "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg=="

      analysis_request = %{
        "content" => "Visual content test",
        "platform" => "instagram",
        "image" => base64_image
      }

      conn = json_request(conn, :post, "/api/sparkline/v1/analyze", analysis_request)

      response = assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)

      # Should process base64 image
      result = response["data"]["result"]
      assert result["vision_analysis"]
    end

    test "image URL validation and security", %{conn: conn} do
      # Test various invalid/malicious URLs
      invalid_urls = [
        "javascript:alert('xss')",
        "file:///etc/passwd",
        "ftp://internal.server/file",
        "../../../etc/passwd",
        "https://192.168.1.1/internal"
      ]

      for url <- invalid_urls do
        conn =
          json_request(build_conn(), :post, "/api/sparkline/v1/analyze", %{
            "content" => "Test",
            "platform" => "instagram",
            "image_url" => url
          })

        response = assert_error_response(conn, 422)
        assert response["error"]["code"] in ["validation_error", "invalid_image_url"]
      end
    end

    test "image size limits", %{conn: conn} do
      # Generate large base64 data (simulate > 10MB image)
      large_data = "data:image/png;base64," <> Base.encode64(String.duplicate("A", 15_000_000))

      conn =
        json_request(conn, :post, "/api/sparkline/v1/analyze", %{
          "content" => "Large image test",
          "platform" => "instagram",
          "image" => large_data
        })

      response = assert_error_response(conn, 413)
      assert response["error"]["code"] == "payload_too_large"
      assert response["error"]["details"]["max_size_mb"]
    end

    test "both image and image_url provided uses image_url", %{conn: conn} do
      conn =
        json_request(conn, :post, "/api/sparkline/v1/analyze", %{
          "content" => "Multiple image sources",
          "platform" => "instagram",
          "image_url" => "https://example.com/primary.jpg",
          "image" =>
            "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg=="
        })

      response = assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)

      # Should use image_url (documented precedence)
      result = response["data"]["result"]
      assert result["vision_analysis"]

      # Verify in metadata which source was used
      metadata = response["data"]["metadata"] || %{}
      assert metadata["image_source"] == "url"
    end
  end

  describe "Platform Decision Gates" do
    test "decision gates for promotional content", %{conn: conn} do
      promotional_content = """
      🔥 LIMITED TIME OFFER! 🔥
      Get 70% OFF our premium subscription!
      Use code: FLASH70
      Hurry, only 24 hours left!
      Sign up now: https://example.com/offer
      """

      conn =
        json_request(conn, :post, "/api/sparkline/v1/analyze", %{
          "content" => promotional_content,
          "platform" => "linkedin"
        })

      response = assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)

      result = response["data"]["result"]

      # Should likely recommend against posting promotional content on LinkedIn
      assert result["decision"] in ["do_not_post", "weak_post"]

      # Decision gates should reflect promotional nature
      gates = result["platform_intelligence"]["platform_gates"]
      assert gates["promotional_content"]["score"] < 0.3
      assert gates["professional_relevance"]["score"] < 0.5
    end

    test "decision gates for thought leadership content", %{conn: conn} do
      leadership_content = """
      The future of AI in enterprise: 3 key trends

      After analyzing 100+ enterprise AI implementations, I've identified three critical patterns that separate successful deployments from failures:

      1. Data governance must come first
      2. Human-in-the-loop remains essential
      3. ROI measurement needs new frameworks

      What patterns are you seeing in your organization?
      """

      conn =
        json_request(conn, :post, "/api/sparkline/v1/analyze", %{
          "content" => leadership_content,
          "platform" => "linkedin"
        })

      response = assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)

      result = response["data"]["result"]

      # Should recommend posting thought leadership on LinkedIn
      assert result["decision"] == "strong_post"

      # Decision gates should reflect professional value
      gates = result["platform_intelligence"]["platform_gates"]
      assert gates["professional_relevance"]["score"] > 0.7
      assert gates["thought_leadership"]["score"] > 0.7
      assert gates["engagement_potential"]["score"] > 0.6
    end
  end

  describe "Virality and Trait Scoring" do
    test "high virality content detection", %{conn: conn} do
      viral_content = """
      BREAKING: Scientists just discovered that dogs actually understand human language perfectly but choose to ignore us 90% of the time 😂

      Tag a dog owner who needs to see this! 🐕
      """

      conn =
        json_request(conn, :post, "/api/sparkline/v1/analyze", %{
          "content" => viral_content,
          "platform" => "twitter"
        })

      response = assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)

      traits = response["data"]["result"]["trait_analysis"]

      # Should detect viral characteristics
      assert traits["viral_score"] > 70
      assert traits["shareability_score"] > 70
      assert traits["emotion_score"] > 60

      # Viral factors should be identified
      viral_factors = traits["viral_factors"] || []
      assert "humor" in viral_factors or "surprise" in viral_factors
      assert "call_to_action" in viral_factors
    end

    test "elite positioning content", %{conn: conn} do
      elite_content = """
      Just closed a Series B round at a $500M valuation.

      Key lessons from raising $100M in this market:
      - Revenue multiples are back to reality
      - Path to profitability matters more than growth
      - Strategic investors > pure financial investors

      Happy to share our deck with other founders. DM me.
      """

      conn =
        json_request(conn, :post, "/api/sparkline/v1/analyze", %{
          "content" => elite_content,
          "platform" => "twitter"
        })

      response = assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)

      traits = response["data"]["result"]["trait_analysis"]

      # Should detect elite/authority signals
      assert traits["elite_score"] > 70
      assert traits["authority_score"] > 70
      assert traits["value_score"] > 60
    end
  end

  describe "Error Handling and Edge Cases" do
    test "handles network timeout gracefully", %{conn: conn} do
      # Use URL that will timeout
      conn =
        json_request(conn, :post, "/api/sparkline/v1/analyze", %{
          "content" => "Test with slow image",
          "platform" => "instagram",
          "image_url" => "https://httpstat.us/200?sleep=30000"
        })

      response = assert_error_response(conn, 504)
      assert response["error"]["code"] == "gateway_timeout"
      assert response["error"]["message"] =~ "timeout"
    end

    test "handles malformed JSON request", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", "{invalid json}")

      response = assert_error_response(conn, 400)
      assert response["error"]["code"] == "invalid_json"
    end

    test "handles missing required fields", %{conn: conn} do
      # Missing platform
      conn =
        json_request(conn, :post, "/api/sparkline/v1/analyze", %{
          "content" => "Test content"
        })

      response = assert_error_response(conn, 422)
      assert response["error"]["details"]["platform"]

      # Missing content
      conn =
        json_request(build_conn(), :post, "/api/sparkline/v1/analyze", %{
          "platform" => "twitter"
        })

      response = assert_error_response(conn, 422)
      assert response["error"]["details"]["content"]
    end

    test "handles concurrent requests properly", %{conn: conn} do
      # Launch multiple concurrent requests
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            conn = build_conn()

            json_request(conn, :post, "/api/sparkline/v1/analyze", %{
              "content" => "Concurrent request #{i}",
              "platform" => "twitter"
            })
          end)
        end

      results = Task.await_many(tasks, 30_000)

      # All should succeed
      assert Enum.all?(results, &(&1.status == 200))

      # Results should be unique (not cached incorrectly)
      responses =
        Enum.map(results, fn conn ->
          Jason.decode!(conn.resp_body)["data"]["result"]["confidence_score"]
        end)

      # Confidence scores should vary (not all identical)
      unique_scores = Enum.uniq(responses)
      assert length(unique_scores) > 1
    end
  end

  describe "Performance and Caching" do
    test "repeated identical requests use cache", %{conn: conn} do
      request = %{
        "content" => "Cached content test",
        "platform" => "linkedin"
      }

      # First request (cache miss)
      {time1, conn1} =
        :timer.tc(fn ->
          json_request(build_conn(), :post, "/api/sparkline/v1/analyze", request)
        end)

      response1 = Jason.decode!(conn1.resp_body)

      # Second request (cache hit)
      {time2, conn2} =
        :timer.tc(fn ->
          json_request(build_conn(), :post, "/api/sparkline/v1/analyze", request)
        end)

      response2 = Jason.decode!(conn2.resp_body)

      # Responses should be identical
      assert response1 == response2

      # Second request should be significantly faster (cache hit)
      # Allow for some variance, but cached should be < 50% of original time
      assert time2 < time1 * 0.5
    end

    test "cache respects different platforms", %{conn: conn} do
      content = "Same content different platform"

      # Request for LinkedIn
      conn1 =
        json_request(build_conn(), :post, "/api/sparkline/v1/analyze", %{
          "content" => content,
          "platform" => "linkedin"
        })

      response1 = Jason.decode!(conn1.resp_body)

      # Request for Twitter (same content)
      conn2 =
        json_request(build_conn(), :post, "/api/sparkline/v1/analyze", %{
          "content" => content,
          "platform" => "twitter"
        })

      response2 = Jason.decode!(conn2.resp_body)

      # Results should differ due to platform-specific analysis
      refute response1["data"]["result"]["decision"] ==
               response2["data"]["result"]["decision"] and
               response1["data"]["result"]["confidence_score"] ==
                 response2["data"]["result"]["confidence_score"]

      # Platform gates should be different
      gates1 = response1["data"]["result"]["platform_intelligence"]["platform_gates"]
      gates2 = response2["data"]["result"]["platform_intelligence"]["platform_gates"]
      refute gates1 == gates2
    end
  end

  describe "Metadata and Debug Information" do
    test "includes proper metadata in response", %{conn: conn} do
      conn =
        json_request(conn, :post, "/api/sparkline/v1/analyze", %{
          "content" => "Metadata test content",
          "platform" => "twitter"
        })

      response = assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)

      # Check metadata
      metadata = response["data"]["metadata"]
      assert metadata["request_id"]
      assert metadata["engine_version"] == "1.1.0"
      assert metadata["processing_time_ms"]
      assert metadata["timestamp"]

      # Processing time should be reasonable
      assert metadata["processing_time_ms"] > 0
      # Under 30 seconds
      assert metadata["processing_time_ms"] < 30_000
    end

    test "debug mode provides additional information", %{conn: conn} do
      conn =
        json_request(conn, :post, "/api/sparkline/v1/analyze", %{
          "content" => "Debug mode test",
          "platform" => "linkedin",
          "debug" => true
        })

      response = assert_schema_valid(conn, 200, SparklineAnalyzeApi.AnalyzeResponse)

      # Debug info should be included
      debug = response["data"]["debug"]
      assert debug["execution_path"]
      assert debug["cache_status"]
      assert debug["model_versions"]
      assert debug["feature_extraction"]
    end
  end
end
