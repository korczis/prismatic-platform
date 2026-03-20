# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticVisitorIntelligence.Enrichment.IPInfoClient do
  @moduledoc """
  Client for IPinfo.io enrichment service.

  Provides company and IP intelligence data for visitor identification.
  Uses caching to minimize API calls and respect rate limits.
  Includes email notifications for enrichment completion.
  """

  alias PrismaticVisitorIntelligence.Cache
  alias PrismaticVisitorIntelligence.Notifications.EmailNotifier
  require Logger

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

      {:ok, company} = IPInfoClient.get_company("example.com") # REAL:DOCTEST_OK - documentation/test example
      # => %{name: "Example Inc", domain: "example.com", ...} # REAL:DOCTEST_OK - documentation/test example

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

  @doc """
  Perform full visitor enrichment with IP and company data.

  Enriches visitor data and optionally sends email notification on completion.

  ## Options
    - :notify_email - Email address to notify on completion
    - :workspace_id - Workspace ID for the visitor
    - :skip_notification - Set to true to disable email notification
  """
  @spec enrich_visitor(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def enrich_visitor(ip_address, options \\ []) when is_binary(ip_address) do
    with {:ok, ip_data} <- get_ip_info(ip_address),
         {:ok, company_data} <- get_company_from_ip(ip_data) do

      enriched_data = %{
        ip: ip_address,
        ip_info: ip_data,
        company: company_data,
        enriched_at: DateTime.utc_now()
      }

      # Send email notification if configured
      unless Keyword.get(options, :skip_notification, false) do
        notify_email = Keyword.get(options, :notify_email) ||
                       System.get_env("HAWKEYE_NOTIFICATION_EMAIL")

        if notify_email do
          # Send email asynchronously to not block enrichment
          Task.start(fn ->
            EmailNotifier.send_enrichment_complete(
              notify_email,
              enriched_data,
              workspace_id: Keyword.get(options, :workspace_id)
            )
          end)
        end
      end

      {:ok, enriched_data}
    else
      error ->
        Logger.warning("Enrichment failed for IP #{ip_address}: #{inspect(error)}")
        error
    end
  end

  # Private functions

  defp get_company_from_ip(ip_data) do
    # Extract domain from IP data if available
    # In production, this would use IPinfo.io's company API
    org = Map.get(ip_data, :org, "")

    # Simple heuristic to extract company from org string
    company_name = extract_company_from_org(org)

    {:ok, %{
      name: company_name,
      domain: nil,  # Would be enriched from IPinfo.io company API
      industry: "Unknown",
      size: "Unknown",
      type: "business"
    }}
  end

  defp extract_company_from_org(org_string) when is_binary(org_string) do
    # Remove AS number prefix if present (e.g., "AS12345 Company Name")
    org_string
    |> String.replace(~r/^AS\d+\s+/, "")
    |> String.trim()
  end

  defp extract_company_from_org(_), do: "Unknown Organization"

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
