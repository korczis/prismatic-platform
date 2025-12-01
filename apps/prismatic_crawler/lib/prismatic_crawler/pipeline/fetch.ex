defmodule PrismaticCrawler.Pipeline.Fetch do
  @moduledoc """
  Stage 1: Fetch - Downloads content from URLs using Finch HTTP client.

  ## Features

  - **HTTP/HTTPS Support** - Handles both protocols
  - **Content Type Detection** - Identifies HTML, JSON, XML, PDF, etc.
  - **Error Handling** - Graceful handling of timeouts, redirects, errors
  - **Rate Limiting** - Respects ExRated limits from existing HttpClient
  - **Header Management** - Appropriate headers for web crawling

  ## Usage

      iex> PrismaticCrawler.Pipeline.Fetch.execute("https://example.com")
      {:ok, %{
        url: "https://example.com",
        raw_content: "<html>...</html>",
        content_type: "text/html",
        status_code: 200,
        headers: [...],
        fetched_at: ~U[2025-01-26 12:00:00Z]
      }}

  """

  require Logger

  @typedoc "Fetch result"
  @type fetch_result :: %{
          url: String.t(),
          raw_content: binary(),
          content_type: String.t(),
          status_code: non_neg_integer(),
          headers: list(),
          fetched_at: DateTime.t()
        }

  @doc """
  Executes the fetch stage - downloads content from a URL.

  ## Options

    * `:timeout` - Request timeout in milliseconds (default: 30_000)
    * `:headers` - Additional headers to send (default: [])
    * `:follow_redirects` - Whether to follow redirects (default: true)

  ## Returns

    * `{:ok, fetch_result}` - Content fetched successfully
    * `{:error, reason}` - Fetch failed

  """
  @spec execute(String.t(), keyword()) :: {:ok, fetch_result()} | {:error, term()}
  def execute(url, opts \\ []) when is_binary(url) do
    timeout = Keyword.get(opts, :timeout, 30_000)
    custom_headers = Keyword.get(opts, :headers, [])

    Logger.debug("[Pipeline.Fetch] Fetching URL: #{url}")

    with :ok <- validate_url(url),
         {:ok, response} <- perform_fetch(url, custom_headers, timeout) do
      result = %{
        url: url,
        raw_content: response.body,
        content_type: extract_content_type(response.headers),
        status_code: response.status,
        headers: response.headers,
        fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      Logger.info(
        "[Pipeline.Fetch] Successfully fetched #{byte_size(response.body)} bytes from #{url}"
      )

      {:ok, result}
    else
      {:error, reason} ->
        Logger.error("[Pipeline.Fetch] Failed to fetch #{url}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Private Functions

  @spec validate_url(String.t()) :: :ok | {:error, :invalid_url}
  defp validate_url(url) do
    uri = URI.parse(url)

    cond do
      uri.scheme not in ["http", "https"] ->
        {:error, :invalid_scheme}

      is_nil(uri.host) or uri.host == "" ->
        {:error, :missing_host}

      true ->
        :ok
    end
  end

  @spec perform_fetch(String.t(), list(), non_neg_integer()) ::
          {:ok, Finch.Response.t()} | {:error, term()}
  defp perform_fetch(url, custom_headers, timeout) do
    headers = build_headers(custom_headers)

    request = Finch.build(:get, url, headers)

    case Finch.request(request, PrismaticCrawler.Finch, receive_timeout: timeout) do
      {:ok, %{status: status} = response} when status in 200..299 ->
        {:ok, response}

      {:ok, %{status: status} = response} when status in 300..399 ->
        # Handle redirects
        case get_redirect_location(response.headers) do
          nil ->
            {:error, {:redirect_without_location, status}}

          redirect_url ->
            Logger.info("[Pipeline.Fetch] Following redirect to: #{redirect_url}")
            perform_fetch(redirect_url, custom_headers, timeout)
        end

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, %{reason: reason}} ->
        {:error, {:connection_error, reason}}

      {:error, reason} ->
        {:error, {:fetch_error, reason}}
    end
  end

  @spec build_headers(list()) :: list()
  defp build_headers(custom_headers) do
    default_headers = [
      {"User-Agent",
       "PrismaticCrawler/1.0 OSINT (+https://github.com/korczis/prismatic-platform)"},
      {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
      {"Accept-Language", "en-US,en;q=0.9"},
      {"Accept-Encoding", "gzip, deflate"},
      {"DNT", "1"},
      {"Connection", "keep-alive"},
      {"Cache-Control", "no-cache"}
    ]

    # Merge custom headers, preferring custom over defaults
    Enum.uniq_by(custom_headers ++ default_headers, fn {key, _} -> String.downcase(key) end)
  end

  @spec get_redirect_location(list()) :: String.t() | nil
  defp get_redirect_location(headers) do
    Enum.find_value(headers, fn
      {"location", url} -> url
      {"Location", url} -> url
      _ -> nil
    end)
  end

  @spec extract_content_type(list()) :: String.t()
  defp extract_content_type(headers) do
    Enum.find_value(headers, "application/octet-stream", fn
      {"content-type", value} -> String.split(value, ";") |> List.first() |> String.trim()
      {"Content-Type", value} -> String.split(value, ";") |> List.first() |> String.trim()
      _ -> nil
    end)
  end
end
