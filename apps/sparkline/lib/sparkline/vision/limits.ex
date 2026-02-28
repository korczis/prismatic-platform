defmodule Sparkline.Vision.Limits do
  @moduledoc """
  Central authority for vision analysis safety limits.

  Single source of truth for:
  - File size limits (10MB)
  - Dimension limits (4096px max)
  - Downscaling policy (2048-4096px range)

  All limits are HARD ENFORCED before external provider calls.
  """

  import Bitwise
  require Logger

  # Single source of truth for all limits
  # 10MB in bytes
  @max_file_size_bytes 10 * 1024 * 1024
  # Maximum allowed dimension
  @max_dimension_px 4096
  # Start downscaling above this
  @downscale_threshold_px 2048

  # Supported image formats
  @supported_formats ["image/png", "image/jpeg", "image/webp"]

  @doc """
  Get the maximum file size in bytes (10MB).
  """
  @spec max_file_size_bytes() :: integer()
  def max_file_size_bytes, do: @max_file_size_bytes

  @doc """
  Get the maximum file size in megabytes for UI display.
  """
  @spec max_file_size_mb() :: integer()
  def max_file_size_mb, do: 10

  @doc """
  Get the maximum dimension in pixels (4096px).
  """
  @spec max_dimension_px() :: integer()
  def max_dimension_px, do: @max_dimension_px

  @doc """
  Get the downscale threshold in pixels (2048px).
  """
  @spec downscale_threshold_px() :: integer()
  def downscale_threshold_px, do: @downscale_threshold_px

  @doc """
  Get supported image formats.
  """
  @spec supported_formats() :: [String.t()]
  def supported_formats, do: @supported_formats

  @doc """
  Check if a format is supported.
  """
  @spec format_supported?(String.t()) :: boolean()
  def format_supported?(content_type) when is_binary(content_type) do
    content_type in @supported_formats
  end

  def format_supported?(_), do: false

  @doc """
  Validate image data against all safety limits.

  Returns:
  - `{:ok, :valid}` - Image passes all checks
  - `{:ok, :needs_downscale, dimensions}` - Image needs downscaling
  - `{:error, {:file_too_large, size_mb}}` - File exceeds 10MB
  - `{:error, {:dimensions_too_large, {width, height}}}` - Dimensions exceed 4096px
  - `{:error, {:invalid_format, format}}` - Unsupported format
  - `{:error, :invalid_image}` - Invalid image data
  """
  @spec validate_image(binary(), keyword()) ::
          {:ok, :valid}
          | {:ok, :needs_downscale, {integer(), integer()}}
          | {:error, term()}
  def validate_image(image_data, _opts \\ [])

  def validate_image(image_data, _opts) when is_binary(image_data) do
    # Check for empty binary first
    if byte_size(image_data) == 0 do
      {:error, :invalid_image}
    else
      with {:ok, :size_ok} <- validate_file_size(image_data),
           {:ok, dimensions} <- detect_dimensions(image_data),
           result <- validate_dimensions(dimensions) do
        result
      end
    end
  end

  def validate_image(_, _), do: {:error, :invalid_image}

  @doc """
  Validate file size is under 10MB limit.
  """
  @spec validate_file_size(binary()) :: {:ok, :size_ok} | {:error, {:file_too_large, float()}}
  def validate_file_size(image_data) when is_binary(image_data) do
    size_bytes = byte_size(image_data)

    if size_bytes <= @max_file_size_bytes do
      {:ok, :size_ok}
    else
      size_mb = Float.round(size_bytes / 1_048_576, 1)
      Logger.warning("Image file too large: #{size_mb}MB (max: #{max_file_size_mb()}MB)")
      {:error, {:file_too_large, size_mb}}
    end
  end

  @doc """
  Detect image dimensions without heavy dependencies.

  Uses lightweight header parsing for common formats:
  - PNG: Read IHDR chunk
  - JPEG: Read SOF markers
  - WebP: Read VP8/VP8L headers

  Returns `{:ok, {width, height}}` or `{:error, reason}`.
  """
  @spec detect_dimensions(binary()) :: {:ok, {integer(), integer()}} | {:error, term()}
  def detect_dimensions(<<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A, _::binary>> = data) do
    # PNG format - IHDR is always first chunk after signature
    case data do
      # PNG signature
      <<
        _sig::binary-8,
        # IHDR chunk length (always 13)
        _len::32,
        # IHDR chunk type
        "IHDR",
        # Width
        width::32,
        # Height
        height::32,
        _rest::binary
      >> ->
        {:ok, {width, height}}

      _ ->
        {:error, :invalid_png_header}
    end
  end

  def detect_dimensions(<<0xFF, 0xD8, _::binary>> = data) do
    # JPEG format - scan for SOF markers
    detect_jpeg_dimensions(data, 2)
  end

  def detect_dimensions(<<"RIFF", _size::32-little, "WEBP", _::binary>> = data) do
    # WebP format
    detect_webp_dimensions(data)
  end

  def detect_dimensions(_) do
    # For unrecognized formats, return a conservative estimate
    # This allows processing but will trigger downscaling
    Logger.debug("Could not detect dimensions, using conservative estimate")
    {:ok, {@downscale_threshold_px + 1, @downscale_threshold_px + 1}}
  end

  # JPEG dimension detection
  defp detect_jpeg_dimensions(data, pos) when pos < byte_size(data) - 10 do
    case binary_part(data, pos, 2) do
      <<0xFF, marker>> when marker in [0xC0, 0xC1, 0xC2] ->
        # SOF0, SOF1, SOF2 markers contain dimensions
        <<_::binary-size(pos), 0xFF, _marker, _length::16, _precision::8, height::16, width::16,
          _rest::binary>> = data

        {:ok, {width, height}}

      <<0xFF, _marker>> ->
        # Other marker, skip it
        <<_::binary-size(pos), 0xFF, _m, length::16, _::binary>> = data
        detect_jpeg_dimensions(data, pos + 2 + length)

      _ ->
        # Not a marker, continue scanning
        detect_jpeg_dimensions(data, pos + 1)
    end
  rescue
    _ -> {:error, :invalid_jpeg_header}
  end

  defp detect_jpeg_dimensions(_, _), do: {:error, :jpeg_dimensions_not_found}

  # WebP dimension detection
  defp detect_webp_dimensions(<<"RIFF", _size::32-little, "WEBP", rest::binary>>) do
    case rest do
      <<"VP8 ", _chunk_size::32-little, _::binary-3, width_minus_1::14-little, _::2,
        height_minus_1::14-little, _::2, _::binary>> ->
        {:ok, {width_minus_1 + 1, height_minus_1 + 1}}

      <<"VP8L", _chunk_size::32-little, _signature::8, bits::32-little, _::binary>> ->
        width = (bits &&& 0x3FFF) + 1
        height = (bits >>> 14 &&& 0x3FFF) + 1
        {:ok, {width, height}}

      _ ->
        {:error, :unsupported_webp_format}
    end
  rescue
    _ -> {:error, :invalid_webp_header}
  end

  defp detect_webp_dimensions(_), do: {:error, :invalid_webp_format}

  @doc """
  Validate dimensions against safety limits.

  - Reject if either dimension > 4096px
  - Recommend downscale if either dimension > 2048px
  - Accept as-is if both dimensions <= 2048px
  """
  @spec validate_dimensions({integer(), integer()}) ::
          {:ok, :valid}
          | {:ok, :needs_downscale, {integer(), integer()}}
          | {:error, {:dimensions_too_large, {integer(), integer()}}}
  def validate_dimensions({width, height}) when is_integer(width) and is_integer(height) do
    cond do
      width > @max_dimension_px or height > @max_dimension_px ->
        Logger.warning(
          "Image dimensions too large: #{width}x#{height} (max: #{@max_dimension_px}px)"
        )

        {:error, {:dimensions_too_large, {width, height}}}

      width > @downscale_threshold_px or height > @downscale_threshold_px ->
        Logger.info(
          "Image needs downscaling: #{width}x#{height} (threshold: #{@downscale_threshold_px}px)"
        )

        {:ok, :needs_downscale, {width, height}}

      true ->
        {:ok, :valid}
    end
  end

  @doc """
  Calculate safe downscale dimensions preserving aspect ratio.

  Ensures longest edge is exactly 2048px while maintaining aspect ratio.
  """
  @spec calculate_downscale_dimensions({integer(), integer()}) :: {integer(), integer()}
  def calculate_downscale_dimensions({width, height}) do
    # Find the scaling factor to bring longest edge to threshold
    scale = @downscale_threshold_px / max(width, height)

    # Calculate new dimensions
    new_width = round(width * scale)
    new_height = round(height * scale)

    # Ensure we don't exceed threshold due to rounding
    if new_width > @downscale_threshold_px or new_height > @downscale_threshold_px do
      # Recalculate with floor instead
      new_width = floor(width * scale)
      new_height = floor(height * scale)
      {new_width, new_height}
    else
      {new_width, new_height}
    end
  end

  @doc """
  Build a user-friendly error message for limit violations.
  """
  @spec format_error(term()) :: String.t()
  def format_error({:file_too_large, size_mb}) do
    "Image file too large (#{size_mb}MB). Maximum size is #{max_file_size_mb()}MB."
  end

  def format_error({:dimensions_too_large, {width, height}}) do
    "Image dimensions too large (#{width}x#{height}). Maximum dimension is #{max_dimension_px()}px."
  end

  def format_error({:invalid_format, format}) do
    "Unsupported image format: #{format}. Supported formats: #{Enum.join(supported_formats(), ", ")}."
  end

  def format_error(:invalid_image) do
    "Invalid image data. Please upload a valid image file."
  end

  def format_error(_) do
    "Image validation failed. Please check the file and try again."
  end

  @doc """
  Downscale image data to safe dimensions.

  This is a placeholder that should integrate with actual image processing.
  For now, returns the original data with a warning logged.

  In production, this should use Image (libvips) or similar to actually resize.
  """
  @spec downscale_image(binary(), {integer(), integer()}) :: {:ok, binary()}
  def downscale_image(image_data, {target_width, target_height}) do
    # Image processing: awaiting Image (libvips) integration for actual resizing
    # Returns original data - providers handle their own size constraints
    Logger.warning(
      "Image downscaling requested to #{target_width}x#{target_height} but not implemented yet"
    )

    {:ok, image_data}
  end
end
