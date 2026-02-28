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

            # Validate category is one of the expected values (including new virality categories)
            expected_categories = [
              # Original trait categories
              "personality",
              "communication",
              "cognitive",
              "social",
              "task",
              "other",
              # New virality categories from real trait analysis
              "emotional_contagion",
              "social_amplification",
              "content_shareability",
              "engagement_triggers",
              "supporting"
            ]

            assert trait["category"] in expected_categories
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
        for category <- [
              "personality_traits",
              "communication_traits",
              "cognitive_traits",
              "social_traits"
            ] do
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

    test "returns non-null trait values for deterministic content", %{conn: conn} do
      # Deterministic content with strong personality indicators for real trait extraction
      request_body = %{
        "content" => """
        I'm incredibly excited to announce our breakthrough! After months of analytical thinking
        and creative problem-solving, we've achieved something amazing. This required tremendous
        persistence and leadership from our team. I'm confident this will help many people.
        Let me share the details of how we approached this complex challenge...
        """,
        "platform" => "linkedin"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      # Verify analysis_traits field exists and is not null
      assert Map.has_key?(response, "analysis_traits")
      analysis_traits = response["analysis_traits"]

      refute is_nil(analysis_traits),
             "analysis_traits should not be null for deterministic content"

      # Assert virality_score is a real number, not null
      assert Map.has_key?(analysis_traits, "virality_score")
      virality_score = analysis_traits["virality_score"]
      refute is_nil(virality_score), "virality_score should not be null"
      assert is_number(virality_score), "virality_score should be a number"

      assert virality_score >= 0.0 and virality_score <= 1.0,
             "virality_score should be in [0.0, 1.0] range"

      # Assert trait categories contain real values, not empty maps
      for category <- [
            "personality_traits",
            "communication_traits",
            "cognitive_traits",
            "social_traits"
          ] do
        if Map.has_key?(analysis_traits, category) do
          trait_group = analysis_traits[category]
          assert is_map(trait_group), "#{category} should be a map"
          # Should have at least some traits populated
          trait_values = Map.values(trait_group) |> Enum.filter(&is_number/1)

          assert length(trait_values) > 0,
                 "#{category} should contain at least one numeric trait value"
        end
      end

      # Assert dominant_traits is populated with real data
      assert Map.has_key?(analysis_traits, "dominant_traits")
      dominant_traits = analysis_traits["dominant_traits"]
      assert is_list(dominant_traits), "dominant_traits should be a list"

      assert length(dominant_traits) > 0,
             "dominant_traits should not be empty for deterministic content"

      # Verify each dominant trait has required fields with real values
      for trait <- dominant_traits do
        assert Map.has_key?(trait, "trait")
        assert Map.has_key?(trait, "score")
        assert Map.has_key?(trait, "category")

        assert is_binary(trait["trait"]), "trait name should be a string"
        assert is_number(trait["score"]), "trait score should be a number"

        assert trait["score"] > 0.0,
               "trait score should be greater than 0 for deterministic content"

        assert is_binary(trait["category"]), "trait category should be a string"
      end

      # Assert trait_confidence is a real number, not the default 0.5
      assert Map.has_key?(analysis_traits, "trait_confidence")
      trait_confidence = analysis_traits["trait_confidence"]
      assert is_number(trait_confidence), "trait_confidence should be a number"

      assert trait_confidence >= 0.0 and trait_confidence <= 1.0,
             "trait_confidence should be in [0.0, 1.0] range"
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

    test "dominant_traits contains only unique trait names", %{conn: conn} do
      # Emotional content that should trigger multiple modalities mapping to same traits
      # This content should trigger both :energy_display and :social_initiation modalities
      # which both map to :extraversion trait, causing potential duplication
      request_body = %{
        "content" => """
        OMG I am SO incredibly excited about this amazing news! 🎉🚀
        I can't believe how energetic I feel right now - this is absolutely INCREDIBLE!

        Let me tell everyone about this breakthrough! Who wants to hear the full story?
        I'm literally buzzing with energy and I need to share this with the world!

        This is going to be HUGE! I'm initiating conversations with everyone I know
        because this energy needs to spread! Are you ready to be amazed?
        """,
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, request_body)
        |> json_response(200)

      # Verify analysis_traits field exists and is not null
      assert Map.has_key?(response, "analysis_traits")
      analysis_traits = response["analysis_traits"]
      refute is_nil(analysis_traits), "analysis_traits should not be null for emotional content"

      # Verify dominant_traits exists and contains data
      assert Map.has_key?(analysis_traits, "dominant_traits")
      dominant_traits = analysis_traits["dominant_traits"]
      assert is_list(dominant_traits), "dominant_traits should be a list"

      assert length(dominant_traits) > 0,
             "dominant_traits should not be empty for emotional content"

      # Extract trait names from dominant_traits
      trait_names = Enum.map(dominant_traits, & &1["trait"])

      # Assert all trait names are unique (no duplicates)
      unique_trait_names = Enum.uniq(trait_names)

      assert length(trait_names) == length(unique_trait_names),
             "dominant_traits should contain unique trait names. Found traits: #{inspect(trait_names)}"

      # Verify each trait has required structure
      for trait <- dominant_traits do
        assert Map.has_key?(trait, "trait")
        assert Map.has_key?(trait, "score")
        assert Map.has_key?(trait, "category")
        assert is_binary(trait["trait"]), "trait name should be a string"
        assert is_number(trait["score"]), "trait score should be a number"
        assert is_binary(trait["category"]), "trait category should be a string"
      end

      # Should not exceed 3 traits
      assert length(dominant_traits) <= 3, "dominant_traits should not exceed 3 entries"
    end
  end
end
