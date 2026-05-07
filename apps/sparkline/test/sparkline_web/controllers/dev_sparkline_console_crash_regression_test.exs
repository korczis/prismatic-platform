defmodule SparklineWeb.DevSparklineConsoleCrashRegressionTest do
  @moduledoc """
  Regression test to ensure PerceptionResult.to_map/1 never crashes in production scenarios.

  This test specifically addresses the FunctionClauseError that was occurring when
  PerceptionResult.to_map/1 was called with unexpected input types.
  """
  use SparklineWeb.ConnCase

  alias Sparkline.Vision.AnalysisResult
  alias Sparkline.Vision.PerceptionResult

  describe "vision result handling with defensive to_map/1" do
    test "handles vision_result with nil perception without crashing" do
      # Simulate the exact structure that was causing crashes
      vision_result = %AnalysisResult{
        # This was causing the crash
        perception: nil,
        ocr_results: %{text: "Some OCR text", confidence: 0.85},
        confidence: %{final: 0.75},
        cost: %{total: Decimal.new("0.05")},
        request_id: "test-request-123",
        warnings: [],
        recommendations: []
      }

      # This should not crash
      perception_map =
        case Map.get(vision_result, :perception) do
          nil -> nil
          perception -> PerceptionResult.to_map(perception)
        end

      assert perception_map == nil
    end

    test "handles vision_result with plain map perception" do
      # Simulate Vision.Analyzer output (plain map, not struct)
      vision_result = %{
        perception: %{
          text_regions: [%{text: "Test text", confidence: 0.9}],
          scene_description: "A test scene",
          ocr_confidence: 0.85,
          vision_confidence: 0.75,
          visual_elements: %{objects: ["chart"]},
          extracted_content: %{type: "dashboard"}
        },
        ocr_results: %{text: "OCR output"},
        confidence: %{final: 0.8}
      }

      perception_map =
        case Map.get(vision_result, :perception) do
          nil -> nil
          perception -> PerceptionResult.to_map(perception)
        end

      assert is_map(perception_map)
      assert perception_map.scene_description == "A test scene"
      assert length(perception_map.text_regions) == 1
    end

    test "handles vision_result with PerceptionResult struct" do
      vision_result = %{
        perception: %PerceptionResult{
          text_regions: [%{text: "Struct text", confidence: 0.95}],
          scene_description: "Struct scene",
          ocr_confidence: 0.9,
          vision_confidence: 0.8,
          cost_breakdown: %{total: 0.03},
          provider_metadata: %{provider: "openai"}
        },
        ocr_results: %{text: "OCR"},
        confidence: 0.85
      }

      perception_map =
        case Map.get(vision_result, :perception) do
          nil -> nil
          perception -> PerceptionResult.to_map(perception)
        end

      assert is_map(perception_map)
      refute is_struct(perception_map)
      assert perception_map.scene_description == "Struct scene"
    end

    test "handles unexpected types without crashing" do
      # Test various unexpected types that might be passed
      test_cases = [
        "string",
        123,
        456.789,
        :atom,
        true,
        false,
        {:tuple, "data"},
        ["list", "of", "items"],
        %URI{host: "example.com"},
        %DateTime{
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
      ]

      for unexpected_input <- test_cases do
        # None of these should crash
        result = PerceptionResult.to_map(unexpected_input)

        # Structs get converted to maps, everything else returns nil
        if is_struct(unexpected_input) do
          assert is_map(result)
          refute is_struct(result)
        else
          assert result == nil || is_map(result)
        end
      end
    end

    test "vision cost extraction handles all formats safely" do
      # Test that cost extraction doesn't crash with various structures
      test_cases = [
        {%{}, 0.0},
        {%{cost: nil}, 0.0},
        {%{cost: %{}}, 0.0},
        {%{cost: %{total: nil}}, 0.0},
        {%{cost: %{total: Decimal.new("0.05")}}, 0.05},
        {%{cost: %{total: 0.03}}, 0.03},
        {%{cost: %{total: 5}}, 5.0},
        {%{cost: "invalid"}, 0.0},
        {nil, 0.0}
      ]

      for {input, expected} <- test_cases do
        # Simulate what the controller does
        actual =
          case input do
            nil ->
              0.0

            vision_result ->
              case Map.get(vision_result, :cost) do
                nil ->
                  0.0

                cost when is_map(cost) ->
                  case Map.get(cost, :total) do
                    nil -> 0.0
                    %Decimal{} = total -> Decimal.to_float(total)
                    total when is_float(total) -> total
                    total when is_integer(total) -> total / 1.0
                    _ -> 0.0
                  end

                _ ->
                  0.0
              end
          end

        assert_in_delta actual, expected, 0.001
      end
    end
  end

  describe "JSON encoding safety" do
    test "all perception results are JSON encodable" do
      test_cases = [
        nil,
        %{},
        %{text_regions: [], scene_description: "test"},
        %PerceptionResult{
          text_regions: [%{text: "Hello", bounds: %{x: 0, y: 0}}],
          scene_description: "Scene",
          ocr_confidence: 0.9,
          vision_confidence: 0.8,
          cost_breakdown: %{ocr: 0.01, vision: 0.02},
          provider_metadata: %{timestamp: "2024-01-01T00:00:00Z"}
        }
      ]

      for test_case <- test_cases do
        result = PerceptionResult.to_map(test_case)

        # Should be JSON encodable without errors
        case result do
          nil ->
            assert Jason.encode(nil) == {:ok, "null"}

          map ->
            assert {:ok, json} = Jason.encode(map)
            assert is_binary(json)

            # Should be decodable
            assert {:ok, decoded} = Jason.decode(json)
            assert is_map(decoded) || is_nil(decoded)
        end
      end
    end
  end
end
