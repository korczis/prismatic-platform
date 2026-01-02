defmodule PrismaticOsintSources.Adapters.Global.GDELT do
  @moduledoc """
  GDELT OSINT adapter for global event monitoring.

  GDELT (Global Database of Events, Language, and Tone) monitors
  broadcast, print, and web news worldwide in real-time.

  ## Features

  - **Event Tracking**: Real-time global event monitoring
  - **Geo Search**: Geographic event search
  - **Theme Analysis**: Topic and theme extraction
  - **Tone Analysis**: Sentiment and tone metrics
  - **Network Analysis**: Actor and location networks

  ## API Documentation

  - https://blog.gdeltproject.org/gdelt-doc-2-0-api-debuts/
  - Rate Limits: Fair use, no official limits

  ## Usage

      {:ok, state} = GDELT.init([])
      {:ok, findings} = GDELT.run("search query", state)

  Note: GDELT's API is free and doesn't require authentication.

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.gdeltproject.org/api/v2"
  @default_timeout 60_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :gdelt

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.GDELT.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.GDELT.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.GDELT.init([])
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

    iex> PrismaticOsintSources.Adapters.Global.GDELT.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GDELT.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GDELT.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("gdelt"),
           {:ok, query, opts} <- parse_subject(subject),
           {:ok, data} <- search_doc(query, opts, state) do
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
  Search GDELT documents.
  """
  @spec search_doc(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search doc.

    iex> PrismaticOsintSources.Adapters.Global.GDELT.search_doc(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GDELT.search_doc(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GDELT.search_doc(arg_3, arg_3, %{})
    result
  """
  def search_doc(query, opts \\ [], state) do
    params =
      [
        {"query", query},
        {"mode", Keyword.get(opts, :mode, "ArtList")},
        {"maxrecords", to_string(Keyword.get(opts, :max_records, 75))},
        {"format", "json"}
      ]
      |> add_optional_params(opts)

    query_string = URI.encode_query(params)
    url = "#{state.base_url}/doc/doc?#{query_string}"

    get_request(url, state)
  end

  @doc """
  Search GDELT geographic data.
  """
  @spec search_geo(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search geo.

    iex> PrismaticOsintSources.Adapters.Global.GDELT.search_geo(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GDELT.search_geo(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GDELT.search_geo(arg_3, arg_3, %{})
    result
  """
  def search_geo(query, opts \\ [], state) do
    params =
      [
        {"query", query},
        {"format", "GeoJSON"}
      ]
      |> add_optional_params(opts)

    query_string = URI.encode_query(params)
    url = "#{state.base_url}/geo/geo?#{query_string}"

    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec add_optional_params([{String.t(), String.t()}], keyword()) :: [{String.t(), String.t()}]
  defp add_optional_params(params, opts) do
    optional_mappings = [
      {:timespan, "timespan"},
      {:sourcelang, "sourcelang"},
      {:sourcecountry, "sourcecountry"},
      {:theme, "theme"},
      {:near, "near"},
      {:sort, "sort"}
    ]

    Enum.reduce(optional_mappings, params, fn {key, param_name}, acc ->
      case Keyword.get(opts, key) do
        nil -> acc
        value -> [{param_name, to_string(value)} | acc]
      end
    end)
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("GDELT API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("GDELT HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t(), keyword()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    {:ok, subject, []}
  end

  defp parse_subject(%{query: query} = map) when is_binary(query) do
    opts =
      map
      |> Map.drop([:query])
      |> Enum.map(fn {k, v} -> {k, v} end)

    {:ok, query, opts}
  end

  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(query, data) do
    articles = Map.get(data, "articles") || []

    # Analyze sources and countries
    source_counts =
      articles
      |> Enum.map(fn a -> Map.get(a, "domain") end)
      |> Enum.filter(& &1)
      |> Enum.frequencies()

    country_counts =
      articles
      |> Enum.map(fn a -> Map.get(a, "sourcecountry") end)
      |> Enum.filter(& &1)
      |> Enum.frequencies()

    # Analyze tone
    tones =
      articles
      |> Enum.map(fn a -> Map.get(a, "tone") end)
      |> Enum.filter(& &1)

    avg_tone = if Enum.empty?(tones), do: 0.0, else: Enum.sum(tones) / length(tones)

    formatted_articles =
      articles
      |> Enum.take(20)
      |> Enum.map(fn article ->
        %{
          title: Map.get(article, "title"),
          url: Map.get(article, "url"),
          domain: Map.get(article, "domain"),
          language: Map.get(article, "language"),
          source_country: Map.get(article, "sourcecountry"),
          seen_date: Map.get(article, "seendate"),
          tone: Map.get(article, "tone"),
          socialimage: Map.get(article, "socialimage")
        }
      end)

    [
      Finding.new(
        title: "GDELT: \"#{truncate(query, 30)}\" - #{length(articles)} articles",
        snippet: build_snippet(formatted_articles, country_counts, avg_tone),
        category: :activity,
        risk_level: assess_risk(avg_tone),
        confidence: 0.85,
        source_type: :news,
        source_ref: "https://www.gdeltproject.org/",
        metadata: %{
          provider: "gdelt",
          query: query,
          total_results: length(articles),
          source_distribution: source_counts,
          country_distribution: country_counts,
          average_tone: avg_tone,
          articles: formatted_articles
        }
      )
    ]
  end

  @spec assess_risk(float()) :: atom()
  defp assess_risk(tone) do
    cond do
      tone < -5 -> :high
      tone < -2 -> :medium
      true -> :low
    end
  end

  @spec build_snippet([map()], map(), float()) :: String.t()
  defp build_snippet([], _, _) do
    "No articles found matching the query."
  end

  defp build_snippet([first | _] = _articles, countries, avg_tone) do
    top_countries =
      countries
      |> Enum.sort_by(fn {_k, v} -> -v end)
      |> Enum.take(3)
      |> Enum.map(fn {c, _} -> c end)
      |> Enum.join(", ")

    tone_str =
      cond do
        avg_tone > 2 -> "Positive tone"
        avg_tone < -2 -> "Negative tone"
        true -> "Neutral tone"
      end

    """
    Latest: #{truncate(first.title || "", 60)}
    Countries: #{top_countries}
    Analysis: #{tone_str} (avg: #{Float.round(avg_tone, 2)})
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
      %{provider: :gdelt, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
