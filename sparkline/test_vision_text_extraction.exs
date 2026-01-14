#!/usr/bin/env elixir

# Test script for Vision Text Extraction Fix
# Usage: mix run test_vision_text_extraction.exs

require Logger

defmodule VisionTextExtractionTest do
  @moduledoc """
  Test the vision text extraction pipeline to ensure it properly extracts text from images.
  """

  alias Sparkline.Vision.Perception
  alias Sparkline.Vision.PerceptionResult

  def run do
    Logger.configure(level: :info)
    IO.puts("\n🔍 Testing Vision Text Extraction Pipeline\n")

    # Test 1: Mock test without API key
    test_mock_extraction()

    # Test 2: Test with actual image if API key is available
    if System.get_env("OPENAI_API_KEY") do
      test_real_extraction()
    else
      IO.puts("⚠️  OPENAI_API_KEY not set - skipping real API test")
      IO.puts("   Set OPENAI_API_KEY environment variable to test real extraction")
    end

    IO.puts("\n✅ Test completed!\n")
  end

  defp test_mock_extraction do
    IO.puts("📝 Test 1: Mock extraction (no API key required)")
    IO.puts("=========================================")

    # Create mock image data
    # PNG header
    mock_image = <<137, 80, 78, 71, 13, 10, 26, 10>>

    # Test perception without API key (should use mock)
    case Perception.perceive(mock_image, vision_provider: :openai) do
      {:ok, result} ->
        display_result(result, "Mock")

      {:error, reason} ->
        IO.puts("❌ Mock test failed: #{inspect(reason)}")
    end
  end

  defp test_real_extraction do
    IO.puts("\n📝 Test 2: Real extraction with OpenAI API")
    IO.puts("=========================================")

    # For testing, we'll create a simple test image or use a URL
    # In a real scenario, you'd load the G9Ya4dsW8AAQ7qa.jpeg file
    test_image_path = "/tmp/test_meme.jpg"

    # Check if we have a test image
    image_data =
      case File.read(test_image_path) do
        {:ok, data} ->
          IO.puts("✓ Using test image: #{test_image_path}")
          data

        {:error, _} ->
          # Create a simple test case
          IO.puts("ℹ️  No test image found, using sample PNG data")
          # In production, you'd use the actual meme image
          <<137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82>>
      end

    # Test with actual API
    case Perception.perceive(image_data,
           vision_provider: :openai,
           # Skip OCR, use vision only
           ocr_enabled: false,
           vision_enabled: true,
           caption: "Test meme with text: WOMEN WHO SLEEP NAKED LIVE 7 YEARS LONGER"
         ) do
      {:ok, result} ->
        display_result(result, "Real API")
        validate_extraction(result)

      {:error, reason} ->
        IO.puts("❌ Real API test failed: #{inspect(reason)}")
    end
  end

  defp display_result(%PerceptionResult{} = result, label) do
    IO.puts("\n#{label} Result:")
    IO.puts("-" <> String.duplicate("-", 50))

    # Convert to map for easier display
    result_map = PerceptionResult.to_map(result)

    IO.puts("Scene Description: #{inspect(result_map[:scene_description])}")
    IO.puts("Extracted Text: #{inspect(result_map[:extracted_text])}")
    IO.puts("Text Regions Count: #{length(result_map[:text_regions] || [])}")
    IO.puts("OCR Confidence: #{result_map[:ocr_confidence]}")
    IO.puts("Vision Confidence: #{result_map[:vision_confidence]}")

    if result_map[:text_regions] && length(result_map[:text_regions]) > 0 do
      IO.puts("\nText Regions:")

      Enum.each(result_map[:text_regions], fn region ->
        IO.puts("  - #{inspect(region[:text])} (confidence: #{region[:confidence]})")
      end)
    end

    metadata = result_map[:provider_metadata] || %{}
    IO.puts("\nMetadata:")
    IO.puts("  Has extracted text: #{metadata[:has_extracted_text]}")
    IO.puts("  Text regions count: #{metadata[:text_regions_count]}")
    IO.puts("  Processing time: #{metadata[:processing_time_ms]}ms")
  end

  defp validate_extraction(result) do
    result_map = PerceptionResult.to_map(result)
    extracted = result_map[:extracted_text] || ""

    IO.puts("\n🔍 Validation:")
    IO.puts("-" <> String.duplicate("-", 50))

    # Check if we extracted the expected meme text
    expected_phrases = [
      "WOMEN WHO SLEEP NAKED",
      "7 YEARS LONGER",
      "sleep naked",
      "live longer"
    ]

    found_phrases =
      Enum.filter(expected_phrases, fn phrase ->
        String.contains?(String.downcase(extracted), String.downcase(phrase))
      end)

    if length(found_phrases) > 0 do
      IO.puts("✅ SUCCESS: Found expected phrases:")

      Enum.each(found_phrases, fn phrase ->
        IO.puts("   ✓ #{phrase}")
      end)
    else
      IO.puts("⚠️  WARNING: Expected meme text not found")
      IO.puts("   Expected phrases like: #{Enum.join(expected_phrases, ", ")}")
      IO.puts("   Extracted text: #{inspect(extracted)}")
    end

    # Check text regions
    if result_map[:text_regions] && length(result_map[:text_regions]) > 0 do
      IO.puts("✅ Text regions populated: #{length(result_map[:text_regions])} regions")
    else
      IO.puts("❌ No text regions extracted")
    end

    # Check confidence
    if result_map[:vision_confidence] && result_map[:vision_confidence] > 0.5 do
      IO.puts("✅ Vision confidence acceptable: #{result_map[:vision_confidence]}")
    else
      IO.puts("⚠️  Low vision confidence: #{result_map[:vision_confidence]}")
    end
  end
end

# Run the test
VisionTextExtractionTest.run()
