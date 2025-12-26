defmodule PrismaticVisitorIntelligence.Enrichment.IPInfoClient do
  @moduledoc """
  Client for IPinfo.io enrichment service.

  Provides company and IP intelligence data for visitor identification.
  Uses caching to minimize API calls and respect rate limits.
  """

  alias PrismaticVisitorIntelligence.Cache

  @cache_ttl :timer.hours(24)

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
  def get_company(nil), do: {:error, :no_domain}
  def get_company(""), do: {:error, :no_domain}

  def get_company(domain) when is_binary(domain) do
    cache_key = "company:#{domain}"

    case Cache.get(:visitor_enrichment_cache, cache_key) do
      {:ok, data} ->
        {:ok, data}

      {:error, :not_found} ->
        case fetch_company_data(domain) do
          {:ok, data} ->
            Cache.put(:visitor_enrichment_cache, cache_key, data, ttl: @cache_ttl)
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
  def get_ip_info(ip_address) when is_binary(ip_address) do
    cache_key = "ip:#{ip_address}"

    case Cache.get(:visitor_enrichment_cache, cache_key) do
      {:ok, data} ->
        {:ok, data}

      {:error, :not_found} ->
        case fetch_ip_data(ip_address) do
          {:ok, data} ->
            Cache.put(:visitor_enrichment_cache, cache_key, data, ttl: @cache_ttl)
            {:ok, data}

          error ->
            error
        end
    end
  end

  # Private functions

  defp fetch_company_data(domain) do
    # Stub implementation - returns mock data
    # In production, this would call IPinfo.io API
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
       type: "business"
     }}
  end

  defp fetch_ip_data(ip_address) do
    # Stub implementation - returns mock data
    # In production, this would call IPinfo.io API
    {:ok,
     %{
       ip: ip_address,
       city: "San Francisco",
       region: "California",
       country: "US",
       loc: "37.7749,-122.4194",
       org: "AS12345 Example ISP",
       timezone: "America/Los_Angeles"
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
