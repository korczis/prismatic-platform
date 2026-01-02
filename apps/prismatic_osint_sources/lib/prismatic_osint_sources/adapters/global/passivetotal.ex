defmodule PrismaticOsintSources.Adapters.Global.PassiveTotal do
  @moduledoc """
  PassiveTotal OSINT adapter for passive DNS and threat intelligence.

  PassiveTotal (RiskIQ) provides comprehensive passive DNS data,
  WHOIS history, SSL certificates, and threat intelligence.

  ## Features

  - **Passive DNS**: Historical DNS resolutions
  - **WHOIS**: Current and historical WHOIS
  - **SSL Certificates**: Certificate history
  - **Subdomains**: Subdomain enumeration
  - **Host Pairs**: Related infrastructure

  ## API Documentation

  - https://api.riskiq.net/api/concepts.html
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = PassiveTotal.init(username: "user", api_key: "key")
      {:ok, findings} = PassiveTotal.run("example.com", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          username: String.t(),
          api_key: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.passivetotal.org/v2"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :passivetotal

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.init([])
    result
  """
  def init(opts) do
    username = Keyword.get(opts, :username) || System.get_env("PASSIVETOTAL_USERNAME")
    api_key = Keyword.get(opts, :api_key) || System.get_env("PASSIVETOTAL_API_KEY")

    cond do
      is_nil(username) or username == "" ->
        {:error, :missing_username}

      is_nil(api_key) or api_key == "" ->
        {:error, :missing_api_key}

      true ->
        {:ok,
         %{
           username: username,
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

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("passivetotal"),
           {:ok, query} <- parse_subject(subject),
           {:ok, data} <- get_passive_dns(query, state) do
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
  Get passive DNS records.
  """
  @spec get_passive_dns(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets passive dns given query and given state.

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.get_passive_dns(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.get_passive_dns(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.get_passive_dns(arg_3, %{})
    {:ok, result}
  """
  def get_passive_dns(query, state) do
    url = "#{state.base_url}/dns/passive"
    post_request(url, %{"query" => query}, state)
  end

  @doc """
  Get unique passive DNS resolutions.
  """
  @spec get_unique_resolutions(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets unique resolutions given query and given state.

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.get_unique_resolutions(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.get_unique_resolutions(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.get_unique_resolutions(arg_3, %{})
    {:ok, result}
  """
  def get_unique_resolutions(query, state) do
    url = "#{state.base_url}/dns/passive/unique"
    post_request(url, %{"query" => query}, state)
  end

  @doc """
  Get WHOIS data.
  """
  @spec get_whois(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets whois given query and given state.

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.get_whois(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.get_whois(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.get_whois(arg_3, %{})
    {:ok, result}
  """
  def get_whois(query, state) do
    url = "#{state.base_url}/whois"
    post_request(url, %{"query" => query}, state)
  end

  @doc """
  Get subdomains.
  """
  @spec get_subdomains(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets subdomains given query and given state.

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.get_subdomains(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.get_subdomains(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.PassiveTotal.get_subdomains(arg_3, %{})
    {:ok, result}
  """
  def get_subdomains(query, state) do
    url = "#{state.base_url}/enrichment/subdomains"
    get_request(url <> "?query=#{URI.encode(query)}", state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    auth = Base.encode64("#{state.username}:#{state.api_key}")

    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"Authorization", String.to_charlist("Basic #{auth}")},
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
        Logger.warning("PassiveTotal API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("PassiveTotal HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @spec post_request(String.t(), map(), state()) :: {:ok, map()} | {:error, term()}
  defp post_request(url, body, state) do
    auth = Base.encode64("#{state.username}:#{state.api_key}")

    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"Content-Type", ~c"application/json"},
      {~c"Authorization", String.to_charlist("Basic #{auth}")},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    body_json = Jason.encode!(body)

    case :httpc.request(
           :post,
           {String.to_charlist(url), headers, ~c"application/json", body_json},
           [timeout: state.timeout],
           []
         ) do
      {:ok, {{_, 200, _}, _headers, resp_body}} ->
        {:ok, Jason.decode!(List.to_string(resp_body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, resp_body}} ->
        Logger.warning("PassiveTotal API error: #{status} - #{resp_body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("PassiveTotal HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    {:ok, subject}
  end

  defp parse_subject(%{domain: domain}), do: {:ok, domain}
  defp parse_subject(%{ip: ip}), do: {:ok, ip}
  defp parse_subject(%{query: query}), do: {:ok, query}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(query, data) do
    results = Map.get(data, "results") || []
    total = Map.get(data, "totalRecords", length(results))

    # Extract unique IPs/domains
    unique_resolutions =
      results
      |> Enum.map(&Map.get(&1, "resolve"))
      |> Enum.filter(& &1)
      |> Enum.uniq()

    # Get date range
    dates =
      results
      |> Enum.flat_map(fn r ->
        [Map.get(r, "firstSeen"), Map.get(r, "lastSeen")]
      end)
      |> Enum.filter(& &1)
      |> Enum.sort()

    first_seen = List.first(dates)
    last_seen = List.last(dates)

    [
      Finding.new(
        title: "PassiveTotal: #{truncate(query, 30)} - #{total} DNS records",
        snippet: build_snippet(query, total, unique_resolutions, first_seen, last_seen),
        category: :technical,
        risk_level: :low,
        confidence: 0.92,
        source_type: :tech_analysis,
        source_ref: "https://community.riskiq.com/",
        metadata: %{
          provider: "passivetotal",
          query: query,
          total_records: total,
          unique_resolutions: Enum.take(unique_resolutions, 50),
          resolution_count: length(unique_resolutions),
          first_seen: first_seen,
          last_seen: last_seen,
          records:
            results
            |> Enum.take(30)
            |> Enum.map(fn r ->
              %{
                resolve: Map.get(r, "resolve"),
                record_type: Map.get(r, "recordType"),
                first_seen: Map.get(r, "firstSeen"),
                last_seen: Map.get(r, "lastSeen"),
                source: Map.get(r, "source")
              }
            end)
        }
      )
    ]
  end

  @spec build_snippet(String.t(), integer(), [String.t()], String.t() | nil, String.t() | nil) ::
          String.t()
  defp build_snippet(_query, 0, _resolutions, _first, _last) do
    "No passive DNS records found."
  end

  defp build_snippet(_query, total, resolutions, first, last) do
    res_str = resolutions |> Enum.take(5) |> Enum.join(", ")
    more = if length(resolutions) > 5, do: " (+#{length(resolutions) - 5} more)", else: ""

    date_range = if first && last, do: "#{first} to #{last}", else: "Unknown"

    """
    DNS Records: #{total} | Unique: #{length(resolutions)}
    Resolutions: #{res_str}#{more}
    Date range: #{date_range}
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
      %{provider: :passivetotal, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
