defmodule SparklineWeb.SparklineAnalyzeTraitsTest do
  @moduledoc """
  Tests for analysis_traits field in Sparkline API responses.
  Validates that trait analysis is properly exposed in API responses.
  """
  use SparklineWeb.ConnCase, async: true

  @endpoint_path "/api/sparkline/v1/analyze"

  describe "analysis_traits field" do
    test "includes analysis_traits in response structure", %{conn: conn} do
      # Test content with strong personality indicators
      request_body = %{
        "content" => """
        🚀 BREAKING NEWS! Our revolutionary AI platform just hit 1 MILLION users!

        This is absolutely INCREDIBLE! I'm literally shaking with excitement right now.
        We've been working day and night for 18 months, and seeing this validation
        from the community is just... wow. I can't even describe it.

        Thank you to everyone who believed in us when we were just a crazy idea!
        Your support means EVERYTHING! ❤️🙏

        #StartupLife #AI #Innovation #Grateful #MindBlown
        """,
        "platform" => "linkedin"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      # Verify response structure
      assert is_map(response)
      assert Map.has_key?(response, "analysis_traits")

      # The field can be null if trait analysis is unavailable
      # but it should always be present in the response
      if analysis_traits = response["analysis_traits"] do
        # If present, validate the structure
        assert is_map(analysis_traits)

        # Check for expected trait categories (may be empty maps)
        if Map.has_key?(analysis_traits, "personality_traits") do
          assert is_map(analysis_traits["personality_traits"])
        end

        if Map.has_key?(analysis_traits, "communication_traits") do
          assert is_map(analysis_traits["communication_traits"])
        end

        if Map.has_key?(analysis_traits, "cognitive_traits") do
          assert is_map(analysis_traits["cognitive_traits"])
        end

        if Map.has_key?(analysis_traits, "social_traits") do
          assert is_map(analysis_traits["social_traits"])
        end

        # Check for dominant traits array
        if Map.has_key?(analysis_traits, "dominant_traits") do
          assert is_list(analysis_traits["dominant_traits"])

          # If there are dominant traits, validate their structure
          for trait <- analysis_traits["dominant_traits"] do
            assert Map.has_key?(trait, "trait")
            assert Map.has_key?(trait, "score")
            assert Map.has_key?(trait, "category")

            # Validate category is one of the expected values
            assert trait["category"] in ["personality", "communication", "cognitive", "social", "task", "other"]
          end
        end

        # Check for virality score
        if Map.has_key?(analysis_traits, "virality_score") do
          if score = analysis_traits["virality_score"] do
            assert is_number(score)
            assert score >= 0.0 and score <= 1.0
          end
        end

        # Check for trait confidence
        if Map.has_key?(analysis_traits, "trait_confidence") do
          if confidence = analysis_traits["trait_confidence"] do
            assert is_number(confidence)
            assert confidence >= 0.0 and confidence <= 1.0
          end
        end
      end
    end

    test "trait scores are within valid range when present", %{conn: conn} do
      request_body = %{
        "content" => "Test content for trait analysis validation",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      # If trait analysis is present, validate score ranges
      if analysis_traits = response["analysis_traits"] do
        # Check all trait scores are in valid range [0.0, 1.0]
        for category <- ["personality_traits", "communication_traits", "cognitive_traits", "social_traits"] do
          if traits = analysis_traits[category] do
            for {_trait_name, score} <- traits do
              if is_number(score) do
                assert score >= 0.0 and score <= 1.0,
                       "Trait score #{score} is out of range [0.0, 1.0]"
              end
            end
          end
        end
      end
    end

    test "analysis_traits is null when trait analysis unavailable", %{conn: conn} do
      # Minimal content that might not trigger trait analysis
      request_body = %{
        "content" => "Hi",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      # Field should be present even if null
      assert Map.has_key?(response, "analysis_traits")
      # It's okay for it to be null when unavailable
      # The important thing is the field exists
    end

    test "preserves backward compatibility with existing fields", %{conn: conn} do
      request_body = %{
        "content" => "Standard test content for API compatibility check",
        "platform" => "linkedin"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      # Verify all existing fields are still present
      assert Map.has_key?(response, "meta")
      assert Map.has_key?(response, "analysis")
      assert Map.has_key?(response, "platform_intelligence")
      assert Map.has_key?(response, "counterfactuals")
      assert Map.has_key?(response, "explanations")
      assert Map.has_key?(response, "debug_available")

      # New field should also be present
      assert Map.has_key?(response, "analysis_traits")

      # Verify core analysis structure unchanged
      assert is_map(response["analysis"])
      assert Map.has_key?(response["analysis"], "score")
      assert Map.has_key?(response["analysis"], "confidence")
      assert Map.has_key?(response["analysis"], "decision")
      assert Map.has_key?(response["analysis"], "epistemic_status")
    end
  end
end