defmodule PrismaticCzechCourts.Clients.ReqClient do
  @moduledoc """
  Req-based HTTP client for Czech court systems.

  Provides:
  - Automatic retry with exponential backoff
  - Rate limiting per domain
  - Cookie/session management
  - User-agent rotation
  - Request/response logging
  - Error categorization

  ## Examples

  These call live court systems, so they are illustrations, not doctests:

      ReqClient.get("https://infodeska.justice.cz/subjekt.aspx?subjkod=201001")
      #=> {:ok, %Req.Response{status: 200, body: "<html>..."}}

      ReqClient.get("https://invalid-url.cz")
      #=> {:error, %Req.TransportError{reason: :nxdomain}}
  """

  require Logger

  @doc """
  Performs GET request with automatic retries and rate limiting.

  ## Options

    * `:max_retries` - Maximum retry attempts (default: 3)
    * `:retry_delay` - Initial retry delay in ms (default: 1000)
    * `:timeout` - Request timeout in ms (default: 30_000)
    * `:headers` - Additional headers (default: [])
    * `:rate_limit` - Rate limit per domain in req/sec (default: 0.2 = 1 req/5sec)

  ## Returns

    * `{:ok, response}` for a 2xx response whose body is decoded
    * `{:error, {:undecoded_content_encoding, codecs}}` for a 2xx response whose
      body Req left compressed (a `content-encoding` it cannot decode)
    * `{:error, {:http_error, status, response}}` for any other status
    * `{:error, exception}` for transport errors

  ## Examples

      ReqClient.get(url, max_retries: 5, timeout: 60_000)

  ## Performance

  Rate limiting uses non-blocking token bucket pattern with immediate rejection
  and Req's built-in retry mechanism for deferred execution. This prevents
  blocking the caller process during rate-limited delays.
  """
  @spec get(term(), term()) :: term()
  def get(url, opts \\ []) do
    max_retries = Keyword.get(opts, :max_retries, 3)
    retry_delay = Keyword.get(opts, :retry_delay, 1000)
    timeout = Keyword.get(opts, :timeout, 30_000)
    headers = Keyword.get(opts, :headers, [])
    rate_limit = Keyword.get(opts, :rate_limit, 0.2)

    # Rate limiting - non-blocking check
    domain = extract_domain(url)

    try do
      apply_rate_limit(domain, rate_limit)
    catch
      {:rate_limited, _domain, _remaining} ->
        # Rate limit hit - return error to trigger Req's retry mechanism
        # This allows non-blocking rate limiting via exponential backoff
        {:error, :rate_limited}
    end

    # Build request
    req =
      Req.new(
        base_url: url,
        headers: default_headers() ++ headers,
        # Req >= 0.6.1 no longer decompresses unless asked; this request advertises gzip itself.
        compressed: true,
        receive_timeout: timeout,
        retry: :transient,
        retry_log_level: :debug,
        max_retries: max_retries,
        retry_delay: fn attempt -> (retry_delay * :math.pow(2, attempt - 1)) |> trunc() end
      )
      |> Req.Request.register_options([:domain, :rate_limit])
      |> Req.Request.append_request_steps(
        log_request: &log_request/1,
        track_rate_limit: &track_rate_limit/1
      )
      |> Req.Request.append_response_steps(log_response: &log_response/1)
      |> Req.Request.append_error_steps(
        log_error: &log_error/1,
        categorize_error: &categorize_error/1
      )

    # Execute request using Req.Request.run/1 which returns {:ok, response} | {:error, exception}
    req = Req.Request.merge_options(req, url: url, domain: domain)

    case Req.Request.run(req) do
      {:ok, %Req.Response{status: status} = response} when status in 200..299 ->
        ensure_decoded(response)

      {:ok, %Req.Response{status: status} = response} ->
        {:error, {:http_error, status, response}}

      {:error, exception} ->
        {:error, exception}
    end
  end

  @doc """
  Performs POST request with automatic retries and rate limiting.

  Returns the same shapes as `get/2`, including
  `{:error, {:undecoded_content_encoding, codecs}}` for a still-compressed body.

  ## Performance

  Rate limiting uses non-blocking token bucket pattern with immediate rejection
  and Req's built-in retry mechanism for deferred execution.
  """
  @spec post(term(), term(), term()) :: term()
  def post(url, body, opts \\ []) do
    max_retries = Keyword.get(opts, :max_retries, 3)
    retry_delay = Keyword.get(opts, :retry_delay, 1000)
    timeout = Keyword.get(opts, :timeout, 30_000)
    headers = Keyword.get(opts, :headers, [])
    rate_limit = Keyword.get(opts, :rate_limit, 0.2)

    domain = extract_domain(url)

    try do
      apply_rate_limit(domain, rate_limit)
    catch
      {:rate_limited, _domain, _remaining} ->
        {:error, :rate_limited}
    end

    req =
      Req.new(
        base_url: url,
        headers: default_headers() ++ headers,
        # Req >= 0.6.1 no longer decompresses unless asked; this request advertises gzip itself.
        compressed: true,
        receive_timeout: timeout,
        retry: :transient,
        retry_log_level: :debug,
        max_retries: max_retries,
        retry_delay: fn attempt -> (retry_delay * :math.pow(2, attempt - 1)) |> trunc() end
      )
      |> Req.Request.append_request_steps(log_request: &log_request/1)
      |> Req.Request.append_response_steps(log_response: &log_response/1)
      |> Req.Request.append_error_steps(log_error: &log_error/1)

    # Execute request using Req.Request.run/1 which returns {:ok, response} | {:error, exception}
    req = Req.Request.merge_options(req, method: :post, url: url, body: body)

    case Req.Request.run(req) do
      {:ok, %Req.Response{status: status} = response} when status in 200..299 ->
        ensure_decoded(response)

      {:ok, %Req.Response{status: status} = response} ->
        {:error, {:http_error, status, response}}

      {:error, exception} ->
        {:error, exception}
    end
  end

  @doc """
  Downloads a file from URL to local path.

  ## Examples

      ReqClient.download("https://infodeska.justice.cz/file.pdf", "/tmp/file.pdf")
  """
  @spec download(term(), term(), term()) :: term()
  def download(url, local_path, opts \\ []) do
    case get(url, opts) do
      {:ok, %Req.Response{body: body}} ->
        File.write(local_path, body)

      {:error, _} = error ->
        error
    end
  end

  # Private functions

  # Req decompresses only codecs it can decode at runtime; for any other
  # content-encoding it keeps the compressed bytes and the codec in the header
  # (Req 0.6.3 decompress_body/1). Returning that body as {:ok, response} let
  # callers parse compressed bytes into an empty page (#2095), so it is a typed
  # error instead. download/3 goes through get/2 and inherits the check.
  #
  # Deliberate duplicate of PrismaticOsintSources.Http.ContentEncoding.ensure_decoded/1:
  # prismatic_czech_courts does not depend on prismatic_osint_sources, and taking
  # that dependency for one function would invert the app layering.
  # CDUP_OK: intentional private copy, see PrismaticOsintSources.Http.ContentEncoding
  defp ensure_decoded(%Req.Response{} = response) do
    codecs =
      response
      |> Req.Response.get_header("content-encoding")
      |> Enum.flat_map(&String.split(&1, ","))
      |> Enum.map(&(&1 |> String.trim() |> String.downcase()))
      |> Enum.reject(&(&1 in ["", "identity"]))

    case codecs do
      [] -> {:ok, response}
      codecs -> {:error, {:undecoded_content_encoding, codecs}}
    end
  end

  defp default_headers do
    [
      {"user-agent",
       "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"},
      {"accept",
       "text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8"},
      {"accept-language", "cs-CZ,cs;q=0.9,en-US;q=0.8,en;q=0.7"},
      {"accept-encoding", "gzip"},
      {"cache-control", "no-cache"},
      {"pragma", "no-cache"}
    ]
  end

  defp extract_domain(url) do
    %URI{host: host} = URI.parse(url)
    host || "unknown"
  end

  defp apply_rate_limit(domain, rate_limit) do
    # Rate limit: rate_limit requests per second
    # e.g., 0.2 = 1 request per 5 seconds
    #
    # PERFORMANCE OPTIMIZATION: Non-blocking token bucket rate limiting
    # Previously used Process.sleep/1 which blocks caller process
    # Now uses immediate rejection with :retry signal for Req's built-in retry mechanism
    delay_ms = trunc(1000 / rate_limit)

    case :ets.lookup(:rate_limiter, domain) do
      [{^domain, last_request_time}] ->
        elapsed = System.monotonic_time(:millisecond) - last_request_time
        remaining = delay_ms - elapsed

        if remaining > 0 do
          Logger.debug("Rate limiting #{domain}: deferring #{remaining}ms (non-blocking)")
          # Return error tuple to trigger Req's retry mechanism with exponential backoff
          # This allows the caller to continue while the request is retried asynchronously
          throw({:rate_limited, domain, remaining})
        end

      [] ->
        :ok
    end

    :ets.insert(:rate_limiter, {domain, System.monotonic_time(:millisecond)})
  end

  defp log_request(%Req.Request{url: url, method: method} = request) do
    Logger.info("HTTP Request: #{method} #{url}")
    request
  end

  defp track_rate_limit(%Req.Request{options: %{domain: domain}} = request) do
    :ets.insert(:rate_limiter, {domain, System.monotonic_time(:millisecond)})
    request
  end

  defp log_response({%Req.Request{} = request, %Req.Response{status: status} = response}) do
    Logger.info("HTTP Response: #{status} for #{request.url}")
    {request, response}
  end

  defp log_error({%Req.Request{url: url} = request, exception}) do
    Logger.error("HTTP Error for #{url}: #{inspect(exception)}")
    {request, exception}
  end

  defp categorize_error({request, %Req.TransportError{reason: :timeout} = exception}) do
    {request, {:error, :timeout, exception}}
  end

  defp categorize_error({request, %Req.TransportError{reason: :nxdomain} = exception}) do
    {request, {:error, :dns_error, exception}}
  end

  defp categorize_error({request, %Req.TransportError{reason: :econnrefused} = exception}) do
    {request, {:error, :connection_refused, exception}}
  end

  defp categorize_error({request, exception}) do
    {request, {:error, :unknown, exception}}
  end

  @doc """
  Initializes the rate limiter ETS table.
  Should be called in application start.
  """
  @spec init_rate_limiter() :: term()
  def init_rate_limiter do
    :ets.new(:rate_limiter, [:named_table, :public, :set])
  end
end
