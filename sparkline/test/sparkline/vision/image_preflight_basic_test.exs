defmodule Sparkline.Vision.ImagePreflightBasicTest do
  use ExUnit.Case, async: true

  alias Sparkline.Vision.ImagePreflight

  describe "basic preflight functionality" do
    test "rejects non-image input (strings are binaries but not valid images)" do
      assert {:rejected, :invalid_format, metadata} =
               ImagePreflight.normalize_for_vision("not binary")

      assert metadata.status == :rejected
      assert metadata.rejection_reason == :invalid_format
      assert String.contains?(metadata.error, "Could not detect image format")
    end

    test "rejects truly non-binary input" do
      assert {:rejected, :invalid_input, metadata} = ImagePreflight.normalize_for_vision(123)

      assert metadata.status == :rejected
      assert metadata.rejection_reason == :invalid_input
      assert String.contains?(metadata.error, "Invalid image data provided")
    end

    test "rejects empty binary" do
      assert {:rejected, :invalid_input, metadata} = ImagePreflight.normalize_for_vision(<<>>)

      assert metadata.status == :rejected
      assert metadata.rejection_reason == :invalid_input
      assert String.contains?(metadata.error, "Empty image data provided")
    end

    test "rejects invalid image format" do
      invalid_data = <<1, 2, 3, 4, 5, 6, 7, 8>>

      assert {:rejected, :invalid_format, metadata} =
               ImagePreflight.normalize_for_vision(invalid_data)

      assert metadata.status == :rejected
      assert metadata.rejection_reason == :invalid_format
      assert metadata.resize_attempted == false
      assert String.contains?(metadata.error, "Could not detect image format")
    end

    test "accepts small valid PNG image" do
      # Create minimal valid PNG
      small_png = create_minimal_png(800, 600)

      assert {:ok, image_data, metadata} = ImagePreflight.normalize_for_vision(small_png)

      assert metadata.status == :accepted
      assert metadata.dimensions == {800, 600}
      assert metadata.resize_attempted == false
      assert image_data == small_png
    end

    test "handles oversized image (will attempt resize and fail without Vix)" do
      # Create oversized PNG
      oversized_png = create_minimal_png(5000, 4000)

      assert {:rejected, :resize_failed, metadata} =
               ImagePreflight.normalize_for_vision(oversized_png)

      assert metadata.status == :rejected
      assert metadata.rejection_reason == :resize_failed
      assert metadata.resize_attempted == true
      assert metadata.original_dimensions == {5000, 4000}
      assert is_integer(metadata.resize_duration_ms)
      assert String.contains?(metadata.error, "Failed to resize image")
    end

    test "module functions return correct constants" do
      assert ImagePreflight.max_dimension_px() == 4096
      assert ImagePreflight.resize_timeout_ms() == 100
    end
  end

  describe "telemetry events" do
    test "emits telemetry events for resize operations" do
      # Setup telemetry capture
      test_pid = self()

      :telemetry.attach(
        "test-preflight-basic",
        [:sparkline, :vision, :preflight_resize_attempted],
        fn _name, measurements, metadata, _ ->
          send(test_pid, {:telemetry_event, measurements, metadata})
        end,
        nil
      )

      # Try oversized image
      oversized_png = create_minimal_png(6000, 3000)
      ImagePreflight.normalize_for_vision(oversized_png)

      # Should receive resize attempted event
      assert_receive {:telemetry_event, measurements, metadata}, 1000

      assert measurements.original_width == 6000
      assert measurements.original_height == 3000
      assert metadata.target_dimensions == {4096, 2048}

      :telemetry.detach("test-preflight-basic")
    end
  end

  # Helper to create minimal valid PNG with specified dimensions
  defp create_minimal_png(width, height) do
    # PNG signature + IHDR header with correct dimensions
    <<
      # PNG signature
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      # IHDR chunk length (13 bytes)
      0x00,
      0x00,
      0x00,
      0x0D,
      # IHDR chunk type
      0x49,
      0x48,
      0x44,
      0x52,
      # Width (big-endian 32-bit)
      width::32,
      # Height (big-endian 32-bit)
      height::32,
      # Bit depth, color type, compression, filter, interlace
      0x08,
      0x02,
      0x00,
      0x00,
      0x00,
      # CRC (placeholder - in real PNG this would be calculated)
      0x00,
      0x00,
      0x00,
      0x00
    >>
  end
end
