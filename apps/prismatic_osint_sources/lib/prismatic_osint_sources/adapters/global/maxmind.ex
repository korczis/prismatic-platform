defmodule PrismaticOsintSources.Adapters.Global.MaxMind do
  @moduledoc """
  MaxMind OSINT adapter for IP geolocation intelligence.

  MaxMind provides accurate IP geolocation data including
  city, region, country, ISP, and organization information.

  ## Features

  - **GeoIP2 Precision**: City-level accuracy
  - **ISP Data**: Organization and ASN
  - **Connection Type**: Cellular, cable, DSL, etc.
  - **Domain Info**: Registered domain
  - **Anonymous IP**: VPN/proxy detection

  ## API Documentation

  - https://dev.maxmind.com/geoip/docs/web-services
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = MaxMind.init(account_id: "123", license_key: "key")
      {:ok, findings} = MaxMind.run("8.8.8.8", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          account_id: String.t(),
          license_key: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://geoip.maxmind.com/geoip/v2.1"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :maxmind

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.init([])
    result
  """
  def init(opts) do
    account_id = Keyword.get(opts, :account_id) || System.get_env("MAXMIND_ACCOUNT_ID")
    license_key = Keyword.get(opts, :license_key) || System.get_env("MAXMIND_LICENSE_KEY")

    cond do
      is_nil(account_id) or account_id == "" ->
        {:error, :missing_account_id}

      is_nil(license_key) or license_key == "" ->
        {:error, :missing_license_key}

      true ->
        {:ok,
         %{
           account_id: account_id,
           license_key: license_key,
           base_url: Keyword.get(opts, :base_url, @default_base_url),
           timeout: Keyword.get(opts, :timeout, @default_timeout)
         }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("maxmind"),
           {:ok, ip} <- parse_subject(subject),
           {:ok, data} <- insights(ip, state) do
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
  Get full insights for an IP.
  """
  @spec insights(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes insights.

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.insights(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.insights(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.insights(arg_3, %{})
    result
  """
  def insights(ip, state) do
    url = "#{state.base_url}/insights/#{ip}"
    get_request(url, state)
  end

  @doc """
  Get city data for an IP.
  """
  @spec city(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes city.

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.city(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.city(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.city(arg_3, %{})
    result
  """
  def city(ip, state) do
    url = "#{state.base_url}/city/#{ip}"
    get_request(url, state)
  end

  @doc """
  Get country data for an IP.
  """
  @spec country(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes country.

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.country(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.country(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.MaxMind.country(arg_3, %{})
    result
  """
  def country(ip, state) do
    url = "#{state.base_url}/country/#{ip}"
    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    auth = Base.encode64("#{state.account_id}:#{state.license_key}")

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

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("MaxMind API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("MaxMind HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    # Validate IP format
    if String.match?(subject, ~r/^(\d{1,3}\.){3}\d{1,3}$/) or
         String.match?(subject, ~r/^[a-fA-F0-9:]+$/) do
      {:ok, subject}
    else
      {:error, :invalid_ip}
    end
  end

  defp parse_subject(%{ip: ip}), do: parse_subject(ip)
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(ip, data) do
    city = get_in(data, ["city", "names", "en"])
    country = get_in(data, ["country", "names", "en"])
    country_code = get_in(data, ["country", "iso_code"])
    continent = get_in(data, ["continent", "names", "en"])

    location = Map.get(data, "location") || %{}
    latitude = Map.get(location, "latitude")
    longitude = Map.get(location, "longitude")
    accuracy_radius = Map.get(location, "accuracy_radius")
    time_zone = Map.get(location, "time_zone")

    traits = Map.get(data, "traits") || %{}
    isp = Map.get(traits, "isp")
    organization = Map.get(traits, "organization")
    asn = Map.get(traits, "autonomous_system_number")
    as_org = Map.get(traits, "autonomous_system_organization")
    connection_type = Map.get(traits, "connection_type")
    user_type = Map.get(traits, "user_type")
    domain = Map.get(traits, "domain")

    # Anonymous IP detection
    is_anonymous = Map.get(traits, "is_anonymous", false)
    is_anonymous_vpn = Map.get(traits, "is_anonymous_vpn", false)
    is_hosting_provider = Map.get(traits, "is_hosting_provider", false)
    is_tor_exit_node = Map.get(traits, "is_tor_exit_node", false)

    location_str = [city, country] |> Enum.filter(& &1) |> Enum.join(", ")

    [
      Finding.new(
        title: "MaxMind: #{ip} - #{location_str}",
        snippet: build_snippet(ip, city, country, isp, is_anonymous, is_tor_exit_node),
        category: :technical,
        risk_level: assess_risk(is_anonymous, is_tor_exit_node, is_hosting_provider),
        confidence: 0.92,
        source_type: :tech_analysis,
        source_ref: "https://www.maxmind.com/",
        metadata: %{
          provider: "maxmind",
          ip: ip,
          city: city,
          country: country,
          country_code: country_code,
          continent: continent,
          latitude: latitude,
          longitude: longitude,
          accuracy_radius_km: accuracy_radius,
          time_zone: time_zone,
          isp: isp,
          organization: organization,
          asn: asn,
          as_organization: as_org,
          connection_type: connection_type,
          user_type: user_type,
          domain: domain,
          is_anonymous: is_anonymous,
          is_anonymous_vpn: is_anonymous_vpn,
          is_hosting_provider: is_hosting_provider,
          is_tor_exit_node: is_tor_exit_node,
          is_public_proxy: Map.get(traits, "is_public_proxy", false),
          is_residential_proxy: Map.get(traits, "is_residential_proxy", false)
        }
      )
    ]
  end

  @spec build_snippet(
          String.t(),
          String.t() | nil,
          String.t() | nil,
          String.t() | nil,
          boolean(),
          boolean()
        ) ::
          String.t()
  defp build_snippet(ip, city, country, isp, is_anonymous, is_tor) do
    location_str = [city, country] |> Enum.filter(& &1) |> Enum.join(", ")
    location_str = if location_str == "", do: "Unknown location", else: location_str

    anon_str =
      cond do
        is_tor -> "🧅 TOR Exit Node"
        is_anonymous -> "🕵️ Anonymous"
        true -> ""
      end

    isp_str = if isp, do: "ISP: #{isp}", else: "ISP: Unknown"

    """
    #{ip} → #{location_str}
    #{isp_str}
    #{anon_str}
    """
    |> String.trim()
  end

  @spec assess_risk(boolean(), boolean(), boolean()) :: atom()
  defp assess_risk(is_anonymous, is_tor, is_hosting) do
    cond do
      is_tor -> :high
      is_anonymous -> :medium
      is_hosting -> :low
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
      %{provider: :maxmind, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
