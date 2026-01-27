defmodule Sparkline.Vision.StrictModeIntegrationTest do
  use ExUnit.Case
  alias Sparkline.Vision.Analyzer
  alias Sparkline.Vision.Perception

  describe "strict mode integration" do
    setup do
      # Save original env vars
      original_no_mock = System.get_env("VISION_NO_MOCK")
      original_provider = System.get_env("VISION_PROVIDER")
      original_anthropic_key = System.get_env("ANTHROPIC_API_KEY")
      original_openai_key = System.get_env("OPENAI_API_KEY")

      # Save original analyzer implementation
      original_analyzer_impl = Application.get_env(:sparkline, :vision_analyzer_impl)

      # Use real analyzer for integration tests
      Application.put_env(:sparkline, :vision_analyzer_impl, nil)

      on_exit(fn ->
        # Restore original env vars
        restore_env("VISION_NO_MOCK", original_no_mock)
        restore_env("VISION_PROVIDER", original_provider)
        restore_env("ANTHROPIC_API_KEY", original_anthropic_key)
        restore_env("OPENAI_API_KEY", original_openai_key)

        # Restore analyzer implementation
        Application.put_env(:sparkline, :vision_analyzer_impl, original_analyzer_impl)
      end)

      :ok
    end

    test "Perception.perceive fails hard in strict mode without API key" do
      System.put_env("VISION_NO_MOCK", "1")
      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")

      image_data = "https://example.com/image.png"

      assert {:error, :anthropic_api_key_missing} = Perception.perceive(image_data)
    end

    test "Perception.perceive fails when requesting anthropic without key" do
      System.put_env("VISION_NO_MOCK", "1")
      System.delete_env("ANTHROPIC_API_KEY")

      image_data = "https://example.com/image.png"

      assert {:error, :anthropic_api_key_missing} =
               Perception.perceive(image_data, provider: :anthropic)
    end

    test "Perception.estimate_cost fails in strict mode without API key" do
      System.put_env("VISION_NO_MOCK", "1")
      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")

      image_data = "test image data"

      assert {:error, :anthropic_api_key_missing} = Perception.estimate_cost(image_data)
    end

    test "Analyzer.analyze fails hard in strict mode without API key" do
      System.put_env("VISION_NO_MOCK", "1")
      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")

      image_data = "https://example.com/image.png"

      assert {:error, :anthropic_api_key_missing} = Analyzer.analyze(image_data)
    end

    test "Analyzer.analyze propagates missing key error properly" do
      System.put_env("VISION_NO_MOCK", "1")
      System.put_env("VISION_PROVIDER", "anthropic")
      System.delete_env("ANTHROPIC_API_KEY")

      image_data = "https://example.com/image.png"

      assert {:error, :anthropic_api_key_missing} = Analyzer.analyze(image_data)
    end

    test "no fallback to mock in strict mode when provider fails" do
      System.put_env("VISION_NO_MOCK", "1")
      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")

      # Try to explicitly use mock - should fail
      assert {:error, :vision_provider_required} =
               Perception.perceive("test", provider: :mock)
    end
  end

  describe "non-strict mode allows mock fallback" do
    setup do
      # Save original env vars
      original_no_mock = System.get_env("VISION_NO_MOCK")
      original_anthropic_key = System.get_env("ANTHROPIC_API_KEY")

      # Save original analyzer implementation
      original_analyzer_impl = Application.get_env(:sparkline, :vision_analyzer_impl)

      # Use real analyzer for integration tests
      Application.put_env(:sparkline, :vision_analyzer_impl, nil)

      on_exit(fn ->
        restore_env("VISION_NO_MOCK", original_no_mock)
        restore_env("ANTHROPIC_API_KEY", original_anthropic_key)

        # Restore analyzer implementation
        Application.put_env(:sparkline, :vision_analyzer_impl, original_analyzer_impl)
      end)

      # Ensure strict mode is OFF
      System.delete_env("VISION_NO_MOCK")
      System.delete_env("ANTHROPIC_API_KEY")
      :ok
    end

    test "Perception.perceive uses mock when no API keys" do
      image_data = "https://example.com/image.png"

      # Should not error - uses mock provider
      assert {:ok, result} = Perception.perceive(image_data)
      assert result.provider_metadata.vision.mock == true
    end

    test "Analyzer.analyze works with mock in non-strict mode" do
      image_data = "https://example.com/image.png"

      # Should not error - uses mock provider
      assert {:ok, result} = Analyzer.analyze(image_data)
      assert is_map(result)
    end
  end

  describe "real Anthropic API call (requires ANTHROPIC_API_KEY)" do
    @describetag :expensive
    @describetag :integration
    setup do
      # Check if we have a real API key first
      if !System.get_env("ANTHROPIC_API_KEY") do
        {:ok, skip: true}
      else
        # Save original env vars
        original_no_mock = System.get_env("VISION_NO_MOCK")

        # Save original analyzer implementation
        original_analyzer_impl = Application.get_env(:sparkline, :vision_analyzer_impl)

        # Use real analyzer for integration tests
        Application.put_env(:sparkline, :vision_analyzer_impl, nil)

        # Force strict mode for real test
        System.put_env("VISION_NO_MOCK", "1")

        on_exit(fn ->
          restore_env("VISION_NO_MOCK", original_no_mock)

          # Restore analyzer implementation
          Application.put_env(:sparkline, :vision_analyzer_impl, original_analyzer_impl)
        end)

        :ok
      end
    end

    # 30 second timeout for API call
    @tag timeout: 30_000
    test "performs real vision analysis with Anthropic API" do
      # This test only runs if ANTHROPIC_API_KEY is set
      # Use a small test image URL that's publicly accessible
      image_url =
        "https://upload.wikimedia.org/wikipedia/commons/thumb/4/47/PNG_transparency_demonstration_1.png/240px-PNG_transparency_demonstration_1.png"

      assert {:ok, result} = Perception.perceive(image_url)

      # Verify we got real results (not mock)
      refute Map.get(result.provider_metadata.vision, :mock, false)
      assert result.vision_confidence > 0
      assert is_binary(result.scene_description)
      assert result.cost_breakdown.vision > 0
    end

    test "real Analyzer.analyze with strict mode and Anthropic" do
      image_url =
        "https://upload.wikimedia.org/wikipedia/commons/thumb/4/47/PNG_transparency_demonstration_1.png/240px-PNG_transparency_demonstration_1.png"

      assert {:ok, result} = Analyzer.analyze(image_url)

      # Verify we got real analysis results
      assert is_map(result.perception)
      assert Decimal.compare(result.cost.total, Decimal.new("0")) == :gt
      refute is_nil(result.vision_llm_results)
    end
  end

  # Helper to restore env vars
  defp restore_env(_key, nil), do: :ok
  defp restore_env(key, value), do: System.put_env(key, value)
end
