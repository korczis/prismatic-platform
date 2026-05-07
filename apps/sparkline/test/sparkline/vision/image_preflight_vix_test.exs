defmodule Sparkline.Vision.ImagePreflightVixTest do
  @moduledoc """
  Test actual Vix/libvips image resizing functionality.

  BRAVO SQUAD: Tests for real image resizing with Vix backend.
  """

  use ExUnit.Case, async: true

  alias Sparkline.Vision.ImagePreflight

  require Logger

  describe "Vix backend availability" do
    test "Vix module is loaded and available" do
      assert Code.ensure_loaded?(Vix.Vips.Image)
      Logger.info("✅ Vix module loaded successfully")
    end

    test "can create and manipulate a test image" do
      # Create a simple 100x100 black image for testing
      {:ok, image} = Vix.Vips.Operation.black(100, 100)
      assert %Vix.Vips.Image{} = image
      assert Vix.Vips.Image.width(image) == 100
      assert Vix.Vips.Image.height(image) == 100
      Logger.info("✅ Vix can create and manipulate images")
    end
  end

  describe "actual image resizing with Vix" do
    setup do
      # Create test images of various sizes
      {:ok, small_img} = create_test_image(800, 600)
      {:ok, medium_img} = create_test_image(2000, 1500)
      {:ok, large_img} = create_test_image(6000, 4500)
      {:ok, huge_img} = create_test_image(10_000, 7500)

      %{
        small_image: small_img,
        medium_image: medium_img,
        large_image: large_img,
        huge_image: huge_img
      }
    end

    test "accepts small images without resizing", %{small_image: image_data} do
      result = ImagePreflight.normalize_for_vision(image_data)

      assert {:ok, returned_data, metadata} = result
      assert metadata.status == :accepted
      assert metadata.dimensions == {800, 600}
      refute metadata[:original_dimensions]
      refute metadata.resize_attempted

      Logger.info("✅ Small image accepted without resize")
    end

    test "accepts medium images under threshold", %{medium_image: image_data} do
      result = ImagePreflight.normalize_for_vision(image_data)

      assert {:ok, _returned_data, metadata} = result
      assert metadata.status == :accepted
      assert metadata.dimensions == {2000, 1500}
      refute metadata[:original_dimensions]

      Logger.info("✅ Medium image accepted without resize")
    end

    test "resizes large images exceeding threshold", %{large_image: image_data} do
      result = ImagePreflight.normalize_for_vision(image_data)

      assert {:ok, resized_data, metadata} = result
      assert metadata.status == :resized
      assert metadata.original_dimensions == {6000, 4500}

      # Check that longest edge is now 4096px
      {width, height} = metadata.dimensions
      assert max(width, height) == 4096

      # Verify aspect ratio preserved (within rounding)
      original_ratio = 6000 / 4500
      new_ratio = width / height
      assert abs(original_ratio - new_ratio) < 0.01

      # Verify the resized data is actually smaller
      assert byte_size(resized_data) < byte_size(image_data)

      Logger.info("✅ Large image successfully resized from 6000x4500 to #{width}x#{height}")
    end

    test "resizes huge images with proper dimensions", %{huge_image: image_data} do
      result = ImagePreflight.normalize_for_vision(image_data)

      assert {:ok, resized_data, metadata} = result
      assert metadata.status == :resized
      assert metadata.original_dimensions == {10_000, 7500}

      # Check dimensions
      {width, height} = metadata.dimensions
      assert max(width, height) == 4096
      # Landscape, so width should be max
      assert width == 4096
      # Proportional height
      assert height == round(7500 * (4096 / 10_000))

      # Should have timing info
      assert is_integer(metadata.resize_duration_ms)
      assert metadata.resize_duration_ms > 0
      # Should be under timeout
      assert metadata.resize_duration_ms < 100

      Logger.info("✅ Huge image resized in #{metadata.resize_duration_ms}ms")
    end

    test "respects 100ms timeout for resize operations" do
      # Create an extremely large image that might take longer to process
      {:ok, massive_img} = create_test_image(20_000, 15_000)

      # The resize should still complete or timeout within bounds
      start_time = System.monotonic_time(:millisecond)
      result = ImagePreflight.normalize_for_vision(massive_img)
      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should complete within reasonable bounds (timeout + overhead)
      # 100ms timeout + 50ms overhead allowance
      assert elapsed < 150

      case result do
        {:ok, _, metadata} ->
          assert metadata.resize_duration_ms <= 100
          Logger.info("✅ Massive image resized within timeout: #{metadata.resize_duration_ms}ms")

        {:rejected, :resize_timeout, metadata} ->
          assert metadata.error =~ "timed out"
          Logger.info("✅ Massive image correctly timed out after 100ms")

        other ->
          flunk("Unexpected result: #{inspect(other)}")
      end
    end

    test "handles JPEG format correctly" do
      # Create a JPEG test image
      {:ok, jpeg_data} = create_test_jpeg(5000, 3750)

      result = ImagePreflight.normalize_for_vision(jpeg_data)
      assert {:ok, resized_data, metadata} = result
      assert metadata.status == :resized
      assert metadata.original_dimensions == {5000, 3750}

      # Output should be JPEG
      # JPEG magic bytes
      assert resized_data =~ ~r/^\xFF\xD8/

      Logger.info("✅ JPEG image resized successfully")
    end

    test "handles PNG format correctly" do
      # Create a PNG test image
      {:ok, png_data} = create_test_png(5000, 3750)

      result = ImagePreflight.normalize_for_vision(png_data)
      assert {:ok, resized_data, metadata} = result
      assert metadata.status == :resized

      # Even though input is PNG, output is JPEG for efficiency
      # JPEG magic bytes
      assert resized_data =~ ~r/^\xFF\xD8/

      Logger.info("✅ PNG image resized to JPEG successfully")
    end

    test "gracefully handles corrupt image data" do
      corrupt_data = <<0xFF, 0xD8, 0xFF, 0xE0>> <> :crypto.strong_rand_bytes(1000)

      result = ImagePreflight.normalize_for_vision(corrupt_data)
      assert {:rejected, reason, metadata} = result
      assert reason in [:invalid_format, :resize_failed, :resize_error]
      assert metadata.error =~ ~r/format|resize|processing/i

      Logger.info("✅ Corrupt image properly rejected")
    end
  end

  describe "telemetry events" do
    test "emits resize attempt telemetry" do
      {:ok, large_img} = create_test_image(6000, 4500)

      ref = make_ref()

      handler = fn name, measurements, metadata, config ->
        if config.ref == ref do
          send(self(), {:telemetry, name, measurements, metadata})
        end
      end

      handler_id = "test-resize-attempt-#{System.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:sparkline, :vision, :preflight_resize_attempted],
        handler,
        %{ref: ref}
      )

      ImagePreflight.normalize_for_vision(large_img)

      assert_receive {:telemetry, [:sparkline, :vision, :preflight_resize_attempted],
                      %{original_width: 6000, original_height: 4500},
                      %{target_dimensions: {4096, _}}},
                     1000

      :telemetry.detach(handler_id)
      Logger.info("✅ Telemetry events properly emitted")
    end
  end

  # Helper functions

  defp create_test_image(width, height) do
    # Create a simple gradient image for testing
    {:ok, image} = Vix.Vips.Operation.black(width, height)

    # Convert to JPEG bytes
    case Vix.Vips.Image.write_to_buffer(image, ".jpg[Q=80]") do
      {:ok, data} -> {:ok, data}
      error -> error
    end
  end

  defp create_test_jpeg(width, height) do
    create_test_image(width, height)
  end

  defp create_test_png(width, height) do
    {:ok, image} = Vix.Vips.Operation.black(width, height)

    # Convert to PNG bytes
    case Vix.Vips.Image.write_to_buffer(image, ".png") do
      {:ok, data} -> {:ok, data}
      error -> error
    end
  end
end
