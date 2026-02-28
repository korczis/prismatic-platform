defmodule Sparkline.Vision.AnalysisResultJsonSafetyTest do
  use ExUnit.Case, async: true
  alias Sparkline.Vision.AnalysisResult

  describe "to_public_map/1" do
    test "converts struct to JSON-safe map" do
      result = AnalysisResult.new()

      # Set some test data
      result = %{
        result
        | image_url: "https://example.com/image.jpg",
          request_id: "test-123",
          processing_time_ms: 500,
          confidence: %{
            base: 0.5,
            final: 0.8,
            adjustments: [],
            provenance: "test",
            transparency_report: "test report"
          },
          cost: %{
            ocr: Decimal.new("0.01"),
            vision_llm: Decimal.new("0.02"),
            total: Decimal.new("0.03"),
            currency: "USD"
          },
          timestamp: ~U[2024-01-10 12:00:00Z]
      }

      # Convert to public map
      public_map = AnalysisResult.to_public_map(result)

      # Verify it's a map with string keys
      assert is_map(public_map)
      assert Map.has_key?(public_map, "image_url")
      assert Map.has_key?(public_map, "request_id")
      assert Map.has_key?(public_map, "confidence")
      assert Map.has_key?(public_map, "cost")

      # Verify nested structures are preserved
      assert public_map["image_url"] == "https://example.com/image.jpg"
      assert public_map["request_id"] == "test-123"
      assert public_map["processing_time_ms"] == 500

      # Verify cost is converted properly
      assert public_map["cost"]["ocr"] == "0.01"
      assert public_map["cost"]["vision_llm"] == "0.02"
      assert public_map["cost"]["total"] == "0.03"
      assert public_map["cost"]["currency"] == "USD"

      # Verify timestamp is converted to ISO8601 string
      assert public_map["timestamp"] == "2024-01-10T12:00:00Z"

      # Verify it can be JSON encoded
      assert {:ok, json} = Jason.encode(public_map)
      assert is_binary(json)
    end

    test "handles nil values gracefully" do
      result = %AnalysisResult{
        image_url: nil,
        cost: nil,
        timestamp: nil
      }

      public_map = AnalysisResult.to_public_map(result)

      assert public_map["image_url"] == nil
      assert public_map["cost"] == nil
      assert public_map["timestamp"] == nil

      # Verify it can still be JSON encoded
      assert {:ok, _json} = Jason.encode(public_map)
    end

    test "resulting map is fully JSON-encodable without deriving Jason.Encoder" do
      # Create a complex result with various nested structures
      result = %AnalysisResult{
        perception: %{
          text_regions: [%{x: 10, y: 20, text: "Hello"}],
          scene_description: "A test scene",
          ocr_confidence: 0.95,
          vision_confidence: 0.9,
          visual_elements: %{
            objects: ["cat", "dog"],
            colors: ["red", "blue"]
          },
          extracted_content: %{
            title: "Test Title",
            body: "Test Body"
          }
        },
        warnings: [
          %{
            type: :low_confidence,
            severity: :medium,
            message: "Low confidence detected",
            source: :ocr
          }
        ],
        cost: %{
          ocr: Decimal.new("0.01"),
          vision_llm: Decimal.new("0.02"),
          total: Decimal.new("0.03"),
          currency: "USD"
        },
        timestamp: DateTime.utc_now()
      }

      # Convert to public map
      public_map = AnalysisResult.to_public_map(result)

      # This should NOT raise an error even though AnalysisResult doesn't derive Jason.Encoder
      assert {:ok, json_string} = Jason.encode(public_map)

      # Verify we can decode it back
      assert {:ok, decoded} = Jason.decode(json_string)

      # Verify structure is preserved
      assert decoded["perception"]["text_regions"] == [%{"x" => 10, "y" => 20, "text" => "Hello"}]
      assert decoded["perception"]["visual_elements"]["objects"] == ["cat", "dog"]
      assert decoded["cost"]["total"] == "0.03"
    end
  end
end
