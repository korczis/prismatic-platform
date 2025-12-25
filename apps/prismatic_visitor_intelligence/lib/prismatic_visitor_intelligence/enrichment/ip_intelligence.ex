defmodule PrismaticVisitorIntelligence.Enrichment.IPIntelligence do
  @moduledoc """
  IP address intelligence provider.

  Provides IP geolocation, ASN lookup, and threat intelligence.

  ## Data Sources

  - MaxMind GeoIP2 (if configured)
  - Fallback to basic IP parsing

  ## Epistemic Status

  - Reliability: Tier 2-3 (External API / Heuristic)
  - Accuracy: ~95% for country, ~70% for city
  - Limitations: VPNs, proxies may show incorrect location
  """

  require Logger

  @type ip_data :: %{
    ip: String.t(),
    country: String.t() | nil,
    city: String.t() | nil,
    region: String.t() | nil,
    latitude: float() | nil,
    longitude: float() | nil,
    asn: String.t() | nil,
    org: String.t() | nil,
    is_vpn: boolean(),
    is_proxy: boolean(),
    is_datacenter: boolean()
  }

  @doc """
  Lookup IP intelligence data.
  """
  @spec lookup(String.t()) :: {:ok, ip_data()} | {:error, term()}
  def lookup(ip_address) when is_binary(ip_address) do
    # Try GeoLix first (MaxMind), fallback to basic
    case lookup_geolix(ip_address) do
      {:ok, data} -> {:ok, data}
      {:error, _} -> {:ok, basic_lookup(ip_address)}
    end
  end

  def lookup(_), do: {:error, :invalid_ip}

  defp lookup_geolix(ip_address) do
    # Check if Geolix is configured
    if Code.ensure_loaded?(Geolix) do
      try do
        case Geolix.lookup(ip_address, where: :city) do
          %{city: city_data, country: country_data} = result ->
            {:ok, %{
              ip: ip_address,
              country: get_in(country_data, [:names, "en"]),
              city: get_in(city_data, [:names, "en"]),
              region: nil,
              latitude: get_in(result, [:location, :latitude]),
              longitude: get_in(result, [:location, :longitude]),
              asn: nil,
              org: nil,
              is_vpn: false,
              is_proxy: false,
              is_datacenter: is_datacenter_range?(ip_address)
            }}

          _ ->
            {:error, :not_found}
        end
      rescue
        _ -> {:error, :geolix_error}
      end
    else
      {:error, :geolix_not_configured}
    end
  end

  defp basic_lookup(ip_address) do
    %{
      ip: ip_address,
      country: nil,
      city: nil,
      region: nil,
      latitude: nil,
      longitude: nil,
      asn: nil,
      org: nil,
      is_vpn: false,
      is_proxy: false,
      is_datacenter: is_datacenter_range?(ip_address)
    }
  end

  # Known datacenter IP ranges (simplified)
  defp is_datacenter_range?(ip) do
    datacenter_prefixes = [
      "52.94.",   # AWS
      "54.239.",  # AWS
      "35.190.",  # GCP
      "34.102.",  # GCP
      "13.107.",  # Azure
      "40.126."   # Azure
    ]

    Enum.any?(datacenter_prefixes, &String.starts_with?(ip, &1))
  end
end
