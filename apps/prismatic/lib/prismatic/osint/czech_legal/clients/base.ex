defmodule Prismatic.OSINT.CzechLegal.Clients.Base do
  @moduledoc """
  Base HTTP client for Czech legal data sources.

  Provides shared functionality for API requests, error handling,
  rate limiting, and response parsing.

  Requests pass `compressed: true`, so Req sets `Accept-Encoding` to the codecs
  it can decode at runtime; a caller's own `Accept-Encoding` header is dropped.
  A 2xx body Req could not decode (a codec without a decoder) is refused with
  `{:error, {:undecoded_content_encoding, codecs}}` instead of reaching Floki,
  where it read as a page with no records (GitLab #2095).
  """

  alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter
  alias PrismaticOsintSources.Http.ContentEncoding

  require Logger

  @default_timeout 30_000

  @doc """
  Make HTTP GET request with retry logic and error handling.
  """
  @spec get(term(), term()) :: term()
  def get(url, opts \\ []) do
    # Handle both keyword list and map formats
    opts = if is_list(opts), do: Enum.into(opts, %{}), else: opts

    headers = build_headers(Map.get(opts, :headers) || [])
    params = Map.get(opts, :params) || []
    timeout = Map.get(opts, :timeout) || @default_timeout

    request =
      [
        url: url,
        headers: headers,
        # Req >= 0.6.1 decompresses only when asked; this also makes Req
        # advertise exactly the codecs it can decode.
        compressed: true,
        params: params,
        receive_timeout: timeout,
        retry: false
      ]
      |> merge_req_overrides()
      |> Req.new()

    Logger.debug("Czech OSINT API request: #{url}")

    case Req.get(request) do
      {:ok, %Req.Response{status: 200} = response} ->
        decoded_body(response, url)

      {:ok, %Req.Response{status: 404}} ->
        {:error, :not_found}

      {:ok, %Req.Response{status: 429}} ->
        {:error, :rate_limited}

      {:ok, %Req.Response{status: status, body: body}} ->
        Logger.warning("Czech OSINT API unexpected status #{status}: #{inspect(body)}")
        {:error, {:http_error, status, body}}

      {:error, %Req.TransportError{reason: reason}} ->
        Logger.error("Czech OSINT API transport error: #{inspect(reason)}")
        {:error, {:transport_error, reason}}

      {:error, reason} ->
        Logger.error("Czech OSINT API error: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Make HTTP POST request with retry logic and error handling.
  """
  @spec post(term(), term(), term()) :: term()
  def post(url, body, opts \\ []) do
    # Callers pass a keyword list; `Map.get/2` on it raised BadMapError.
    opts = if is_list(opts), do: Enum.into(opts, %{}), else: opts

    headers = build_headers(Map.get(opts, :headers) || [])
    timeout = Map.get(opts, :timeout) || @default_timeout

    request =
      [
        url: url,
        headers: headers,
        # Req >= 0.6.1 decompresses only when asked; this also makes Req
        # advertise exactly the codecs it can decode.
        compressed: true,
        json: body,
        receive_timeout: timeout,
        retry: false
      ]
      |> merge_req_overrides()
      |> Req.new()

    Logger.debug("Czech OSINT API POST request: #{url}")

    case Req.post(request) do
      {:ok, %Req.Response{status: status} = response} when status in [200, 201] ->
        decoded_body(response, url)

      {:ok, %Req.Response{status: 404}} ->
        {:error, :not_found}

      {:ok, %Req.Response{status: 429}} ->
        {:error, :rate_limited}

      {:ok, %Req.Response{status: status, body: response_body}} ->
        Logger.warning("Czech OSINT API unexpected status #{status}: #{inspect(response_body)}")
        {:error, {:http_error, status, response_body}}

      {:error, reason} ->
        Logger.error("Czech OSINT API POST error: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Parse HTML response using Floki (if available).
  Falls back to simple string extraction if Floki is not available.
  """
  @spec parse_html(term()) :: term()
  def parse_html(html) when is_binary(html) do
    # Parse HTML with Floki for proper DOM structure access
    case Floki.parse_document(html) do
      {:ok, document} -> {:ok, document}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Extract text content from HTML element using Floki.
  """
  @spec extract_text(term(), term()) :: term()
  def extract_text(html, selector) when is_binary(html) and is_binary(selector) do
    case parse_html(html) do
      {:ok, document} ->
        document
        |> Floki.find(selector)
        |> Floki.text(deep: true)
        |> String.trim()

      {:error, _} ->
        # Fallback to simple text extraction
        String.trim(html)
    end
  end

  @spec extract_text(term(), term()) :: term()
  def extract_text(document, selector) when is_list(document) and is_binary(selector) do
    document
    |> Floki.find(selector)
    |> Floki.text(deep: true)
    |> String.trim()
  end

  # Single injection point for `Req` options. Production leaves
  # `:czech_legal_req_options` unset; tests set `plug: {Req.Test, name}` so no
  # socket is opened (the same seam as `Prismatic.Registries.ReqOptions`).
  defp merge_req_overrides(options) do
    Keyword.merge(options, Application.get_env(:prismatic, :czech_legal_req_options, []))
  end

  # A body still in a codec Req could not decode is refused, not parsed as an
  # empty page (see moduledoc).
  defp decoded_body(%Req.Response{} = response, url) do
    case ContentEncoding.ensure_decoded(response) do
      {:ok, %Req.Response{body: body}} ->
        {:ok, body}

      {:error, {:undecoded_content_encoding, codecs}} = error ->
        Logger.error(
          "Czech OSINT API response from #{url} is still #{Enum.join(codecs, ", ")}-encoded"
        )

        error
    end
  end

  # Build request headers with User-Agent and Accept headers.
  #
  # No Accept-Encoding: `compressed: true` makes Req set it to the codecs it can
  # decode, and only when the request has none, so a caller's value is dropped
  # too. The old default "gzip, deflate" invited deflate, which Req cannot decode.
  defp build_headers(custom_headers) do
    default_headers = [
      {"User-Agent", "PrismaticPlatform/1.0 (Legal Research)"},
      {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
      {"Accept-Language", "cs,en;q=0.9"}
    ]

    custom_headers =
      Enum.reject(custom_headers, fn {name, _value} -> header_name(name) == "accept-encoding" end)

    # Header names are strings, so `Keyword.merge/2` raised ArgumentError as
    # soon as a caller passed its own headers. A custom header replaces the
    # default of the same (case-insensitive) name.
    custom_names = MapSet.new(custom_headers, fn {name, _value} -> header_name(name) end)

    Enum.reject(default_headers, fn {name, _value} ->
      MapSet.member?(custom_names, header_name(name))
    end) ++ custom_headers
  end

  # Req turns an atom name's underscores into dashes (`:accept_encoding`).
  defp header_name(name), do: name |> to_string() |> String.downcase() |> String.replace("_", "-")

  @doc """
  Wait for `source`'s next request slot: requests of one source go at least
  `interval_ms` apart, across every process of the VM.

  The slot comes from `Prismatic.OSINT.CzechLegal.Clients.RateLimiter.reserve/2`,
  then the caller waits for it here. Returns `:ok` when the request may go, or
  the limiter's error (`{:error, :rate_limiter_not_started}` when it is not
  running): the caller must not send the request then.

  GitLab #2094 (item 12): this used to wait `delay_ms` inside the calling
  process only, so callers running at the same time all sent together and a
  government server saw a burst, not one request per interval.
  """
  @spec rate_limit(term(), non_neg_integer()) ::
          :ok | {:error, :rate_limiter_not_started | {:rate_limiter_unavailable, term()}}
  def rate_limit(source, interval_ms) when is_integer(interval_ms) and interval_ms >= 0 do
    with {:ok, wait_ms} <- RateLimiter.reserve(source, interval_ms) do
      wait(wait_ms)
    end
  end

  defp wait(0), do: :ok

  # Suspends only the calling process; no message is sent or awaited.
  defp wait(wait_ms) do
    receive do
    after
      wait_ms -> :ok
    end
  end

  @doc """
  Sanitize search query for Czech legal databases.
  """
  @spec sanitize_query(term()) :: term()
  def sanitize_query(query) when is_binary(query) do
    query
    |> String.trim()
    |> String.replace(~r/[^\p{L}\p{N}\s\-]/u, "")
    |> String.slice(0, 255)
  end
end
