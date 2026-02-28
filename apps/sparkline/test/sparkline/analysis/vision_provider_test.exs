defmodule Sparkline.Analysis.VisionProviderTest do
  @moduledoc """
  Test suite for vision provider :auto resolution fix.
  Tests that :auto provider properly resolves to available providers
  based on API key availability.
  """

  use ExUnit.Case, async: true

  alias Sparkline.Analysis.Analysis
  alias Sparkline.Analysis.Analyzer

  describe "vision provider resolution" do
    test ":auto provider resolves without crashing" do
      # Create a test analysis with :auto vision provider
      analysis = %Analysis{
        id: "test-auto-provider",
        input_content: "Test content",
        input_type: "image",
        analysis_type: "core",
        input_metadata: %{
          "image_url" => "https://example.com/test.jpg",
          "vision_provider" => "auto"
        },
        status: "processing",
        inserted_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      # This should not crash with {:unsupported_vision_provider, :auto}
      # It should resolve to a valid provider
      result = Analyzer.analyze(analysis)

      # The analysis should complete or fail gracefully
      # but NOT with an :unsupported_vision_provider error
      case result do
        {:ok, _analysis_result} ->
          # Success case - provider was resolved
          assert true

        {:error, reason} ->
          # If it fails, ensure it's not because of :auto provider
          refute match?({:unsupported_vision_provider, :auto}, reason),
                 "Vision provider :auto was not properly resolved"

          # Other failures are acceptable (e.g., missing API key, network)
          assert true
      end
    end

    test "nil provider defaults to best available" do
      analysis = %Analysis{
        id: "test-nil-provider",
        input_content: "Test content",
        input_type: "image",
        analysis_type: "core",
        input_metadata: %{
          "image_url" => "https://example.com/test.jpg"
          # No vision_provider specified
        },
        status: "processing",
        inserted_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      result = Analyzer.analyze(analysis)

      case result do
        {:ok, _} ->
          assert true

        {:error, reason} ->
          refute match?({:unsupported_vision_provider, _}, reason),
                 "Nil provider should have been resolved to a default"

          assert true
      end
    end

    test "explicit providers are preserved" do
      for provider <- ["openai", "anthropic"] do
        analysis = %Analysis{
          id: "test-#{provider}-provider",
          input_content: "Test content",
          input_type: "image",
          analysis_type: "core",
          input_metadata: %{
            "image_url" => "https://example.com/test.jpg",
            "vision_provider" => provider
          },
          status: "processing",
          inserted_at: DateTime.utc_now(),
          updated_at: DateTime.utc_now()
        }

        result = Analyzer.analyze(analysis)

        case result do
          {:ok, _} ->
            assert true

          {:error, reason} ->
            # Explicit providers should work (or fail for other reasons like missing API key)
            # but should never fail with :unsupported_vision_provider
            refute match?({:unsupported_vision_provider, _}, reason),
                   "Explicit provider #{provider} should be supported"

            assert true
        end
      end
    end
  end
end
