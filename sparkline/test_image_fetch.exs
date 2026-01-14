#!/usr/bin/env elixir

# Test script to verify image fetching works correctly after BadMapError fix
# Run with: elixir test_image_fetch.exs

Mix.install([
  {:sparkline, path: ".", env: :dev}
])

# Start required applications
Application.ensure_all_started(:logger)
Application.ensure_all_started(:finch)

# Start Finch
{:ok, _} = Finch.start_link(name: SparklineFinch)

# Test URL (a small test image)
test_url = "https://via.placeholder.com/150"

IO.puts("\n=== Testing Image Fetch with Fixed Boundary ===")
IO.puts("URL: #{test_url}\n")

alias Sparkline.Image.Ingestor

# Helper to detect format
detect_format = fn
  <<0xFF, 0xD8, 0xFF, _rest::binary>> -> "JPEG"
  <<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, _rest::binary>> -> "PNG"
  <<_::binary-size(8), "WEBP", _rest::binary>> -> "WebP"
  <<0x47, 0x49, 0x46, _rest::binary>> -> "GIF"
  _ -> "Unknown"
end

# Test the ingest function
case Ingestor.ingest(test_url) do
  {:ok, image_bytes} ->
    IO.puts("✅ SUCCESS: Image fetched successfully!")
    IO.puts("   Size: #{byte_size(image_bytes)} bytes")
    IO.puts("   Format detected: #{detect_format.(image_bytes)}")

  {:error, reason} ->
    IO.puts("❌ ERROR: #{inspect(reason)}")
end

IO.puts("\n=== Test Complete ===")
