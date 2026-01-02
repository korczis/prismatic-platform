defmodule PrismaticOsintSources.Adapters.Global.Ahmia do
  @moduledoc """
  Ahmia OSINT adapter for Tor hidden services search.

  Ahmia is a search engine for .onion sites on the Tor network,
  providing indexed content from the dark web.

  ## Features

  - **Hidden Service Search**: Search .onion sites
  - **Content Indexing**: Indexed dark web pages
  - **Filtering**: Excludes known abuse content
  - **Statistics**: Service availability data
  - **API Access**: Public search API

  ## API Documentation

  - https://ahmia.fi/documentation/
  - Rate Limits: Be respectful, public service

  ## Usage

      {:ok, state} = Ahmia.init([])
      {:ok, findings} = Ahmia.run("marketplace drugs", state)

  Note: This adapter is for OSINT research only. All searches are
  logged and filtered for illegal content.

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://ahmia.fi"
  @default_timeout 30_000

  # High-risk keywords for darknet content
  @high_risk_keywords [
    "marketplace",
    "drugs",
    "weapons",
    "fraud",
    "carding",
    "hacking",
    "ransomware",
    "exploit"
  ]

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :ahmia

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.Ahmia.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Ahmia.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Ahmia.init([])
    result
  """
  def init(opts) do
    {:ok,
     %{
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.Ahmia.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Ahmia.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Ahmia.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("ahmia"),
           {:ok, query} <- parse_subject(subject),
           {:ok, data} <- search(query, state) do
        findings = build_findings(query, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Search for .onion sites.
  """
  @spec search(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Global.Ahmia.search(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Ahmia.search(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Ahmia.search(arg_3, %{})
    result
  """
  def search(query, state) do
    url = "#{state.base_url}/search/?q=#{URI.encode(query)}"
    get_html_request(url, state)
  end

  @doc """
  Get statistics about indexed onion services.
  """
  @spec get_stats(state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets stats given state.

    iex> PrismaticOsintSources.Adapters.Global.Ahmia.get_stats(%{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Ahmia.get_stats(%{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Ahmia.get_stats(%{})
    {:ok, result}
  """
  def get_stats(state) do
    url = "#{state.base_url}/stats/onions"
    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0 (Research)"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Ahmia API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Ahmia HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @spec get_html_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_html_request(url, state) do
    headers = [
      {~c"Accept", ~c"text/html"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0 (Research)"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        html = List.to_string(body)
        {:ok, parse_search_results(html)}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Ahmia error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Ahmia HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @spec parse_search_results(String.t()) :: map()
  defp parse_search_results(html) do
    # Parse HTML search results
    results = extract_results(html)
    %{"results" => results, "count" => length(results)}
  end

  @spec extract_results(String.t()) :: [map()]
  defp extract_results(html) do
    # Extract search result entries using regex
    # Pattern for Ahmia search results
    result_pattern =
      ~r/<li class="result"[^>]*>.*?<a href="([^"]+)"[^>]*>([^<]+)<\/a>.*?<p[^>]*>([^<]*)<\/p>/s

    Regex.scan(result_pattern, html)
    |> Enum.map(fn [_full, url, title, description] ->
      # Extract onion address if present
      onion_match = Regex.run(~r/([a-z2-7]{16,56}\.onion)/, url)
      onion_address = if onion_match, do: Enum.at(onion_match, 1)

      %{
        "url" => String.trim(url),
        "title" => HtmlEntities.decode(String.trim(title)),
        "description" => HtmlEntities.decode(String.trim(description)),
        "onion_address" => onion_address
      }
    end)
    |> Enum.take(50)
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    {:ok, subject}
  end

  defp parse_subject(%{query: query}), do: {:ok, query}
  defp parse_subject(%{search: query}), do: {:ok, query}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(query, data) do
    results = Map.get(data, "results") || []
    count = Map.get(data, "count", 0)

    query_lower = String.downcase(query)
    has_high_risk = Enum.any?(@high_risk_keywords, &String.contains?(query_lower, &1))

    [
      Finding.new(
        title: "Ahmia: \"#{truncate(query, 30)}\" - #{count} dark web results",
        snippet: build_snippet(query, count, results),
        category: :technical,
        risk_level: if(has_high_risk, do: :high, else: :medium),
        confidence: 0.80,
        source_type: :search_engine,
        source_ref: "https://ahmia.fi/search/?q=#{URI.encode(query)}",
        metadata: %{
          provider: "ahmia",
          query: query,
          result_count: count,
          results:
            results
            |> Enum.take(20)
            |> Enum.map(fn r ->
              %{
                title: Map.get(r, "title"),
                url: Map.get(r, "url"),
                onion_address: Map.get(r, "onion_address"),
                description: truncate(Map.get(r, "description"), 200)
              }
            end),
          onion_addresses:
            results
            |> Enum.map(&Map.get(&1, "onion_address"))
            |> Enum.filter(& &1)
            |> Enum.uniq()
            |> Enum.take(10),
          has_high_risk_keywords: has_high_risk,
          search_type: "dark_web"
        }
      )
    ]
  end

  @spec build_snippet(String.t(), integer(), [map()]) :: String.t()
  defp build_snippet(_query, 0, _results) do
    "No dark web results found."
  end

  defp build_snippet(_query, count, results) do
    top_results =
      results
      |> Enum.take(3)
      |> Enum.map(&Map.get(&1, "title", "Untitled"))
      |> Enum.join(", ")

    onion_count =
      results
      |> Enum.map(&Map.get(&1, "onion_address"))
      |> Enum.filter(& &1)
      |> Enum.uniq()
      |> length()

    """
    Found #{count} results across #{onion_count} .onion sites
    Top results: #{truncate(top_results, 100)}
    ⚠️ Dark web content - use with caution
    """
    |> String.trim()
  end

  @spec truncate(String.t() | nil, integer()) :: String.t()
  defp truncate(nil, _length), do: ""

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
      %{provider: :ahmia, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end

# Note: Uses HtmlEntities module from exploit_db.ex
