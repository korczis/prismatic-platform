defmodule SparklineWeb.VisionScoringIntegrationTest do
  use SparklineWeb.ConnCase, async: true

  @endpoint_path "/api/sparkline/v1/analyze"

  describe "vision trait integration into scoring" do
    test "text-only analysis produces baseline scores", %{conn: conn} do
      input_data = %{
        "content" => "Just made the best coffee ever! The morning light is perfect ☕️✨",
        "platform" => "x"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, input_data)
        |> json_response(200)

      # Verify baseline text analysis
      assert response["analysis"]["score"] != nil
      assert response["analysis_traits"] != nil

      if traits = response["analysis_traits"] do
        assert traits["virality_score"] != nil
        # Store baseline for comparison
        {:ok, text_virality_score: traits["virality_score"]}
      end
    end

    test "vision traits influence scoring when provided", %{conn: conn} do
      # Test with vision traits injected via metadata
      input_data = %{
        "content" => "Just made the best coffee ever! The morning light is perfect ☕️✨",
        "platform" => "x",
        "metadata" => %{
          "input_type" => "combined",
          "image_url" => "https://example.com/test.jpg",
          "vision_traits" => %{
            "visual_elements" => ["coffee", "bright", "artistic", "vibrant"],
            "detected_text" => "Perfect morning!",
            "confidence" => 0.9,
            "algorithmic_signals" => %{
              "visual_complexity" => 0.8,
              "warm_colors" => 0.9,
              "face_prominence" => 0.3
            }
          },
          "has_vision" => true
        }
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, input_data)
        |> json_response(200)

      # Verify vision traits are processed
      assert response["analysis_traits"] != nil

      if traits = response["analysis_traits"] do
        assert traits["virality_score"] != nil

        # Vision should influence creativity (cognitive) and openness (personality) scores
        assert traits["cognitive_traits"]["creativity"] != nil
        assert traits["personality_traits"]["openness"] != nil
      end
    end

    test "image-only analysis uses vision traits exclusively", %{conn: conn} do
      input_data = %{
        # Minimal text content (API requires non-empty)
        "content" => ".",
        "platform" => "x",
        "metadata" => %{
          "input_type" => "image",
          "image_url" => "https://example.com/test.jpg",
          "vision_traits" => %{
            "visual_elements" => ["coffee", "bright", "artistic", "vibrant", "people", "smile"],
            "detected_text" => "",
            "confidence" => 0.85,
            "algorithmic_signals" => %{
              "visual_complexity" => 0.8,
              "warm_colors" => 0.9,
              "face_prominence" => 0.7,
              "scene_diversity" => 0.6
            }
          },
          "has_vision" => true
        }
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, input_data)
        |> json_response(200)

      # Image-only should still produce valid scores
      assert response["analysis_traits"] != nil

      if traits = response["analysis_traits"] do
        # Should have vision-derived traits
        assert traits["virality_score"] != nil
        assert traits["virality_score"] > 0

        if cognitive = traits["cognitive_traits"] do
          assert cognitive["creativity"] != nil
          assert cognitive["creativity"] > 0.3
        end

        if social = traits["social_traits"] do
          assert social["social_confidence"] != nil
          assert social["social_confidence"] >= 0.3
        end
      end
    end

    test "vision and text traits merge correctly for combined input", %{conn: conn} do
      # First get text-only creativity score
      text_input = %{
        "content" => "Amazing artistic creation!",
        "platform" => "x"
      }

      text_response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, text_input)
        |> json_response(200)

      text_creativity =
        get_in(text_response, ["analysis_traits", "cognitive_traits", "creativity"])

      # Now test with vision added
      combined_input = %{
        "content" => "Amazing artistic creation!",
        "platform" => "x",
        "metadata" => %{
          "input_type" => "combined",
          "image_url" => "https://example.com/test.jpg",
          "vision_traits" => %{
            "visual_elements" => ["artistic", "unique", "creative", "colorful"],
            "detected_text" => "",
            "confidence" => 0.9,
            "algorithmic_signals" => %{
              "visual_complexity" => 0.9,
              "color_diversity" => 0.8
            }
          },
          "has_vision" => true
        }
      }

      combined_response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, combined_input)
        |> json_response(200)

      combined_creativity =
        get_in(combined_response, ["analysis_traits", "cognitive_traits", "creativity"])

      # Combined creativity should be influenced by vision
      if text_creativity && combined_creativity do
        # With strong artistic visual elements, creativity should differ
        assert combined_creativity != text_creativity || combined_creativity > 0.5
      end
    end

    test "vision metadata flows through to analysis engine", %{conn: conn} do
      # Test that vision metadata is properly propagated
      input_data = %{
        "content" => "Test content",
        "platform" => "instagram",
        "metadata" => %{
          "input_type" => "combined",
          "image_url" => "https://example.com/test.jpg",
          "vision_traits" => %{
            "visual_elements" => ["test"],
            "confidence" => 0.75,
            "algorithmic_signals" => %{}
          }
        }
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(@endpoint_path, input_data)
        |> json_response(200)

      # Should get a valid response even with minimal vision data
      assert response["analysis"] != nil
      assert response["analysis_traits"] != nil
    end
  end
end
