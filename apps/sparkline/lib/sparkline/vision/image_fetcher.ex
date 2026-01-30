defmodule Sparkline.Vision.ImageFetcher do
  @moduledoc """
  Server-side image fetching for vision analysis.

  Fetches images from URLs with security, size limits, and timeout controls.
  Integrated with the vision analysis pipeline to enable server-side processing
  of image_url fields in analyze API requests.
  """

  require Logger

  # Configuration
  # 10MB max
  @max_image_size 10 * 1024 * 1024
  # 5 second timeout
  @fetch_timeout_ms 5_000
  # HTTPS only for security
  @allowed_schemes ["https"]

  @doc """
  Fetches an image from a URL with security and size validation.

  ## Parameters
    - `url` - The image URL to fetch
    - `opts` - Options (currently unused, for future expansion)

  ## Returns
    - `{:ok, image_data}` - Successfully fetched image binary
    - `{:error, reason}` - Fetch failed with reason

  ## Examples

      iex> ImageFetcher.fetch_image("https://example.com/image.jpg")
      {:ok, <<...>>}

      iex> ImageFetcher.fetch_image("http://insecure.com/image.jpg")
      {:error, :invalid_scheme}

      iex> ImageFetcher.fetch_image("not-a-url")
      {:error, :invalid_url}
  """
  @spec fetch_image(String.t(), keyword()) :: {:ok, binary()} | {:error, atom() | String.t()}
  def fetch_image(url, opts \\ [])

  def fetch_image(nil, _opts), do: {:error, :no_url}
  def fetch_image("", _opts), do: {:error, :empty_url}

  def fetch_image(url, _opts) when is_binary(url) do
    with {:ok, uri} <- validate_url(url),
         :ok <- validate_scheme(uri),
         {:ok, image_data} <- perform_fetch(url),
         :ok <- validate_size(image_data) do
      Logger.info("Vision image fetched successfully",
        url: url,
        size_bytes: byte_size(image_data)
      )

      {:ok, image_data}
    else
      {:error, reason} = error ->
        Logger.warning("Vision image fetch failed",
          url: url,
          reason: reason
        )

        error
    end
  end

  def fetch_image(_, _), do: {:error, :invalid_url}

  # Validate URL structure
  defp validate_url(url) do
    case URI.parse(url) do
      %URI{scheme: scheme, host: host} when not is_nil(scheme) and not is_nil(host) ->
        {:ok, %URI{scheme: scheme, host: host}}

      _ ->
        {:error, :invalid_url}
    end
  end

  # Validate URL scheme for security
  defp validate_scheme(%URI{scheme: scheme}) do
    if scheme in @allowed_schemes do
      :ok
    else
      {:error, :invalid_scheme}
    end
  end

  # Validate image size
  defp validate_size(data) when is_binary(data) do
    if byte_size(data) <= @max_image_size do
      :ok
    else
      {:error, :image_too_large}
    end
  end

  # Perform the actual HTTP fetch using Erlang's built-in httpc
  defp perform_fetch(url) do
    # Ensure inets application is started
    :inets.start()
    :ssl.start()

    request = {String.to_charlist(url), []}

    # Get CA certificates with fallback
    cacerts = get_cacerts()

    http_opts = [
      timeout: @fetch_timeout_ms,
      connect_timeout: 2000,
      ssl: [
        verify: :verify_peer,
        cacerts: cacerts,
        depth: 3,
        # Enable SNI for proper hostname verification
        server_name_indication: String.to_charlist(extract_hostname(url)),
        customize_hostname_check: [
          match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
        ]
      ]
    ]

    opts = [body_format: :binary]

    case :httpc.request(:get, request, http_opts, opts) do
      {:ok, {{_, 200, _}, headers, body}} ->
        # Check content type
        content_type = get_header(headers, ~c"content-type")

        if valid_image_content_type?(content_type) do
          {:ok, body}
        else
          {:error, :invalid_content_type}
        end

      {:ok, {{_, status_code, _}, _, _}} ->
        {:error, {:http_error, status_code}}

      {:error,
       {:failed_connect,
        [{:to_address, _}, {:inet, [:inet], {:tls_alert, {:handshake_failure, _}}}]}} ->
        Logger.error("TLS handshake failure for #{url} - likely certificate issue")
        {:error, :tls_handshake_failure}

      {:error, {:failed_connect, [{:to_address, _}, {:inet, [:inet], {:options, {:cacerts, _}}}]}} ->
        Logger.error("CA certificates issue for #{url} - missing or invalid CA bundle")
        {:error, :cacerts_error}

      {:error, reason} ->
        Logger.error("Image fetch error for #{url}: #{inspect(reason)}")
        {:error, reason}
    end
  rescue
    e ->
      Logger.error("Image fetch exception: #{inspect(e)}")
      {:error, :fetch_exception}
  end

  # Get header value (case-insensitive)
  defp get_header(headers, name) do
    name_lower = String.downcase(to_string(name))

    Enum.find_value(headers, fn {key, value} ->
      if String.downcase(to_string(key)) == name_lower do
        to_string(value)
      end
    end)
  end

  # Validate content type is an image
  defp valid_image_content_type?(nil), do: false

  defp valid_image_content_type?(content_type) do
    String.starts_with?(String.downcase(content_type), [
      "image/jpeg",
      "image/jpg",
      "image/png",
      "image/gif",
      "image/webp",
      "image/svg"
    ])
  end

  # Get CA certificates with fallback mechanisms
  defp get_cacerts() do
    try do
      # First try to get certificates from public_key
      cacerts = :public_key.cacerts_get()

      if cacerts && cacerts != [] do
        Logger.debug("Using cacerts from public_key (#{length(cacerts)} certs)")
        cacerts
      else
        load_system_cacerts()
      end
    rescue
      _e ->
        # Fallback to loading from system
        load_system_cacerts()
    end
  end

  # Load CA certificates from system paths
  defp load_system_cacerts() do
    cert_paths = [
      # Alpine/Debian
      "/etc/ssl/certs/ca-certificates.crt",
      # RHEL/CentOS
      "/etc/pki/tls/certs/ca-bundle.crt",
      # OpenSUSE
      "/etc/ssl/ca-bundle.pem",
      # Alpine ca-certificates-bundle
      "/etc/ssl/cert.pem",
      # macOS Homebrew
      "/usr/local/etc/openssl/cert.pem"
    ]

    cert_path = Enum.find(cert_paths, &File.exists?/1)

    if cert_path do
      Logger.info("Loading CA certificates from #{cert_path}")

      case File.read(cert_path) do
        {:ok, pem_data} ->
          certs =
            :public_key.pem_decode(pem_data)
            |> Enum.map(fn {:Certificate, cert, _} -> cert end)

          Logger.debug("Loaded #{length(certs)} certificates from #{cert_path}")
          certs

        {:error, reason} ->
          Logger.error("Failed to read CA certificates from #{cert_path}: #{inspect(reason)}")
          # Return empty list to trigger cert verification errors rather than crash
          []
      end
    else
      Logger.error("No CA certificate bundle found in system paths: #{inspect(cert_paths)}")
      []
    end
  end

  # Extract hostname from URL for SNI
  defp extract_hostname(url) do
    case URI.parse(url) do
      %URI{host: host} when not is_nil(host) -> host
      _ -> ""
    end
  end
end
