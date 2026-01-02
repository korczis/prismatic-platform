defmodule PrismaticOsintSources.Adapters.Global.IPData do
  @moduledoc """
  IPData OSINT adapter for comprehensive IP intelligence.

  IPData provides enriched IP data including geolocation, ASN,
  carrier, threat intelligence, and privacy detection.

  ## Features

  - **Geolocation**: Country, region, city, coordinates
  - **ASN Data**: Autonomous System Number and organization
  - **Carrier Data**: Mobile carrier detection
  - **Threat Intelligence**: Malicious IP detection
  - **Privacy Detection**: VPN, Proxy, Tor, Relay detection
  - **Company Data**: Company name and domain for IPs

  ## API Documentation

  - https://docs.ipdata.co/
  - Rate Limits: 1500/day (free), higher on paid plans

  ## Usage

      {:ok, state} = IPData.init(api_key: "your-key")
      {:ok, findings} = IPData.run("8.8.8.8", state)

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

  @default_base_url "https://api.ipdata.co"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :ipdata

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.IPData.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.IPData.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.IPData.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("IPDATA_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.IPData.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPData.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPData.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("ipdata"),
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

    iex> PrismaticOsintSources.Adapters.Global.IPData.lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPData.lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPData.lookup(arg_3, %{})
    result
  """
  def lookup(ip, state) do
    lookup_ip(ip, state)
  end

  @doc """
  Look up multiple IPs in bulk.
  """
  @spec bulk_lookup([String.t()], state()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Executes bulk lookup.

    iex> PrismaticOsintSources.Adapters.Global.IPData.bulk_lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPData.bulk_lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPData.bulk_lookup(arg_3, %{})
    result
  """
  def bulk_lookup(ips, state) when is_list(ips) do
    url = "#{state.base_url}/bulk?api-key=#{state.api_key}"

    headers = [
      {"Accept", "application/json"},
      {"Content-Type", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    body = Jason.encode!(ips)

    case :httpc.request(
           :post,
           {String.to_charlist(url), headers, ~c"application/json", body},
           [timeout: state.timeout],
           []
         ) do
      {:ok, {{_, 200, _}, _headers, response_body}} ->
        {:ok, Jason.decode!(List.to_string(response_body))}

      {:ok, {{_, status, _}, _, response_body}} ->
        Logger.warning("IPData bulk API error: #{status} - #{response_body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        {:error, {:http_error, reason}}
    end
  end

  @doc """
  Check if an IP is a known threat.
  """
  @spec check_threat(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Checks threat given ip and given state.

    iex> PrismaticOsintSources.Adapters.Global.IPData.check_threat(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPData.check_threat(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPData.check_threat(arg_3, %{})
    result
  """
  def check_threat(ip, state) do
    case lookup_ip(ip, state) do
      {:ok, data} ->
        threat = Map.get(data, "threat", %{})
        {:ok, threat}

      error ->
        error
    end
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup_ip(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup_ip(ip, state) do
    url = "#{state.base_url}/#{ip}?api-key=#{state.api_key}"

    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("IPData API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("IPData HTTP error: #{inspect(reason)}")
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
    region = Map.get(data, "region")

    asn = Map.get(data, "asn", %{})
    carrier = Map.get(data, "carrier", %{})
    threat = Map.get(data, "threat", %{})
    company = Map.get(data, "company", %{})
    privacy = extract_privacy_flags(data)

    [
      Finding.new(
        title: "IPData: #{ip} - #{city}, #{country}",
        snippet: build_snippet(ip, data),
        category: :technical,
        risk_level: assess_risk(threat, privacy),
        confidence: 0.92,
        source_type: :tech_analysis,
        source_ref: "https://ipdata.co/",
        metadata: %{
          provider: "ipdata",
          ip: ip,
          # Location
          continent: Map.get(data, "continent_name"),
          continent_code: Map.get(data, "continent_code"),
          country: country,
          country_code: Map.get(data, "country_code"),
          region: region,
          region_code: Map.get(data, "region_code"),
          city: city,
          postal: Map.get(data, "postal"),
          latitude: Map.get(data, "latitude"),
          longitude: Map.get(data, "longitude"),
          calling_code: Map.get(data, "calling_code"),
          emoji_flag: Map.get(data, "emoji_flag"),
          is_eu: Map.get(data, "is_eu"),
          # ASN
          asn: Map.get(asn, "asn"),
          asn_name: Map.get(asn, "name"),
          asn_domain: Map.get(asn, "domain"),
          asn_route: Map.get(asn, "route"),
          asn_type: Map.get(asn, "type"),
          # Carrier
          carrier_name: Map.get(carrier, "name"),
          carrier_mcc: Map.get(carrier, "mcc"),
          carrier_mnc: Map.get(carrier, "mnc"),
          # Company
          company_name: Map.get(company, "name"),
          company_domain: Map.get(company, "domain"),
          company_type: Map.get(company, "type"),
          # Timezone
          timezone: Map.get(data, "time_zone", %{}) |> Map.get("name"),
          timezone_offset: Map.get(data, "time_zone", %{}) |> Map.get("offset"),
          # Currency
          currency: Map.get(data, "currency", %{}) |> Map.get("code"),
          # Languages
          languages: Map.get(data, "languages", []) |> Enum.map(& &1["name"]),
          # Privacy/Threat
          privacy: privacy,
          threat: %{
            is_tor: Map.get(threat, "is_tor"),
            is_icloud_relay: Map.get(threat, "is_icloud_relay"),
            is_proxy: Map.get(threat, "is_proxy"),
            is_datacenter: Map.get(threat, "is_datacenter"),
            is_anonymous: Map.get(threat, "is_anonymous"),
            is_known_attacker: Map.get(threat, "is_known_attacker"),
            is_known_abuser: Map.get(threat, "is_known_abuser"),
            is_threat: Map.get(threat, "is_threat"),
            is_bogon: Map.get(threat, "is_bogon"),
            blocklists: Map.get(threat, "blocklists", [])
          }
        }
      )
    ]
  end

  @spec extract_privacy_flags(map()) :: map()
  defp extract_privacy_flags(data) do
    threat = Map.get(data, "threat", %{})

    %{
      is_vpn: Map.get(threat, "is_vpn", false),
      is_proxy: Map.get(threat, "is_proxy", false),
      is_tor: Map.get(threat, "is_tor", false),
      is_relay: Map.get(threat, "is_icloud_relay", false),
      is_datacenter: Map.get(threat, "is_datacenter", false),
      is_anonymous: Map.get(threat, "is_anonymous", false)
    }
  end

  @spec build_snippet(String.t(), map()) :: String.t()
  defp build_snippet(_ip, data) do
    country = Map.get(data, "country_name", "Unknown")
    city = Map.get(data, "city", "Unknown")
    region = Map.get(data, "region")

    asn = Map.get(data, "asn", %{})
    company = Map.get(data, "company", %{})
    threat = Map.get(data, "threat", %{})

    location =
      if region do
        "#{city}, #{region}, #{country}"
      else
        "#{city}, #{country}"
      end

    asn_str = "#{Map.get(asn, "asn")} - #{Map.get(asn, "name", "Unknown")}"
    company_str = Map.get(company, "name", "Unknown")

    flags =
      [
        if(Map.get(threat, "is_vpn"), do: "VPN"),
        if(Map.get(threat, "is_proxy"), do: "Proxy"),
        if(Map.get(threat, "is_tor"), do: "Tor"),
        if(Map.get(threat, "is_datacenter"), do: "Datacenter"),
        if(Map.get(threat, "is_known_attacker"), do: "Known Attacker"),
        if(Map.get(threat, "is_threat"), do: "Threat")
      ]
      |> Enum.filter(& &1)
      |> Enum.join(", ")

    base = """
    Location: #{location}
    ASN: #{asn_str}
    Company: #{company_str}
    """

    if flags != "" do
      base <> "Flags: #{flags}"
    else
      base
    end
    |> String.trim()
  end

  @spec assess_risk(map(), map()) :: atom()
  defp assess_risk(threat, privacy) do
    cond do
      Map.get(threat, "is_known_attacker") == true -> :critical
      Map.get(threat, "is_known_abuser") == true -> :high
      Map.get(threat, "is_threat") == true -> :high
      Map.get(privacy, :is_tor) == true -> :high
      Map.get(privacy, :is_anonymous) == true -> :medium
      Map.get(privacy, :is_vpn) == true -> :medium
      Map.get(privacy, :is_proxy) == true -> :medium
      Map.get(threat, "is_datacenter") == true -> :low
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
      %{provider: :ipdata, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
