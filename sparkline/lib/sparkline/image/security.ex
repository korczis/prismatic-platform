defmodule Sparkline.Image.Security do
  @moduledoc """
  Security validation functions for image ingestion.

  Provides URL validation, DNS resolution, and IP address validation
  to prevent SSRF attacks.
  """

  require Logger

  # Image dimension and size limits
  @max_image_width 4096
  @max_image_height 4096
  # 12 megapixels
  @max_image_pixels 12_000_000
  # 6MB (6 * 1024 * 1024)
  @max_image_bytes 6_291_456

  # Allowed MIME types (whitelist)
  @allowed_mime_types [
    "image/jpeg",
    "image/jpg",
    "image/png",
    "image/webp"
  ]

  # Explicitly blocked MIME types
  @blocked_mime_types [
    "image/gif",
    "image/svg+xml",
    "image/tiff",
    "image/bmp"
  ]

  # Blocked IP ranges (private, loopback, link-local, etc.)
  @blocked_ranges [
    # IPv4 ranges
    # Loopback
    {127, 0, 0, 0, 8},
    # Private Class A
    {10, 0, 0, 0, 8},
    # Private Class B
    {172, 16, 0, 0, 12},
    # Private Class C
    {192, 168, 0, 0, 16},
    # Link-local
    {169, 254, 0, 0, 16},
    # This network
    {0, 0, 0, 0, 8},
    # Multicast
    {224, 0, 0, 0, 4},
    # Reserved
    {240, 0, 0, 0, 4}
  ]

  @doc """
  Validates a URL for security concerns.

  Ensures:
  - Valid URL format
  - HTTPS or HTTP scheme only
  - No file:// or other schemes
  - No credentials in URL
  - Valid hostname
  """
  def validate_url(url) when is_binary(url) do
    uri = URI.parse(url)

    cond do
      uri.scheme not in ["http", "https"] ->
        {:error, :invalid_scheme}

      uri.userinfo != nil ->
        {:error, :credentials_in_url}

      uri.host == nil ->
        {:error, :invalid_host}

      String.contains?(uri.host, ["localhost", "127.0.0.1", "0.0.0.0"]) ->
        {:error, :localhost_not_allowed}

      # Block metadata service endpoint
      String.contains?(uri.host, ["169.254.169.254", "metadata"]) ->
        {:error, :metadata_service_blocked}

      true ->
        {:ok, url}
    end
  rescue
    _ -> {:error, :invalid_url}
  end

  def validate_url(_), do: {:error, :invalid_url}

  @doc """
  Resolves DNS to get the actual IP address.

  This prevents DNS rebinding attacks by resolving the IP
  before making the request.
  """
  def resolve_dns(url) when is_binary(url) do
    uri = URI.parse(url)
    hostname = to_charlist(uri.host)

    case :inet.getaddrs(hostname, :inet) do
      {:ok, [ip | _]} ->
        ip_string = :inet.ntoa(ip) |> to_string()
        {:ok, ip_string}

      {:error, :nxdomain} ->
        {:error, :dns_not_found}

      {:error, reason} ->
        Logger.warning("DNS resolution failed: #{inspect(reason)}")
        {:error, :dns_failed}
    end
  end

  @doc """
  Validates that an IP address is not in blocked ranges.

  Prevents SSRF attacks by blocking private, loopback, and
  other special-use IP addresses.
  """
  def validate_ip_address(ip_string) when is_binary(ip_string) do
    case parse_ip(ip_string) do
      {:ok, ip_tuple} ->
        if ip_blocked?(ip_tuple) do
          {:error, :blocked_ip}
        else
          :ok
        end

      :error ->
        {:error, :invalid_ip}
    end
  end

  defp parse_ip(ip_string) do
    ip_string
    |> to_charlist()
    |> :inet.parse_address()
  end

  defp ip_blocked?(ip_tuple) when tuple_size(ip_tuple) == 4 do
    # Check IPv4 addresses
    Enum.any?(@blocked_ranges, fn range ->
      in_range?(ip_tuple, range)
    end)
  end

  defp ip_blocked?(ip_tuple) when tuple_size(ip_tuple) == 8 do
    # IPv6 - block common local addresses
    case ip_tuple do
      # ::1 loopback
      {0, 0, 0, 0, 0, 0, 0, 1} -> true
      # Link-local
      {0xFE80, _, _, _, _, _, _, _} -> true
      # Unique local
      {0xFC00, _, _, _, _, _, _, _} -> true
      # Unique local
      {0xFD00, _, _, _, _, _, _, _} -> true
      _ -> false
    end
  end

  # Block unknown formats
  defp ip_blocked?(_), do: true

  defp in_range?({a, b, c, d}, {base_a, base_b, base_c, base_d, bits}) do
    import Bitwise

    # Convert to integer for comparison
    ip_int = (a <<< 24) + (b <<< 16) + (c <<< 8) + d
    base_int = (base_a <<< 24) + (base_b <<< 16) + (base_c <<< 8) + base_d

    # Create mask
    mask = 0xFFFFFFFF <<< (32 - bits) &&& 0xFFFFFFFF

    # Check if IP is in range
    (ip_int &&& mask) == (base_int &&& mask)
  end

  @doc """
  Validates redirect chain for security.

  Ensures:
  - Maximum redirect count not exceeded
  - Each redirect URL is validated
  - No redirect to blocked IPs
  """
  def validate_redirect(url, redirect_count, max_redirects) do
    if redirect_count >= max_redirects do
      {:error, :too_many_redirects}
    else
      with {:ok, _validated} <- validate_url(url),
           {:ok, ip} <- resolve_dns(url),
           :ok <- validate_ip_address(ip) do
        {:ok, url}
      else
        error -> error
      end
    end
  end

  @doc """
  Validates image dimensions against security limits.

  Returns:
  - `:ok` if dimensions are within limits
  - `{:error, :image_too_large_dimensions}` if width or height exceeds limit
  - `{:error, :image_too_large_pixels}` if total pixels exceed limit
  """
  def validate_dimensions(width, height) when is_integer(width) and is_integer(height) do
    pixels = width * height

    cond do
      width > @max_image_width ->
        {:error, :image_too_large_dimensions}

      height > @max_image_height ->
        {:error, :image_too_large_dimensions}

      pixels > @max_image_pixels ->
        {:error, :image_too_large_pixels}

      true ->
        :ok
    end
  end

  def validate_dimensions(_, _), do: {:error, :invalid_dimensions}

  @doc """
  Validates MIME type against whitelist.

  Returns:
  - `:ok` if MIME type is allowed
  - `{:error, :gif_not_supported}` for GIF images
  - `{:error, :image_unsupported_mime}` for other unsupported types
  """
  def validate_mime_type(mime_type) when is_binary(mime_type) do
    normalized = String.downcase(mime_type)

    cond do
      normalized in @allowed_mime_types ->
        :ok

      normalized == "image/gif" ->
        {:error, :gif_not_supported}

      normalized in @blocked_mime_types ->
        {:error, :image_unsupported_mime}

      String.starts_with?(normalized, "image/") ->
        {:error, :image_unsupported_mime}

      true ->
        {:error, :invalid_mime_type}
    end
  end

  def validate_mime_type(_), do: {:error, :invalid_mime_type}

  @doc """
  Returns the security limits configuration.
  """
  def get_limits do
    %{
      max_image_bytes: @max_image_bytes,
      max_image_width: @max_image_width,
      max_image_height: @max_image_height,
      max_image_pixels: @max_image_pixels,
      allowed_mime_types: @allowed_mime_types,
      blocked_mime_types: @blocked_mime_types,
      redirect_policy: :disallow
    }
  end
end
