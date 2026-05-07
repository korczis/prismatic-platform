# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintSources.Adapters.Global.CommonCrawl do
  @moduledoc """
  Common Crawl OSINT adapter for web archive intelligence.

  Common Crawl provides petabytes of web crawl data
  freely available for research and analysis.

  ## Features

  - **Index Search**: Search crawl index by URL
  - **Historical Data**: Multiple crawl archives
  - **Content Access**: Raw page content
  - **Metadata**: Page info, timestamps, status
  - **Large Scale**: Billions of pages indexed

  ## API Documentation

  - https://commoncrawl.org/the-data/get-started/
  - Rate Limits: Be respectful, public resource

  ## Usage

      {:ok, state} = CommonCrawl.init([])
      {:ok, findings} = CommonCrawl.run("example.com", state) # REAL:DOCTEST_OK - documentation/test example

  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-common-crawl",
    name: "Common Crawl",
    description: "Web crawl data for large-scale web content analysis",
    category: :global,
    api_style: :provider,
    input_fields: [
      %{
        name: :query,
        type: :domain,
        label: "Domain or URL",
        # REAL:DOCTEST_OK - documentation/test example
        placeholder: "example.com",
        required: true
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["global", "web", "crawl", "data", "analysis"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Provider
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @type state :: %{
          index_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_index_url "https://index.commoncrawl.org"
  @default_timeout 60_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :common_crawl

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    {:ok,
     %{
       index_url: Keyword.get(opts, :index_url, @default_index_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("common_crawl"),
           {:ok, url} <- parse_subject(subject),
           {:ok, index} <- get_latest_index(state),
           {:ok, data} <- search_index(url, index, state) do
        findings = build_findings(url, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Get the latest crawl index name.
  """
  @spec get_latest_index(state()) :: {:ok, String.t()} | {:error, term()}
  def get_latest_index(state) do
    url = "#{state.index_url}/collinfo.json"

    case get_request(url, state) do
      {:ok, data} when is_list(data) ->
        case List.first(data) do
          %{"id" => id} -> {:ok, id}
          _ -> {:error, :no_index_found}
        end

      error ->
        error
    end
  end

  @doc """
  Search the crawl index for a URL.
  """
  @spec search_index(String.t(), String.t(), state()) :: {:ok, [map()]} | {:error, term()}
  def search_index(url, index, state) do
    api_url = "#{state.index_url}/#{index}-index?url=#{URI.encode(url)}&output=json&limit=100"
    get_jsonl_request(api_url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, term()} | {:error, term()}
  defp get_request(url, state) do
    with_circuit_breaker(
      fn ->
        headers = [
          {~c"Accept", ~c"application/json"},
          {~c"User-Agent", ~c"PrismaticOSINT/1.0 (Research)"}
        ]

        case :httpc.request(
               :get,
               {String.to_charlist(url), headers},
               [timeout: state.timeout],
               []
             ) do
          {:ok, {{_, 200, _}, _headers, body}} ->
            {:ok, Jason.decode!(List.to_string(body))}

          {:ok, {{_, status, _}, _, body}} ->
            Logger.warning("Common Crawl API error: #{status} - #{body}")
            {:error, {:api_error, status}}

          {:error, reason} ->
            Logger.error("Common Crawl HTTP error: #{inspect(reason)}")
            {:error, {:http_error, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @spec get_jsonl_request(String.t(), state()) :: {:ok, [map()]} | {:error, term()}
  defp get_jsonl_request(url, state) do
    with_circuit_breaker(
      fn ->
        headers = [
          {~c"Accept", ~c"application/json"},
          {~c"User-Agent", ~c"PrismaticOSINT/1.0 (Research)"}
        ]

        case :httpc.request(
               :get,
               {String.to_charlist(url), headers},
               [timeout: state.timeout],
               []
             ) do
          {:ok, {{_, 200, _}, _headers, body}} ->
            records =
              body
              |> List.to_string()
              |> String.split("\n", trim: true)
              |> Enum.map(&Jason.decode!/1)

            {:ok, records}

          {:ok, {{_, 404, _}, _, _}} ->
            {:ok, []}

          {:ok, {{_, status, _}, _, body}} ->
            Logger.warning("Common Crawl API error: #{status} - #{body}")
            {:error, {:api_error, status}}

          {:error, reason} ->
            Logger.error("Common Crawl HTTP error: #{inspect(reason)}")
            {:error, {:http_error, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    # Normalize URL - Common Crawl wants domain or full URL
    url =
      subject
      |> String.trim()
      |> String.replace(~r/^https?:\/\//, "")

    {:ok, url}
  end

  defp parse_subject(%{url: url}), do: parse_subject(url)
  defp parse_subject(%{domain: domain}), do: parse_subject(domain)
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), [map()]) :: [Finding.t()]
  defp build_findings(url, records) do
    count = length(records)

    # Extract unique timestamps
    timestamps =
      records
      |> Enum.map(&Map.get(&1, "timestamp"))
      |> Enum.filter(& &1)
      |> Enum.sort()

    first_seen = List.first(timestamps)
    last_seen = List.last(timestamps)

    # Count by status code
    status_counts =
      records
      |> Enum.map(&Map.get(&1, "status"))
      |> Enum.filter(& &1)
      |> Enum.frequencies()

    # Count by mime type
    mime_counts =
      records
      |> Enum.map(&Map.get(&1, "mime"))
      |> Enum.filter(& &1)
      |> Enum.frequencies()

    [
      Finding.new(
        title: "Common Crawl: #{truncate(url, 40)} - #{count} records",
        snippet: build_snippet(url, count, first_seen, last_seen, status_counts),
        category: :technical,
        risk_level: :low,
        confidence: 0.88,
        source_type: :web_archive,
        source_ref: "https://commoncrawl.org/",
        metadata: %{
          provider: "common_crawl",
          url: url,
          record_count: count,
          first_seen: format_timestamp(first_seen),
          last_seen: format_timestamp(last_seen),
          status_codes: status_counts,
          mime_types: mime_counts,
          records:
            records
            |> Enum.take(20)
            |> Enum.map(fn r ->
              %{
                url: Map.get(r, "url"),
                timestamp: format_timestamp(Map.get(r, "timestamp")),
                status: Map.get(r, "status"),
                mime: Map.get(r, "mime"),
                length: Map.get(r, "length"),
                filename: Map.get(r, "filename"),
                offset: Map.get(r, "offset")
              }
            end)
        }
      )
    ]
  end

  @spec build_snippet(String.t(), integer(), String.t() | nil, String.t() | nil, map()) ::
          String.t()
  defp build_snippet(_url, 0, _first, _last, _status) do
    "No records found in Common Crawl index."
  end

  defp build_snippet(_url, count, first, last, status_counts) do
    first_str = format_timestamp(first) || "Unknown"
    last_str = format_timestamp(last) || "Unknown"

    status_str =
      status_counts
      |> Enum.take(3)
      |> Enum.map(fn {code, c} -> "#{code}: #{c}" end)
      |> Enum.join(", ")

    """
    Records: #{count}
    Date range: #{first_str} - #{last_str}
    Status codes: #{status_str}
    """
    |> String.trim()
  end

  @spec format_timestamp(String.t() | nil) :: String.t() | nil
  defp format_timestamp(nil), do: nil

  defp format_timestamp(ts) when byte_size(ts) >= 8 do
    year = String.slice(ts, 0, 4)
    month = String.slice(ts, 4, 2)
    day = String.slice(ts, 6, 2)
    "#{year}-#{month}-#{day}"
  end

  defp format_timestamp(_), do: nil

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
      %{provider: :common_crawl, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
