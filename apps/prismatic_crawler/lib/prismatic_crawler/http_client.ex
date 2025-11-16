defmodule PrismaticCrawler.HttpClient do
  @moduledoc """
  HTTP client with intelligent retry logic, rate limiting, and robust error handling.
  """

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

  defp perform_request(method, url, body, headers, timeout, retries) do
    request = build_request(method, url, body, headers)

    case Finch.request(request, PrismaticCrawler.Finch, timeout: timeout) do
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
      {"Accept-Encoding", "gzip, deflate"},
      {"DNT", "1"},
      {"Connection", "keep-alive"},
      {"Cache-Control", "no-cache"}
    ]

    all_headers = Enum.uniq_by(headers ++ default_headers, fn {key, _} -> key end)

    Finch.build(method, url, all_headers, body)
  end

  defp handle_response(%{status: status} = _response, method, url, body, headers, timeout, retries)
       when status in [429, 503, 502, 504] and retries > 0 do

    delay = calculate_exponential_backoff(retries)
    Logger.warning("Received #{status}, retrying in #{delay}ms")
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

  defp handle_response(%{status: 301, headers: response_headers} = _response, method, _url, body, headers, timeout, retries) do
    case find_location_header(response_headers) do
      nil ->
        {:error, :redirect_without_location}

      redirect_url ->
        Logger.info("Following redirect to: #{redirect_url}")
        perform_request(method, redirect_url, body, headers, timeout, retries)
    end
  end

  defp handle_response(%{status: 302, headers: response_headers} = _response, method, _url, body, headers, timeout, retries) do
    case find_location_header(response_headers) do
      nil ->
        {:error, :redirect_without_location}

      redirect_url ->
        Logger.info("Following redirect to: #{redirect_url}")
        perform_request(method, redirect_url, body, headers, timeout, retries)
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
    @base_delay * :math.pow(2, base) |> round()
  end
end
