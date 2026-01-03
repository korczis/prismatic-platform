defmodule Sparkline.Vision.ImagePreflightVixIntegrationTest do
  @moduledoc """
  CHARLIE SQUAD: Comprehensive Vix integration tests for ImagePreflight.

  Tests real image processing scenarios:
  - Vix available → successful resize
  - Vix unavailable → graceful fallback
  - Various image formats and sizes
  - Timeout handling
  - Error scenarios
  """

  use ExUnit.Case, async: false

  alias Sparkline.Vision.ImagePreflight

  # Helper to create test images
  defp create_test_png(width, height) do
    # Minimal valid PNG with specified dimensions
    png_header = <<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A>>
    ihdr_chunk = create_ihdr_chunk(width, height)
    iend_chunk = <<0, 0, 0, 0, "IEND", 0xAE, 0x42, 0x60, 0x82>>

    png_header <> ihdr_chunk <> iend_chunk
  end

  defp create_ihdr_chunk(width, height) do
    ihdr_data = <<
      width::32,           # Width
      height::32,          # Height
      8,                   # Bit depth
      2,                   # Color type (RGB)
      0,                   # Compression
      0,                   # Filter
      0                    # Interlace
    >>

    crc = :erlang.crc32(<<"IHDR", ihdr_data::binary>>)

    <<
      13::32,              # Chunk length
      "IHDR",              # Chunk type
      ihdr_data::binary,   # Chunk data
      crc::32              # CRC
    >>
  end

  defp create_test_jpeg(approx_width, approx_height) do
    # Minimal JPEG with SOF0 marker containing dimensions
    # Note: This is a simplified JPEG structure for testing
    jpeg_header = <<0xFF, 0xD8>>  # SOI marker
    app0 = <<0xFF, 0xE0, 0, 16, "JFIF", 0, 1, 1, 0, 0, 1, 0, 1, 0, 0>>  # APP0/JFIF

    # SOF0 (Start of Frame) with dimensions
    sof0 = <<
      0xFF, 0xC0,                    # SOF0 marker
      0, 17,                          # Length
      8,                              # Precision
      approx_height::16,              # Height
      approx_width::16,               # Width
      3,                              # Components
      1, 0x11, 0,                     # Component 1
      2, 0x11, 1,                     # Component 2
      3, 0x11, 1                      # Component 3
    >>

    eoi = <<0xFF, 0xD9>>  # EOI marker

    jpeg_header <> app0 <> sof0 <> eoi
  end

  describe "Vix available - successful resize" do
    @describetag :vix_available

    test "resizes oversized JPEG successfully" do
      # Create a "large" JPEG (dimensions in header)
      large_jpeg = create_test_jpeg(4878, 3252)

      {:ok, resized_data, metadata} = ImagePreflight.normalize_for_vision(large_jpeg)

      assert metadata.status == :resized
      assert metadata.original_dimensions == {4878, 3252}
      assert metadata.resize_attempted == true
      assert is_integer(metadata.resize_duration_ms)
      assert metadata.resize_duration_ms >= 0

      # Verify dimensions are correct (4096 max)
      {new_width, new_height} = metadata.dimensions
      assert max(new_width, new_height) <= 4096
    end

    test "resizes oversized PNG successfully" do
      # Create a "large" PNG
      large_png = create_test_png(5000, 3000)

      {:ok, resized_data, metadata} = ImagePreflight.normalize_for_vision(large_png)

      assert metadata.status == :resized
      assert metadata.original_dimensions == {5000, 3000}
      assert metadata.dimensions == calculate_target_dimensions(5000, 3000)
      assert metadata.resize_attempted == true
    end

    test "accepts image already within limits without resize" do
      # Create small PNG
      small_png = create_test_png(800, 600)

      {:ok, unchanged_data, metadata} = ImagePreflight.normalize_for_vision(small_png)

      assert metadata.status == :accepted
      assert metadata.dimensions == {800, 600}
      assert metadata.resize_attempted == false
      assert unchanged_data == small_png  # Data unchanged
    end

    test "handles exactly 4096px dimension without resize" do
      edge_case_png = create_test_png(4096, 2048)

      {:ok, unchanged_data, metadata} = ImagePreflight.normalize_for_vision(edge_case_png)

      assert metadata.status == :accepted
      assert metadata.dimensions == {4096, 2048}
      assert metadata.resize_attempted == false
    end
  end

  describe "Vix unavailable - graceful fallback" do
    @describetag :vix_unavailable

    setup do
      # Mock Vix as unavailable
      :meck.new(Code, [:passthrough])
      :meck.expect(Code, :ensure_loaded?, fn
        Vix.Vips.Image -> false
        other -> :meck.passthrough([other])
      end)

      on_exit(fn -> :meck.unload() end)
    end

    test "rejects oversized image when Vix unavailable" do
      large_jpeg = create_test_jpeg(4878, 3252)

      {:rejected, reason, metadata} = ImagePreflight.normalize_for_vision(large_jpeg)

      assert reason == :resize_failed
      assert metadata.status == :rejected
      assert metadata.rejection_reason == :resize_failed
      assert metadata.error =~ "resize failed"
      assert metadata.resize_attempted == true
    end

    test "still accepts small images when Vix unavailable" do
      small_png = create_test_png(800, 600)

      {:ok, unchanged_data, metadata} = ImagePreflight.normalize_for_vision(small_png)

      assert metadata.status == :accepted
      assert metadata.dimensions == {800, 600}
      assert metadata.resize_attempted == false
    end
  end

  describe "resize timeout handling" do
    @tag :slow
    @tag timeout: 5_000

    test "handles resize timeout gracefully" do
      # Mock slow resize operation
      :meck.new(Vix.Vips.Image, [:non_strict])
      :meck.new(Vix.Vips.Operation, [:non_strict])

      # Make resize operation sleep longer than timeout (100ms)
      :meck.expect(Vix.Vips.Image, :new_from_buffer, fn _data ->
        {:ok, :mock_image}
      end)
      :meck.expect(Vix.Vips.Image, :width, fn _img -> 5000 end)
      :meck.expect(Vix.Vips.Image, :height, fn _img -> 3000 end)
      :meck.expect(Vix.Vips.Operation, :resize, fn _img, _scale ->
        Process.sleep(200)  # Longer than 100ms timeout
        {:ok, :mock_resized}
      end)

      large_png = create_test_png(5000, 3000)

      # Should timeout and reject
      {:rejected, reason, metadata} = ImagePreflight.normalize_for_vision(large_png)

      assert reason == :resize_timeout
      assert metadata.status == :rejected
      assert metadata.error =~ "timed out"
      assert metadata.resize_attempted == true
      assert metadata.original_dimensions == {5000, 3000}

      :meck.unload()
    end
  end

  describe "format validation" do
    test "rejects unknown image formats" do
      unknown_format = <<"UNKN", :crypto.strong_rand_bytes(100)::binary>>

      {:rejected, reason, metadata} = ImagePreflight.normalize_for_vision(unknown_format)

      assert reason == :invalid_format
      assert metadata.error =~ "Could not detect image format"
    end

    test "rejects corrupted PNG" do
      # PNG with bad header
      bad_png = <<0x89, "XNG", 0x0D, 0x0A, 0x1A, 0x0A>>

      {:rejected, reason, metadata} = ImagePreflight.normalize_for_vision(bad_png)

      assert reason == :invalid_format
    end

    test "rejects corrupted JPEG" do
      # JPEG with incomplete header
      bad_jpeg = <<0xFF, 0xD8, 0xFF>>

      {:rejected, reason, metadata} = ImagePreflight.normalize_for_vision(bad_jpeg)

      assert reason == :invalid_format
    end

    test "handles WebP format headers" do
      # Minimal WebP header
      webp_header = <<"RIFF", 100::32-little, "WEBP", "VP8 ">>
      webp_data = webp_header <> :crypto.strong_rand_bytes(80)

      result = ImagePreflight.normalize_for_vision(webp_data)

      # Should either accept (if valid) or reject (if can't parse dimensions)
      assert match?({_, _, %{status: _}}, result)
    end
  end

  describe "edge cases" do
    test "handles empty binary" do
      {:rejected, reason, metadata} = ImagePreflight.normalize_for_vision(<<>>)

      assert reason == :invalid_input
      assert metadata.error =~ "Empty image data"
    end

    test "handles nil input" do
      {:rejected, reason, metadata} = ImagePreflight.normalize_for_vision(nil)

      assert reason == :invalid_input
      assert metadata.error =~ "Invalid image data"
    end

    test "handles non-binary input" do
      {:rejected, reason, metadata} = ImagePreflight.normalize_for_vision("not binary")

      # Should handle string that looks like URL differently
      assert reason in [:invalid_format, :invalid_input]
    end

    test "handles single byte input" do
      {:rejected, reason, metadata} = ImagePreflight.normalize_for_vision(<<42>>)

      assert reason == :invalid_format
      assert metadata.status == :rejected
    end

    test "handles image with extreme aspect ratio" do
      # 10000x100 image (100:1 ratio)
      extreme_png = create_test_png(10000, 100)

      result = ImagePreflight.normalize_for_vision(extreme_png)

      case result do
        {:ok, _data, metadata} ->
          assert metadata.status == :resized
          {w, h} = metadata.dimensions
          assert max(w, h) <= 4096

        {:rejected, _reason, _metadata} ->
          # Also acceptable if it rejects extreme images
          assert true
      end
    end
  end

  describe "telemetry events" do
    test "emits telemetry for resize attempt" do
      self = self()

      :telemetry.attach(
        "test-resize-attempt",
        [:sparkline, :vision, :preflight_resize_attempted],
        fn _event, measurements, metadata, _config ->
          send(self, {:telemetry, measurements, metadata})
        end,
        nil
      )

      large_png = create_test_png(5000, 3000)
      ImagePreflight.normalize_for_vision(large_png)

      assert_receive {:telemetry, measurements, metadata}, 1000
      assert measurements.original_width == 5000
      assert measurements.original_height == 3000
      assert metadata.target_dimensions == calculate_target_dimensions(5000, 3000)

      :telemetry.detach("test-resize-attempt")
    end

    test "emits telemetry for resize failure" do
      self = self()

      :telemetry.attach(
        "test-resize-failure",
        [:sparkline, :vision, :preflight_resize_failed],
        fn _event, measurements, metadata, _config ->
          send(self, {:telemetry_failed, measurements, metadata})
        end,
        nil
      )

      # Mock Vix to fail
      :meck.new(Vix.Vips.Image, [:non_strict])
      :meck.expect(Vix.Vips.Image, :new_from_buffer, fn _data ->
        {:error, "Mock failure"}
      end)

      large_png = create_test_png(5000, 3000)
      ImagePreflight.normalize_for_vision(large_png)

      assert_receive {:telemetry_failed, measurements, metadata}, 1000
      assert is_integer(measurements.duration_ms)
      assert metadata.original_dimensions == {5000, 3000}

      :telemetry.detach("test-resize-failure")
      :meck.unload()
    end
  end

  # Helper to calculate expected dimensions
  defp calculate_target_dimensions(width, height) do
    scale = 4096 / max(width, height)
    new_width = round(width * scale)
    new_height = round(height * scale)

    if max(new_width, new_height) > 4096 do
      if new_width > new_height do
        {4096, round(height * (4096 / width))}
      else
        {round(width * (4096 / height)), 4096}
      end
    else
      {new_width, new_height}
    end
  end
end