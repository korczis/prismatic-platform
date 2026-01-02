defmodule PrismaticOsintSources.Adapters.Global.TinEye do
  @moduledoc """
  TinEye OSINT adapter for reverse image search intelligence.

  TinEye provides reverse image search to find where images
  appear online and track image usage.

  ## Features

  - **Reverse Image Search**: Find image sources
  - **Image Tracking**: Monitor image usage
  - **Oldest Match**: Find original source
  - **Size Variants**: Discover different resolutions
  - **Domain Analysis**: Where images appear

  ## API Documentation

  - https://services.tineye.com/developers/
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = TinEye.init(api_key: "your-key")
      {:ok, findings} = TinEye.run("https://example.com/image.jpg", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.tineye.com/rest"
  @default_timeout 60_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :tineye

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.TinEye.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.TinEye.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.TinEye.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("TINEYE_API_KEY")

    if is_nil(api_key) or api_key == "" do
      {:error, :missing_api_key}
    else
      {:ok,
       %{
         api_key: api_key,
         base_url: Keyword.get(opts, :base_url, @default_base_url),
         timeout: Keyword.get(opts, :timeout, @default_timeout)
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.TinEye.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TinEye.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TinEye.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("tineye"),
           {:ok, image_url} <- parse_subject(subject),
           {:ok, data} <- search_by_url(image_url, state) do
        findings = build_findings(image_url, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Search by image URL.
  """
  @spec search_by_url(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search by url.

    iex> PrismaticOsintSources.Adapters.Global.TinEye.search_by_url("https://example.com/1", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TinEye.search_by_url("https://example.com/2", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TinEye.search_by_url("https://example.com/3", %{})
    result
  """
  def search_by_url(image_url, state) do
    url = "#{state.base_url}/search/?image_url=#{URI.encode(image_url)}"
    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"x-api-key", String.to_charlist(state.api_key)},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("TinEye API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("TinEye HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    if String.starts_with?(subject, "http") do
      {:ok, subject}
    else
      {:error, :invalid_url}
    end
  end

  defp parse_subject(%{url: url}), do: parse_subject(url)
  defp parse_subject(%{image_url: url}), do: parse_subject(url)
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(image_url, data) do
    results = Map.get(data, "results") || %{}
    matches = Map.get(results, "matches") || []
    total_results = Map.get(results, "total_results", 0)

    # Extract unique domains
    domains =
      matches
      |> Enum.map(fn m -> get_in(m, ["domain"]) end)
      |> Enum.filter(& &1)
      |> Enum.frequencies()

    # Find oldest match
    oldest =
      matches
      |> Enum.filter(fn m -> Map.get(m, "crawl_date") end)
      |> Enum.sort_by(fn m -> Map.get(m, "crawl_date") end)
      |> List.first()

    [
      Finding.new(
        title: "TinEye: #{truncate(image_url, 40)} - #{total_results} matches",
        snippet: build_snippet(total_results, domains, oldest),
        category: :technical,
        risk_level: :low,
        confidence: 0.90,
        source_type: :search_engine,
        source_ref: "https://tineye.com/",
        metadata: %{
          provider: "tineye",
          image_url: image_url,
          total_results: total_results,
          domain_count: map_size(domains),
          domains: domains,
          oldest_match:
            if(oldest,
              do: %{
                domain: Map.get(oldest, "domain"),
                crawl_date: Map.get(oldest, "crawl_date"),
                backlink: get_in(oldest, ["backlinks", Access.at(0), "url"])
              }
            ),
          matches:
            matches
            |> Enum.take(20)
            |> Enum.map(fn m ->
              %{
                domain: Map.get(m, "domain"),
                crawl_date: Map.get(m, "crawl_date"),
                image_url: Map.get(m, "image_url"),
                width: Map.get(m, "width"),
                height: Map.get(m, "height"),
                backlink: get_in(m, ["backlinks", Access.at(0), "url"])
              }
            end)
        }
      )
    ]
  end

  @spec build_snippet(integer(), map(), map() | nil) :: String.t()
  defp build_snippet(0, _domains, _oldest) do
    "No matches found - image may be unique or not indexed."
  end

  defp build_snippet(total, domains, oldest) do
    top_domains =
      domains
      |> Enum.sort_by(fn {_k, v} -> -v end)
      |> Enum.take(3)
      |> Enum.map(fn {d, c} -> "#{d}: #{c}" end)
      |> Enum.join(", ")

    oldest_str =
      if oldest, do: "Oldest: #{Map.get(oldest, "crawl_date")}", else: "Oldest: Unknown"

    """
    Matches: #{total} across #{map_size(domains)} domains
    Top domains: #{top_domains}
    #{oldest_str}
    """
    |> String.trim()
  end

  @spec truncate(String.t(), integer()) :: String.t()
  defp truncate(string, length) do
    if String.length(string) > length do
      String.slice(string, 0, length) <> "..."
    else
      string
    end
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  @spec emit_telemetry(term(), integer()) :: :ok
  defp emit_telemetry(result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, findings} -> {:success, %{findings_count: length(findings)}}
        {:error, reason} -> {:error, %{error_reason: inspect(reason)}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :provider, :run],
      %{duration: duration},
      %{provider: :tineye, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
