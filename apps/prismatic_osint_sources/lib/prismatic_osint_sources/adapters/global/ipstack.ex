defmodule PrismaticOsintSources.Adapters.Global.IPStack do
  @moduledoc """
  IPStack OSINT adapter for IP geolocation intelligence.

  IPStack provides accurate IP geolocation data including country,
  region, city, coordinates, timezone, and connection details.

  ## Features

  - **IP Geolocation**: Country, region, city, lat/long
  - **Connection Info**: ISP, ASN, connection type
  - **Security Data**: Proxy, VPN, Tor detection (paid)
  - **Currency/Language**: Local currency and language info
  - **Timezone**: Timezone and UTC offset

  ## API Documentation

  - https://ipstack.com/documentation
  - Rate Limits: Based on subscription (free: 1000/month)

  ## Usage

      {:ok, state} = IPStack.init(api_key: "your-key")
      {:ok, findings} = IPStack.run("8.8.8.8", state)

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

  @default_base_url "http://api.ipstack.com"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :ipstack

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.IPStack.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.IPStack.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.IPStack.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("IPSTACK_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.IPStack.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPStack.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPStack.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("ipstack"),
           {:ok, ip} <- extract_ip(subject),
           {:ok, data} <- lookup_ip(ip, state) do
        findings = build_findings(ip, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Look up a single IP address.
  """
  @spec lookup(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup.

    iex> PrismaticOsintSources.Adapters.Global.IPStack.lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPStack.lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPStack.lookup(arg_3, %{})
    result
  """
  def lookup(ip, state) do
    lookup_ip(ip, state)
  end

  @doc """
  Look up multiple IPs in bulk (paid feature).
  """
  @spec bulk_lookup([String.t()], state()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Executes bulk lookup.

    iex> PrismaticOsintSources.Adapters.Global.IPStack.bulk_lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPStack.bulk_lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPStack.bulk_lookup(arg_3, %{})
    result
  """
  def bulk_lookup(ips, state) when is_list(ips) do
    ip_list = Enum.join(ips, ",")
    url = "#{state.base_url}/#{ip_list}?access_key=#{state.api_key}"
    get_request(url, state)
  end

  @doc """
  Look up requester's own IP.
  """
  @spec check_own_ip(state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Checks own ip given state.

    iex> PrismaticOsintSources.Adapters.Global.IPStack.check_own_ip(%{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPStack.check_own_ip(%{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPStack.check_own_ip(%{})
    result
  """
  def check_own_ip(state) do
    url = "#{state.base_url}/check?access_key=#{state.api_key}"
    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup_ip(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup_ip(ip, state) do
    # Request all available modules
    modules = "main,currency,timezone"
    url = "#{state.base_url}/#{ip}?access_key=#{state.api_key}&output=json&modules=#{modules}"
    get_request(url, state)
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))

        # Check for API errors
        case Map.get(data, "success") do
          false ->
            error = Map.get(data, "error", %{})
            {:error, {:api_error, Map.get(error, "code"), Map.get(error, "info")}}

          _ ->
            {:ok, data}
        end

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("IPStack API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("IPStack HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Extraction
  # ============================================================================

  @spec extract_ip(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp extract_ip(subject) when is_binary(subject) do
    if valid_ip?(subject) do
      {:ok, subject}
    else
      {:error, :invalid_ip}
    end
  end

  defp extract_ip(%{ip: ip}), do: {:ok, ip}
  defp extract_ip(_), do: {:error, :invalid_subject}

  @spec valid_ip?(String.t()) :: boolean()
  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(ip, data) do
    country = Map.get(data, "country_name", "Unknown")
    city = Map.get(data, "city", "Unknown")
    region = Map.get(data, "region_name")

    location = Map.get(data, "location", %{})
    timezone = Map.get(data, "time_zone", %{})
    currency = Map.get(data, "currency", %{})
    connection = Map.get(data, "connection", %{})

    [
      Finding.new(
        title: "IPStack: #{ip} - #{city}, #{country}",
        snippet: build_snippet(data),
        category: :technical,
        risk_level: assess_risk(data),
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://ipstack.com/",
        metadata: %{
          provider: "ipstack",
          ip: ip,
          ip_type: Map.get(data, "type"),
          continent: Map.get(data, "continent_name"),
          country_code: Map.get(data, "country_code"),
          country: country,
          region: region,
          region_code: Map.get(data, "region_code"),
          city: city,
          zip: Map.get(data, "zip"),
          latitude: Map.get(data, "latitude"),
          longitude: Map.get(data, "longitude"),
          # Location details
          calling_code: Map.get(location, "calling_code"),
          is_eu: Map.get(location, "is_eu"),
          languages: Map.get(location, "languages", []) |> Enum.map(& &1["name"]),
          # Timezone
          timezone_id: Map.get(timezone, "id"),
          timezone_offset: Map.get(timezone, "gmt_offset"),
          current_time: Map.get(timezone, "current_time"),
          # Currency
          currency_code: Map.get(currency, "code"),
          currency_name: Map.get(currency, "name"),
          currency_symbol: Map.get(currency, "symbol"),
          # Connection (if available)
          asn: Map.get(connection, "asn"),
          isp: Map.get(connection, "isp"),
          connection_type: Map.get(connection, "connection_type"),
          # Security flags (paid)
          is_proxy: Map.get(data, "security", %{}) |> Map.get("is_proxy"),
          is_crawler: Map.get(data, "security", %{}) |> Map.get("is_crawler"),
          is_tor: Map.get(data, "security", %{}) |> Map.get("is_tor"),
          threat_level: Map.get(data, "security", %{}) |> Map.get("threat_level")
        }
      )
    ]
  end

  @spec build_snippet(map()) :: String.t()
  defp build_snippet(data) do
    country = Map.get(data, "country_name", "Unknown")
    city = Map.get(data, "city", "Unknown")
    region = Map.get(data, "region_name")

    location = Map.get(data, "location", %{})
    timezone = Map.get(data, "time_zone", %{})
    connection = Map.get(data, "connection", %{})

    location_str = if region, do: "#{city}, #{region}, #{country}", else: "#{city}, #{country}"
    coords = "#{Map.get(data, "latitude")}, #{Map.get(data, "longitude")}"
    tz = Map.get(timezone, "id", "Unknown")
    isp = Map.get(connection, "isp", "Unknown")

    eu_flag = if Map.get(location, "is_eu"), do: " (EU)", else: ""

    """
    Location: #{location_str}#{eu_flag}
    Coordinates: #{coords}
    Timezone: #{tz}
    ISP: #{isp}
    """
    |> String.trim()
  end

  @spec assess_risk(map()) :: atom()
  defp assess_risk(data) do
    security = Map.get(data, "security", %{})

    cond do
      Map.get(security, "is_tor") == true -> :high
      Map.get(security, "is_proxy") == true -> :medium
      Map.get(security, "threat_level") in ["high", "elevated"] -> :high
      Map.get(security, "threat_level") == "medium" -> :medium
      true -> :low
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
      %{provider: :ipstack, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
