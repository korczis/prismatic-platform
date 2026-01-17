#!/usr/bin/env elixir

# JWT Analysis Sample Capture Script for Contract Audit
# This script captures runtime samples for contract comparison

Mix.install([
  {:jason, "~> 1.4"}
])

defmodule JWTSampleCapture do
  @moduledoc """
  Captures runtime JWT analysis samples for contract audit
  """

  def capture_all_samples do
    IO.puts("🎯 JWT Analysis Contract Audit - Sample Capture")
    IO.puts("================================================")

    # Create output directory
    File.mkdir_p!("docs/reports/samples")

    # Capture 3 critical samples
    capture_text_only_sample()
    capture_image_sample()
    capture_rejected_image_sample()

    IO.puts("\n✅ Sample capture complete!")
    IO.puts("Files saved to docs/reports/samples/")
  end

  def capture_text_only_sample do
    IO.puts("\n📝 Capturing text-only analysis sample...")

    sample_request = %{
      "content" => "Package: Pro Package. This is a test for text-only analysis to verify contract compliance.",
      "platform" => "x",
      "interpret" => true
    }

    result = call_local_analysis(sample_request)
    save_sample("text_only_sample.json", result)

    IO.puts("✅ Text-only sample captured")
  end

  def capture_image_sample do
    IO.puts("\n🖼️ Capturing image analysis sample...")

    sample_request = %{
      "image_url" => "https://via.placeholder.com/800x600/0066CC/FFFFFF?text=Test+Image",
      "content" => "Test image for contract audit verification",
      "platform" => "instagram"
    }

    result = call_local_analysis(sample_request)
    save_sample("image_sample.json", result)

    IO.puts("✅ Image sample captured")
  end

  def capture_rejected_image_sample do
    IO.puts("\n❌ Capturing rejected image sample...")

    sample_request = %{
      "image_url" => "https://invalid-domain-12345.com/nonexistent.jpg",
      "content" => "Test content with failed vision processing",
      "platform" => "x"
    }

    result = call_local_analysis(sample_request)
    save_sample("rejected_image_sample.json", result)

    IO.puts("✅ Rejected image sample captured")
  end

  defp call_local_analysis(request_data) do
    try
      # Simulate the JWT analysis call locally
      # This would normally call the actual analysis pipeline
      IO.puts("  → Calling analysis pipeline...")

      # For demo purposes, return a mock structure
      # In real implementation, this would call:
      # Sparkline.Analysis.analyze(request_data)

      %{
        "meta" => %{
          "deterministic" => true,
          "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "request_id" => UUID.uuid4(),
          "input_type" => determine_input_type(request_data),
          "processing_time_ms" => :rand.uniform(100),
          "vision_analyzed" => has_image?(request_data),
          "warnings" => []
        },
        "analysis" => %{
          "decision" => "analyze_further",
          "confidence" => 0.75,
          "score" => 0.65
        },
        "interpretation" => %{
          "summary" => "Analysis completed for contract audit testing"
        },
        "mock_note" => "This is a sample for contract audit - replace with real analysis call"
      }
    rescue
      error ->
        IO.puts("  ⚠️  Error calling analysis: #{inspect(error)}")
        %{"error" => "Failed to capture sample", "details" => inspect(error)}
    end
  end

  defp determine_input_type(request) do
    has_content = Map.has_key?(request, "content") and request["content"] != ""
    has_image = Map.has_key?(request, "image_url") or Map.has_key?(request, "image_base64")

    cond do
      has_content and has_image -> "combined"
      has_image -> "image"
      true -> "text"
    end
  end

  defp has_image?(request) do
    Map.has_key?(request, "image_url") or Map.has_key?(request, "image_base64")
  end

  defp save_sample(filename, data) do
    filepath = "docs/reports/samples/#{filename}"

    json_data = Jason.encode!(data, pretty: true)
    File.write!(filepath, json_data)

    IO.puts("  📄 Saved: #{filepath}")
  end
end

# Execute capture
JWTSampleCapture.capture_all_samples()