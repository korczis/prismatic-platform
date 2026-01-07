defmodule Sparkline.Vision.AnthropicIntegrationTest do
  @moduledoc """
  Tests to ensure Anthropic Claude Vision is used when API key is present.
  """
  use ExUnit.Case, async: false

  alias Sparkline.Vision.ProviderResolver
  alias Sparkline.Vision.Perception

  describe "Anthropic provider selection" do
    @tag :requires_anthropic_key
    test "uses Anthropic when ANTHROPIC_API_KEY is set" do
      if System.get_env("ANTHROPIC_API_KEY") do
        # Ensure strict mode is enabled
        System.delete_env("VISION_ALLOW_MOCK")

        provider = ProviderResolver.resolve_provider()
        assert provider == :anthropic
      else
        # Skip test if no API key
        :ok
      end
    end

    test "returns error in strict mode without API key" do
      # Temporarily unset API keys
      original_anthropic = System.get_env("ANTHROPIC_API_KEY")
      original_openai = System.get_env("OPENAI_API_KEY")

      try do
        System.delete_env("ANTHROPIC_API_KEY")
        System.delete_env("OPENAI_API_KEY")
        System.delete_env("VISION_ALLOW_MOCK")

        # Should fail in strict mode (default)
        result = ProviderResolver.resolve_provider()
        assert result == {:error, :vision_provider_required}
      after
        # Restore original keys
        if original_anthropic, do: System.put_env("ANTHROPIC_API_KEY", original_anthropic)
        if original_openai, do: System.put_env("OPENAI_API_KEY", original_openai)
      end
    end

    test "perception fails gracefully without API key in strict mode" do
      original_anthropic = System.get_env("ANTHROPIC_API_KEY")

      try do
        System.delete_env("ANTHROPIC_API_KEY")
        System.delete_env("OPENAI_API_KEY")
        System.delete_env("VISION_ALLOW_MOCK")

        # Mock image data
        image_data = <<137, 80, 78, 71, 13, 10, 26, 10>>

        # Should return appropriate error
        result = Perception.perceive(image_data)
        assert {:error, _reason} = result
      after
        if original_anthropic, do: System.put_env("ANTHROPIC_API_KEY", original_anthropic)
      end
    end
  end

  describe "Vision pipeline crash prevention" do
    test "analyzer handles tuple inputs without crashing" do
      # This test verifies the fix for the hallucination guard crash
      # The guard should normalize inputs properly

      # Create a mock perception result tuple (the problematic case)
      perception_tuple =
        {:ok,
         %{
           text_regions: [%{text: "test", confidence: 0.8}],
           ocr_blocks: []
         }}

      # The hallucination guard should handle this without crashing
      result = Sparkline.Vision.Safety.HallucinationGuard.apply_guard(perception_tuple)
      assert {:ok, _guarded} = result
    end
  end
end
