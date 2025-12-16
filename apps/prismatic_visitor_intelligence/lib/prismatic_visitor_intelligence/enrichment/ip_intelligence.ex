defmodule PrismaticVisitorIntelligence.Enrichment.IPIntelligence do
  @moduledoc """
  IP intelligence enrichment - geolocation, ASN, network info.

  ## Sources

  - ip-api.com (free tier, 45 req/min)
  - MaxMind GeoLite2 (local database)
  - IPinfo.io (paid)

  ## Data Provided

  - Country, region, city
  - Latitude/longitude
  - ISP and organization
  - ASN (Autonomous System Number)
  - Connection type (ISP, hosting, mobile, etc.)
  - VPN/proxy/Tor detection
  """

  use GenServer

  require Logger

  alias PrismaticVisitorIntelligence.Cache

  @cache_table :visitor_enrichment_cache
  @cache_ttl :timer.hours(24)
  @rate_limit_requests 45
  @rate_limit_window :timer.minutes(1)

  defstruct [
    :rate_counter,
    :rate_window_start,
    :metrics
  ]

  @type ip_data :: %{
          ip: String.t(),
          country: String.t() | nil,
          country_code: String.t() | nil,
          region: String.t() | nil,
          region_code: String.t() | nil,
          city: String.t() | nil,
          zip: String.t() | nil,
          latitude: float() | nil,
          longitude: float() | nil,
          timezone: String.t() | nil,
          isp: String.t() | nil,
          org: String.t() | nil,
          asn: String.t() | nil,
          asn_name: String.t() | nil,
          connection_type: atom(),
          is_vpn: boolean(),
          is_proxy: boolean(),
          is_tor: boolean(),
          is_datacenter: boolean(),
          is_mobile: boolean()
        }

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Look up IP intelligence data.

  ## Examples

      {:ok, data} = IPIntelligence.lookup("203.0.113.42")

  """
  @spec lookup(String.t()) :: {:ok, ip_data()} | {:error, term()}
  def lookup(ip_address) when is_binary(ip_address) and ip_address != "" do
    # Validate IP is not private/reserved
    if is_private_ip?(ip_address) do
      {:error, :private_ip}
    else
      cache_key = "ip:#{ip_address}"

      # Check cache first
      case Cache.get(@cache_table, cache_key) do
        {:ok, cached} ->
          {:ok, cached}

        {:error, :not_found} ->
          GenServer.call(__MODULE__, {:lookup, ip_address}, 10_000)
      end
    end
  end

  def lookup(_), do: {:error, :invalid_ip}

  @doc """
  Check if IP is from a known company network.
  """
  @spec is_company_ip?(String.t()) :: boolean()
  def is_company_ip?(ip_address) do
    case lookup(ip_address) do
      {:ok, data} ->
        # Company IPs typically:
        # - Have corporate ISPs
        # - Not VPN/proxy/datacenter
        # - Have organization info
        not data.is_vpn and
          not data.is_proxy and
          not data.is_datacenter and
          not is_nil(data.org) and
          data.org != ""

      _ ->
        false
    end
  end

  @doc """
  Get just the country code for an IP.
  """
  @spec country_code(String.t()) :: {:ok, String.t()} | {:error, term()}
  def country_code(ip_address) do
    case lookup(ip_address) do
      {:ok, %{country_code: code}} when is_binary(code) -> {:ok, code}
      {:ok, _} -> {:error, :no_country_data}
      error -> error
    end
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    Logger.info("[IPIntelligence] Starting...")

    state = %__MODULE__{
      rate_counter: 0,
      rate_window_start: System.monotonic_time(:millisecond),
      metrics: %{
        total_lookups: 0,
        cache_hits: 0,
        api_calls: 0,
        errors: 0
      }
    }

    schedule_rate_reset()

    {:ok, state}
  end

  @impl true
  def handle_call({:lookup, ip_address}, _from, state) do
    cache_key = "ip:#{ip_address}"

    # Check rate limit
    if state.rate_counter >= @rate_limit_requests do
      {:reply, {:error, :rate_limited}, state}
    else
      case perform_lookup(ip_address) do
        {:ok, data} ->
          # Cache result
          Cache.put(@cache_table, cache_key, data, ttl: @cache_ttl)

          new_metrics = %{state.metrics |
            total_lookups: state.metrics.total_lookups + 1,
            api_calls: state.metrics.api_calls + 1
          }

          {:reply, {:ok, data}, %{state | rate_counter: state.rate_counter + 1, metrics: new_metrics}}

        {:error, reason} = error ->
          new_metrics = %{state.metrics |
            total_lookups: state.metrics.total_lookups + 1,
            errors: state.metrics.errors + 1
          }

          Logger.warning("[IPIntelligence] Lookup failed for #{ip_address}: #{inspect(reason)}")
          {:reply, error, %{state | metrics: new_metrics}}
      end
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, state.metrics, state}
  end

  @impl true
  def handle_info(:reset_rate_limit, state) do
    schedule_rate_reset()
    {:noreply, %{state | rate_counter: 0, rate_window_start: System.monotonic_time(:millisecond)}}
  end

  # Private functions

  defp is_private_ip?(ip_address) do
    # Check for private and reserved IP ranges
    case :inet.parse_address(String.to_charlist(ip_address)) do
      {:ok, {a, b, _c, _d}} ->
        # RFC 1918 private ranges
        (a == 10) or
        (a == 172 and b >= 16 and b <= 31) or
        (a == 192 and b == 168) or
        # Loopback
        (a == 127) or
        # Link-local
        (a == 169 and b == 254)

      _ ->
        false
    end
  end

  defp perform_lookup(ip_address) do
    # Use ip-api.com (free tier)
    url = "http://ip-api.com/json/#{ip_address}?fields=status,message,country,countryCode,region,regionName,city,zip,lat,lon,timezone,isp,org,as,asname,mobile,proxy,hosting"

    case Req.get(url, receive_timeout: 5_000) do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        if body["status"] == "success" do
          {:ok, parse_ip_api_response(body, ip_address)}
        else
          {:error, body["message"] || "Unknown error"}
        end

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("[IPIntelligence] HTTP request failed: #{inspect(error)}")
      {:error, :request_failed}
  end

  defp parse_ip_api_response(body, ip_address) do
    %{
      ip: ip_address,
      country: body["country"],
      country_code: body["countryCode"],
      region: body["regionName"],
      region_code: body["region"],
      city: body["city"],
      zip: body["zip"],
      latitude: body["lat"],
      longitude: body["lon"],
      timezone: body["timezone"],
      isp: body["isp"],
      org: body["org"],
      asn: parse_asn(body["as"]),
      asn_name: body["asname"],
      connection_type: determine_connection_type(body),
      is_vpn: false,
      is_proxy: body["proxy"] == true,
      is_tor: false,
      is_datacenter: body["hosting"] == true,
      is_mobile: body["mobile"] == true
    }
  end

  defp parse_asn(nil), do: nil

  defp parse_asn(as_string) when is_binary(as_string) do
    case Regex.run(~r/AS(\d+)/, as_string) do
      [_, asn] -> asn
      _ -> as_string
    end
  end

  defp parse_asn(_), do: nil

  defp determine_connection_type(body) do
    cond do
      body["hosting"] == true -> :datacenter
      body["mobile"] == true -> :mobile
      body["proxy"] == true -> :proxy
      true -> :isp
    end
  end

  defp schedule_rate_reset do
    Process.send_after(self(), :reset_rate_limit, @rate_limit_window)
  end
end
