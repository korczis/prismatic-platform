defmodule Sparkline.Vision.Safety.HallucinationGuardNormalizationTest do
  @moduledoc """
  Tests for HallucinationGuard normalization to prevent tuple/map crashes.
  """
  use ExUnit.Case, async: true

  alias Sparkline.Vision.PerceptionResult
  alias Sparkline.Vision.Safety.HallucinationGuard

  describe "apply_guard/1 normalization" do
    test "handles direct map input" do
      input = %{
        text_regions: [
          %{text: "Clear text", confidence: 0.95},
          %{text: "Fuzzy text", confidence: 0.45}
        ],
        ocr_blocks: []
      }

      assert {:ok, result} = HallucinationGuard.apply_guard(input)
      assert result.guard_applied == true
      assert is_list(result.hallucination_guard_warnings)
    end

    test "handles {:ok, map} tuple input" do
      inner_map = %{
        text_regions: [
          %{text: "Clear text", confidence: 0.95},
          %{text: "Fuzzy text", confidence: 0.45}
        ],
        ocr_blocks: []
      }

      # This is the problematic case that was causing crashes
      input = {:ok, inner_map}

      assert {:ok, result} = HallucinationGuard.apply_guard(input)
      assert result.guard_applied == true
      assert is_list(result.hallucination_guard_warnings)
    end

    test "handles PerceptionResult struct" do
      input = %PerceptionResult{
        text_regions: [
          %{text: "Clear text", confidence: 0.95}
        ],
        extracted_text: "Clear text",
        scene_description: "Test scene",
        ocr_confidence: 0.85,
        vision_confidence: 0.90,
        cost_breakdown: %{ocr: 0.01, vision: 0.05},
        provider_metadata: %{}
      }

      assert {:ok, result} = HallucinationGuard.apply_guard(input)
      assert result.guard_applied == true
    end

    test "passes through {:error, reason} tuples" do
      input = {:error, :some_failure}

      assert {:error, :some_failure} = HallucinationGuard.apply_guard(input)
    end

    test "handles invalid input types gracefully" do
      input = "not a map or tuple"

      assert {:error, {:invalid_perception_input, "not a map or tuple"}} =
               HallucinationGuard.apply_guard(input)
    end

    test "marks low confidence text as unreadable" do
      input = %{
        text_regions: [
          %{text: "High confidence", confidence: 0.95},
          %{text: "Low confidence", confidence: 0.45}
        ],
        ocr_blocks: []
      }

      assert {:ok, result} = HallucinationGuard.apply_guard(input)

      # First region should be unchanged
      assert Enum.at(result.text_regions, 0).text == "High confidence"

      # Second region should be marked as unreadable
      assert Enum.at(result.text_regions, 1).text == "[UNREADABLE]"
      assert Enum.at(result.text_regions, 1).original_attempt == "Low confidence"
      assert Enum.at(result.text_regions, 1).marked == true
    end

    test "generates appropriate warnings for low confidence regions" do
      input = %{
        text_regions: [
          %{text: "Low conf 1", confidence: 0.45, position: %{x: 10, y: 20}},
          %{text: "Low conf 2", confidence: 0.35, position: %{x: 30, y: 40}}
        ],
        ocr_blocks: []
      }

      assert {:ok, result} = HallucinationGuard.apply_guard(input)

      warnings = result.hallucination_guard_warnings
      # Should generate one warning summarizing all unreadable regions
      assert length(warnings) == 1
      assert List.first(warnings).severity == :warning
      assert List.first(warnings).affected_regions == 2
    end
  end
end
