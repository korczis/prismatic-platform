defmodule PrismaticOsintSources.Adapters.Global.SpyOnWeb do
  @moduledoc """
  SpyOnWeb OSINT adapter for website relationship intelligence.

  SpyOnWeb identifies websites owned by the same entity through
  shared analytics IDs, AdSense codes, and other identifiers.

  ## Features

  - **Analytics ID Search**: Find sites with same GA/GTM
  - **AdSense Lookup**: Sites with same AdSense publisher
  - **IP Reverse**: Sites on same IP
  - **DNS Reverse**: Sites with same nameservers
  - **Network Mapping**: Discover related sites

  ## API Documentation

  - https://api.spyonweb.com/
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = SpyOnWeb.init(access_token: "***REMOVED***")
      {:ok, findings} = SpyOnWeb.run("UA-12345678", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          access_token: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.spyonweb.com/v1"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :spyonweb

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.init([])
    result
  """
  def init(opts) do
    access_token = Keyword.get(opts, :access_token) || System.get_env("SPYONWEB_ACCESS_TOKEN")

    if is_nil(access_token) or access_token == "" do
      {:error, :missing_access_token}
    else
      {:ok,
       %{
         access_token: access_token,
         base_url: Keyword.get(opts, :base_url, @default_base_url),
         timeout: Keyword.get(opts, :timeout, @default_timeout)
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("spyonweb"),
           {:ok, query_type, query} <- parse_subject(subject),
           {:ok, data} <- lookup(query_type, query, state) do
        findings = build_findings(query_type, query, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Search by domain.
  """
  @spec lookup_domain(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup domain.

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.lookup_domain(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.lookup_domain(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.lookup_domain(arg_3, %{})
    result
  """
  def lookup_domain(domain, state) do
    get_request("#{state.base_url}/domain/#{domain}?access_token=#{state.access_token}", state)
  end

  @doc """
  Search by Google Analytics ID.
  """
  @spec lookup_analytics(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup analytics.

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.lookup_analytics("id_1", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.lookup_analytics("id_2", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.lookup_analytics("id_3", %{})
    result
  """
  def lookup_analytics(analytics_id, state) do
    get_request(
      "#{state.base_url}/analytics/#{analytics_id}?access_token=#{state.access_token}",
      state
    )
  end

  @doc """
  Search by AdSense publisher ID.
  """
  @spec lookup_adsense(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup adsense.

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.lookup_adsense("id_1", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.lookup_adsense("id_2", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.lookup_adsense("id_3", %{})
    result
  """
  def lookup_adsense(adsense_id, state) do
    get_request(
      "#{state.base_url}/adsense/#{adsense_id}?access_token=#{state.access_token}",
      state
    )
  end

  @doc """
  Search by IP address.
  """
  @spec lookup_ip(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup ip.

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.lookup_ip(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.lookup_ip(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SpyOnWeb.lookup_ip(arg_3, %{})
    result
  """
  def lookup_ip(ip, state) do
    get_request("#{state.base_url}/ip/#{ip}?access_token=#{state.access_token}", state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:domain, query, state), do: lookup_domain(query, state)
  defp lookup(:analytics, query, state), do: lookup_analytics(query, state)
  defp lookup(:adsense, query, state), do: lookup_adsense(query, state)
  defp lookup(:ip, query, state), do: lookup_ip(query, state)

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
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
        Logger.warning("SpyOnWeb API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("SpyOnWeb HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      # Google Analytics
      String.match?(subject, ~r/^UA-\d+-\d+$/) ->
        {:ok, :analytics, subject}

      String.match?(subject, ~r/^G-[A-Z0-9]+$/) ->
        {:ok, :analytics, subject}

      # AdSense
      String.match?(subject, ~r/^pub-\d+$/) ->
        {:ok, :adsense, subject}

      # IP address
      String.match?(subject, ~r/^(\d{1,3}\.){3}\d{1,3}$/) ->
        {:ok, :ip, subject}

      # Domain
      String.match?(subject, ~r/^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z]{2,})+$/i) ->
        {:ok, :domain, subject}

      true ->
        {:ok, :domain, subject}
    end
  end

  defp parse_subject(%{domain: domain}), do: {:ok, :domain, domain}
  defp parse_subject(%{analytics: id}), do: {:ok, :analytics, id}
  defp parse_subject(%{adsense: id}), do: {:ok, :adsense, id}
  defp parse_subject(%{ip: ip}), do: {:ok, :ip, ip}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(query_type, query, data) do
    result = Map.get(data, "result") || %{}

    # Extract related domains based on query type
    related_domains = extract_related_domains(result, query_type)

    # Extract analytics/adsense IDs
    analytics_ids = extract_ids(result, "analytics")
    adsense_ids = extract_ids(result, "adsense")

    [
      Finding.new(
        title: "SpyOnWeb: #{query} - #{length(related_domains)} related sites",
        snippet: build_snippet(query_type, query, related_domains, analytics_ids, adsense_ids),
        category: :technical,
        risk_level: :low,
        confidence: 0.88,
        source_type: :tech_analysis,
        source_ref: "https://spyonweb.com/#{query}",
        metadata: %{
          provider: "spyonweb",
          query: query,
          query_type: query_type,
          related_domains: Enum.take(related_domains, 100),
          related_count: length(related_domains),
          analytics_ids: analytics_ids,
          adsense_ids: adsense_ids,
          raw_result: result
        }
      )
    ]
  end

  @spec extract_related_domains(map(), atom()) :: [String.t()]
  defp extract_related_domains(result, _query_type) do
    # Extract from different possible locations in response
    domains_from_analytics =
      result
      |> Map.get("analytics", %{})
      |> Enum.flat_map(fn {_id, domains} ->
        if is_list(domains), do: domains, else: Map.keys(domains)
      end)

    domains_from_adsense =
      result
      |> Map.get("adsense", %{})
      |> Enum.flat_map(fn {_id, domains} ->
        if is_list(domains), do: domains, else: Map.keys(domains)
      end)

    domains_from_ip =
      result
      |> Map.get("ip", %{})
      |> Enum.flat_map(fn {_ip, domains} ->
        if is_list(domains), do: domains, else: Map.keys(domains)
      end)

    (domains_from_analytics ++ domains_from_adsense ++ domains_from_ip)
    |> Enum.filter(&is_binary/1)
    |> Enum.uniq()
  end

  @spec extract_ids(map(), String.t()) :: [String.t()]
  defp extract_ids(result, type) do
    result
    |> Map.get(type, %{})
    |> Map.keys()
  end

  @spec build_snippet(atom(), String.t(), [String.t()], [String.t()], [String.t()]) :: String.t()
  defp build_snippet(query_type, _query, domains, analytics, adsense) do
    type_str = query_type |> Atom.to_string() |> String.capitalize()

    domains_str =
      domains
      |> Enum.take(5)
      |> Enum.join(", ")

    more = if length(domains) > 5, do: " (+#{length(domains) - 5} more)", else: ""

    ids_str =
      cond do
        match?([_ | _], analytics) -> "Analytics: #{length(analytics)} IDs"
        match?([_ | _], adsense) -> "AdSense: #{length(adsense)} IDs"
        true -> ""
      end

    """
    Query type: #{type_str}
    Related sites: #{length(domains)} - #{domains_str}#{more}
    #{ids_str}
    """
    |> String.trim()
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
      %{provider: :spyonweb, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
