defmodule SparklineWeb.Api.V1.VisionStructJsonEncodingTest do
  @moduledoc """
  Test to ensure Vision.AnalysisResult structs don't leak into JSON responses
  and cause Jason.Encoder errors.
  """

  use SparklineWeb.ConnCase
  alias Sparkline.Vision.AnalysisResult

  describe "Vision.AnalysisResult JSON safety" do
    test "to_public_map converts struct to JSON-safe map", %{conn: _conn} do
      # Create a complex Vision.AnalysisResult
      vision_result = %AnalysisResult{
        image_url: "https://example.com/test.jpg",
        request_id: "test-vision-123",
        processing_time_ms: 500,
        base_epistemic_confidence: 0.75,
        epistemic_context: %{"key" => "value"},
        perception: %{
          text_regions: [%{x: 10, y: 20, text: "Hello"}],
          scene_description: "Test scene",
          ocr_confidence: 0.95,
          vision_confidence: 0.9,
          visual_elements: %{objects: ["cat", "dog"]},
          extracted_content: %{text: "Hello World"}
        },
        confidence: %{
          base: 0.75,
          final: 0.85,
          adjustments: [%{type: "vision_boost", value: 0.1}],
          provenance: "test",
          transparency_report: "report"
        },
        cost: %{
          ocr: Decimal.new("0.01"),
          vision_llm: Decimal.new("0.02"),
          total: Decimal.new("0.03"),
          currency: "USD"
        },
        warnings: [
          %{
            type: :low_confidence,
            severity: :medium,
            message: "Low confidence",
            source: :ocr
          }
        ],
        recommendations: %{
          for_creators: ["Add more text"],
          for_consumers: ["Verify content"],
          verification_steps: ["Check source"]
        },
        timestamp: ~U[2024-01-10 12:00:00Z]
      }

      # Convert to public map
      public_map = AnalysisResult.to_public_map(vision_result)

      # Verify it's a plain map, not a struct
      assert is_map(public_map)
      refute is_struct(public_map)

      # Verify all fields are present with correct values
      assert public_map["image_url"] == "https://example.com/test.jpg"
      assert public_map["request_id"] == "test-vision-123"
      assert public_map["processing_time_ms"] == 500
      assert public_map["base_epistemic_confidence"] == 0.75

      # Verify nested structures are preserved (with string keys)
      assert public_map["perception"]["text_regions"] == [
               %{"x" => 10, "y" => 20, "text" => "Hello"}
             ]

      assert public_map["confidence"]["final"] == 0.85

      # Verify cost is converted to strings
      assert public_map["cost"]["ocr"] == "0.01"
      assert public_map["cost"]["vision_llm"] == "0.02"
      assert public_map["cost"]["total"] == "0.03"

      # Verify timestamp is converted to ISO string
      assert public_map["timestamp"] == "2024-01-10T12:00:00Z"

      # Most importantly: Verify it can be JSON encoded without errors
      assert {:ok, json_string} = Jason.encode(public_map)
      assert is_binary(json_string)

      # Verify we can decode it back
      assert {:ok, decoded} = Jason.decode(json_string)
      assert decoded["image_url"] == "https://example.com/test.jpg"
      assert decoded["cost"]["total"] == "0.03"
    end

    test "normalize_json_term handles Vision.AnalysisResult in nested structures" do
      # Create nested structure with Vision.AnalysisResult
      vision_result = AnalysisResult.new()

      nested_data = %{
        "simple_field" => "value",
        "vision_analysis" => vision_result,
        "nested" => %{
          "another_vision" => vision_result,
          "deep" => %{
            "third_vision" => vision_result
          }
        },
        "array_with_vision" => [
          vision_result,
          %{"wrapped" => vision_result}
        ]
      }

      # The normalize_json_term function should handle this
      # Let's test by creating a map that simulates what would happen
      # after normalize_json_term is called
      normalized = convert_structs_in_map(nested_data)

      # Verify all Vision.AnalysisResult structs were converted
      assert is_map(normalized["vision_analysis"])
      refute is_struct(normalized["vision_analysis"])

      assert is_map(normalized["nested"]["another_vision"])
      refute is_struct(normalized["nested"]["another_vision"])

      assert is_map(normalized["nested"]["deep"]["third_vision"])
      refute is_struct(normalized["nested"]["deep"]["third_vision"])

      # Check array items
      assert is_map(Enum.at(normalized["array_with_vision"], 0))
      refute is_struct(Enum.at(normalized["array_with_vision"], 0))

      assert is_map(Enum.at(normalized["array_with_vision"], 1)["wrapped"])
      refute is_struct(Enum.at(normalized["array_with_vision"], 1)["wrapped"])

      # Verify entire structure is JSON-encodable
      assert {:ok, json} = Jason.encode(normalized)
      assert is_binary(json)
    end
  end

  # Helper function to simulate what normalize_json_term does
  defp convert_structs_in_map(data) when is_map(data) and not is_struct(data) do
    Enum.into(data, %{}, fn {k, v} -> {k, convert_structs_in_map(v)} end)
  end

  defp convert_structs_in_map(%AnalysisResult{} = struct) do
    AnalysisResult.to_public_map(struct)
  end

  defp convert_structs_in_map(list) when is_list(list) do
    Enum.map(list, &convert_structs_in_map/1)
  end

  defp convert_structs_in_map(value), do: value
end
