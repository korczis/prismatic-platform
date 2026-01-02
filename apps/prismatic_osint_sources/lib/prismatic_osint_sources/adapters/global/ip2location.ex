defmodule PrismaticOsintSources.Adapters.Global.IP2Location do
  @moduledoc """
  IP2Location OSINT adapter for IP geolocation and proxy detection.

  IP2Location provides accurate IP geolocation data along with
  proxy/VPN detection capabilities.

  ## Features

  - **IP Geolocation**: Country, region, city, coordinates
  - **Proxy Detection**: VPN, Proxy, Datacenter detection
  - **ISP/ASN Data**: Network provider information
  - **Domain Lookup**: Associated domain for IP
  - **Usage Type**: Commercial, residential, education, etc.

  ## API Documentation

  - https://www.ip2location.io/documentation
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = IP2Location.init(api_key: "your-key")
      {:ok, findings} = IP2Location.run("8.8.8.8", state)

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

  @default_base_url "https://api.ip2location.io"
  @default_timeout 30_000

  # Usage types from IP2Location
  @usage_types %{
    "COM" => "Commercial",
    "ORG" => "Organization",
    "GOV" => "Government",
    "MIL" => "Military",
    "EDU" => "Education",
    "LIB" => "Library",
    "CDN" => "Content Delivery Network",
    "ISP" => "ISP",
    "MOB" => "Mobile ISP",
    "DCH" => "Data Center/Web Hosting",
    "SES" => "Search Engine Spider",
    "RSV" => "Reserved"
  }

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :ip2location

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("IP2LOCATION_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("ip2location"),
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
  Look up IP geolocation data.
  """
  @spec lookup(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup.

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.lookup(arg_3, %{})
    result
  """
  def lookup(ip, state) do
    lookup_ip(ip, state)
  end

  @doc """
  Check if IP is a proxy/VPN.
  """
  @spec check_proxy(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Checks proxy given ip and given state.

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.check_proxy(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.check_proxy(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.check_proxy(arg_3, %{})
    result
  """
  def check_proxy(ip, state) do
    case lookup_ip(ip, state) do
      {:ok, data} ->
        proxy_info = %{
          is_proxy: Map.get(data, "is_proxy"),
          proxy_type: Map.get(data, "proxy_type"),
          threat: Map.get(data, "threat")
        }

        {:ok, proxy_info}

      error ->
        error
    end
  end

  @doc """
  Get domain associated with IP.
  """
  @spec get_domain(String.t(), state()) :: {:ok, String.t() | nil} | {:error, term()}
  @doc """
  Gets domain given ip and given state.

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.get_domain(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.get_domain(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.IP2Location.get_domain(arg_3, %{})
    {:ok, result}
  """
  def get_domain(ip, state) do
    case lookup_ip(ip, state) do
      {:ok, data} -> {:ok, Map.get(data, "domain")}
      error -> error
    end
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup_ip(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup_ip(ip, state) do
    url = "#{state.base_url}/?key=#{state.api_key}&ip=#{ip}&format=json"

    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))

        # Check for API errors
        case Map.get(data, "error") do
          nil ->
            {:ok, data}

          error ->
            {:error, {:api_error, Map.get(error, "error_code"), Map.get(error, "error_message")}}
        end

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("IP2Location API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("IP2Location HTTP error: #{inspect(reason)}")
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
    city = Map.get(data, "city_name", "Unknown")
    region = Map.get(data, "region_name")

    usage_code = Map.get(data, "usage_type", "")
    usage_type = Map.get(@usage_types, usage_code, usage_code)

    is_proxy = Map.get(data, "is_proxy")
    proxy_type = Map.get(data, "proxy_type")

    [
      Finding.new(
        title: "IP2Location: #{ip} - #{city}, #{country}",
        snippet: build_snippet(data),
        category: :technical,
        risk_level: assess_risk(is_proxy, proxy_type),
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://www.ip2location.io/",
        metadata: %{
          provider: "ip2location",
          ip: ip,
          # Location
          country_code: Map.get(data, "country_code"),
          country: country,
          region: region,
          city: city,
          latitude: Map.get(data, "latitude"),
          longitude: Map.get(data, "longitude"),
          zip_code: Map.get(data, "zip_code"),
          # Network
          isp: Map.get(data, "isp"),
          domain: Map.get(data, "domain"),
          net_speed: Map.get(data, "net_speed"),
          idd_code: Map.get(data, "idd_code"),
          area_code: Map.get(data, "area_code"),
          weather_station_code: Map.get(data, "weather_station_code"),
          weather_station_name: Map.get(data, "weather_station_name"),
          mcc: Map.get(data, "mcc"),
          mnc: Map.get(data, "mnc"),
          mobile_brand: Map.get(data, "mobile_brand"),
          elevation: Map.get(data, "elevation"),
          usage_type: usage_type,
          usage_type_code: usage_code,
          # ASN
          as: Map.get(data, "as"),
          asn: Map.get(data, "asn"),
          as_name: Map.get(data, "as_name"),
          # Proxy detection
          is_proxy: is_proxy,
          proxy_type: proxy_type,
          threat: Map.get(data, "threat"),
          # Address type
          address_type: Map.get(data, "address_type")
        }
      )
    ]
  end

  @spec build_snippet(map()) :: String.t()
  defp build_snippet(data) do
    country = Map.get(data, "country_name", "Unknown")
    city = Map.get(data, "city_name", "Unknown")
    region = Map.get(data, "region_name")
    isp = Map.get(data, "isp", "Unknown")
    domain = Map.get(data, "domain")

    usage_code = Map.get(data, "usage_type", "")
    usage_type = Map.get(@usage_types, usage_code, usage_code)

    is_proxy = Map.get(data, "is_proxy")
    proxy_type = Map.get(data, "proxy_type")

    location =
      if region do
        "#{city}, #{region}, #{country}"
      else
        "#{city}, #{country}"
      end

    proxy_str =
      if is_proxy do
        "\nProxy: Yes (#{proxy_type || "Unknown type"})"
      else
        ""
      end

    domain_str = if domain && domain != "-", do: "\nDomain: #{domain}", else: ""

    """
    Location: #{location}
    ISP: #{isp}
    Usage Type: #{usage_type}#{domain_str}#{proxy_str}
    """
    |> String.trim()
  end

  @spec assess_risk(boolean() | nil, String.t() | nil) :: atom()
  defp assess_risk(is_proxy, proxy_type) do
    cond do
      proxy_type in ["TOR", "VPN"] -> :high
      proxy_type in ["DCH", "SES"] -> :medium
      is_proxy == true -> :medium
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
      %{provider: :ip2location, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
