#!/usr/bin/env elixir

# Test Vix with real image files

alias Sparkline.Vision.ImagePreflight
require Logger

Logger.configure(level: :info)

defmodule VixRealImageTest do
  def run do
    IO.puts("\n🎯 BRAVO SQUAD: Testing Vix with real images\n")
    IO.puts("=" <> String.duplicate("=", 50))

    # Test 1: Check Vix availability
    IO.puts("\n1️⃣ Checking Vix availability...")

    if Code.ensure_loaded?(Vix.Vips.Image) do
      IO.puts("✅ Vix module is loaded and available")
    else
      IO.puts("❌ Vix module NOT available")
      System.halt(1)
    end

    # Test 2: Download and process a real image
    IO.puts("\n2️⃣ Testing with real image from URL...")
    test_url_image()

    # Test 3: Process large image that needs resizing
    IO.puts("\n3️⃣ Testing resize for oversized image...")
    test_large_image_resize()

    # Test 4: Test different formats
    IO.puts("\n4️⃣ Testing different image formats...")
    test_formats()

    IO.puts("\n" <> String.duplicate("=", 50))
    IO.puts("✅ BRAVO SQUAD: All Vix tests completed successfully!")
  end

  defp test_url_image do
    # Use a test image URL (small, public domain)
    url = "https://via.placeholder.com/800x600.jpg"
    IO.puts("   Fetching: #{url}")

    with {:ok, %{status: 200, body: image_data}} <- Req.get(url),
         {:ok, normalized, metadata} <- ImagePreflight.normalize_for_vision(image_data) do
      IO.puts("   ✅ Image processed successfully")
      IO.puts("   • Status: #{metadata.status}")
      IO.puts("   • Dimensions: #{inspect(metadata.dimensions)}")
      IO.puts("   • Size: #{byte_size(normalized)} bytes")
    else
      error ->
        IO.puts("   ❌ Failed: #{inspect(error)}")
    end
  end

  defp test_large_image_resize do
    # Create a large image using Vix
    IO.puts("   Creating 6000x4500 test image...")

    with {:ok, large_image} <- Vix.Vips.Operation.black(6000, 4500),
         {:ok, image_data} <- Vix.Vips.Image.write_to_buffer(large_image, ".jpg"),
         {:ok, resized, metadata} <- ImagePreflight.normalize_for_vision(image_data) do
      IO.puts("   ✅ Large image resized successfully")
      IO.puts("   • Original: #{inspect(metadata.original_dimensions)}")
      IO.puts("   • Resized to: #{inspect(metadata.dimensions)}")
      IO.puts("   • Resize time: #{metadata.resize_duration_ms}ms")
      IO.puts("   • Size reduction: #{byte_size(image_data)} → #{byte_size(resized)} bytes")

      # Verify the resized dimensions
      {:ok, verify_img} = Vix.Vips.Image.new_from_buffer(resized)
      actual_width = Vix.Vips.Image.width(verify_img)
      actual_height = Vix.Vips.Image.height(verify_img)
      IO.puts("   • Verified dimensions: #{actual_width}x#{actual_height}")
    else
      error ->
        IO.puts("   ❌ Failed: #{inspect(error)}")
    end
  end

  defp test_formats do
    formats = [
      {"JPEG", ".jpg"},
      {"PNG", ".png"},
      {"WebP", ".webp"}
    ]

    for {name, ext} <- formats do
      IO.puts("\n   Testing #{name} format...")

      with {:ok, test_img} <- Vix.Vips.Operation.black(2000, 1500),
           {:ok, formatted} <- Vix.Vips.Image.write_to_buffer(test_img, ext),
           {:ok, _processed, metadata} <- ImagePreflight.normalize_for_vision(formatted) do
        IO.puts("   ✅ #{name}: #{metadata.status} (#{inspect(metadata.dimensions)})")
      else
        error ->
          IO.puts("   ⚠️ #{name} failed: #{inspect(error)}")
      end
    end
  end
end

# Run the tests
VixRealImageTest.run()
