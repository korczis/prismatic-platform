defmodule Sparkline.Vision.PerceptionResultTest do
  @moduledoc """
  Regression tests for PerceptionResult.to_map functionality.

  These tests ensure PerceptionResult structs are safely converted to maps
  for JSON encoding and template rendering without causing crashes.

  Previous issues fixed:
  - Structs not implementing Access behavior causing BadMapError
  - Nested structs not being properly normalized
  - JSON encoding failures due to struct metadata
  """
  use ExUnit.Case, async: true

  alias Sparkline.Vision.PerceptionResult

  # Test helper struct for testing nested struct normalization
  defmodule TestStruct do
    defstruct [:field1, :field2]
  end

  defmodule TextRegion do
    defstruct [:x, :y, :text, :confidence]
  end

  describe "to_map/1 - Access behavior regression tests" do
    test "converts PerceptionResult struct to plain map" do
      result = %PerceptionResult{
        text_regions: [%{x: 10, y: 20, text: "Hello"}],
        scene_description: "A test scene",
        ocr_confidence: 0.95,
        vision_confidence: 0.87,
        cost_breakdown: %{total: 0.05, currency: "USD"},
        provider_metadata: %{provider: "test"}
      }

      map = PerceptionResult.to_map(result)

      # Should be a plain map, not a struct
      refute is_struct(map)
      assert is_map(map)

      # All fields should be present
      assert map.text_regions == result.text_regions
      assert map.scene_description == result.scene_description
      assert map.ocr_confidence == result.ocr_confidence
      assert map.vision_confidence == result.vision_confidence
      assert map.cost_breakdown == result.cost_breakdown
      assert map.provider_metadata == result.provider_metadata
    end

    test "handles nil input gracefully" do
      assert PerceptionResult.to_map(nil) == nil
    end

    test "resulting map is JSON encodable" do
      result = %PerceptionResult{
        text_regions: [
          %{x: 10, y: 20, text: "Region 1", confidence: 0.9},
          %{x: 50, y: 60, text: "Region 2", confidence: 0.85}
        ],
        scene_description: "Complex scene with nested data",
        ocr_confidence: 0.92,
        vision_confidence: 0.88,
        cost_breakdown: %{
          ocr: 0.0,
          vision: 0.03,
          total: 0.03,
          currency: "USD"
        },
        provider_metadata: %{
          ocr: %{provider: "tesseract", version: "5.0"},
          vision: %{provider: "openai", model: "gpt-4o", tokens: 150}
        }
      }

      map = PerceptionResult.to_map(result)

      # Should be able to encode to JSON without errors
      assert {:ok, json} = Jason.encode(map)
      assert is_binary(json)

      # Should be able to decode back
      assert {:ok, decoded} = Jason.decode(json)
      assert is_map(decoded)
    end

    test "recursively normalizes nested structs" do
      result = %PerceptionResult{
        text_regions: [],
        scene_description: "Test",
        ocr_confidence: 0.9,
        vision_confidence: 0.8,
        cost_breakdown: %{total: 0.05},
        provider_metadata: %{
          custom: %TestStruct{field1: "value1", field2: "value2"},
          nested: %{
            inner_struct: %TestStruct{field1: "inner1", field2: "inner2"}
          }
        }
      }

      map = PerceptionResult.to_map(result)

      # Nested structs should be converted to maps
      refute is_struct(map.provider_metadata.custom)
      assert is_map(map.provider_metadata.custom)
      assert map.provider_metadata.custom.field1 == "value1"
      assert map.provider_metadata.custom.field2 == "value2"

      # Deeply nested structs should also be converted
      refute is_struct(map.provider_metadata.nested.inner_struct)
      assert is_map(map.provider_metadata.nested.inner_struct)
      assert map.provider_metadata.nested.inner_struct.field1 == "inner1"
    end

    test "handles lists of structs in text_regions" do
      result = %PerceptionResult{
        text_regions: [
          %TextRegion{x: 10, y: 20, text: "First", confidence: 0.95},
          %TextRegion{x: 30, y: 40, text: "Second", confidence: 0.90}
        ],
        scene_description: "Scene",
        ocr_confidence: 0.93,
        vision_confidence: 0.85,
        cost_breakdown: %{},
        provider_metadata: %{}
      }

      map = PerceptionResult.to_map(result)

      # Each struct in the list should be normalized
      for region <- map.text_regions do
        refute is_struct(region)
        assert is_map(region)
        assert Map.has_key?(region, :x)
        assert Map.has_key?(region, :y)
        assert Map.has_key?(region, :text)
        assert Map.has_key?(region, :confidence)
      end

      # Should be JSON encodable
      assert {:ok, _json} = Jason.encode(map)
    end

    test "preserves all data types during normalization" do
      result = %PerceptionResult{
        text_regions: [
          %{int: 42, float: 3.14, string: "test", atom: :symbol, bool: true, nil: nil}
        ],
        scene_description: nil,
        ocr_confidence: 0.0,
        vision_confidence: 1.0,
        cost_breakdown: %{nested: %{deeply: %{nested: "value"}}},
        provider_metadata: %{list: [1, 2, 3], pairs: [["a", 1], ["b", 2]]}
      }

      map = PerceptionResult.to_map(result)

      region = List.first(map.text_regions)
      assert region.int == 42
      assert region.float == 3.14
      assert region.string == "test"
      assert region.atom == :symbol
      assert region.bool == true
      assert region.nil == nil

      assert map.scene_description == nil
      assert map.ocr_confidence == 0.0
      assert map.vision_confidence == 1.0
      assert map.cost_breakdown.nested.deeply.nested == "value"
      assert map.provider_metadata.list == [1, 2, 3]
      assert map.provider_metadata.pairs == [["a", 1], ["b", 2]]
    end

    test "handles empty PerceptionResult" do
      result = %PerceptionResult{
        text_regions: [],
        scene_description: nil,
        ocr_confidence: 0.0,
        vision_confidence: 0.0,
        cost_breakdown: %{},
        provider_metadata: %{}
      }

      map = PerceptionResult.to_map(result)

      assert is_map(map)
      refute is_struct(map)
      assert map.text_regions == []
      assert map.scene_description == nil
      assert map.cost_breakdown == %{}
      assert map.provider_metadata == %{}

      # Should be JSON encodable even when empty
      assert {:ok, json} = Jason.encode(map)
      assert is_binary(json)
    end

    test "handles partially initialized PerceptionResult" do
      # Some fields might be nil in error cases
      result = %PerceptionResult{
        text_regions: nil,
        scene_description: "Partial data",
        ocr_confidence: nil,
        vision_confidence: 0.5,
        cost_breakdown: nil,
        provider_metadata: %{error: "OCR failed"}
      }

      map = PerceptionResult.to_map(result)

      assert is_map(map)
      assert map.text_regions == nil
      assert map.scene_description == "Partial data"
      assert map.ocr_confidence == nil
      assert map.vision_confidence == 0.5
      assert map.cost_breakdown == nil
      assert map.provider_metadata == %{error: "OCR failed"}

      # Should still be JSON encodable
      assert {:ok, _json} = Jason.encode(map)
    end

    test "map can be accessed with bracket notation" do
      result = %PerceptionResult{
        text_regions: [%{text: "Hello"}],
        scene_description: "Test scene",
        ocr_confidence: 0.9,
        vision_confidence: 0.8,
        cost_breakdown: %{total: 0.05},
        provider_metadata: %{provider: "test"}
      }

      map = PerceptionResult.to_map(result)

      # This would fail with a struct (no Access behavior)
      # but works with a plain map
      assert map[:text_regions] == [%{text: "Hello"}]
      assert map[:scene_description] == "Test scene"
      assert map[:ocr_confidence] == 0.9
      assert map[:vision_confidence] == 0.8
      assert map[:cost_breakdown][:total] == 0.05
      assert map[:provider_metadata][:provider] == "test"
    end

    test "deeply nested mixed data structures are normalized" do
      # Test complex real-world scenario
      result = %PerceptionResult{
        text_regions: [
          %{
            bbox: %{x: 10, y: 20, width: 100, height: 50},
            text: "Complex region",
            confidence: 0.95,
            metadata: %{
              language: "en",
              script: "latin",
              orientation: 0
            }
          }
        ],
        scene_description: "Complex scene",
        ocr_confidence: 0.9,
        vision_confidence: 0.85,
        cost_breakdown: %{
          providers: %{
            ocr: %{name: "tesseract", cost: 0.0},
            vision: %{name: "openai", cost: 0.03}
          },
          total: 0.03,
          currency: "USD",
          timestamp: "2024-01-01T00:00:00Z"
        },
        provider_metadata: %{
          ocr: %{
            provider: "tesseract",
            timing: %{
              preprocessing: 0.1,
              processing: 0.5,
              postprocessing: 0.05
            }
          },
          vision: %{
            provider: "openai",
            model: "gpt-4o",
            usage: %{
              prompt_tokens: 100,
              completion_tokens: 50,
              total_tokens: 150
            }
          }
        }
      }

      map = PerceptionResult.to_map(result)

      # All nested structures should be plain maps
      assert is_map(map)
      refute is_struct(map)

      # Check nested text region data
      region = List.first(map.text_regions)
      assert is_map(region.bbox)
      assert region.bbox.x == 10
      assert is_map(region.metadata)
      assert region.metadata.language == "en"

      # Check nested cost breakdown
      assert is_map(map.cost_breakdown.providers.ocr)
      assert map.cost_breakdown.providers.ocr.name == "tesseract"
      assert is_map(map.cost_breakdown.providers.vision)
      assert map.cost_breakdown.providers.vision.cost == 0.03

      # Check nested provider metadata
      assert is_map(map.provider_metadata.ocr.timing)
      assert map.provider_metadata.ocr.timing.preprocessing == 0.1
      assert is_map(map.provider_metadata.vision.usage)
      assert map.provider_metadata.vision.usage.total_tokens == 150

      # Everything should be JSON encodable
      assert {:ok, json} = Jason.encode(map)
      assert is_binary(json)

      # And decodable
      assert {:ok, decoded} = Jason.decode(json)
      assert is_map(decoded)
    end
  end

  describe "to_map/1 - defensive programming for unexpected inputs" do
    test "handles plain map input (from analyzer)" do
      # This is the actual format from Vision.Analyzer
      plain_map = %{
        text_regions: [%{text: "From analyzer", confidence: 0.9}],
        scene_description: "Analyzed scene",
        ocr_confidence: 0.85,
        vision_confidence: 0.75,
        visual_elements: %{objects: ["chart", "text"]},
        extracted_content: %{type: "dashboard"}
      }

      result = PerceptionResult.to_map(plain_map)
      assert is_map(result)
      assert result == plain_map
    end

    test "handles other struct types by converting to map" do
      # Test with Date struct
      date = ~D[2024-01-01]
      result = PerceptionResult.to_map(date)
      assert is_map(result)
      assert result.year == 2024
      assert result.month == 1
      assert result.day == 1

      # Test with DateTime struct
      datetime = ~U[2024-01-01 12:00:00Z]
      result2 = PerceptionResult.to_map(datetime)
      assert is_map(result2)
      assert result2.year == 2024
      assert result2.hour == 12
    end

    test "handles list input by taking first element" do
      # Empty list returns nil
      assert PerceptionResult.to_map([]) == nil

      # Single element list
      perception = %{text_regions: [], scene_description: "From list"}
      result = PerceptionResult.to_map([perception])
      assert result == perception

      # Multiple elements - takes first
      first = %{scene_description: "First"}
      second = %{scene_description: "Second"}
      result2 = PerceptionResult.to_map([first, second])
      assert result2 == first
    end

    test "handles unexpected primitive types without crashing" do
      # All these should return nil without crashing
      assert PerceptionResult.to_map("string") == nil
      assert PerceptionResult.to_map(123) == nil
      assert PerceptionResult.to_map(456.789) == nil
      assert PerceptionResult.to_map(:atom) == nil
      assert PerceptionResult.to_map(true) == nil
      assert PerceptionResult.to_map(false) == nil
      assert PerceptionResult.to_map({:tuple, "data"}) == nil
      assert PerceptionResult.to_map(fn -> "function" end) == nil
      # PID
      assert PerceptionResult.to_map(self()) == nil
      # Reference
      assert PerceptionResult.to_map(make_ref()) == nil
    end

    test "integration: safely handles nil perception from vision_result" do
      # Simulates the actual crash scenario
      vision_result = %{
        perception: nil,
        ocr_results: %{text: "OCR text"},
        confidence: 0.8,
        cost: %{total: Decimal.new("0.05")}
      }

      # This is what the controller does
      perception_data =
        case Map.get(vision_result, :perception) do
          nil -> nil
          perception -> PerceptionResult.to_map(perception)
        end

      assert perception_data == nil
    end

    test "integration: handles map perception from analyzer" do
      # This is the actual format returned by Vision.Analyzer
      vision_result = %{
        perception: %{
          text_regions: [%{text: "Test", confidence: 0.9}],
          scene_description: "A scene",
          ocr_confidence: 0.85,
          vision_confidence: 0.75,
          visual_elements: %{},
          extracted_content: %{}
        },
        ocr_results: %{text: "OCR text"},
        confidence: 0.8
      }

      perception_data =
        case Map.get(vision_result, :perception) do
          nil -> nil
          perception -> PerceptionResult.to_map(perception)
        end

      assert is_map(perception_data)
      assert perception_data.scene_description == "A scene"
      assert length(perception_data.text_regions) == 1
    end

    test "handles struct with nil fields" do
      result = %PerceptionResult{
        text_regions: nil,
        scene_description: nil,
        ocr_confidence: nil,
        vision_confidence: nil,
        cost_breakdown: nil,
        provider_metadata: nil
      }

      map = PerceptionResult.to_map(result)
      assert is_map(map)

      expected_keys = [
        :text_regions,
        :scene_description,
        :ocr_confidence,
        :vision_confidence,
        :cost_breakdown,
        :provider_metadata
      ]

      assert Enum.sort(Map.keys(map)) == Enum.sort(expected_keys)
      assert Enum.all?(Map.values(map), &(&1 == nil))
    end

    test "handles deeply nested mixed types" do
      complex = %{
        text_regions: [
          # Wrong type but shouldn't crash
          "string",
          # Wrong type but shouldn't crash
          123,
          %{text: "Valid", confidence: 0.9},
          # Struct that needs conversion
          %URI{host: "example.com", port: 443}
        ],
        # Struct as description
        scene_description: %Date{year: 2024, month: 1, day: 1},
        visual_elements: %{
          nested_struct: %DateTime{
            year: 2024,
            month: 1,
            day: 1,
            hour: 12,
            minute: 0,
            second: 0,
            microsecond: {0, 0},
            utc_offset: 0,
            std_offset: 0,
            time_zone: "Etc/UTC",
            zone_abbr: "UTC"
          }
        }
      }

      result = PerceptionResult.to_map(complex)
      assert is_map(result)

      # String and number stay as-is in the list
      assert Enum.at(result.text_regions, 0) == "string"
      assert Enum.at(result.text_regions, 1) == 123

      # Map stays as map
      third = Enum.at(result.text_regions, 2)
      assert is_map(third)
      assert third.text == "Valid"

      # Struct gets converted
      fourth = Enum.at(result.text_regions, 3)
      assert is_map(fourth)
      refute is_struct(fourth)
      assert fourth.host == "example.com"

      # Scene description struct gets converted
      assert is_map(result.scene_description)
      refute is_struct(result.scene_description)
      assert result.scene_description.year == 2024

      # Nested struct gets converted
      assert is_map(result.visual_elements.nested_struct)
      refute is_struct(result.visual_elements.nested_struct)
      assert result.visual_elements.nested_struct.hour == 12
    end
  end
end
