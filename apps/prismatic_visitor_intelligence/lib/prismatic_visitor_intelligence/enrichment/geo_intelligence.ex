defmodule PrismaticVisitorIntelligence.Enrichment.GeoIntelligence do
  @moduledoc """
  Geolocation intelligence - extended location data.
  """

  use GenServer

  require Logger

  alias PrismaticVisitorIntelligence.Cache
  alias PrismaticVisitorIntelligence.Enrichment.IPIntelligence

  @cache_table :visitor_enrichment_cache
  @cache_ttl :timer.hours(24)

  defstruct [:metrics]

  @type geo_data :: %{
          country: String.t() | nil,
          country_code: String.t() | nil,
          region: String.t() | nil,
          city: String.t() | nil,
          postal_code: String.t() | nil,
          latitude: float() | nil,
          longitude: float() | nil,
          timezone: String.t() | nil,
          currency_code: String.t() | nil,
          calling_code: String.t() | nil,
          is_eu: boolean(),
          is_gdpr_region: boolean()
        }

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec lookup(String.t()) :: {:ok, geo_data()} | {:error, term()}
  def lookup(ip_address) when is_binary(ip_address) do
    cache_key = "geo:#{ip_address}"

    case Cache.get(@cache_table, cache_key) do
      {:ok, cached} ->
        {:ok, cached}

      {:error, :not_found} ->
        GenServer.call(__MODULE__, {:lookup, ip_address}, 10_000)
    end
  end

  def lookup(_), do: {:error, :invalid_ip}

  @impl true
  def init(_opts) do
    Logger.info("[GeoIntelligence] Starting...")

    state = %__MODULE__{
      metrics: %{total_lookups: 0, successful: 0, failed: 0}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:lookup, ip_address}, _from, state) do
    result = perform_lookup(ip_address)

    case result do
      {:ok, data} ->
        cache_key = "geo:#{ip_address}"
        Cache.put(@cache_table, cache_key, data, ttl: @cache_ttl)

        new_metrics = %{state.metrics |
          total_lookups: state.metrics.total_lookups + 1,
          successful: state.metrics.successful + 1
        }

        {:reply, {:ok, data}, %{state | metrics: new_metrics}}

      error ->
        new_metrics = %{state.metrics |
          total_lookups: state.metrics.total_lookups + 1,
          failed: state.metrics.failed + 1
        }

        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, state.metrics, state}
  end

  defp perform_lookup(ip_address) do
    # Use IP intelligence data and extend it
    case IPIntelligence.lookup(ip_address) do
      {:ok, ip_data} ->
        country_code = ip_data.country_code

        geo_data = %{
          country: ip_data.country,
          country_code: country_code,
          region: ip_data.region,
          city: ip_data.city,
          postal_code: ip_data.zip,
          latitude: ip_data.latitude,
          longitude: ip_data.longitude,
          timezone: ip_data.timezone,
          currency_code: get_currency_code(country_code),
          calling_code: get_calling_code(country_code),
          is_eu: is_eu_country?(country_code),
          is_gdpr_region: is_gdpr_region?(country_code)
        }

        {:ok, geo_data}

      error ->
        error
    end
  end

  @eu_countries ~w(AT BE BG HR CY CZ DK EE FI FR DE GR HU IE IT LV LT LU MT NL PL PT RO SK SI ES SE)

  defp is_eu_country?(nil), do: false
  defp is_eu_country?(code), do: code in @eu_countries

  defp is_gdpr_region?(nil), do: false
  defp is_gdpr_region?(code) do
    # EU + EEA + UK + Switzerland
    code in @eu_countries or code in ~w(IS LI NO GB CH)
  end

  @currency_codes %{
    "US" => "USD", "GB" => "GBP", "EU" => "EUR", "JP" => "JPY", "CN" => "CNY",
    "CA" => "CAD", "AU" => "AUD", "CH" => "CHF", "CZ" => "CZK", "PL" => "PLN"
  }

  defp get_currency_code(nil), do: nil
  defp get_currency_code(code) do
    Map.get(@currency_codes, code) ||
      (if is_eu_country?(code), do: "EUR", else: nil)
  end

  @calling_codes %{
    "US" => "+1", "GB" => "+44", "DE" => "+49", "FR" => "+33", "JP" => "+81",
    "CN" => "+86", "CA" => "+1", "AU" => "+61", "CH" => "+41", "CZ" => "+420"
  }

  defp get_calling_code(nil), do: nil
  defp get_calling_code(code), do: Map.get(@calling_codes, code)
end
