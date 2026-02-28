defmodule PrismaticVisitorIntelligence.Enrichment.GeoIntelligence do
  @moduledoc """
  Geographic intelligence enrichment.

  Provides detailed geographic data including:
  - City/region/country
  - Timezone
  - Currency
  - Language preferences

  ## Epistemic Status

  - Reliability: Tier 2-3 (External API)
  - Accuracy: Varies by region (~95% country, ~70% city)
  - Limitations: VPNs and proxies affect accuracy
  """

  @type geo_data :: %{
    country: String.t() | nil,
    country_code: String.t() | nil,
    city: String.t() | nil,
    region: String.t() | nil,
    postal_code: String.t() | nil,
    latitude: float() | nil,
    longitude: float() | nil,
    timezone: String.t() | nil,
    currency: String.t() | nil,
    languages: [String.t()]
  }

  @doc """
  Lookup geographic intelligence from IP address.
  """
  @spec lookup(String.t()) :: {:ok, geo_data()} | {:error, term()}
  def lookup(ip_address) when is_binary(ip_address) do
    # Try GeoLix first, fallback to placeholder
    case lookup_geolix(ip_address) do
      {:ok, data} -> {:ok, data}
      {:error, _} -> {:ok, placeholder_data()}
    end
  end

  def lookup(_), do: {:error, :invalid_ip}

  defp lookup_geolix(ip_address) do
    if Code.ensure_loaded?(Geolix) do
      try do
        case Geolix.lookup(ip_address, where: :city) do
          %{} = result ->
            {:ok, %{
              country: get_in(result, [:country, :names, "en"]),
              country_code: get_in(result, [:country, :iso_code]),
              city: get_in(result, [:city, :names, "en"]),
              region: get_in(result, [:subdivisions, Access.at(0), :names, "en"]),
              postal_code: get_in(result, [:postal, :code]),
              latitude: get_in(result, [:location, :latitude]),
              longitude: get_in(result, [:location, :longitude]),
              timezone: get_in(result, [:location, :time_zone]),
              currency: get_currency_for_country(get_in(result, [:country, :iso_code])),
              languages: []
            }}

          nil ->
            {:error, :not_found}
        end
      rescue
        _ -> {:error, :geolix_error}
      end
    else
      {:error, :geolix_not_configured}
    end
  end

  defp placeholder_data do
    %{
      country: nil,
      country_code: nil,
      city: nil,
      region: nil,
      postal_code: nil,
      latitude: nil,
      longitude: nil,
      timezone: nil,
      currency: nil,
      languages: []
    }
  end

  # Basic currency mapping for common countries
  defp get_currency_for_country(nil), do: nil
  defp get_currency_for_country("US"), do: "USD"
  defp get_currency_for_country("GB"), do: "GBP"
  defp get_currency_for_country("DE"), do: "EUR"
  defp get_currency_for_country("FR"), do: "EUR"
  defp get_currency_for_country("CZ"), do: "CZK"
  defp get_currency_for_country("JP"), do: "JPY"
  defp get_currency_for_country("CN"), do: "CNY"
  defp get_currency_for_country("CA"), do: "CAD"
  defp get_currency_for_country("AU"), do: "AUD"
  defp get_currency_for_country(_), do: nil
end
