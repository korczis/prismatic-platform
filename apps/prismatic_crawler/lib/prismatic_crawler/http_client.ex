defmodule PrismaticCrawler.HttpClient do
  @moduledoc """
  HTTP client with intelligent retry logic, rate limiting, and robust error handling.
  """

  alias PrismaticCrawler.ContentEncoding

  require Logger

  @default_timeout 30_000
  @max_retries 3
  @base_delay 1000

  @doc """
  Perform GET request with intelligent retry and rate limiting.
  """
  @spec get(term(), term()) :: term()
  def get(url, headers \\ [], opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    retries = Keyword.get(opts, :retries, @max_retries)

    # Ensure ExRated is properly initialized
    ensure_ex_rated_initialized()

    # Rate limiting check
    case ExRated.check_rate(:crawler_rate_limit, 60_000, 30) do
      {:ok, _count} ->
        perform_request(:get, url, "", headers, timeout, retries)

      {:error, _limit} ->
        Logger.warning("Rate limit exceeded, waiting...")
        # Non-blocking delay
        ref = make_ref()
        Process.send_after(self(), {__MODULE__, :rate_limit_delay_complete, ref}, 2000)

        receive do
          {__MODULE__, :rate_limit_delay_complete, ^ref} -> :ok
        after
          2100 -> :ok
        end

        get(url, headers, opts)
    end
  end

  @doc """
  Perform POST request with intelligent retry and rate limiting.
  """
  @spec post(term(), term(), term()) :: term()
  def post(url, body, headers \\ [], opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    retries = Keyword.get(opts, :retries, @max_retries)

    case ExRated.check_rate(:crawler_rate_limit, 60_000, 30) do
      {:ok, _count} ->
        perform_request(:post, url, body, headers, timeout, retries)

      {:error, _limit} ->
        Logger.warning("Rate limit exceeded, waiting...")
        # Non-blocking delay
        ref = make_ref()
        Process.send_after(self(), {__MODULE__, :rate_limit_delay_complete, ref}, 2000)

        receive do
          {__MODULE__, :rate_limit_delay_complete, ^ref} -> :ok
        after
          2100 -> :ok
        end

        post(url, body, headers, opts)
    end
  end

  @doc """
  Perform DELETE request with intelligent retry and rate limiting.
  """
  @spec delete(term(), term()) :: term()
  def delete(url, headers \\ [], opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    retries = Keyword.get(opts, :retries, @max_retries)

    # Ensure ExRated is properly initialized
    ensure_ex_rated_initialized()

    # Rate limiting check
    case ExRated.check_rate(:crawler_rate_limit, 60_000, 30) do
      {:ok, _count} ->
        perform_request(:delete, url, "", headers, timeout, retries)

      {:error, _limit} ->
        Logger.warning("Rate limit exceeded, waiting...")
        # Non-blocking delay
        ref = make_ref()
        Process.send_after(self(), {__MODULE__, :rate_limit_delay_complete, ref}, 2000)

        receive do
          {__MODULE__, :rate_limit_delay_complete, ^ref} -> :ok
        after
          2100 -> :ok
        end

        delete(url, headers, opts)
    end
  end

  defp perform_request(method, url, body, headers, timeout, retries) do
    request = build_request(method, url, body, headers)

    # Finch (0.23 locked) validates request options and raised ArgumentError on
    # the unknown :timeout this used to pass, so no request ever went out.
    case Finch.request(request, PrismaticCrawler.Finch, receive_timeout: timeout) do
      {:ok, response} ->
        handle_response(response, method, url, body, headers, timeout, retries)

      {:error, reason} when retries > 0 ->
        Logger.warning("Request failed, retrying in #{@base_delay}ms: #{inspect(reason)}")
        # Non-blocking delay
        ref = make_ref()
        Process.send_after(self(), {__MODULE__, :retry_delay_complete, ref}, @base_delay)

        receive do
          {__MODULE__, :retry_delay_complete, ^ref} -> :ok
        after
          @base_delay + 100 -> :ok
        end

        perform_request(method, url, body, headers, timeout, retries - 1)

      {:error, reason} ->
        Logger.error("Request failed after all retries: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp build_request(method, url, body, headers) do
    default_headers = [
      {"User-Agent", "PrismaticCrawler/1.0 Business Intelligence (+https://github.com/korczis/prismatic)"},
      {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
      {"Accept-Language", "cs,en;q=0.9"},
      # Finch hands back the body as sent and decompresses nothing; advertising
      # gzip or deflate got compressed bytes parsed as an empty page (#2095).
      {"Accept-Encoding", "identity"},
      {"DNT", "1"},
      {"Connection", "keep-alive"},
      {"Cache-Control", "no-cache"}
    ]

    all_headers = Enum.uniq_by(headers ++ default_headers, fn {key, _} -> key end)

    Finch.build(method, url, all_headers, body)
  end

  defp handle_response(
         %{status: status, headers: response_headers} = _response,
         method,
         url,
         body,
         headers,
         timeout,
         retries
       )
       when status in [429, 503, 502, 504] and retries > 0 do
    # Check for Retry-After header (RFC 7231)
    delay =
      case find_retry_after_header(response_headers) do
        nil ->
          # No Retry-After header, use exponential backoff
          calculate_exponential_backoff(retries)

        retry_after_value ->
          # Parse Retry-After header (seconds or HTTP date)
          parse_retry_after(retry_after_value, retries)
      end

    Logger.warning(
      "Received #{status}, retrying in #{delay}ms (#{if find_retry_after_header(response_headers), do: "server-specified", else: "exponential backoff"})"
    )

    # Non-blocking delay
    ref = make_ref()
    Process.send_after(self(), {__MODULE__, :backoff_delay_complete, ref}, delay)

    receive do
      {__MODULE__, :backoff_delay_complete, ^ref} -> :ok
    after
      delay + 100 -> :ok
    end

    perform_request(method, url, body, headers, timeout, retries - 1)
  end

  defp handle_response(
         %{status: 301, headers: response_headers} = _response,
         method,
         _url,
         body,
         headers,
         timeout,
         retries
       ) do
    case find_location_header(response_headers) do
      nil ->
        {:error, :redirect_without_location}

      redirect_url ->
        Logger.info("Following redirect to: #{redirect_url}")
        perform_request(method, redirect_url, body, headers, timeout, retries)
    end
  end

  defp handle_response(
         %{status: 302, headers: response_headers} = _response,
         method,
         _url,
         body,
         headers,
         timeout,
         retries
       ) do
    case find_location_header(response_headers) do
      nil ->
        {:error, :redirect_without_location}

      redirect_url ->
        Logger.info("Following redirect to: #{redirect_url}")
        perform_request(method, redirect_url, body, headers, timeout, retries)
    end
  end

  # Finch decodes nothing: a 2xx body whose content-encoding names anything but
  # identity is still compressed and would parse as an empty page (#2095).
  defp handle_response(%{status: status} = response, _method, url, _body, _headers, _, _) when status in 200..299 do
    with {:error, {:undecoded_content_encoding, codecs}} = error <-
           ContentEncoding.ensure_identity(response) do
      Logger.error("Response from #{url} is still #{Enum.join(codecs, ", ")}-encoded")
      error
    end
  end

  defp handle_response(response, _method, _url, _body, _headers, _timeout, _retries) do
    {:ok, response}
  end

  defp find_location_header(headers) do
    Enum.find_value(headers, fn
      {"location", url} -> url
      {"Location", url} -> url
      _ -> nil
    end)
  end

  defp calculate_exponential_backoff(retries_left) do
    base = @max_retries - retries_left + 1
    base_delay = (@base_delay * :math.pow(2, base)) |> round()

    # Add jitter (0-50% of base delay) to prevent thundering herd
    jitter = :rand.uniform(div(base_delay, 2))

    base_delay + jitter
  end

  defp find_retry_after_header(headers) do
    Enum.find_value(headers, fn
      {"retry-after", value} -> value
      {"Retry-After", value} -> value
      _ -> nil
    end)
  end

  defp parse_retry_after(retry_after_value, retries_left) do
    case Integer.parse(retry_after_value) do
      {seconds, _} when seconds > 0 ->
        # Retry-After is in seconds
        # Cap at reasonable maximum (5 minutes)
        min(seconds * 1000, 300_000)

      _ ->
        # Retry-After is HTTP date format or invalid
        # Fall back to exponential backoff
        Logger.warning("Could not parse Retry-After header: #{retry_after_value}, using exponential backoff")
        calculate_exponential_backoff(retries_left)
    end
  end

  # Ensure ExRated is properly initialized
  defp ensure_ex_rated_initialized do
    # Try a dummy call to see if ExRated is working
    ExRated.check_rate(:test_bucket, 1000, 1)
  rescue
    ArgumentError ->
      # ExRated not properly initialized, start it
      Logger.debug("Initializing ExRated...")
      Application.ensure_all_started(:ex_rated)
      # Use backoff strategy with process message instead of blocking sleep
      wait_for_ex_rated_ready(50, 5)
  end

  # Non-blocking wait for ExRated to be ready
  defp wait_for_ex_rated_ready(delay_ms, max_attempts) do
    case try_ex_rated() do
      :ok ->
        :ok

      :not_ready when max_attempts > 0 ->
        Process.send_after(self(), :retry_ex_rated, delay_ms)

        receive do
          :retry_ex_rated ->
            wait_for_ex_rated_ready(delay_ms, max_attempts - 1)
        after
          delay_ms * 2 ->
            Logger.warning("ExRated initialization timeout, proceeding anyway")
            :timeout
        end

      :not_ready ->
        Logger.warning("ExRated failed to initialize after retries")
        :failed
    end
  end

  defp try_ex_rated do
    ExRated.check_rate(:test_bucket, 1000, 1)
    :ok
  rescue
    ArgumentError ->
      :not_ready
  end
end
