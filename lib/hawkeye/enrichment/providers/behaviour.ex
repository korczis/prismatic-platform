defmodule Hawkeye.Enrichment.Providers.Behaviour do
  @moduledoc """
  Behavior interface for HAWKEYE enrichment providers.

  Defines callbacks and response schemas for all provider types:
  - Geo/IP enrichment providers
  - Company enrichment providers
  - Person enrichment providers
  - Domain enrichment providers

  All providers must implement health checks and return normalized responses.
  """

  @doc """
  Health check for provider availability.

  Returns provider status, latency, and any relevant metadata.
  Should complete within 5 seconds.
  """
  @callback health_check() :: {:ok, health_status()} | {:error, term()}

  @doc """
  Get provider metadata including name, version, and capabilities.
  """
  @callback provider_info() :: provider_info()

  @doc """
  Enrich IP address with geolocation and network information.

  ## Parameters
  - `ip_address` - IPv4 or IPv6 address as string
  - `opts` - Provider-specific options

  ## Returns
  Normalized geo response or error
  """
  @callback enrich_ip(ip_address :: String.t(), opts :: keyword()) ::
              {:ok, geo_response()} | {:error, error_response()}

  @doc """
  Enrich domain with company and technical information.

  ## Parameters
  - `domain` - Fully qualified domain name
  - `opts` - Provider-specific options

  ## Returns
  Normalized domain response or error
  """
  @callback enrich_domain(domain :: String.t(), opts :: keyword()) ::
              {:ok, domain_response()} | {:error, error_response()}

  @doc """
  Enrich company data with additional business information.

  ## Parameters
  - `company_data` - Map with company identifiers (name, domain, etc.)
  - `opts` - Provider-specific options

  ## Returns
  Normalized company response or error
  """
  @callback enrich_company(company_data :: map(), opts :: keyword()) ::
              {:ok, company_response()} | {:error, error_response()}

  @doc """
  Enrich person data with professional information.

  ## Parameters
  - `person_data` - Map with person identifiers (email, name, etc.)
  - `opts` - Provider-specific options

  ## Returns
  Normalized person response or error
  """
  @callback enrich_person(person_data :: map(), opts :: keyword()) ::
              {:ok, person_response()} | {:error, error_response()}

  @doc """
  Batch enrich multiple entities of the same type.

  ## Parameters
  - `type` - :ip, :domain, :company, or :person
  - `entities` - List of entities to enrich
  - `opts` - Provider-specific options

  ## Returns
  List of normalized responses with entity correlation
  """
  @callback batch_enrich(type :: enrichment_type(), entities :: list(), opts :: keyword()) ::
              {:ok, list(enrichment_result())} | {:error, error_response()}

  # Optional callbacks - providers can choose which to implement
  @optional_callbacks [enrich_ip: 2, enrich_domain: 2, enrich_company: 2, enrich_person: 2, batch_enrich: 3]

  # Type definitions

  @type enrichment_type :: :ip | :domain | :company | :person

  @type provider_info :: %{
          name: String.t(),
          version: String.t(),
          capabilities: list(enrichment_type()),
          rate_limits: rate_limits(),
          required_config: list(atom())
        }

  @type rate_limits :: %{
          requests_per_second: non_neg_integer(),
          requests_per_minute: non_neg_integer(),
          requests_per_hour: non_neg_integer(),
          concurrent_requests: non_neg_integer()
        }

  @type health_status :: %{
          status: :healthy | :degraded | :unhealthy,
          latency_ms: non_neg_integer(),
          last_check: DateTime.t(),
          error_count: non_neg_integer(),
          success_rate: float(),
          metadata: map()
        }

  @type geo_response :: %{
          # Location data
          country: String.t() | nil,
          country_code: String.t() | nil,
          city: String.t() | nil,
          region: String.t() | nil,
          region_code: String.t() | nil,
          postal_code: String.t() | nil,
          latitude: float() | nil,
          longitude: float() | nil,
          timezone: String.t() | nil,

          # Network data
          asn: String.t() | nil,
          as_org: String.t() | nil,
          isp: String.t() | nil,
          connection_type: String.t() | nil,

          # Risk and classification
          is_vpn: boolean() | nil,
          is_proxy: boolean() | nil,
          is_tor: boolean() | nil,
          is_hosting: boolean() | nil,
          is_mobile: boolean() | nil,
          threat_level: :low | :medium | :high | nil,

          # Metadata
          confidence: float(),
          provider: String.t(),
          timestamp: DateTime.t(),
          raw_response: map() | nil
        }

  @type domain_response :: %{
          # Domain information
          domain: String.t(),
          registered_domain: String.t() | nil,
          tld: String.t() | nil,
          subdomains: list(String.t()),

          # DNS records
          a_records: list(String.t()),
          mx_records: list(String.t()),
          ns_records: list(String.t()),
          txt_records: list(String.t()),

          # Technical details
          ssl_cert: ssl_info() | nil,
          technologies: list(technology_info()),
          cms: String.t() | nil,
          hosting_provider: String.t() | nil,
          cdn_provider: String.t() | nil,

          # Company association
          company_name: String.t() | nil,
          company_domain: String.t() | nil,

          # Risk and reputation
          reputation_score: float() | nil,
          is_parked: boolean() | nil,
          is_malicious: boolean() | nil,
          categories: list(String.t()),

          # Metadata
          confidence: float(),
          provider: String.t(),
          timestamp: DateTime.t(),
          raw_response: map() | nil
        }

  @type company_response :: %{
          # Basic information
          name: String.t(),
          legal_name: String.t() | nil,
          domain: String.t() | nil,
          website: String.t() | nil,
          description: String.t() | nil,

          # Classification
          industry: String.t() | nil,
          industry_group: String.t() | nil,
          sector: String.t() | nil,
          naics_code: String.t() | nil,
          sic_code: String.t() | nil,

          # Size and metrics
          employee_count: integer() | nil,
          employee_range: String.t() | nil,
          revenue: number() | nil,
          revenue_range: String.t() | nil,
          funding_total: number() | nil,

          # Location
          headquarters: address_info() | nil,
          locations: list(address_info()),

          # Contact
          phone: String.t() | nil,
          email_domains: list(String.t()),

          # Social presence
          linkedin_url: String.t() | nil,
          twitter_handle: String.t() | nil,
          facebook_url: String.t() | nil,
          crunchbase_url: String.t() | nil,

          # Business details
          founded_year: integer() | nil,
          public_symbol: String.t() | nil,
          type: String.t() | nil,
          tags: list(String.t()),
          technologies: list(String.t()),

          # Metadata
          confidence: float(),
          provider: String.t(),
          timestamp: DateTime.t(),
          raw_response: map() | nil
        }

  @type person_response :: %{
          # Identity
          full_name: String.t() | nil,
          first_name: String.t() | nil,
          last_name: String.t() | nil,
          email: String.t() | nil,

          # Professional
          title: String.t() | nil,
          seniority: String.t() | nil,
          department: String.t() | nil,
          company_name: String.t() | nil,
          company_domain: String.t() | nil,

          # Contact
          phone: String.t() | nil,
          location: String.t() | nil,

          # Social profiles
          linkedin_url: String.t() | nil,
          twitter_handle: String.t() | nil,
          github_username: String.t() | nil,

          # Metadata
          confidence: float(),
          provider: String.t(),
          timestamp: DateTime.t(),
          raw_response: map() | nil
        }

  @type ssl_info :: %{
          issuer: String.t() | nil,
          subject: String.t() | nil,
          valid_from: DateTime.t() | nil,
          valid_until: DateTime.t() | nil,
          is_valid: boolean() | nil,
          cipher_suite: String.t() | nil
        }

  @type technology_info :: %{
          name: String.t(),
          category: String.t(),
          version: String.t() | nil,
          confidence: float()
        }

  @type address_info :: %{
          street: String.t() | nil,
          city: String.t() | nil,
          state: String.t() | nil,
          postal_code: String.t() | nil,
          country: String.t() | nil,
          country_code: String.t() | nil,
          latitude: float() | nil,
          longitude: float() | nil
        }

  @type error_response :: %{
          error_type: error_type(),
          message: String.t(),
          details: map() | nil,
          retry_after: non_neg_integer() | nil,
          provider: String.t() | nil,
          timestamp: DateTime.t()
        }

  @type error_type ::
          :invalid_input
          | :not_found
          | :rate_limited
          | :unauthorized
          | :provider_error
          | :network_error
          | :timeout
          | :invalid_response

  @type enrichment_result :: %{
          entity: term(),
          result: {:ok, map()} | {:error, error_response()},
          duration_ms: non_neg_integer()
        }

  @doc """
  Helper function to create a standardized error response.
  """
  @spec error(error_type(), String.t(), keyword()) :: error_response()
  def error(type, message, opts \\ []) do
    %{
      error_type: type,
      message: message,
      details: Keyword.get(opts, :details),
      retry_after: Keyword.get(opts, :retry_after),
      provider: Keyword.get(opts, :provider),
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Helper function to add standard metadata to responses.
  """
  @spec add_metadata(map(), String.t(), float()) :: map()
  def add_metadata(response, provider, confidence) do
    response
    |> Map.put(:provider, provider)
    |> Map.put(:confidence, confidence)
    |> Map.put(:timestamp, DateTime.utc_now())
  end

  @doc """
  Validate if a provider implements required callbacks for given capability.
  """
  @spec validates_capability?(module(), enrichment_type()) :: boolean()
  def validates_capability?(provider_module, capability) do
    case capability do
      :ip -> function_exported?(provider_module, :enrich_ip, 2)
      :domain -> function_exported?(provider_module, :enrich_domain, 2)
      :company -> function_exported?(provider_module, :enrich_company, 2)
      :person -> function_exported?(provider_module, :enrich_person, 2)
      _ -> false
    end
  end
end
