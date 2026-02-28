defmodule Sparkline.Vision.ImagePreflight do
  @moduledoc """
  Image preflight safety boundary for vision analysis pipeline.

  Performs cheap dimension detection and optional auto-resize before vision provider calls.
  Ensures all images are within safe processing limits (≤4096px longest edge) with
  hard timeout protection.

  ## Usage

      iex> image_data = File.read!("large_image.jpg")
      iex> ImagePreflight.normalize_for_vision(image_data)
      {:ok, resized_data, %{status: :resized, original_dimensions: {4878, 3252}}}

      iex> small_image = File.read!("small_image.png")
      iex> ImagePreflight.normalize_for_vision(small_image)
      {:ok, small_image, %{status: :accepted, dimensions: {800, 600}}}

      iex> invalid_image = <<0, 1, 2>>
      iex> ImagePreflight.normalize_for_vision(invalid_image)
      {:rejected, :invalid_format, %{error: "Could not detect image format"}}

  ## Safety Guarantees

  - Hard timeout of 100ms for resize operations
  - Explicit rejection on resize failure (no fallback to text-only)
  - Minimal dependencies (lightweight header parsing)
  - Production-safe error handling

  ## Integration

  This module integrates with the existing vision pipeline:

  1. Call `normalize_for_vision/1` before `VisionAnalyzer.analyze/2`
  2. On `{:ok, image, meta}` → proceed with vision analysis
  3. On `{:rejected, reason, meta}` → REJECT ENTIRE REQUEST (no fallback)
  """

  require Logger

  alias Sparkline.Vision.Limits

  # Hard limits for preflight checks
  @max_dimension_px 4096
  # Resize to exactly this size for longest edge
  @target_dimension_px 4096
  @resize_timeout_ms 100

  @doc """
  Normalize image for vision analysis with preflight safety checks.

  Performs fast dimension detection and optional resize to ensure image
  is within safe limits for vision providers.

  ## Parameters
    - `image_data` - Binary image data (PNG, JPEG, WebP supported)
    - `opts` - Options (currently unused, for future expansion)

  ## Returns
    - `{:ok, normalized_image, metadata}` - Image is ready for vision analysis
    - `{:rejected, reason, metadata}` - Image rejected, skip vision analysis

  ## Metadata Keys
    - `:status` - :accepted | :resized | :rejected
    - `:dimensions` - {width, height} of final image
    - `:original_dimensions` - {width, height} before processing (if resized)
    - `:resize_duration_ms` - Time taken for resize operation (if applicable)
    - `:rejection_reason` - Detailed reason for rejection
    - `:error` - Error message for UI display
  """
  @spec normalize_for_vision(binary(), keyword()) ::
          {:ok, binary(), map()} | {:rejected, atom(), map()}
  def normalize_for_vision(image_data, opts \\ [])

  def normalize_for_vision(image_data, _opts) when is_binary(image_data) do
    # ALPHA SQUAD: Ultimate safety wrapper
    try do
      # Check for empty binary or obviously invalid data
      if byte_size(image_data) == 0 do
        metadata = %{
          status: :rejected,
          rejection_reason: :invalid_input,
          error: "Empty image data provided",
          resize_attempted: false
        }

        {:rejected, :invalid_input, metadata}
      else
        Logger.debug("Image preflight: checking #{byte_size(image_data)} bytes")

        with {:ok, dimensions} <- detect_dimensions_fast(image_data),
             {:ok, {final_data, metadata}} <- check_dimensions_and_resize(image_data, dimensions) do
          {:ok, final_data, metadata}
        else
          {:error, {reason, metadata}} ->
            # Resize failed with metadata
            Logger.debug("Image preflight rejected: #{reason}")
            {:rejected, reason, metadata}

          {:error, reason} ->
            metadata = %{
              status: :rejected,
              rejection_reason: reason,
              error: format_rejection_reason(reason),
              resize_attempted: false
            }

            Logger.debug("Image preflight rejected: #{reason}")
            {:rejected, reason, metadata}

          # Catch any unexpected patterns from with clause
          other ->
            Logger.warning("Image preflight unexpected pattern: #{inspect(other)}")

            metadata = %{
              status: :rejected,
              rejection_reason: :unexpected_error,
              error: "Image analysis failed unexpectedly",
              resize_attempted: false,
              debug_info: inspect(other)
            }

            {:rejected, :unexpected_error, metadata}
        end
      end
    rescue
      error ->
        Logger.error("Image preflight crashed: #{inspect(error)}")

        metadata = %{
          status: :rejected,
          rejection_reason: :preflight_crash,
          error: "Image processing failed",
          resize_attempted: false,
          crash_info: inspect(error)
        }

        {:rejected, :preflight_crash, metadata}
    end
  end

  def normalize_for_vision(_, _) do
    {:rejected, :invalid_input,
     %{
       status: :rejected,
       rejection_reason: :invalid_input,
       error: "Invalid image data provided"
     }}
  end

  # Fast dimension detection using lightweight header parsing
  defp detect_dimensions_fast(image_data) do
    # Try to detect dimensions, but be strict about formats
    case detect_specific_format_dimensions(image_data) do
      {:ok, dimensions} -> {:ok, dimensions}
      {:error, _reason} -> {:error, :invalid_format}
    end
  end

  # Detect dimensions for specific known formats only
  defp detect_specific_format_dimensions(
         <<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A, _::binary>> = data
       ) do
    # PNG format - delegate to existing logic
    Limits.detect_dimensions(data)
  end

  defp detect_specific_format_dimensions(<<0xFF, 0xD8, _::binary>> = data) do
    # JPEG format - delegate to existing logic
    Limits.detect_dimensions(data)
  end

  defp detect_specific_format_dimensions(<<"RIFF", _size::32-little, "WEBP", _::binary>> = data) do
    # WebP format - delegate to existing logic
    Limits.detect_dimensions(data)
  end

  defp detect_specific_format_dimensions(_) do
    # Unknown format - reject rather than using conservative estimate
    {:error, :invalid_format}
  end

  # Check dimensions and resize if necessary
  defp check_dimensions_and_resize(image_data, {width, height}) do
    max_dimension = max(width, height)

    cond do
      max_dimension <= @max_dimension_px ->
        # Image is within limits, accept as-is
        metadata = %{
          status: :accepted,
          dimensions: {width, height},
          resize_attempted: false
        }

        Logger.debug("Image preflight: accepted #{width}x#{height}")
        {:ok, {image_data, metadata}}

      max_dimension > @max_dimension_px ->
        # Image exceeds limits, attempt resize
        Logger.info("Image preflight: resizing from #{width}x#{height}")

        case attempt_resize_with_timeout(image_data, {width, height}) do
          {:ok, {resized_data, metadata}} ->
            {:ok, {resized_data, metadata}}

          {:error, {reason, metadata}} ->
            # Resize failed, reject the image entirely but preserve metadata
            {:error, {reason, metadata}}

          {:error, reason} ->
            # Fallback for simple error format
            {:error, reason}
        end
    end
  end

  # Attempt resize with hard timeout
  defp attempt_resize_with_timeout(image_data, {width, height}) do
    start_time = System.monotonic_time(:millisecond)

    # Calculate target dimensions (longest edge = 4096px)
    target_dimensions = calculate_target_dimensions({width, height})

    # Emit telemetry for resize attempt
    :telemetry.execute(
      [:sparkline, :vision, :preflight_resize_attempted],
      %{original_width: width, original_height: height},
      %{target_dimensions: target_dimensions}
    )

    # Store task reference for cleanup
    resize_task =
      Task.async(fn ->
        resize_image_safe(image_data, target_dimensions)
      end)

    try do
      case Task.await(resize_task, @resize_timeout_ms) do
        {:ok, resized_data} ->
          duration_ms = System.monotonic_time(:millisecond) - start_time

          metadata = %{
            status: :resized,
            dimensions: target_dimensions,
            original_dimensions: {width, height},
            resize_duration_ms: duration_ms,
            resize_attempted: true
          }

          Logger.info(
            "Image preflight: resized to #{elem(target_dimensions, 0)}x#{elem(target_dimensions, 1)} in #{duration_ms}ms"
          )

          {:ok, {resized_data, metadata}}

        {:error, reason} ->
          duration_ms = System.monotonic_time(:millisecond) - start_time

          # Emit telemetry for resize failure
          :telemetry.execute(
            [:sparkline, :vision, :preflight_resize_failed],
            %{duration_ms: duration_ms},
            %{reason: reason, original_dimensions: {width, height}}
          )

          metadata = %{
            status: :rejected,
            rejection_reason: :resize_failed,
            error: "Failed to resize image: #{reason}",
            resize_attempted: true,
            resize_duration_ms: duration_ms,
            original_dimensions: {width, height}
          }

          Logger.warning("Image preflight: resize failed after #{duration_ms}ms: #{reason}")
          {:error, {:resize_failed, metadata}}
      end
    catch
      :exit, {:timeout, _} ->
        # Brutally kill the resize task to prevent resource leak
        Task.shutdown(resize_task, :brutal_kill)

        duration_ms = System.monotonic_time(:millisecond) - start_time

        # Emit telemetry for timeout
        :telemetry.execute(
          [:sparkline, :vision, :preflight_resize_timeout],
          %{duration_ms: duration_ms},
          %{original_dimensions: {width, height}}
        )

        metadata = %{
          status: :rejected,
          rejection_reason: :resize_timeout,
          error: "Image resize timed out after #{@resize_timeout_ms}ms",
          resize_attempted: true,
          resize_duration_ms: duration_ms,
          original_dimensions: {width, height}
        }

        Logger.warning("Image preflight: resize timeout after #{duration_ms}ms")
        {:error, {:resize_timeout, metadata}}

      kind, reason ->
        # Brutally kill the resize task to prevent resource leak on any error
        Task.shutdown(resize_task, :brutal_kill)

        duration_ms = System.monotonic_time(:millisecond) - start_time

        metadata = %{
          status: :rejected,
          rejection_reason: :resize_error,
          error: "Image resize error: #{inspect(reason)}",
          resize_attempted: true,
          resize_duration_ms: duration_ms,
          original_dimensions: {width, height}
        }

        Logger.error(
          "Image preflight: resize error after #{duration_ms}ms - #{kind}: #{inspect(reason)}"
        )

        {:error, {:resize_error, metadata}}
    end
  end

  # Calculate target dimensions preserving aspect ratio
  defp calculate_target_dimensions({width, height}) do
    # Scale so longest edge becomes exactly @target_dimension_px
    scale = @target_dimension_px / max(width, height)

    new_width = round(width * scale)
    new_height = round(height * scale)

    # Ensure we don't accidentally exceed due to rounding
    if max(new_width, new_height) > @target_dimension_px do
      if new_width > new_height do
        {@target_dimension_px, round(height * (@target_dimension_px / width))}
      else
        {round(width * (@target_dimension_px / height)), @target_dimension_px}
      end
    else
      {new_width, new_height}
    end
  end

  # Safe image resize implementation with fallback
  defp resize_image_safe(image_data, {target_width, target_height}) do
    # Try to use Vix (libvips) if available, fallback to reject
    try do
      # Check if Vix is available
      if Code.ensure_loaded?(Vix.Vips.Image) do
        resize_with_vix(image_data, target_width, target_height)
      else
        # Vix not available, reject for now
        # In production, could integrate with other libraries
        {:error, "Image processing library not available"}
      end
    rescue
      error ->
        Logger.warning("Image resize failed: #{inspect(error)}")
        {:error, "Resize operation failed"}
    end
  end

  # Resize using Vix (libvips) - handle optional dependency
  if Code.ensure_loaded?(Vix.Vips.Image) do
    defp resize_with_vix(image_data, target_width, target_height) do
      try do
        with {:ok, image} <- Vix.Vips.Image.new_from_buffer(image_data),
             width when is_integer(width) <- Vix.Vips.Image.width(image),
             height when is_integer(height) <- Vix.Vips.Image.height(image),
             scale <- target_width / width,
             {:ok, resized} <- Vix.Vips.Operation.resize(image, scale),
             {:ok, output_data} <- Vix.Vips.Image.write_to_buffer(resized, ".jpg[Q=85]") do
          Logger.debug(
            "Successfully resized from #{width}x#{height} to #{target_width}x#{target_height} using Vix"
          )

          {:ok, output_data}
        else
          error ->
            Logger.warning("Vix resize failed: #{inspect(error)}")
            {:error, "Vix resize failed: #{inspect(error)}"}
        end
      rescue
        error ->
          Logger.warning("Vix resize error: #{inspect(error)}")
          {:error, "Vix operation failed"}
      end
    end
  else
    defp resize_with_vix(_image_data, _target_width, _target_height) do
      {:error, "Vix library not available for image resizing"}
    end
  end

  # Format rejection reasons for user-friendly display
  defp format_rejection_reason(:invalid_format) do
    "Could not detect image format. Please use PNG, JPEG, or WebP."
  end

  defp format_rejection_reason(:resize_failed) do
    "Image too large and resize failed. Please manually resize to #{@max_dimension_px}px or smaller."
  end

  defp format_rejection_reason(:resize_timeout) do
    "Image resize timed out (#{@resize_timeout_ms}ms limit). Please use a smaller image."
  end

  defp format_rejection_reason(:resize_error) do
    "Image processing error occurred. Please try a different image."
  end

  defp format_rejection_reason(:invalid_input) do
    "Invalid image data provided."
  end

  defp format_rejection_reason(reason) when is_atom(reason) do
    "Image preflight failed: #{reason}"
  end

  defp format_rejection_reason(reason) do
    "Image preflight failed: #{inspect(reason)}"
  end

  @doc """
  Get the maximum allowed dimension in pixels.
  """
  @spec max_dimension_px() :: integer()
  def max_dimension_px, do: @max_dimension_px

  @doc """
  Get the resize timeout in milliseconds.
  """
  @spec resize_timeout_ms() :: integer()
  def resize_timeout_ms, do: @resize_timeout_ms
end
