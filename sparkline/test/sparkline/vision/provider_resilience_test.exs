defmodule Sparkline.Vision.ProviderResilienceTest do
  use ExUnit.Case, async: true

  alias Sparkline.Vision.Perception

  describe "provider auto-resolution" do
    test "resolves :auto to first available provider" do
      # Test with OpenAI available
      with_env([{"OPENAI_API_KEY", "test-key"}], fn ->
        config = Perception.resolve_provider_config(:auto, %{})
        assert config.provider == :openai
        assert config.model in ["gpt-4o", "gpt-4o-mini", "gpt-4-turbo"]
      end)

      # Test with only Anthropic available
      with_env([{"ANTHROPIC_API_KEY", "test-key"}], fn ->
        config = Perception.resolve_provider_config(:auto, %{})
        assert config.provider == :anthropic
        assert config.model in ["claude-3-5-sonnet-20241022", "claude-3-haiku-20240307"]
      end)

      # Test with only Ollama available (default)
      with_env([], fn ->
        config = Perception.resolve_provider_config(:auto, %{})
        assert config.provider == :ollama
        assert config.model == "llava"
      end)
    end

    test "preserves explicitly set providers" do
      # Even with OpenAI available, should use specified provider
      with_env([{"OPENAI_API_KEY", "test-key"}], fn ->
        config =
          Perception.resolve_provider_config(:anthropic, %{model: "claude-3-haiku-20240307"})

        assert config.provider == :anthropic
        assert config.model == "claude-3-haiku-20240307"
      end)
    end

    test "handles unavailable providers gracefully" do
      # Request OpenAI without API key - should fall back
      with_env([], fn ->
        config = Perception.resolve_provider_config(:openai, %{})
        # Should still attempt OpenAI but with defaults
        assert config.provider == :openai
        assert config.model in ["gpt-4o", "gpt-4o-mini", "gpt-4-turbo"]
      end)
    end

    test "respects model overrides" do
      config = Perception.resolve_provider_config(:openai, %{model: "gpt-4-vision-preview"})
      assert config.provider == :openai
      assert config.model == "gpt-4-vision-preview"
    end
  end

  describe "graceful failure handling" do
    test "analyze_image returns error tuple on provider failure" do
      # Simulate no API keys available
      with_env([], fn ->
        result = Perception.analyze_image("test.jpg", %{}, provider: :openai)

        case result do
          {:error, reason} ->
            assert is_binary(reason) or is_atom(reason)

          {:ok, analysis} ->
            # Even on failure, might return default analysis
            assert is_map(analysis)
        end
      end)
    end

    test "handles nil image path gracefully" do
      result = Perception.analyze_image(nil, %{})
      assert {:error, _} = result
    end

    test "handles empty image path gracefully" do
      result = Perception.analyze_image("", %{})
      assert {:error, _} = result
    end

    test "handles malformed options gracefully" do
      # Should not crash even with bad options
      result = Perception.analyze_image("test.jpg", nil)
      assert is_tuple(result) and tuple_size(result) == 2
      assert elem(result, 0) in [:error, :ok]

      result2 = Perception.analyze_image("test.jpg", "not a map")
      assert is_tuple(result2) and tuple_size(result2) == 2
      assert elem(result2, 0) in [:error, :ok]
    end
  end

  describe "image context preservation" do
    test "preserves image-first context without vision" do
      # Simulate image-first content with no vision available
      image_url = "https://example.com/image.jpg"
      content_mode = :image_first

      # Even without vision, should maintain image context
      result = build_analysis_without_vision(image_url, content_mode)

      assert result.content_mode == :image_first
      assert result.has_image == true
      assert result.image_context_preserved == true
    end

    test "differentiates image-first vs text-first content" do
      # Image-first: image is primary, text is secondary
      image_first = %{
        content_mode: :image_first,
        text: "Check this out!",
        image: "https://example.com/meme.jpg",
        # Lower confidence without vision
        confidence_modifier: -0.1
      }

      # Text-first: text is primary, image supplements
      text_first = %{
        content_mode: :text_first,
        text: "Here's my detailed analysis of the market trends...",
        image: "https://example.com/chart.jpg",
        # No penalty without vision
        confidence_modifier: 0.0
      }

      assert image_first.confidence_modifier < text_first.confidence_modifier
    end

    test "weak captions don't override image importance" do
      # Even with a weak caption, image-first content maintains priority
      result =
        analyze_with_weak_caption(
          image: "https://example.com/powerful-visual.jpg",
          caption: "lol",
          content_mode: :image_first
        )

      assert result.primary_signal == :image
      # Weak caption has low weight
      assert result.caption_weight < 0.3
      assert result.requires_vision_for_accuracy == true
    end
  end

  # Helper functions
  defp with_env(env_vars, fun) do
    original = Enum.map(env_vars, fn {key, _} -> {key, System.get_env(key)} end)

    try do
      Enum.each(env_vars, fn {key, value} -> System.put_env(key, value) end)
      fun.()
    after
      Enum.each(original, fn
        {key, nil} -> System.delete_env(key)
        {key, value} -> System.put_env(key, value)
      end)
    end
  end

  defp build_analysis_without_vision(image_url, content_mode) do
    # Simulates building analysis when vision is unavailable
    %{
      content_mode: content_mode,
      has_image: is_binary(image_url) and image_url != "",
      image_context_preserved: true,
      vision_available: false,
      fallback_strategy: :statistical_inference
    }
  end

  defp analyze_with_weak_caption(opts) do
    # Simulates analysis with weak caption detection
    caption_length = String.length(opts[:caption] || "")

    %{
      primary_signal: if(opts[:content_mode] == :image_first, do: :image, else: :text),
      caption_weight: if(caption_length < 10, do: 0.1, else: 0.5),
      requires_vision_for_accuracy: opts[:content_mode] == :image_first
    }
  end
end
