defmodule Prismatic.OSINT.CzechLegal.Clients.Base do
  @moduledoc """
  Base HTTP client for Czech legal data sources.

  Provides shared functionality for API requests, error handling,
  rate limiting, and response parsing.
  """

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
        # Req >= 0.6.1 no longer decompresses unless asked; this request advertises gzip itself.
        compressed: true,
        params: params,
        receive_timeout: timeout,
        retry: false
      ]
      |> merge_req_overrides()
      |> Req.new()

    Logger.debug("Czech OSINT API request: #{url}")

    case Req.get(request) do
      {:ok, %Req.Response{status: 200, body: body}} ->
        {:ok, body}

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
        # Req >= 0.6.1 no longer decompresses unless asked; this request advertises gzip itself.
        compressed: true,
        json: body,
        receive_timeout: timeout,
        retry: false
      ]
      |> merge_req_overrides()
      |> Req.new()

    Logger.debug("Czech OSINT API POST request: #{url}")

    case Req.post(request) do
      {:ok, %Req.Response{status: status, body: response_body}} when status in [200, 201] ->
        {:ok, response_body}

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

  # Build request headers with User-Agent and Accept headers.
  defp build_headers(custom_headers) do
    default_headers = [
      {"User-Agent", "PrismaticPlatform/1.0 (Legal Research)"},
      {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
      {"Accept-Language", "cs,en;q=0.9"},
      {"Accept-Encoding", "gzip, deflate"}
    ]

    # Header names are strings, so `Keyword.merge/2` raised ArgumentError as
    # soon as a caller passed its own headers. A custom header replaces the
    # default of the same (case-insensitive) name.
    custom_names =
      MapSet.new(custom_headers, fn {name, _value} -> name |> to_string() |> String.downcase() end)

    Enum.reject(default_headers, fn {name, _value} ->
      MapSet.member?(custom_names, String.downcase(name))
    end) ++ custom_headers
  end

  @doc """
  Rate limit requests to avoid overwhelming Czech government servers.
  Uses non-blocking delay pattern.
  """
  @spec rate_limit(term()) :: term()
  def rate_limit(delay_ms \\ 1000) do
    # Use Process.send_after for non-blocking delay
    ref = make_ref()
    Process.send_after(self(), {:rate_limit_complete, ref}, delay_ms)

    receive do
      {:rate_limit_complete, ^ref} -> :ok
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
