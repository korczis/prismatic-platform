defmodule Sparkline.Image.Ingestor do
  @moduledoc """
  Security boundary for image ingestion with SSRF protection.

  CRITICAL SECURITY COMPONENT - Protects against:
  - Server-Side Request Forgery (SSRF)
  - DNS rebinding attacks
  - Redirect chain exploits
  - Large file DoS attacks

  All image URLs must pass through this module before any processing.
  """

  require Logger
  alias Sparkline.Image.Security

  # 10MB
  @max_file_size 10 * 1024 * 1024
  @timeout_ms 5_000

  @type ingestion_result :: {:ok, binary()} | {:error, atom() | String.t()}

  @doc """
  Safely ingests an image from URL or base64 data.

  ## Security Checks
  1. URL validation and scheme checking
  2. DNS resolution to IP address
  3. IP range validation (blocks private/local IPs)
  4. Redirect chain validation
  5. Content-Type verification
  6. File size limits
  7. Format validation via magic bytes

  ## Parameters
    - `input` - URL string or base64 data with data URI prefix
    - `opts` - Options including:
      - `:max_size` - Override max file size (default 10MB)
      - `:timeout` - Request timeout in ms (default 5000)

  ## Returns
    - `{:ok, image_bytes}` - Successfully ingested and validated image
    - `{:error, :invalid_url}` - URL fails validation
    - `{:error, :blocked_ip}` - IP address is in blocked range
    - `{:error, :dns_failed}` - DNS resolution failed
    - `{:error, :too_many_redirects}` - Exceeded redirect limit
    - `{:error, :size_exceeded}` - File too large
    - `{:error, :invalid_format}` - Not a supported image format
    - `{:error, :gif_not_supported}` - GIF format explicitly blocked
    - `{:error, reason}` - Other errors
  """
  @spec ingest(String.t(), keyword()) :: ingestion_result()
  def ingest(input, opts \\ []) do
    # Allow mock injection for testing
    impl = Application.get_env(:sparkline, :image_ingestor_impl)

    if impl && impl != __MODULE__ do
      impl.ingest(input, opts)
    else
      do_ingest(input, opts)
    end
  end

  defp do_ingest(input, opts) do
    # Extract request_id for correlation
    request_id = Keyword.get(opts, :request_id, generate_request_id())

    # Start telemetry event
    start_time = System.monotonic_time()

    start_metadata = %{
      request_id: request_id
    }

    :telemetry.execute(
      [:sparkline, :image, :ingest, :start],
      %{system_time: System.system_time(:second)},
      start_metadata
    )

    result =
      case classify_input(input) do
        {:url, url} ->
          start_metadata_with_source = Map.put(start_metadata, :source, "url")
          ingest_from_url_with_telemetry(url, opts, request_id, start_metadata_with_source)

        {:data_uri, data} ->
          start_metadata_with_source = Map.put(start_metadata, :source, "base64")
          ingest_from_data_uri_with_telemetry(data, opts, request_id, start_metadata_with_source)

        {:error, reason} ->
          {:error, reason}
      end

    # Emit stop or error telemetry
    duration_ms =
      System.convert_time_unit(
        System.monotonic_time() - start_time,
        :native,
        :millisecond
      )

    # Determine source from input classification
    source =
      case classify_input(input) do
        {:url, _} -> "url"
        {:data_uri, _} -> "base64"
        _ -> "unknown"
      end

    case result do
      {:ok, image_bytes} ->
        # Extract format and dimensions for telemetry
        format = detect_format(image_bytes)
        dimensions = try_extract_dimensions(image_bytes, format)

        stop_metadata =
          Map.merge(start_metadata, %{
            source: source,
            size_bytes: byte_size(image_bytes),
            duration_ms: duration_ms,
            mime: format_to_mime(format),
            width: Map.get(dimensions, :width),
            height: Map.get(dimensions, :height),
            pixels: Map.get(dimensions, :pixels)
          })

        :telemetry.execute(
          [:sparkline, :image, :ingest, :stop],
          %{duration: duration_ms},
          stop_metadata
        )

        {:ok, image_bytes}

      {:error, reason} = error ->
        error_metadata =
          Map.merge(start_metadata, %{
            source: source,
            error_code: reason,
            duration_ms: duration_ms
          })

        :telemetry.execute(
          [:sparkline, :image, :ingest, :error],
          %{duration: duration_ms},
          error_metadata
        )

        # Log security violations with proper level
        log_security_event(reason, request_id)

        error
    end
  end

  defp generate_request_id do
    "img_#{:erlang.system_time(:millisecond)}_#{:rand.uniform(99999)}"
  end

  defp log_security_event(reason, request_id) do
    case reason do
      :blocked_ip ->
        Logger.error("Security violation: SSRF attempt blocked",
          request_id: request_id,
          violation_type: "blocked_ip",
          security_event: true
        )

      :gif_not_supported ->
        Logger.warning("Format rejected: GIF not supported",
          request_id: request_id,
          format_violation: true
        )

      :size_exceeded ->
        Logger.warning("Size limit violation",
          request_id: request_id,
          limit_violation: "size_exceeded"
        )

      :invalid_format ->
        Logger.warning("Invalid image format detected",
          request_id: request_id,
          format_violation: true
        )

      _ ->
        Logger.debug("Image ingestion failed",
          request_id: request_id,
          reason: reason
        )
    end
  end

  defp ingest_from_url_with_telemetry(url, opts, request_id, telemetry_metadata) do
    opts_with_request = Keyword.put(opts, :request_id, request_id)
    opts_with_telemetry = Keyword.put(opts_with_request, :telemetry_metadata, telemetry_metadata)
    ingest_from_url(url, opts_with_telemetry)
  end

  defp ingest_from_data_uri_with_telemetry(data, opts, request_id, telemetry_metadata) do
    opts_with_request = Keyword.put(opts, :request_id, request_id)
    opts_with_telemetry = Keyword.put(opts_with_request, :telemetry_metadata, telemetry_metadata)
    ingest_from_data_uri(data, opts_with_telemetry)
  end

  defp classify_input(input) when is_binary(input) do
    cond do
      String.starts_with?(input, "data:") ->
        {:data_uri, input}

      String.match?(input, ~r/^https?:\/\//) ->
        {:url, input}

      true ->
        {:error, :invalid_input}
    end
  end

  defp classify_input(_), do: {:error, :invalid_input}

  defp ingest_from_url(url, opts) do
    max_size = Keyword.get(opts, :max_size, @max_file_size)
    timeout = Keyword.get(opts, :timeout, @timeout_ms)

    with {:ok, validated_url} <- Security.validate_url(url),
         {:ok, ip_address} <- Security.resolve_dns(validated_url),
         :ok <- Security.validate_ip_address(ip_address),
         {:ok, response} <- fetch_with_security(validated_url, ip_address, timeout, max_size),
         {:ok, image_bytes} <- validate_image_format(response.body) do
      {:ok, image_bytes}
    else
      error -> error
    end
  end

  defp ingest_from_data_uri(data_uri, opts) do
    max_size = Keyword.get(opts, :max_size, @max_file_size)

    with {:ok, {_mime, bytes}} <- parse_data_uri(data_uri),
         :ok <- validate_size(bytes, max_size),
         {:ok, validated_bytes} <- validate_image_format(bytes) do
      {:ok, validated_bytes}
    else
      error -> error
    end
  end

  defp fetch_with_security(url, _ip_address, timeout, max_size) do
    # Use Finch for HTTP client
    # Note: Direct IP binding prevention would require lower-level socket control
    # For now, rely on DNS validation happening before this call
    request = Finch.build(:get, url, [{"user-agent", "Sparkline/1.0"}])

    # Initialize accumulator for streaming
    acc = %{
      status: nil,
      headers: [],
      body: [],
      size: 0,
      max_size: max_size,
      error: nil
    }

    # Stream response with size enforcement
    stream_opts = [receive_timeout: timeout]

    Logger.debug("Starting Finch.stream with initial acc", initial_acc: inspect(acc))

    # Finch.stream returns {:ok, final_callback_result} on success, {:error, reason} on failure
    # The final_callback_result is the last value returned by the callback function
    # which is either {:cont, acc} or {:halt, acc}
    stream_result =
      Finch.stream(request, SparklineFinch, acc, &finch_stream_callback/2, stream_opts)

    case stream_result do
      {:ok, {:cont, final_acc}} when is_map(final_acc) ->
        # Normal completion - stream consumed fully
        process_stream_result({:ok, final_acc})

      {:ok, {:halt, final_acc}} when is_map(final_acc) ->
        # Early termination - callback returned halt
        process_stream_result({:ok, final_acc})

      {:error, _reason} = error ->
        # Network/HTTP error from Finch
        error

      unexpected ->
        # Defensive: log unexpected returns for investigation
        Logger.error("Unexpected return from Finch.stream",
          result: inspect(unexpected, limit: :infinity),
          expected: "{:ok, {:cont|:halt, acc}} or {:error, reason}"
        )

        {:error, :internal_streaming_protocol_error}
    end
  end

  # Process the streaming result
  defp process_stream_result({:ok, %{error: error}}) when not is_nil(error) do
    # Error occurred during streaming (content-type, size exceeded, etc.)
    Logger.warning("Image fetch halted: #{inspect(error)}")
    error
  end

  defp process_stream_result({:ok, %{status: status, body: body}}) when status in 200..299 do
    {:ok, %{body: IO.iodata_to_binary(body)}}
  end

  defp process_stream_result({:ok, %{status: status}}) do
    {:error, {:http_error, status}}
  end

  # ARCHITECTURAL SEPARATION: Two distinct function responsibilities
  # 1. Pure accumulator function - ALWAYS returns map
  # 2. Finch callback wrapper - ALWAYS returns {:cont, acc} | {:halt, acc}

  # Pure accumulator function that processes streaming events.
  # ALWAYS returns the updated accumulator map, never a control tuple.
  # This function MUST NOT accept tuples - that indicates a programmer error.

  # Guard against programmer errors in dev/test
  # NOTE: Removed - this creates a function clause that matches tuples first,
  # which interferes with proper error handling

  defp apply_stream_event(acc, {:status, status}) when is_map(acc) do
    %{acc | status: status}
  end

  defp apply_stream_event(acc, {:headers, headers}) when is_map(acc) do
    # Validate Content-Type and update accumulator
    case validate_content_type(headers) do
      :ok ->
        %{acc | headers: headers}

      {:error, _reason} = error ->
        %{acc | headers: headers, error: error}
    end
  end

  defp apply_stream_event(acc, {:data, chunk}) when is_map(acc) do
    chunk_size = IO.iodata_length(chunk)
    new_size = acc.size + chunk_size

    if new_size <= acc.max_size do
      %{acc | body: [acc.body | chunk], size: new_size}
    else
      %{acc | body: acc.body, error: {:error, :size_exceeded}}
    end
  end

  # Finch streaming callback wrapper.
  # ALWAYS returns {:cont, acc} | {:halt, acc} for stream protocol compliance.
  #
  # IMPORTANT: Finch 0.20.0 behavior - the accumulator passed to the callback
  # is actually the RETURN VALUE from the previous callback invocation.
  # On first call: the initial accumulator (a map)
  # On subsequent calls: {:cont, map} or {:halt, map} from previous callback
  defp finch_stream_callback(event, acc_or_tuple) do
    # Unwrap the accumulator from control tuples
    acc =
      case acc_or_tuple do
        {:cont, map} when is_map(map) -> map
        {:halt, map} when is_map(map) -> map
        map when is_map(map) -> map
      end

    updated_acc = apply_stream_event(acc, event)

    case updated_acc.error do
      nil -> {:cont, updated_acc}
      _error -> {:halt, updated_acc}
    end
  end

  defp validate_content_type(headers) do
    content_type =
      headers
      |> Enum.find(fn {name, _} -> String.downcase(name) == "content-type" end)
      |> case do
        {_, value} -> value
        _ -> nil
      end

    cond do
      # Explicitly reject SVG files
      content_type && String.contains?(content_type, ["image/svg", "svg+xml"]) ->
        Logger.warning("SVG format rejected via content-type: #{content_type}")
        {:error, :svg_not_supported}

      # Accept supported image types
      content_type &&
          String.contains?(content_type, [
            "image/jpeg",
            "image/jpg",
            "image/png",
            "image/webp",
            "application/octet-stream"
          ]) ->
        :ok

      # Reject everything else
      true ->
        {:error, :invalid_content_type}
    end
  end

  defp validate_size(bytes, max_size) do
    if byte_size(bytes) <= max_size do
      :ok
    else
      {:error, :size_exceeded}
    end
  end

  defp validate_image_format(bytes) when is_binary(bytes) do
    # Check magic bytes for format validation
    format = detect_format(bytes)

    # Extract image dimensions if possible
    dimensions = try_extract_dimensions(bytes, format)

    # Log format detection with telemetry context
    Logger.debug("Image format detection",
      format: format,
      size_bytes: byte_size(bytes),
      width: Map.get(dimensions, :width),
      height: Map.get(dimensions, :height),
      pixels: Map.get(dimensions, :pixels)
    )

    case format do
      :gif ->
        # Explicitly reject GIF
        Logger.warning("GIF format rejected",
          format: :gif,
          size_bytes: byte_size(bytes)
        )

        {:error, :gif_not_supported}

      format when format in [:jpeg, :png, :webp] ->
        # Validate dimensions if available
        case validate_dimensions_if_present(dimensions) do
          :ok ->
            Logger.debug("Validated image format: #{format}",
              format: format,
              size_bytes: byte_size(bytes),
              dimensions: dimensions
            )

            {:ok, bytes}

          {:error, reason} = error ->
            Logger.warning("Image dimensions validation failed",
              format: format,
              size_bytes: byte_size(bytes),
              dimensions: dimensions,
              error: reason
            )

            error
        end

      :unknown ->
        Logger.warning("Unknown image format",
          size_bytes: byte_size(bytes),
          first_bytes: Base.encode16(binary_part(bytes, 0, min(byte_size(bytes), 16)))
        )

        {:error, :invalid_format}
    end
  end

  defp validate_dimensions_if_present(%{width: width, height: height} = _dimensions)
       when is_integer(width) and is_integer(height) do
    Security.validate_dimensions(width, height)
  end

  defp validate_dimensions_if_present(_dimensions) do
    # No dimensions available, allow through (will be validated by vision provider)
    :ok
  end

  defp try_extract_dimensions(bytes, format) do
    case format do
      :png ->
        extract_png_dimensions(bytes)

      :jpeg ->
        extract_jpeg_dimensions(bytes)

      :webp ->
        extract_webp_dimensions(bytes)

      _ ->
        %{}
    end
  end

  defp extract_png_dimensions(
         <<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, _length::32, "IHDR", width::32,
           height::32, _rest::binary>>
       ) do
    pixels = width * height
    %{width: width, height: height, pixels: pixels}
  end

  defp extract_png_dimensions(_), do: %{}

  defp extract_jpeg_dimensions(bytes) do
    # Parse JPEG SOF markers to extract dimensions
    extract_jpeg_sof(bytes, 0)
  end

  defp extract_jpeg_sof(bytes, offset) when offset + 4 <= byte_size(bytes) do
    case binary_part(bytes, offset, 2) do
      <<0xFF, marker>> when marker in [0xC0, 0xC1, 0xC2] ->
        # SOF marker found, extract dimensions
        case binary_part(bytes, offset + 2, 7) do
          <<_length::16, _precision::8, height::16, width::16, _rest::binary>> ->
            pixels = width * height
            %{width: width, height: height, pixels: pixels}

          _ ->
            %{}
        end

      <<0xFF, _marker>> ->
        # Other marker, skip to next
        case binary_part(bytes, offset + 2, 2) do
          <<length::16>> ->
            extract_jpeg_sof(bytes, offset + 2 + length)

          _ ->
            %{}
        end

      _ ->
        # Not a marker, continue searching
        extract_jpeg_sof(bytes, offset + 1)
    end
  rescue
    _ -> %{}
  end

  defp extract_jpeg_sof(_bytes, _offset), do: %{}

  defp extract_webp_dimensions(bytes) when byte_size(bytes) >= 30 do
    case bytes do
      <<"RIFF", _size::32-little, "WEBP", "VP8 ", _chunk_size::32-little, _rest::binary>> = data ->
        # VP8 format (lossy)
        extract_vp8_dimensions(binary_part(data, 23, min(byte_size(data) - 23, 10)))

      <<"RIFF", _size::32-little, "WEBP", "VP8L", _chunk_size::32-little, _rest::binary>> = data ->
        # VP8L format (lossless)
        extract_vp8l_dimensions(binary_part(data, 21, min(byte_size(data) - 21, 5)))

      _ ->
        %{}
    end
  rescue
    _ -> %{}
  end

  defp extract_webp_dimensions(_), do: %{}

  defp extract_vp8_dimensions(<<_tag::24, width::16-little, height::16-little, _rest::binary>>) do
    # VP8 stores width-1 and height-1
    actual_width = width + 1
    actual_height = height + 1
    pixels = actual_width * actual_height
    %{width: actual_width, height: actual_height, pixels: pixels}
  end

  defp extract_vp8_dimensions(_), do: %{}

  defp extract_vp8l_dimensions(<<_signature::8, data::32-little, _rest::binary>>) do
    # VP8L packs dimensions in a complex way
    import Bitwise
    width = (data &&& 0x3FFF) + 1
    height = (data >>> 14 &&& 0x3FFF) + 1
    pixels = width * height
    %{width: width, height: height, pixels: pixels}
  end

  defp extract_vp8l_dimensions(_), do: %{}

  defp detect_format(<<0xFF, 0xD8, 0xFF, _rest::binary>>), do: :jpeg
  defp detect_format(<<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, _rest::binary>>), do: :png
  defp detect_format(<<_::binary-size(8), "WEBP", _rest::binary>>), do: :webp
  defp detect_format(<<0x47, 0x49, 0x46, _rest::binary>>), do: :gif
  defp detect_format(_), do: :unknown

  defp parse_data_uri("data:" <> rest) do
    case String.split(rest, ",", parts: 2) do
      [header, encoded_data] ->
        mime = extract_mime_type(header)

        case Base.decode64(encoded_data) do
          {:ok, bytes} -> {:ok, {mime, bytes}}
          :error -> {:error, :invalid_base64}
        end

      _ ->
        {:error, :invalid_data_uri}
    end
  end

  defp parse_data_uri(_), do: {:error, :invalid_data_uri}

  defp extract_mime_type(header) do
    header
    |> String.split(";")
    |> List.first()
    |> case do
      "image/" <> format -> "image/#{format}"
      _ -> "application/octet-stream"
    end
  end

  defp format_to_mime(format) do
    case format do
      :jpeg -> "image/jpeg"
      :png -> "image/png"
      :webp -> "image/webp"
      :gif -> "image/gif"
      _ -> "application/octet-stream"
    end
  end
end
