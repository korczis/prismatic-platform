#!/usr/bin/env elixir

# Test script to debug vision flow
# Run with: elixir scripts/test_vision_flow.exs

defmodule VisionFlowTest do
  def test_get_input_type do
    IO.puts("Testing get_input_type logic:")

    # Test case 1: Both image_url and content
    params1 = %{
      "content" => "test text",
      "image_url" => "https://example.com/image.jpg"
    }
    result1 = get_input_type(params1)
    IO.puts("  With content + image_url: #{result1} (expected: combined)")

    # Test case 2: Only image_url
    params2 = %{"image_url" => "https://example.com/image.jpg"}
    result2 = get_input_type(params2)
    IO.puts("  With only image_url: #{result2} (expected: image)")

    # Test case 3: Only content
    params3 = %{"content" => "test text"}
    result3 = get_input_type(params3)
    IO.puts("  With only content: #{result3} (expected: text)")
  end

  def test_build_metadata do
    IO.puts("\nTesting build_metadata logic:")

    params = %{
      "content" => "test text",
      "image_url" => "https://example.com/image.jpg",
      "platform" => "linkedin",
      "metadata" => %{"campaign" => "Q1-2025"}
    }

    metadata = build_metadata(params)
    IO.puts("  Metadata keys: #{inspect(Map.keys(metadata))}")
    IO.puts("  has_vision: #{metadata["has_vision"]}")
    IO.puts("  image_url: #{metadata["image_url"]}")
    IO.puts("  platform: #{metadata["platform"]}")
  end

  def test_normalize_params do
    IO.puts("\nTesting normalize_params flow:")

    params = %{
      "content" => "test text",
      "image_url" => "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg",
      "platform" => "linkedin",
      "title" => "Test Analysis",
      "metadata" => %{"campaign" => "Q1-2025"}
    }

    normalized = normalize_params(params)
    IO.puts("  input_type: #{normalized["input_type"]} (expected: combined)")
    IO.puts("  input_metadata has image_url?: #{normalized["input_metadata"]["image_url"] != nil}")
    IO.puts("  input_metadata.image_url: #{normalized["input_metadata"]["image_url"]}")
  end

  # Copy the functions from the controller for testing
  defp get_input_type(params) do
    cond do
      params["image_url"] && params["content"] -> "combined"
      params["image_url"] -> "image"
      params["image"] -> "image"
      params["url"] -> "url"
      true -> "text"
    end
  end

  defp build_metadata(params) do
    base_metadata = params["metadata"] || %{}

    metadata =
      base_metadata
      |> Map.put("platform", params["platform"])
      |> Map.put("request_time", DateTime.utc_now() |> DateTime.to_iso8601())

    # Add vision-specific metadata
    metadata =
      if params["image_url"] do
        metadata
        |> Map.put("has_vision", true)
        |> Map.put("image_url", params["image_url"])
        |> Map.put("vision_caption", params["caption"])
      else
        metadata
      end

    metadata
  end

  defp normalize_params(params) do
    %{
      "input_type" => get_input_type(params),
      "input_content" => params["content"],
      "input_metadata" => build_metadata(params),
      # ALWAYS use CORE (LITE is internal only)
      "analysis_type" => "core",
      "external_id" => params["external_id"],
      "title" => params["title"],
      "image_url" => params["image_url"],
      "caption" => params["caption"]
    }
  end
end

VisionFlowTest.test_get_input_type()
VisionFlowTest.test_build_metadata()
VisionFlowTest.test_normalize_params()