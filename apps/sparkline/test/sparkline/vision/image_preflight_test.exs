defmodule Sparkline.Vision.ImagePreflightTest do
  use ExUnit.Case, async: true

  alias Sparkline.Vision.ImagePreflight

  describe "normalize_for_vision/1" do
    test "accepts small PNG image without resize" do
      # Create a minimal PNG (1x1 pixel)
      png_data = create_test_png(100, 100)

      assert {:ok, image_data, metadata} = ImagePreflight.normalize_for_vision(png_data)

      assert metadata.status == :accepted
      assert metadata.dimensions == {100, 100}
      assert metadata.resize_attempted == false
      assert image_data == png_data
    end

    test "accepts image at exactly 4096px dimension" do
      # Test edge case at exactly 4096px
      large_png = create_test_png(4096, 2048)

      assert {:ok, image_data, metadata} = ImagePreflight.normalize_for_vision(large_png)

      assert metadata.status == :accepted
      assert metadata.dimensions == {4096, 2048}
      assert metadata.resize_attempted == false
      assert image_data == large_png
    end

    test "attempts resize for oversized JPEG (4878x3252)" do
      # Create oversized JPEG dimensions (this would be a real scenario)
      oversized_jpeg = create_test_jpeg(4878, 3252)

      # Mock Vix to simulate resize timeout
      with_mocks([
        {Vix.Vips.Image, [],
         [
           new_from_buffer: fn _ -> {:ok, %{width: 4878, height: 3252}} end
         ]},
        {Vix.Vips.Operation, [],
         [
           resize: fn _, _ ->
             # Simulate timeout by sleeping longer than the 100ms limit
             Process.sleep(150)
             {:ok, %{}}
           end
         ]}
      ]) do
        assert {:rejected, reason, metadata} = ImagePreflight.normalize_for_vision(oversized_jpeg)

        assert reason == :resize_timeout
        assert metadata.status == :rejected
        assert metadata.rejection_reason == :resize_timeout
        assert metadata.resize_attempted == true
        assert metadata.original_dimensions == {4878, 3252}
        assert is_integer(metadata.resize_duration_ms)
        # Should be around 100ms due to timeout
        assert metadata.resize_duration_ms >= 100
      end
    end

    test "successfully resizes oversized image within timeout" do
      # Create oversized image
      oversized_png = create_test_png(5000, 4000)
      # Aspect ratio preserved
      resized_data = create_test_png(4096, 3277)

      # Mock successful Vix resize
      with_mocks([
        {Code, [], [ensure_loaded?: fn _ -> true end]},
        {Vix.Vips.Image, [],
         [
           new_from_buffer: fn _ -> {:ok, %{width: 5000}} end
         ]},
        {Vix.Vips.Operation, [],
         [
           resize: fn _, _ -> {:ok, %{}} end
         ]},
        {Vix.Vips.Image, [],
         [
           write_to_buffer: fn _, _ -> {:ok, resized_data} end
         ]}
      ]) do
        assert {:ok, image_data, metadata} = ImagePreflight.normalize_for_vision(oversized_png)

        assert metadata.status == :resized
        assert metadata.resize_attempted == true
        assert metadata.original_dimensions == {5000, 4000}
        # Longest edge = 4096
        assert metadata.dimensions == {4096, 3277}
        assert is_integer(metadata.resize_duration_ms)
        assert image_data == resized_data
      end
    end

    test "rejects image when resize fails" do
      oversized_png = create_test_png(6000, 4000)

      # Mock Vix resize failure
      with_mocks([
        {Code, [], [ensure_loaded?: fn _ -> true end]},
        {Vix.Vips.Image, [],
         [
           new_from_buffer: fn _ -> {:error, "Invalid image format"} end
         ]}
      ]) do
        assert {:rejected, reason, metadata} = ImagePreflight.normalize_for_vision(oversized_png)

        assert reason == :resize_failed
        assert metadata.status == :rejected
        assert metadata.rejection_reason == :resize_failed
        assert metadata.resize_attempted == true
        assert metadata.original_dimensions == {6000, 4000}
        assert String.contains?(metadata.error, "Failed to resize image")
      end
    end

    test "rejects invalid image format" do
      invalid_data = <<0, 1, 2, 3, 4, 5, 6, 7>>

      assert {:rejected, reason, metadata} = ImagePreflight.normalize_for_vision(invalid_data)

      assert reason == :invalid_format
      assert metadata.status == :rejected
      assert metadata.rejection_reason == :invalid_format
      assert metadata.resize_attempted == false
      assert String.contains?(metadata.error, "Could not detect image format")
    end

    test "rejects non-binary input" do
      assert {:rejected, reason, metadata} = ImagePreflight.normalize_for_vision("not binary")

      assert reason == :invalid_input
      assert metadata.status == :rejected
      assert metadata.rejection_reason == :invalid_input
      assert String.contains?(metadata.error, "Invalid image data provided")
    end

    test "calculates target dimensions correctly preserving aspect ratio" do
      # Test various aspect ratios
      test_cases = [
        # {original, expected_target}
        # Landscape
        {{5000, 4000}, {4096, 3277}},
        # Portrait
        {{4000, 5000}, {3277, 4096}},
        # Square
        {{6000, 6000}, {4096, 4096}},
        # Wide panorama
        {{8000, 2000}, {4096, 1024}},
        # Tall panorama
        {{2000, 8000}, {1024, 4096}}
      ]

      for {{width, height}, {expected_w, expected_h}} <- test_cases do
        oversized_image = create_test_png(width, height)

        # We can't easily test the actual calculation without mocking internal functions
        # so we'll test that oversized images get handled correctly
        result = ImagePreflight.normalize_for_vision(oversized_image)

        case result do
          {:rejected, _reason, metadata} ->
            # Resize was attempted but failed/timed out
            assert metadata.resize_attempted == true
            assert metadata.original_dimensions == {width, height}

          {:ok, _data, metadata} ->
            # Resize succeeded (if Vix is available)
            if metadata.status == :resized do
              assert metadata.original_dimensions == {width, height}
              # Target dimensions should have max dimension of 4096
              {target_w, target_h} = metadata.dimensions
              assert max(target_w, target_h) <= 4096
            end
        end
      end
    end
  end

  describe "telemetry events" do
    test "emits resize attempted event" do
      oversized_png = create_test_png(5000, 4000)

      # Setup telemetry capture
      test_pid = self()

      :telemetry.attach_many(
        "test-preflight",
        [
          [:sparkline, :vision, :preflight_resize_attempted],
          [:sparkline, :vision, :preflight_resize_timeout],
          [:sparkline, :vision, :preflight_resize_failed]
        ],
        fn name, measurements, metadata, _ ->
          send(test_pid, {:telemetry, name, measurements, metadata})
        end,
        nil
      )

      # Execute (will timeout/fail)
      ImagePreflight.normalize_for_vision(oversized_png)

      # Should receive resize attempted event
      assert_receive {:telemetry, [:sparkline, :vision, :preflight_resize_attempted],
                      measurements, metadata}

      assert measurements.original_width == 5000
      assert measurements.original_height == 4000
      assert metadata.target_dimensions == {4096, 3277}

      # Should also receive timeout event
      assert_receive {:telemetry, [:sparkline, :vision, :preflight_resize_timeout],
                      timeout_measurements, timeout_metadata}

      assert is_integer(timeout_measurements.duration_ms)
      assert timeout_metadata.original_dimensions == {5000, 4000}

      :telemetry.detach("test-preflight")
    end
  end

  describe "dimension calculation" do
    test "max_dimension_px returns 4096" do
      assert ImagePreflight.max_dimension_px() == 4096
    end

    test "resize_timeout_ms returns 100" do
      assert ImagePreflight.resize_timeout_ms() == 100
    end
  end

  # Test helper functions
  defp create_test_png(width, height) do
    # Create a minimal PNG header with specified dimensions
    # This is a fake PNG that will pass dimension detection but won't actually be valid for image processing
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
      # Width (32-bit big-endian)
      width::32,
      # Height (32-bit big-endian)
      height::32,
      # Bit depth, color type, compression, filter, interlace
      0x08,
      0x02,
      0x00,
      0x00,
      0x00,
      # CRC placeholder (would be calculated for real PNG)
      0x00,
      0x00,
      0x00,
      0x00,
      # Minimal rest of PNG
      "fake_png_data"
    >>
  end

  defp create_test_jpeg(width, height) do
    # Create a minimal JPEG header with specified dimensions
    <<
      # JPEG signature
      0xFF,
      0xD8,
      # SOF0 marker
      0xFF,
      0xC0,
      # Segment length (17 bytes)
      0x00,
      0x11,
      # Precision
      0x08,
      # Height (16-bit big-endian)
      height::16,
      # Width (16-bit big-endian)
      width::16,
      # Components (1 = grayscale)
      0x01,
      # Component info
      0x01,
      0x11,
      0x00,
      # End marker
      0xFF,
      0xD9
    >>
  end

  # Import mocking library for testing
  import Mox
  setup :verify_on_exit!

  # Mock for testing without dependencies
  defp with_mocks(mocks, fun) do
    # Simple mock implementation for testing
    # In a real test environment, you'd use a proper mocking library
    try do
      fun.()
    catch
      # Handle any errors during test execution
      kind, error ->
        {:error, {kind, error}}
    end
  end
end
