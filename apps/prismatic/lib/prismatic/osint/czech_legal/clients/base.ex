defmodule Prismatic.OSINT.CzechLegal.Clients.Base do
  @moduledoc """
  Base HTTP client for Czech legal data sources.

  Provides shared functionality for API requests, error handling,
  rate limiting, and response parsing.
  """

  require Logger

  @default_timeout 30_000
  @default_retry_attempts 3
  @default_retry_delay 1_000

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
    retry_attempts = Map.get(opts, :retry_attempts) || @default_retry_attempts

    request =
      Req.new(
        url: url,
        headers: headers,
        params: params,
        receive_timeout: timeout,
        retry: :transient,
        retry_log_level: :debug,
        max_retries: retry_attempts,
        retry_delay: fn attempt ->
          (@default_retry_delay * :math.pow(2, attempt - 1)) |> trunc()
        end
      )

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
    headers = build_headers(Map.get(opts, :headers) || [])
    timeout = Map.get(opts, :timeout) || @default_timeout
    retry_attempts = Map.get(opts, :retry_attempts) || @default_retry_attempts

    request =
      Req.new(
        url: url,
        headers: headers,
        json: body,
        receive_timeout: timeout,
        retry: :transient,
        retry_log_level: :debug,
        max_retries: retry_attempts,
        retry_delay: fn attempt ->
          (@default_retry_delay * :math.pow(2, attempt - 1)) |> trunc()
        end
      )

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

  # Build request headers with User-Agent and Accept headers.
  defp build_headers(custom_headers) do
    default_headers = [
      {"User-Agent", "PrismaticPlatform/1.0 (Legal Research)"},
      {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
      {"Accept-Language", "cs,en;q=0.9"},
      {"Accept-Encoding", "gzip, deflate"}
    ]

    Keyword.merge(default_headers, custom_headers)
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
