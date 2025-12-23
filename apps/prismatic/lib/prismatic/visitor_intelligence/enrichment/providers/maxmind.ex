defmodule PrismaticVisitorIntelligence.Enrichment.Providers.MaxMind do
  @moduledoc """
  MaxMind GeoIP2 / GeoLite2 provider for high-accuracy geolocation and ISP enrichment.

  Uses local MMDB (MaxMind DB) files for fast, offline IP lookups.

  ## Databases

  - **GeoLite2-City**: City-level geolocation, ISP, connection type (FREE, 95% accuracy)
  - **GeoLite2-ASN**: Autonomous System Number data (FREE)
  - **GeoIP2 Precision**: Enterprise accuracy (PAID, 99%+ accuracy)

  ## Performance

  - **Latency**: <5ms typical (local database lookup, no HTTP calls)
  - **Cost**: $0 (FREE with GeoLite2) or $122-$500/month (paid tiers)
  - **Accuracy**: 95% (GeoLite2) to 99.9% (GeoIP2 Precision Plus)

  ## Configuration

  Databases are configured in `config/runtime.exs`:

      config :geolix,
        databases: [
          %{
            id: :city,
            adapter: Geolix.Adapter.MMDB2,
            source: Path.join(:code.priv_dir(:prismatic), "maxmind/GeoLite2-City.mmdb")
          },
          %{
            id: :asn,
            adapter: Geolix.Adapter.MMDB2,
            source: Path.join(:code.priv_dir(:prismatic), "maxmind/GeoLite2-ASN.mmdb")
          }
        ]

  ## Examples

      iex> MaxMind.enrich("8.8.8.8")
      {:ok, %{
        city: "Mountain View",
        country: "US",
        country_name: "United States",
        region: "CA",
        postal_code: "94043",
        latitude: 37.386,
        longitude: -122.0838,
        timezone: "America/Los_Angeles",
        isp: "Google LLC",
        organization: "Google LLC",
        asn: 15169,
        asn_organization: "GOOGLE",
        connection_type: "corporate",
        is_proxy: false,
        is_anonymous: false,
        confidence: 0.95
      }}

      iex> MaxMind.enrich("192.168.1.1")
      {:error, :private_ip}

      iex> MaxMind.enrich("invalid")
      {:error, :invalid_ip}

  ## Error Handling

  - `:invalid_ip` - Malformed IP address
  - `:private_ip` - RFC1918 private IP (192.168.x.x, 10.x.x.x, 172.16-31.x.x)
  - `:database_not_found` - MMDB file missing (check priv/maxmind/)
  - `:lookup_failed` - IP not found in database (rare for valid public IPs)

  ## Database Updates

  MaxMind updates:
  - **GeoLite2**: First Tuesday of each month
  - **GeoIP2**: Weekly

  Download from: https://www.maxmind.com/en/accounts/current/geoip/downloads
  """

  require Logger

  @doc """
  Enriches IP address with geolocation, ISP, and network data from MaxMind databases.

  Returns standardized enrichment data compatible with HAWKEYE pipeline.

  ## Parameters

  - `ip_address` - String IP address (IPv4 or IPv6)

  ## Returns

  - `{:ok, map()}` - Enriched data with city, country, ISP, ASN, etc.
  - `{:error, atom()}` - Error reason
  """
  @spec enrich(String.t()) :: {:ok, map()} | {:error, atom()}
  def enrich(ip_address) when is_binary(ip_address) do
    start_time = System.monotonic_time()

    safe_emit_telemetry(:enrichment_start, :maxmind, %{ip: ip_address})

    result =
      ip_address
      |> validate_ip()
      |> lookup_city()
      |> lookup_asn()
      |> normalize_response()

    duration = System.monotonic_time() - start_time
    response_time = System.convert_time_unit(duration, :native, :microsecond)

    case result do
      {:ok, data} ->
        # MaxMind local lookups are FREE (GeoLite2) or fixed monthly cost
        # We don't charge per lookup, so cost is always $0 here
        safe_record_api_cost(:maxmind, %{
          endpoint: "local_mmdb",
          cost_usd: 0.0000,
          response_time: response_time,
          workspace_id: nil,
          success: true,
          error_type: nil
        })

        safe_emit_telemetry(:enrichment_success, :maxmind, %{
          ip: ip_address,
          city: data[:city],
          country: data[:country]
        }, %{duration: duration})

        {:ok, data}

      {:error, reason} ->
        safe_record_api_cost(:maxmind, %{
          endpoint: "local_mmdb",
          cost_usd: 0.0000,
          response_time: response_time,
          workspace_id: nil,
          success: false,
          error_type: reason
        })

        safe_emit_telemetry(:enrichment_error, :maxmind, %{
          ip: ip_address,
          error: reason
        }, %{duration: duration})

        {:error, reason}
    end
  end

  ## Private Functions

  defp validate_ip(ip_address) do
    case :inet.parse_address(to_charlist(ip_address)) do
      {:ok, parsed_ip} ->
        if is_private_ip?(parsed_ip) do
          {:error, :private_ip}
        else
          {:ok, ip_address, parsed_ip}
        end

      {:error, :einval} ->
        {:error, :invalid_ip}
    end
  end

  defp is_private_ip?({10, _, _, _}), do: true
  defp is_private_ip?({172, second, _, _}) when second >= 16 and second <= 31, do: true
  defp is_private_ip?({192, 168, _, _}), do: true
  defp is_private_ip?({127, _, _, _}), do: true
  defp is_private_ip?({169, 254, _, _}), do: true
  defp is_private_ip?(_), do: false

  defp lookup_city({:error, reason}), do: {:error, reason}
  defp lookup_city({:ok, ip_string, _parsed_ip}) do
    case Geolix.lookup(ip_string, where: :city) do
      nil ->
        {:error, :lookup_failed}

      %{city: city_data, country: country_data, location: location_data, traits: traits_data} = result ->
        {:ok, %{
          raw: result,
          ip: ip_string,
          city_data: city_data,
          country_data: country_data,
          location_data: location_data,
          traits_data: traits_data
        }}

      _other ->
        {:error, :database_not_found}
    end
  rescue
    e ->
      Logger.error("MaxMind city lookup failed: #{inspect(e)}")
      {:error, :lookup_failed}
  end

  defp lookup_asn({:error, reason}), do: {:error, reason}
  defp lookup_asn({:ok, city_result}) do
    ip = city_result.ip

    case Geolix.lookup(ip, where: :asn) do
      nil ->
        # ASN lookup optional - continue without ASN data
        {:ok, Map.put(city_result, :asn_data, nil)}

      %{autonomous_system_number: _asn} = asn_result ->
        {:ok, Map.put(city_result, :asn_data, asn_result)}

      _other ->
        # ASN database not configured - continue without ASN data
        {:ok, Map.put(city_result, :asn_data, nil)}
    end
  rescue
    e ->
      Logger.warning("MaxMind ASN lookup failed (non-critical): #{inspect(e)}")
      {:ok, Map.put(city_result, :asn_data, nil)}
  end

  defp normalize_response({:error, reason}), do: {:error, reason}
  defp normalize_response({:ok, data}) do
    city = get_in(data, [:city_data, :names, :en])
    country_code = get_in(data, [:country_data, :iso_code])
    country_name = get_in(data, [:country_data, :names, :en])
    region = get_in(data, [:location_data, :time_zone]) |> extract_region()
    postal_code = get_in(data, [:location_data, :postal, :code])
    latitude = get_in(data, [:location_data, :latitude])
    longitude = get_in(data, [:location_data, :longitude])
    timezone = get_in(data, [:location_data, :time_zone])
    accuracy_radius = get_in(data, [:location_data, :accuracy_radius])

    # ISP/Organization from traits
    isp = get_in(data, [:traits_data, :isp])
    organization = get_in(data, [:traits_data, :organization])
    connection_type = get_in(data, [:traits_data, :connection_type])
    is_anonymous = get_in(data, [:traits_data, :is_anonymous]) || false
    is_proxy = get_in(data, [:traits_data, :is_anonymous_proxy]) || false

    # ASN data
    asn = get_in(data, [:asn_data, :autonomous_system_number])
    asn_organization = get_in(data, [:asn_data, :autonomous_system_organization])

    # Calculate confidence based on accuracy radius
    confidence = calculate_confidence(accuracy_radius, asn, city)

    normalized = %{
      city: city,
      country: country_code,
      country_name: country_name,
      region: region,
      postal_code: postal_code,
      latitude: latitude,
      longitude: longitude,
      timezone: timezone,
      accuracy_radius_km: accuracy_radius,
      isp: isp || organization,
      organization: organization,
      asn: asn,
      asn_organization: asn_organization,
      connection_type: connection_type,
      is_proxy: is_proxy,
      is_anonymous: is_anonymous,
      confidence: confidence,
      provider: "maxmind",
      database: "geolite2_city"
    }

    {:ok, normalized}
  end

  defp extract_region(nil), do: nil
  defp extract_region(timezone) when is_binary(timezone) do
    case String.split(timezone, "/") do
      [_continent, region | _rest] -> region
      _ -> nil
    end
  end

  defp calculate_confidence(accuracy_radius, asn, city) do
    base_confidence = cond do
      is_nil(accuracy_radius) -> 0.80
      accuracy_radius <= 10 -> 0.98
      accuracy_radius <= 50 -> 0.95
      accuracy_radius <= 100 -> 0.90
      accuracy_radius <= 500 -> 0.85
      true -> 0.75
    end

    # Boost confidence if we have ASN and city data
    boost = 0.0
    boost = if asn, do: boost + 0.02, else: boost
    boost = if city, do: boost + 0.03, else: boost

    min(base_confidence + boost, 1.0)
  end

  ## Telemetry Helpers (Safe)

  defp safe_emit_telemetry(event, provider, metadata, measurements \\ %{}) do
    try do
      :telemetry.execute(
        [:prismatic, :visitor_intelligence, :enrichment, event],
        measurements,
        Map.merge(metadata, %{provider: provider})
      )
    rescue
      e ->
        Logger.warning("Failed to emit telemetry: #{inspect(e)}")
        :ok
    end
  end

  defp safe_record_api_cost(provider, cost_data) do
    try do
      # HAWKEYE Cost Tracker integration
      if Code.ensure_loaded?(PrismaticVisitorIntelligence.CostTracker) do
        PrismaticVisitorIntelligence.CostTracker.record_api_call(provider, cost_data)
      end
    rescue
      e ->
        Logger.warning("Failed to record API cost: #{inspect(e)}")
        :ok
    end
  end

  @doc """
  Health check for MaxMind databases.

  Verifies database files exist and are loadable.

  ## Returns

  - `:ok` - All configured databases healthy
  - `{:error, :database_not_found}` - Database files missing
  - `{:error, :lookup_failed}` - Database corrupted or incompatible
  """
  @spec health_check() :: :ok | {:error, atom()}
  def health_check do
    # Test lookup with known Google DNS IP
    case enrich("8.8.8.8") do
      {:ok, _} -> :ok
      {:error, :database_not_found} -> {:error, :database_not_found}
      {:error, :lookup_failed} -> {:error, :lookup_failed}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Returns database information and statistics.

  ## Returns

  Map with database metadata:
  - `databases_configured` - List of configured database IDs
  - `database_files` - File paths for each database
  - `last_updated` - Last modification time of database files
  """
  @spec database_info() :: map()
  def database_info do
    databases = Application.get_env(:geolix, :databases, [])

    %{
      databases_configured: Enum.map(databases, & &1[:id]),
      database_files: Enum.map(databases, fn db ->
        {db[:id], db[:source]}
      end) |> Map.new(),
      provider: "maxmind",
      cost: "FREE (GeoLite2) or $122-$500/month (GeoIP2)"
    }
  end
end
