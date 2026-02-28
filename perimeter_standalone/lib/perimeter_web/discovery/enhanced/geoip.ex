defmodule PrismaticPerimeterWeb.Discovery.Enhanced.GeoIP do
  @moduledoc """
  GeoIP location lookup integration for Phase 5 enhanced discovery.

  Uses MaxMind GeoLite2 database (City + ASN) for IP geolocation.
  NO external APIs. NO fallback services.
  If database unavailable or lookup fails → explicit error returned.
  """

  require Logger

  @doc """
  Lookup geolocation information for IP addresses from DNS analysis.

  Returns {:ok, geoip_data} with location mapping or {:error, reason}.
  """
  @spec analyze_geoip(map(), keyword()) :: {:ok, map()} | {:error, atom()}
  def analyze_geoip(dns_data, opts \\ []) do
    request_id = Keyword.get(opts, :request_id)
    a_records = Map.get(dns_data, :a_records, [])

    Logger.debug("[GeoIP] Analyzing GeoIP for #{length(a_records)} IP addresses",
      request_id: request_id
    )

    if a_records == [] do
      Logger.warning("[GeoIP] ❌ No A records for GeoIP lookup")
      {:error, :no_ip_addresses}
    else
      case lookup_geoip_bulk(a_records) do
        {:ok, geoip_results} ->
          geoip_data = %{
            ip_count: length(a_records),
            geoip_results: geoip_results,
            analyzed_at: DateTime.utc_now(),
            source: "maxmind_geoip2"
          }

          Logger.info("[GeoIP] ✅ GeoIP analysis complete for #{length(a_records)} IPs")
          {:ok, geoip_data}

        {:error, reason} ->
          Logger.warning("[GeoIP] ❌ GeoIP analysis failed: #{inspect(reason)}")
          {:error, :geoip_failed}
      end
    end
  end

  # Private functions

  @spec lookup_geoip_bulk([String.t()]) :: {:ok, [map()]} | {:error, term()}
  defp lookup_geoip_bulk(ip_addresses) do
    geoip_results =
      ip_addresses
      |> Enum.take(10)  # Limit to 10 IPs
      |> Enum.map(&lookup_single_geoip/1)
      |> Enum.reject(&is_nil/1)

    if geoip_results == [] do
      {:error, :all_lookups_failed}
    else
      {:ok, geoip_results}
    end
  end

  @spec lookup_single_geoip(String.t()) :: map() | nil
  defp lookup_single_geoip(ip_address) do
    # ONLY MaxMind local database - NO external APIs, NO fallback
    case try_maxmind_lookup(ip_address) do
      {:ok, geoip_info} ->
        Map.put(geoip_info, :ip_address, ip_address)

      {:error, reason} ->
        Logger.debug("[GeoIP] MaxMind lookup failed for #{ip_address}: #{inspect(reason)}")

        # Return structured error instead of nil to track failures
        %{
          ip_address: ip_address,
          city: nil,
          country: nil,
          country_code: nil,
          latitude: nil,
          longitude: nil,
          source: "maxmind_geoip2",
          lookup_status: "failed",
          error: format_error(reason)
        }
    end
  rescue
    exception ->
      Logger.debug("[GeoIP] Exception during lookup for #{ip_address}: #{inspect(exception)}")
      nil
  end

  @spec try_maxmind_lookup(String.t()) :: {:ok, map()} | {:error, term()}
  defp try_maxmind_lookup(ip_address) do
    # Check if Geolix is available and configured
    if Code.ensure_loaded?(Geolix) do
      case Geolix.lookup(ip_address, where: :city) do
        %{city: %{names: %{en: city}}, country: %{iso_code: country_code, names: %{en: country}},
          location: %{latitude: lat, longitude: lon}} = result ->
          {:ok, %{
            city: city,
            country: country,
            country_code: country_code,
            latitude: lat,
            longitude: lon,
            source: "maxmind_geoip2",
            lookup_status: "success",
            timezone: extract_timezone(result)
          }}

        %{country: %{iso_code: country_code, names: %{en: country}}} = result ->
          {:ok, %{
            city: nil,
            country: country,
            country_code: country_code,
            latitude: nil,
            longitude: nil,
            source: "maxmind_geoip2",
            lookup_status: "success",
            timezone: extract_timezone(result)
          }}

        _ ->
          {:error, :maxmind_no_data}
      end
    else
      {:error, :geoip_db_not_loaded}
    end
  rescue
    exception -> {:error, exception}
  end

  @spec extract_timezone(map()) :: String.t() | nil
  defp extract_timezone(%{location: %{time_zone: timezone}}) when is_binary(timezone), do: timezone
  defp extract_timezone(_), do: nil

  @spec format_error(term()) :: String.t()
  defp format_error(:geoip_db_not_loaded), do: "GeoIP database not loaded"
  defp format_error(:maxmind_no_data), do: "No GeoIP data for IP address"
  defp format_error(reason), do: "GeoIP lookup error: #{inspect(reason)}"
end
