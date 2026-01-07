#!/usr/bin/env elixir
# test_image_url_quick.exs - Quick sanity test for image URL functionality

defmodule QuickImageURLTest do
  def test_image_url_processing do
    IO.puts("=== Quick Image URL Test ===\n")

    # Test 1: Valid HTTP URL
    url1 = "https://example.com/image.jpg"
    IO.puts("Testing URL validation for: #{url1}")

    case URI.parse(url1) do
      %URI{scheme: scheme} when scheme in ["http", "https"] ->
        IO.puts("✅ Valid URL detected\n")

      _ ->
        IO.puts("❌ Invalid URL\n")
    end

    # Test 2: Invalid URL
    url2 = "not-a-url"
    IO.puts("Testing invalid URL: #{url2}")

    case URI.parse(url2) do
      %URI{scheme: scheme} when scheme in ["http", "https"] ->
        IO.puts("❌ Should have been invalid\n")

      _ ->
        IO.puts("✅ Correctly rejected invalid URL\n")
    end

    # Test 3: Ingestor integration (if available)
    IO.puts("Testing Ingestor integration...")

    # Try to test with a simple data URI to avoid network calls
    data_uri =
      "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="

    case Sparkline.Image.Ingestor.ingest(data_uri) do
      {:ok, bytes} when is_binary(bytes) ->
        IO.puts("✅ Ingestor successfully processed data URI")
        IO.puts("   Bytes returned: #{byte_size(bytes)}")

      {:error, reason} ->
        IO.puts("⚠️  Ingestor returned error: #{inspect(reason)}")

      _ ->
        IO.puts("❌ Unexpected response from Ingestor")
    end

    IO.puts("\n=== Test Complete ===")
  end
end

# Run the test
QuickImageURLTest.test_image_url_processing()
