defmodule Sparkline.Image.CloudinaryGateway do
  @moduledoc """
  MANDATORY Cloudinary gateway for image URL transformation.

  This module enforces strict image URL routing through Cloudinary's
  fetch API for optimization and transformation. NO PASS-THROUGH is allowed.

  ## Strict Enforcement Rules
  - ALL HTTP(S) URLs MUST be transformed through Cloudinary
  - Data URIs are REJECTED (400 Bad Request)
  - Missing configuration results in 503 Service Unavailable
  - Transformation failures result in 502 Bad Gateway
  - NO fallback to original URLs

  ## Configuration
  Required environment variables:
  - `CLOUDINARY_CLOUD_NAME` - Your Cloudinary cloud name (MANDATORY)
  - `CLOUDINARY_SECURE` - Use HTTPS for delivery (default: true)

  ## Error Codes
  - `:cloudinary_not_configured` - Missing CLOUDINARY_CLOUD_NAME (503)
  - `:data_uri_not_supported` - Data URI provided (400)
  - `:invalid_url` - Invalid URL format (400)
  - `:transformation_failed` - Gateway transformation error (502)
  """

  require Logger

  @default_transformations "w_2048,f_auto,q_auto"
  @telemetry_prefix [:sparkline, :cloudinary, :gateway]

  @type gateway_result :: {:ok, String.t()} | {:error, atom() | String.t()}

  @doc """
  Transform an image URL through Cloudinary gateway (MANDATORY).

  ## Parameters
  - `url` - Original image URL to transform
  - `opts` - Options including:
    - `:request_id` - Request ID for correlation
    - `:transformations` - Override default transformations

  ## Returns
  - `{:ok, cloudinary_url}` - Transformed Cloudinary URL
  - `{:error, :cloudinary_not_configured}` - Missing CLOUDINARY_CLOUD_NAME (503)
  - `{:error, :data_uri_not_supported}` - Data URI provided (400)
  - `{:error, :invalid_url}` - URL is not valid for transformation (400)
  - `{:error, reason}` - Other transformation errors (502)

  ## Examples

      iex> transform_url("https://example.com/image.jpg")
      {:ok, "https://res.cloudinary.com/mycloud/image/fetch/w_2048,f_auto,q_auto/https%3A%2F%2Fexample.com%2Fimage.jpg"}

      iex> transform_url("data:image/png;base64,...")
      {:error, :data_uri_not_supported}
  """
  @spec transform_url(String.t(), keyword()) :: gateway_result()
  def transform_url(url, opts \\ []) do
    start_time = System.monotonic_time()
    request_id = Keyword.get(opts, :request_id, generate_request_id())

    # Start telemetry event
    :telemetry.execute(
      @telemetry_prefix ++ [:transform, :start],
      %{system_time: System.system_time(:second)},
      %{request_id: request_id}
    )

    result = do_transform(url, opts, request_id)

    # Stop telemetry event
    duration_ms =
      System.convert_time_unit(
        System.monotonic_time() - start_time,
        :native,
        :millisecond
      )

    case result do
      {:ok, transformed_url} ->
        :telemetry.execute(
          @telemetry_prefix ++ [:transform, :stop],
          %{duration: duration_ms},
          %{
            request_id: request_id,
            original_url: url,
            transformed_url: transformed_url,
            transformation_applied: true
          }
        )

      {:error, reason} ->
        :telemetry.execute(
          @telemetry_prefix ++ [:transform, :error],
          %{duration: duration_ms},
          %{
            request_id: request_id,
            original_url: url,
            error: reason
          }
        )
    end

    result
  end

  @doc """
  Check if the Cloudinary gateway is properly configured.

  ALWAYS returns true to enforce gateway requirement.
  Configuration missing = service error, not bypass.

  ## Returns
  - `true` - Gateway is REQUIRED (always)
  """
  @spec enabled?() :: boolean()
  def enabled? do
    # ALWAYS ENABLED - no bypass allowed
    true
  end

  @doc """
  Check if Cloudinary configuration exists.

  ## Returns
  - `true` if CLOUDINARY_CLOUD_NAME is configured
  - `false` if missing (will cause 503 errors)
  """
  @spec configured?() :: boolean()
  def configured? do
    has_cloud_name?()
  end

  @doc """
  Get the Cloudinary cloud name from configuration.

  ## Returns
  - `{:ok, cloud_name}` if configured
  - `{:error, :not_configured}` if missing
  """
  @spec get_cloud_name() :: {:ok, String.t()} | {:error, :not_configured}
  def get_cloud_name do
    case System.get_env("CLOUDINARY_CLOUD_NAME") do
      nil -> {:error, :not_configured}
      "" -> {:error, :not_configured}
      cloud_name -> {:ok, String.trim(cloud_name)}
    end
  end

  # Private functions

  defp do_transform(url, opts, request_id) when is_binary(url) do
    cond do
      # REJECT data URIs - no pass-through allowed
      String.starts_with?(url, "data:") ->
        Logger.error("Cloudinary gateway: Data URI not supported",
          request_id: request_id
        )

        {:error, :data_uri_not_supported}

      # REJECT non-HTTP(S) URLs
      not String.match?(url, ~r/^https?:\/\//) ->
        Logger.error("Cloudinary gateway: Invalid URL format",
          request_id: request_id,
          url_prefix: String.slice(url, 0, 20)
        )

        {:error, :invalid_url}

      # MANDATORY transformation for all HTTP(S) URLs
      true ->
        case build_cloudinary_url(url, opts, request_id) do
          {:ok, cloudinary_url} ->
            Logger.info("Cloudinary gateway: URL transformed",
              request_id: request_id,
              original_url: url,
              transformed_url: cloudinary_url
            )

            {:ok, cloudinary_url}

          {:error, :not_configured} ->
            Logger.error("Cloudinary gateway: CLOUDINARY_CLOUD_NAME not configured",
              request_id: request_id
            )

            # Return specific error for missing configuration (503)
            {:error, :cloudinary_not_configured}

          {:error, reason} = error ->
            Logger.error("Cloudinary gateway: Transformation failed",
              request_id: request_id,
              original_url: url,
              error: reason
            )

            # Return transformation error (502)
            error
        end
    end
  end

  defp do_transform(_url, _opts, request_id) do
    Logger.error("Cloudinary gateway: Invalid URL type",
      request_id: request_id
    )

    {:error, :invalid_url}
  end

  defp build_cloudinary_url(original_url, opts, request_id) do
    with {:ok, cloud_name} <- get_cloud_name() do
      # Get transformations (default or custom)
      transformations = Keyword.get(opts, :transformations, @default_transformations)

      # Determine protocol
      protocol = if use_secure?(), do: "https", else: "http"

      # Properly encode the original URL for use in path
      # Double encoding is required: once for the URL itself, then for use in path
      encoded_url = properly_encode_url(original_url)

      # Build Cloudinary fetch URL
      cloudinary_url =
        "#{protocol}://res.cloudinary.com/#{cloud_name}/image/fetch/#{transformations}/#{encoded_url}"

      Logger.debug("Cloudinary gateway: Built URL",
        request_id: request_id,
        cloud_name: cloud_name,
        transformations: transformations,
        encoded_url: encoded_url
      )

      {:ok, cloudinary_url}
    else
      {:error, :not_configured} ->
        {:error, :cloudinary_not_configured}
    end
  end

  defp properly_encode_url(url) do
    # Cloudinary requires proper URL encoding for the fetch URL
    # We need to encode the URL but preserve the protocol separator

    # Parse URL components
    case URI.parse(url) do
      %URI{scheme: scheme, host: host} when not is_nil(scheme) and not is_nil(host) ->
        # For HTTP(S) URLs, encode the entire URL
        # This ensures special characters in path, query params, etc. are handled
        URI.encode(url, &URI.char_unreserved?/1)

      _ ->
        # Fallback for malformed URLs - just encode as-is
        URI.encode(url, &URI.char_unreserved?/1)
    end
  end

  defp has_cloud_name? do
    case System.get_env("CLOUDINARY_CLOUD_NAME") do
      nil -> false
      "" -> false
      _ -> true
    end
  end

  defp use_secure? do
    System.get_env("CLOUDINARY_SECURE", "true") != "false"
  end

  defp generate_request_id do
    "cld_#{:erlang.system_time(:millisecond)}_#{:rand.uniform(99999)}"
  end
end
