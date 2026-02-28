defmodule Sparkline.Vision.PerceptionTest do
  use ExUnit.Case, async: true

  alias Sparkline.Vision.Perception
  alias Sparkline.Vision.PerceptionResult

  describe "perceive/2" do
    test "performs OCR and vision analysis on image data" do
      # Mock image data
      image_data = <<0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46>>

      # Test basic perception without options
      assert {:ok, %PerceptionResult{} = result} = Perception.perceive(image_data)

      assert is_list(result.text_regions)
      assert is_binary(result.scene_description)
      assert is_float(result.ocr_confidence)
      assert is_float(result.vision_confidence)
      assert is_map(result.cost_breakdown)
      assert is_map(result.provider_metadata)

      # Verify cost tracking
      # Tesseract is free
      assert result.cost_breakdown.ocr == 0.0
      # Vision LLM has cost
      assert result.cost_breakdown.vision > 0.0
      assert result.cost_breakdown.total > 0.0
      assert result.cost_breakdown.currency == "USD"
    end

    test "respects budget limits" do
      image_data = <<0xFF, 0xD8, 0xFF, 0xE0>>

      # Test with very low budget that should be exceeded
      assert {:error, {:budget_exceeded, details}} =
               Perception.perceive(image_data, budget_limit: 0.001)

      assert details.limit == 0.001
      assert details.estimated > 0.001
    end

    test "works with OCR only" do
      image_data = <<0xFF, 0xD8, 0xFF, 0xE0>>

      assert {:ok, %PerceptionResult{} = result} =
               Perception.perceive(image_data, vision_enabled: false)

      assert result.ocr_confidence > 0
      assert result.vision_confidence == 0.0
      assert result.cost_breakdown.ocr == 0.0
      assert result.cost_breakdown.vision == 0.0
    end

    test "works with Vision LLM only" do
      image_data = <<0xFF, 0xD8, 0xFF, 0xE0>>

      assert {:ok, %PerceptionResult{} = result} =
               Perception.perceive(image_data, ocr_enabled: false)

      assert result.ocr_confidence == 0.0
      assert result.vision_confidence > 0
      assert result.cost_breakdown.ocr == 0.0
      assert result.cost_breakdown.vision > 0.0
    end

    test "selects different vision providers" do
      image_data = <<0xFF, 0xD8, 0xFF, 0xE0>>

      # Test with OpenAI
      assert {:ok, %PerceptionResult{} = openai_result} =
               Perception.perceive(image_data, vision_provider: :openai)

      assert openai_result.provider_metadata.vision.provider == :openai

      # Test with Anthropic
      assert {:ok, %PerceptionResult{} = anthropic_result} =
               Perception.perceive(image_data, vision_provider: :anthropic)

      assert anthropic_result.provider_metadata.vision.provider == :anthropic
    end

    test "handles invalid provider gracefully" do
      image_data = <<0xFF, 0xD8, 0xFF, 0xE0>>

      # Unknown provider should fail
      assert {:error, {:vision_failed, {:unsupported_vision_provider, :unknown}}} =
               Perception.perceive(image_data,
                 vision_provider: :unknown,
                 ocr_enabled: false
               )
    end
  end

  describe "estimate_cost/2" do
    test "estimates cost for perception operation" do
      # 1MB image
      image_data = String.duplicate(<<0xFF>>, 1024 * 1024)

      assert {:ok, estimate} = Perception.estimate_cost(image_data)

      # Tesseract is free
      assert estimate.ocr_cost == 0.0
      assert estimate.vision_cost > 0.0
      assert estimate.total_cost == estimate.ocr_cost + estimate.vision_cost
      assert estimate.currency == "USD"
    end

    test "estimates cost with different providers" do
      # 1MB image
      image_data = String.duplicate(<<0xFF>>, 1024 * 1024)

      # OpenAI estimate
      assert {:ok, openai_estimate} =
               Perception.estimate_cost(image_data, vision_provider: :openai)

      # Anthropic estimate
      assert {:ok, anthropic_estimate} =
               Perception.estimate_cost(image_data, vision_provider: :anthropic)

      # Costs should be different between providers
      assert openai_estimate.vision_cost != anthropic_estimate.vision_cost
    end

    test "handles disabled components in cost estimate" do
      image_data = <<0xFF, 0xD8, 0xFF, 0xE0>>

      # No OCR
      assert {:ok, no_ocr} =
               Perception.estimate_cost(image_data, ocr_enabled: false)

      assert no_ocr.ocr_cost == 0.0
      assert no_ocr.vision_cost > 0.0

      # No Vision
      assert {:ok, no_vision} =
               Perception.estimate_cost(image_data, vision_enabled: false)

      assert no_vision.ocr_cost == 0.0
      assert no_vision.vision_cost == 0.0
    end
  end
end
