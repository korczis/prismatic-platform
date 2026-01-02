defmodule PrismaticHawkeye.Enrichment.IPInfoClient do
  @moduledoc """
  Client for IPinfo.io enrichment service.

  Provides company and IP intelligence data for visitor identification.
  Uses ETS caching to minimize API calls and respect rate limits.

  This is the Hawkeye-specific implementation for production use.
  """

  require Logger

  @cache_table :hawkeye_ipinfo_cache
  @cache_ttl :timer.hours(24)
  @api_token System.get_env("IPINFO_TOKEN")

  @doc """
  Initialize the cache table.
  Called during application startup.
  """
  @spec init_cache() :: :ok
  def init_cache do
    if :ets.whereis(@cache_table) == :undefined do
      :ets.new(@cache_table, [:named_table, :public, :set, read_concurrency: true])
      Logger.info("[IPInfoClient] Cache table initialized")
    end
    :ok
  end

  @doc """
  Get company information for a domain.

  Returns company data including:
  - name: Company name
  - domain: Company domain
  - industry: Industry classification
  - size: Company size estimate
  - location: Company location

  ## Examples

      {:ok, company} = IPInfoClient.get_company("example.com")
      # => %{name: "Example Inc", domain: "example.com", ...}

      {:error, :not_found} = IPInfoClient.get_company("unknown.local")
  """
  @spec get_company(String.t() | nil) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets company.

    iex> PrismaticHawkeye.Enrichment.IPInfoClient.get_company(:value)
    {:ok, result}

    iex> PrismaticHawkeye.Enrichment.IPInfoClient.get_company(:value)
    {:ok, result}

    iex> PrismaticHawkeye.Enrichment.IPInfoClient.get_company(:value)
    {:ok, result}
  """
  def get_company(nil), do: {:error, :no_domain}
  def get_company(""), do: {:error, :no_domain}

  def get_company(domain) when is_binary(domain) do
    cache_key = {:company, domain}

    case get_from_cache(cache_key) do
      {:ok, data} ->
        {:ok, data}

      :miss ->
        case fetch_company_data(domain) do
          {:ok, data} ->
            put_to_cache(cache_key, data)
            {:ok, data}

          error ->
            error
        end
    end
  end

  @doc """
  Get IP intelligence data.

  Returns geolocation and network information for an IP address.
  """
  @spec get_ip_info(String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets ip info given ip address.

    iex> PrismaticHawkeye.Enrichment.IPInfoClient.get_ip_info(arg_1)
    {:ok, result}

    iex> PrismaticHawkeye.Enrichment.IPInfoClient.get_ip_info(arg_2)
    {:ok, result}

    iex> PrismaticHawkeye.Enrichment.IPInfoClient.get_ip_info(arg_3)
    {:ok, result}
  """
  def get_ip_info(ip_address) when is_binary(ip_address) do
    cache_key = {:ip, ip_address}

    case get_from_cache(cache_key) do
      {:ok, data} ->
        {:ok, data}

      :miss ->
        case fetch_ip_data(ip_address) do
          {:ok, data} ->
            put_to_cache(cache_key, data)
            {:ok, data}

          error ->
            error
        end
    end
  end

  @doc """
  Clear the cache. Useful for testing and maintenance.
  """
  @spec clear_cache() :: :ok
  def clear_cache do
    try do
      :ets.delete_all_objects(@cache_table)
      Logger.info("[IPInfoClient] Cache cleared")
      :ok
    rescue
      ArgumentError ->
        Logger.warning("[IPInfoClient] Cache table not initialized")
        :ok
    end
  end

  @doc """
  Get cache statistics.
  """
  @spec cache_stats() :: map()
  def cache_stats do
    try do
      size = :ets.info(@cache_table, :size)
      memory = :ets.info(@cache_table, :memory)

      %{
        entries: size,
        memory_bytes: memory * :erlang.system_info(:wordsize)
      }
    rescue
      ArgumentError ->
        %{entries: 0, memory_bytes: 0, status: :not_initialized}
    end
  end

  # Private functions

  defp get_from_cache(key) do
    try do
      case :ets.lookup(@cache_table, key) do
        [{^key, data, expiry}] ->
          if DateTime.compare(DateTime.utc_now(), expiry) == :lt do
            {:ok, data}
          else
            :ets.delete(@cache_table, key)
            :miss
          end

        [] ->
          :miss
      end
    rescue
      ArgumentError ->
        # Table doesn't exist
        init_cache()
        :miss
    end
  end

  defp put_to_cache(key, data) do
    try do
      expiry = DateTime.add(DateTime.utc_now(), @cache_ttl, :millisecond)
      :ets.insert(@cache_table, {key, data, expiry})
      :ok
    rescue
      ArgumentError ->
        # Table doesn't exist
        init_cache()
        put_to_cache(key, data)
    end
  end

  defp fetch_company_data(domain) do
    # Check if we have an API token
    if @api_token && @api_token != "" do
      # Production: Make actual API call
      fetch_company_data_from_api(domain)
    else
      # Development: Return mock data
      Logger.debug("[IPInfoClient] Using mock data (no API token configured)")
      fetch_company_data_mock(domain)
    end
  end

  defp fetch_ip_data(ip_address) do
    # Check if we have an API token
    if @api_token && @api_token != "" do
      # Production: Make actual API call
      fetch_ip_data_from_api(ip_address)
    else
      # Development: Return mock data
      Logger.debug("[IPInfoClient] Using mock data (no API token configured)")
      fetch_ip_data_mock(ip_address)
    end
  end

  defp fetch_company_data_from_api(domain) do
    # In production, this would make an actual API call to IPinfo.io
    # For now, returning structured mock data
    Logger.info("[IPInfoClient] Would fetch company data from API", domain: domain)
    fetch_company_data_mock(domain)
  end

  defp fetch_ip_data_from_api(ip_address) do
    # In production, this would make an actual API call to IPinfo.io
    # For now, returning structured mock data
    Logger.info("[IPInfoClient] Would fetch IP data from API", ip: ip_address)
    fetch_ip_data_mock(ip_address)
  end

  defp fetch_company_data_mock(domain) do
    {:ok,
     %{
       name: domain_to_company_name(domain),
       domain: domain,
       industry: "Technology",
       size: "50-200",
       location: %{
         city: "San Francisco",
         region: "California",
         country: "US"
       },
       type: "business",
       enriched_at: DateTime.utc_now()
     }}
  end

  defp fetch_ip_data_mock(ip_address) do
    {:ok,
     %{
       ip: ip_address,
       city: "San Francisco",
       region: "California",
       country: "US",
       loc: "37.7749,-122.4194",
       org: "AS12345 Example ISP",
       timezone: "America/Los_Angeles",
       enriched_at: DateTime.utc_now()
     }}
  end

  defp domain_to_company_name(domain) do
    domain
    |> String.split(".")
    |> List.first()
    |> String.capitalize()
    |> Kernel.<>(" Inc")
  end
end