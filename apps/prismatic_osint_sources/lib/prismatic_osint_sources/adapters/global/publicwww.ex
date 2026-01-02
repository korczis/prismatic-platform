defmodule PrismaticOsintSources.Adapters.Global.PublicWWW do
  @moduledoc """
  PublicWWW OSINT adapter for source code search intelligence.

  PublicWWW indexes website source code enabling search for
  specific code snippets, tracking pixels, and technologies.

  ## Features

  - **Source Code Search**: Find sites using specific code
  - **Analytics Tracking**: Find sites with tracking IDs
  - **Technology Detection**: CDNs, frameworks, widgets
  - **Snippet Search**: HTML, JS, CSS patterns
  - **Bulk Export**: Download matching sites

  ## API Documentation

  - https://publicwww.com/api.html
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = PublicWWW.init(api_key: "your-key")
      {:ok, findings} = PublicWWW.run("UA-12345678", state)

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

  @default_base_url "https://publicwww.com"
  @default_timeout 60_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :publicwww

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.PublicWWW.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.PublicWWW.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.PublicWWW.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("PUBLICWWW_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.PublicWWW.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.PublicWWW.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.PublicWWW.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("publicwww"),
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
  Search for code snippets.
  """
  @spec search(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Global.PublicWWW.search(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.PublicWWW.search(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.PublicWWW.search(arg_3, %{})
    result
  """
  def search(query, state) do
    encoded_query = URI.encode(query)
    url = "#{state.base_url}/websites/#{encoded_query}/?export=csvsnippet&key=#{state.api_key}"
    get_csv_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_csv_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_csv_request(url, state) do
    headers = [
      {~c"Accept", ~c"text/csv"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, parse_csv_response(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("PublicWWW API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("PublicWWW HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @spec parse_csv_response(String.t()) :: map()
  defp parse_csv_response(body) do
    lines = String.split(body, "\n", trim: true)

    results =
      lines
      |> Enum.drop(1)
      |> Enum.map(fn line ->
        case String.split(line, ";", parts: 4) do
          [domain, _rank, snippet | _] ->
            %{
              "domain" => String.trim(domain, "\""),
              "snippet" => String.trim(snippet, "\"")
            }

          [domain | _] ->
            %{"domain" => String.trim(domain, "\"")}

          _ ->
            nil
        end
      end)
      |> Enum.filter(& &1)

    %{"results" => results, "count" => length(results)}
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    {:ok, subject}
  end

  defp parse_subject(%{query: query}), do: {:ok, query}
  defp parse_subject(%{code: code}), do: {:ok, code}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(query, data) do
    results = Map.get(data, "results") || []
    count = Map.get(data, "count", length(results))

    domains =
      results
      |> Enum.map(&Map.get(&1, "domain"))
      |> Enum.filter(& &1)
      |> Enum.uniq()

    query_type = detect_query_type(query)

    [
      Finding.new(
        title: "PublicWWW: \"#{truncate(query, 30)}\" - #{count} sites",
        snippet: build_snippet(query, count, domains, query_type),
        category: :technical,
        risk_level: :low,
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://publicwww.com/websites/#{URI.encode(query)}/",
        metadata: %{
          provider: "publicwww",
          query: query,
          query_type: query_type,
          result_count: count,
          domains: Enum.take(domains, 100),
          results:
            results
            |> Enum.take(50)
            |> Enum.map(fn r ->
              %{
                domain: Map.get(r, "domain"),
                snippet: truncate(Map.get(r, "snippet"), 200)
              }
            end)
        }
      )
    ]
  end

  @spec detect_query_type(String.t()) :: atom()
  defp detect_query_type(query) do
    cond do
      String.match?(query, ~r/^UA-\d+-\d+$/) -> :google_analytics
      String.match?(query, ~r/^G-[A-Z0-9]+$/) -> :google_analytics_4
      String.match?(query, ~r/^GTM-[A-Z0-9]+$/) -> :google_tag_manager
      String.match?(query, ~r/^fbq\(/) -> :facebook_pixel
      String.match?(query, ~r/cloudflare/) -> :cdn
      String.match?(query, ~r/<script/) -> :javascript
      String.match?(query, ~r/\.js"/) -> :javascript_library
      true -> :code_snippet
    end
  end

  @spec build_snippet(String.t(), integer(), [String.t()], atom()) :: String.t()
  defp build_snippet(_query, 0, _domains, _type) do
    "No websites found with this code snippet."
  end

  defp build_snippet(_query, count, domains, type) do
    top_domains =
      domains
      |> Enum.take(5)
      |> Enum.join(", ")

    more = if length(domains) > 5, do: " (+#{length(domains) - 5} more)", else: ""

    type_str = type |> Atom.to_string() |> String.replace("_", " ") |> String.capitalize()

    """
    Found on #{count} websites
    Type: #{type_str}
    Sites: #{top_domains}#{more}
    """
    |> String.trim()
  end

  @spec truncate(String.t() | nil, integer()) :: String.t() | nil
  defp truncate(nil, _length), do: nil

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
      %{provider: :publicwww, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
