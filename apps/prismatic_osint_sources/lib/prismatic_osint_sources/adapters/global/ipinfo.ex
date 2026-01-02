defmodule PrismaticOsintSources.Adapters.Global.IPinfo do
  @moduledoc """
  IPinfo OSINT adapter for IP address intelligence.

  IPinfo provides accurate IP address data including geolocation,
  ASN, company, carrier, privacy detection, and domains hosted.

  ## Features

  - **IP Lookup**: Geolocation, ASN, organization data
  - **ASN Lookup**: ASN details and IP ranges
  - **Privacy Detection**: VPN, proxy, Tor, hosting detection
  - **Company Info**: Company name, domain for business IPs
  - **Hosted Domains**: Domains hosted on an IP

  ## API Documentation

  - https://ipinfo.io/developers
  - Rate Limits: 50,000 requests/month for free tier

  ## Usage

      {:ok, state} = IPinfo.init(token: "***REMOVED***")
      {:ok, findings} = IPinfo.run("8.8.8.8", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          token: String.t() | nil,
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://ipinfo.io"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :ipinfo

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.init([])
    result
  """
  def init(opts) do
    token = Keyword.get(opts, :token) || System.get_env("IPINFO_TOKEN")

    {:ok,
     %{
       token: token,
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("ipinfo"),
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
  Look up IP address information.
  """
  @spec lookup_ip(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup ip.

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.lookup_ip(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.lookup_ip(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.lookup_ip(arg_3, %{})
    result
  """
  def lookup_ip(ip, state) do
    lookup(:ip, ip, state)
  end

  @doc """
  Look up ASN information.
  """
  @spec lookup_asn(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup asn.

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.lookup_asn(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.lookup_asn(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.lookup_asn(arg_3, %{})
    result
  """
  def lookup_asn(asn, state) do
    lookup(:asn, asn, state)
  end

  @doc """
  Get hosted domains for an IP.
  """
  @spec get_hosted_domains(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets hosted domains given ip and given state.

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.get_hosted_domains(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.get_hosted_domains(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.IPinfo.get_hosted_domains(arg_3, %{})
    {:ok, result}
  """
  def get_hosted_domains(ip, state) do
    get_request("#{state.base_url}/domains/#{ip}", state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:ip, ip, state) do
    get_request("#{state.base_url}/#{ip}", state)
  end

  defp lookup(:asn, asn, state) do
    asn_clean = String.replace(asn, ~r/^AS/i, "")
    get_request("#{state.base_url}/AS#{asn_clean}", state)
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers =
      [
        {"Accept", "application/json"},
        {"User-Agent", "PrismaticOSINT/1.0"}
      ] ++
        if state.token do
          [{"Authorization", "Bearer #{state.token}"}]
        else
          []
        end

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("IPinfo API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("IPinfo HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      valid_ip?(subject) -> {:ok, :ip, subject}
      valid_asn?(subject) -> {:ok, :asn, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{ip: ip}), do: {:ok, :ip, ip}
  defp parse_subject(%{asn: asn}), do: {:ok, :asn, to_string(asn)}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(:ip, ip, data) do
    build_ip_findings(ip, data)
  end

  defp build_findings(:asn, asn, data) do
    build_asn_findings(asn, data)
  end

  @spec build_ip_findings(String.t(), map()) :: [Finding.t()]
  defp build_ip_findings(ip, data) do
    city = Map.get(data, "city", "Unknown")
    region = Map.get(data, "region", "Unknown")
    country = Map.get(data, "country", "Unknown")
    org = Map.get(data, "org", "Unknown")
    asn = Map.get(data, "asn", %{})
    company = Map.get(data, "company", %{})
    privacy = Map.get(data, "privacy", %{})
    abuse = Map.get(data, "abuse", %{})

    # Check privacy flags
    is_vpn = Map.get(privacy, "vpn", false)
    is_proxy = Map.get(privacy, "proxy", false)
    is_tor = Map.get(privacy, "tor", false)
    is_hosting = Map.get(privacy, "hosting", false)

    risk_level =
      cond do
        is_tor -> :high
        is_vpn or is_proxy -> :medium
        is_hosting -> :low
        true -> :low
      end

    main_finding = [
      Finding.new(
        title: "IPinfo: #{ip} - #{city}, #{country}",
        snippet: build_ip_snippet(data),
        category: :technical,
        risk_level: risk_level,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://ipinfo.io/#{ip}",
        metadata: %{
          provider: "ipinfo",
          ip: ip,
          hostname: Map.get(data, "hostname"),
          city: city,
          region: region,
          country: country,
          loc: Map.get(data, "loc"),
          org: org,
          postal: Map.get(data, "postal"),
          timezone: Map.get(data, "timezone"),
          asn: Map.get(asn, "asn"),
          asn_name: Map.get(asn, "name"),
          asn_domain: Map.get(asn, "domain"),
          asn_route: Map.get(asn, "route"),
          asn_type: Map.get(asn, "type"),
          company_name: Map.get(company, "name"),
          company_domain: Map.get(company, "domain"),
          company_type: Map.get(company, "type"),
          is_vpn: is_vpn,
          is_proxy: is_proxy,
          is_tor: is_tor,
          is_hosting: is_hosting,
          abuse_email: Map.get(abuse, "email"),
          abuse_phone: Map.get(abuse, "phone")
        }
      )
    ]

    # Add privacy finding if relevant
    privacy_finding =
      if is_vpn or is_proxy or is_tor do
        privacy_type =
          cond do
            is_tor -> "Tor Exit Node"
            is_vpn -> "VPN"
            is_proxy -> "Proxy"
            true -> "Anonymous"
          end

        [
          Finding.new(
            title: "IPinfo: #{ip} - #{privacy_type} Detected",
            snippet:
              "This IP is identified as a #{privacy_type}. Service: #{Map.get(privacy, "service", "Unknown")}",
            category: :technical,
            risk_level: if(is_tor, do: :high, else: :medium),
            confidence: 0.90,
            source_type: :tech_analysis,
            source_ref: "https://ipinfo.io/#{ip}",
            metadata: %{
              provider: "ipinfo",
              ip: ip,
              privacy_type: privacy_type,
              is_vpn: is_vpn,
              is_proxy: is_proxy,
              is_tor: is_tor,
              is_hosting: is_hosting,
              service: Map.get(privacy, "service")
            }
          )
        ]
      else
        []
      end

    main_finding ++ privacy_finding
  end

  @spec build_asn_findings(String.t(), map()) :: [Finding.t()]
  defp build_asn_findings(asn, data) do
    asn_num = Map.get(data, "asn", asn)
    name = Map.get(data, "name", "Unknown")
    country = Map.get(data, "country", "Unknown")
    domain = Map.get(data, "domain")
    num_ips = Map.get(data, "num_ips", 0)
    prefixes = Map.get(data, "prefixes", [])
    prefixes6 = Map.get(data, "prefixes6", [])

    [
      Finding.new(
        title: "IPinfo: #{asn_num} - #{name}",
        snippet: build_asn_snippet(data),
        category: :technical,
        risk_level: :low,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://ipinfo.io/#{asn_num}",
        metadata: %{
          provider: "ipinfo",
          asn: asn_num,
          name: name,
          country: country,
          domain: domain,
          num_ips: num_ips,
          type: Map.get(data, "type"),
          allocated: Map.get(data, "allocated"),
          registry: Map.get(data, "registry"),
          prefixes: Enum.take(prefixes, 10),
          prefixes6: Enum.take(prefixes6, 10),
          peers: Map.get(data, "peers", []),
          upstreams: Map.get(data, "upstreams", []),
          downstreams: Map.get(data, "downstreams", [])
        }
      )
    ]
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_ip_snippet(map()) :: String.t()
  defp build_ip_snippet(data) do
    city = Map.get(data, "city", "Unknown")
    region = Map.get(data, "region", "Unknown")
    country = Map.get(data, "country", "Unknown")
    org = Map.get(data, "org", "Unknown")
    hostname = Map.get(data, "hostname", "None")

    privacy = Map.get(data, "privacy", %{})
    privacy_flags = []
    privacy_flags = if Map.get(privacy, "vpn"), do: ["VPN" | privacy_flags], else: privacy_flags

    privacy_flags =
      if Map.get(privacy, "proxy"), do: ["Proxy" | privacy_flags], else: privacy_flags

    privacy_flags = if Map.get(privacy, "tor"), do: ["Tor" | privacy_flags], else: privacy_flags

    privacy_flags =
      if Map.get(privacy, "hosting"), do: ["Hosting" | privacy_flags], else: privacy_flags

    privacy_str =
      case privacy_flags do
        [_ | _] -> " [#{Enum.join(privacy_flags, ", ")}]"
        [] -> ""
      end

    """
    Location: #{city}, #{region}, #{country}#{privacy_str}
    Organization: #{org}
    Hostname: #{hostname}
    """
    |> String.trim()
  end

  @spec build_asn_snippet(map()) :: String.t()
  defp build_asn_snippet(data) do
    asn = Map.get(data, "asn", "Unknown")
    name = Map.get(data, "name", "Unknown")
    country = Map.get(data, "country", "Unknown")
    num_ips = Map.get(data, "num_ips", 0)
    asn_type = Map.get(data, "type", "Unknown")

    """
    #{asn} - #{name} (#{country})
    Type: #{asn_type} | IP Count: #{format_number(num_ips)}
    """
    |> String.trim()
  end

  @spec format_number(integer()) :: String.t()
  defp format_number(num) when num >= 1_000_000, do: "#{Float.round(num / 1_000_000, 1)}M"
  defp format_number(num) when num >= 1_000, do: "#{Float.round(num / 1_000, 1)}K"
  defp format_number(num), do: "#{num}"

  # ============================================================================
  # Validation
  # ============================================================================

  @spec valid_ip?(String.t()) :: boolean()
  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @spec valid_asn?(String.t()) :: boolean()
  defp valid_asn?(string) do
    String.match?(string, ~r/^(AS)?\d+$/i)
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
      %{provider: :ipinfo, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
