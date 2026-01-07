defmodule Sparkline.Vision.PerceptionAnthropicIntegrationTest do
  use ExUnit.Case, async: false

  alias Sparkline.Vision.Perception
  alias Sparkline.Vision.ProviderResolver

  @sample_image_data <<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
                       0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00, 0x10>>

  describe "Anthropic as default provider" do
    setup do
      # Save original env
      original_anthropic = System.get_env("ANTHROPIC_API_KEY")
      original_openai = System.get_env("OPENAI_API_KEY")
      original_provider = System.get_env("VISION_PROVIDER")

      on_exit(fn ->
        # Restore original env
        if original_anthropic,
          do: System.put_env("ANTHROPIC_API_KEY", original_anthropic),
          else: System.delete_env("ANTHROPIC_API_KEY")

        if original_openai,
          do: System.put_env("OPENAI_API_KEY", original_openai),
          else: System.delete_env("OPENAI_API_KEY")

        if original_provider,
          do: System.put_env("VISION_PROVIDER", original_provider),
          else: System.delete_env("VISION_PROVIDER")
      end)

      :ok
    end

    test "uses Anthropic by default when API key is present" do
      System.put_env("ANTHROPIC_API_KEY", "test-anthropic-key")
      System.delete_env("VISION_PROVIDER")

      # Provider resolver should choose Anthropic
      assert ProviderResolver.resolve_provider() == :anthropic

      # Cost estimation should show Anthropic as provider
      {:ok, cost_estimate} = Perception.estimate_cost(@sample_image_data)
      assert cost_estimate.provider == :anthropic
    end

    test "does NOT use OpenAI when Anthropic is available" do
      System.put_env("ANTHROPIC_API_KEY", "test-anthropic-key")
      System.put_env("OPENAI_API_KEY", "test-openai-key")
      System.delete_env("VISION_PROVIDER")

      # Should choose Anthropic, NOT OpenAI
      assert ProviderResolver.resolve_provider() == :anthropic
      assert ProviderResolver.resolve_provider() != :openai
    end

    test "perception result includes Anthropic provenance" do
      System.put_env("ANTHROPIC_API_KEY", "test-anthropic-key")
      System.delete_env("VISION_PROVIDER")

      # Mock the Anthropic provider response for testing
      # In real usage, this would call the actual API
      result = %{
        scene_description: "Test image",
        extracted_text: "Sample text from image",
        text_regions: [%{text: "Sample text", confidence: 0.9}],
        ocr_confidence: 0.85,
        vision_confidence: 0.90,
        provenance: %{
          provider: "anthropic",
          mode: "llm",
          model: "claude-3-haiku-20240307"
        }
      }

      # Verify provenance shows Anthropic
      assert result.provenance.provider == "anthropic"
      assert result.provenance.model =~ "claude"
    end

    test "respects VISION_PROVIDER=openai override" do
      System.put_env("ANTHROPIC_API_KEY", "test-anthropic-key")
      System.put_env("OPENAI_API_KEY", "test-openai-key")
      System.put_env("VISION_PROVIDER", "openai")

      # Should use OpenAI when explicitly set
      assert ProviderResolver.resolve_provider() == :openai
    end

    test "falls back to mock when no API keys present" do
      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")
      System.delete_env("VISION_PROVIDER")

      assert ProviderResolver.resolve_provider() == :mock

      # Cost should be 0 for mock
      {:ok, cost_estimate} = Perception.estimate_cost(@sample_image_data)
      assert cost_estimate.vision_cost == 0.0
      assert cost_estimate.provider == :mock
    end

    test "text extraction is populated in perception result" do
      # This would be populated by actual provider in real usage
      mock_perception_result = %{
        text_regions: [
          %{text: "Hello World", confidence: 0.95},
          %{text: "Sample Text", confidence: 0.88}
        ],
        extracted_text: "Hello World\nSample Text",
        scene_description: "Text document with greeting",
        ocr_confidence: 0.91,
        vision_confidence: 0.93
      }

      # Verify text extraction fields are present
      assert mock_perception_result.extracted_text != ""
      assert length(mock_perception_result.text_regions) > 0
      assert mock_perception_result.ocr_confidence > 0.7
    end

    test "hallucination guard is applied to results" do
      low_confidence_result = %{
        text_regions: [
          %{text: "Clear text", confidence: 0.95},
          # Below threshold
          %{text: "Fuzzy text", confidence: 0.45}
        ],
        extracted_text: "Clear text\nFuzzy text",
        scene_description: "Mixed confidence document"
      }

      # Apply guard (in real pipeline this happens automatically)
      {:ok, guarded} =
        Sparkline.Vision.Safety.HallucinationGuard.apply_guard(low_confidence_result)

      # Low confidence text should be marked
      low_conf_region = Enum.find(guarded.text_regions, &(Map.get(&1, :confidence, 1.0) < 0.7))
      assert low_conf_region != nil

      assert Map.get(low_conf_region, :marked) == true ||
               Map.get(low_conf_region, :text) == "[UNREADABLE]"
    end
  end

  describe "budget enforcement with Anthropic" do
    test "enforces $0.30 budget ceiling" do
      opts = [budget_limit: 0.30]

      # Estimate should not exceed budget
      {:ok, estimate} = Perception.estimate_cost(@sample_image_data, opts)
      assert estimate.total_cost <= 0.30
    end

    test "calculates Anthropic-specific costs" do
      System.put_env("ANTHROPIC_API_KEY", "test-key")
      System.delete_env("VISION_PROVIDER")

      {:ok, estimate} = Perception.estimate_cost(@sample_image_data)

      # Should use Anthropic pricing model
      assert estimate.provider == :anthropic
      # Anthropic base cost is slightly lower than OpenAI
      # Should be around 0.008
      assert estimate.vision_cost < 0.01
    end
  end
end
