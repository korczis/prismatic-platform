if Mix.env() in [:test, :dev] do
  defmodule Hawkeye.Enrichment.Providers.MockProvider do
    @moduledoc """
    Mock enrichment provider for testing and development.

    **CRITICAL SECURITY NOTICE**: This module contains mock implementations and should
    NEVER be used in production. Compile-time guards ensure it's only available in
    :test and :dev environments.

    Provides deterministic responses for all enrichment types.
    Useful for testing the enrichment pipeline without external API dependencies.

    ## Environment Restrictions

    This module is ONLY compiled in `:test` and `:dev` environments. Production builds
    will exclude this entirely to prevent accidental usage of fake data.

    ## Security Warning

    This provider returns hardcoded fake data including:
    - Fake email addresses (like john.doe@example.com)
    - Mock IP geolocation data
    - Simulated company information

    Using this in production would result in completely inaccurate intelligence data.
    """

    use Hawkeye.Enrichment.Providers.Base,
      name: "MockProvider",
      version: "1.0.0",
      capabilities: [:ip, :domain, :company, :person],
      rate_limits: %{
        requests_per_second: 1000,
        requests_per_minute: 10_000,
        requests_per_hour: 100_000,
        concurrent_requests: 100
      }

    alias Hawkeye.Enrichment.Providers.Behaviour

    @impl true
    def init(config) do
      # Initialize with deterministic test data
      state = %__MODULE__{
        config: config,
        cache: :ets.new(:mock_cache, [:set, :public]),
        health_status: %{
          status: :healthy,
          latency_ms: 1,
          last_check: DateTime.utc_now(),
          error_count: 0,
          success_rate: 100.0,
          metadata: %{mode: :mock}
        },
        metrics: %{
          requests_total: 0,
          requests_success: 0,
          requests_failed: 0,
          total_latency_ms: 0,
          cache_hits: 0,
          cache_misses: 0
        }
      }

      {:ok, state}
    end

    @impl Behaviour
    def enrich_ip(ip_address, opts) do
      # Simulate network latency - use receive/after for non-blocking mock latency
      mock_delay = Keyword.get(opts, :mock_delay, 10)
      # ARCHER SUPREME FIX: Use receive/after instead of blocking Process.sleep
      if mock_delay > 0 do
        receive do
        after
          mock_delay -> :ok
        end
      end

      case ip_address do
        "error" <> _ ->
          {:error, Behaviour.error(:provider_error, "Mock error for testing")}

        _ ->
          response = %{
            # Location data
            country: "United States",
            country_code: "US",
            city: "San Francisco",
            region: "California",
            region_code: "CA",
            postal_code: "94105",
            latitude: 37.7749,
            longitude: -122.4194,
            timezone: "America/Los_Angeles",

            # Network data
            asn: "AS13335",
            as_org: "Cloudflare, Inc.",
            isp: "Cloudflare",
            connection_type: "Corporate",

            # Risk and classification
            is_vpn: false,
            is_proxy: false,
            is_tor: false,
            is_hosting: true,
            is_mobile: false,
            threat_level: :low,

            # Metadata
            confidence: 0.95,
            provider: "MockProvider",
            timestamp: DateTime.utc_now(),
            raw_response: nil
          }

          {:ok, maybe_override(response, ip_address)}
      end
    end

    @impl Behaviour
    def enrich_domain(domain, opts) do
      # Simulate network latency - use receive/after for non-blocking mock latency
      mock_delay = Keyword.get(opts, :mock_delay, 10)
      # ARCHER SUPREME FIX: Use receive/after instead of blocking Process.sleep
      if mock_delay > 0 do
        receive do
        after
          mock_delay -> :ok
        end
      end

      case domain do
        "error" <> _ ->
          {:error, Behaviour.error(:provider_error, "Mock error for testing")}

        _ ->
          response = %{
            # Domain information
            domain: domain,
            registered_domain: extract_registered_domain(domain),
            tld: extract_tld(domain),
            subdomains: ["www", "api", "app"],

            # DNS records
            a_records: ["104.21.49.179", "104.21.49.180"],
            mx_records: ["mx1.example.com", "mx2.example.com"],
            ns_records: ["ns1.example.com", "ns2.example.com"],
            txt_records: ["v=spf1 include:_spf.google.com ~all"],

            # Technical details
            ssl_cert: %{
              issuer: "Let's Encrypt",
              subject: "CN=#{domain}",
              valid_from: DateTime.add(DateTime.utc_now(), -365, :day),
              valid_until: DateTime.add(DateTime.utc_now(), 90, :day),
              is_valid: true,
              cipher_suite: "TLS_AES_256_GCM_SHA384"
            },
            technologies: [
              %{name: "React", category: "JavaScript Frameworks", version: "18.0", confidence: 0.9},
              %{name: "Next.js", category: "Web Frameworks", version: "13.0", confidence: 0.85}
            ],
            cms: nil,
            hosting_provider: "Cloudflare",
            cdn_provider: "Cloudflare",

            # Company association
            company_name: "Example Corp",
            company_domain: domain,

            # Risk and reputation
            reputation_score: 85.0,
            is_parked: false,
            is_malicious: false,
            categories: ["Technology", "SaaS"],

            # Metadata
            confidence: 0.92,
            provider: "MockProvider",
            timestamp: DateTime.utc_now(),
            raw_response: nil
          }

          {:ok, response}
      end
    end

    @impl Behaviour
    def enrich_company(company_data, opts) do
      # Simulate network latency - use receive/after for non-blocking mock latency
      mock_delay = Keyword.get(opts, :mock_delay, 10)
      # ARCHER SUPREME FIX: Use receive/after instead of blocking Process.sleep
      if mock_delay > 0 do
        receive do
        after
          mock_delay -> :ok
        end
      end

      domain = company_data[:domain] || "example.com"
      name = company_data[:name] || "Example Corp"

      case name do
        "error" <> _ ->
          {:error, Behaviour.error(:provider_error, "Mock error for testing")}

        _ ->
          response = %{
            # Basic information
            name: name,
            legal_name: "#{name} Inc.",
            domain: domain,
            website: "https://#{domain}",
            description: "A leading technology company providing innovative solutions.",

            # Classification
            industry: "Software",
            industry_group: "Technology",
            sector: "Information Technology",
            naics_code: "541511",
            sic_code: "7372",

            # Size and metrics
            employee_count: 5000,
            employee_range: "1000-5000",
            revenue: 500_000_000,
            revenue_range: "$100M-$500M",
            funding_total: 150_000_000,

            # Location
            headquarters: %{
              street: "123 Market St",
              city: "San Francisco",
              state: "CA",
              postal_code: "94105",
              country: "United States",
              country_code: "US",
              latitude: 37.7749,
              longitude: -122.4194
            },
            locations: [
              %{
                city: "New York",
                state: "NY",
                country: "United States",
                country_code: "US"
              }
            ],

            # Contact
            phone: "+1-555-123-4567",
            email_domains: [domain],

            # Social presence
            linkedin_url: "https://linkedin.com/company/#{String.replace(name, " ", "-")}",
            twitter_handle: "@#{String.replace(name, " ", "")}",
            facebook_url: nil,
            crunchbase_url: "https://crunchbase.com/organization/#{String.replace(name, " ", "-")}",

            # Business details
            founded_year: 2010,
            public_symbol: nil,
            type: "Private",
            tags: ["B2B", "SaaS", "Enterprise"],
            technologies: ["AWS", "React", "Python", "PostgreSQL"],

            # Metadata
            confidence: 0.88,
            provider: "MockProvider",
            timestamp: DateTime.utc_now(),
            raw_response: nil
          }

          {:ok, response}
      end
    end

    @impl Behaviour
    def enrich_person(person_data, opts) do
      # Simulate network latency - use receive/after for non-blocking mock latency
      mock_delay = Keyword.get(opts, :mock_delay, 10)
      # ARCHER SUPREME FIX: Use receive/after instead of blocking Process.sleep
      if mock_delay > 0 do
        receive do
        after
          mock_delay -> :ok
        end
      end

      # SECURITY FIX: Use test-specific email instead of john.doe@example.com
      email = person_data[:email] || "test.user@mock-example.com"
      [local, domain] = String.split(email, "@", parts: 2)
      [first, last] = parse_name_from_email(local)

      case email do
        "error" <> _ ->
          {:error, Behaviour.error(:provider_error, "Mock error for testing")}

        _ ->
          response = %{
            # Identity
            full_name: "#{first} #{last}",
            first_name: first,
            last_name: last,
            email: email,

            # Professional
            title: "Senior Software Engineer",
            seniority: "Senior",
            department: "Engineering",
            company_name: "Example Corp",
            company_domain: domain,

            # Contact
            phone: nil,
            location: "San Francisco, CA",

            # Social profiles
            linkedin_url: "https://linkedin.com/in/#{local}",
            twitter_handle: "@#{local}",
            github_username: local,

            # Metadata
            confidence: 0.75,
            provider: "MockProvider",
            timestamp: DateTime.utc_now(),
            raw_response: nil
          }

          {:ok, response}
      end
    end

    @impl true
    def do_health_check(_state) do
      # Mock provider is always healthy
      :ok
    end

    @impl true
    def required_config do
      # Mock provider doesn't require any configuration
      []
    end

    # Private helper functions

    defp maybe_override(response, ip) do
      # Special IPs for testing specific scenarios
      case ip do
        "8.8.8.8" ->
          %{response |
            as_org: "Google LLC",
            isp: "Google",
            is_hosting: false,
            threat_level: :low
          }

        "1.1.1.1" ->
          %{response |
            as_org: "Cloudflare, Inc.",
            isp: "Cloudflare",
            is_hosting: true
          }

        "192.168" <> _ ->
          %{response |
            country: "Private Network",
            country_code: "XX",
            city: nil,
            is_vpn: false,
            is_hosting: false,
            confidence: 1.0
          }

        "10." <> _ ->
          %{response |
            country: "Private Network",
            country_code: "XX",
            city: nil,
            is_vpn: false,
            is_hosting: false,
            confidence: 1.0
          }

        _ ->
          response
      end
    end

    defp extract_registered_domain(domain) do
      parts = String.split(domain, ".")

      case length(parts) do
        n when n >= 2 ->
          Enum.slice(parts, -2, 2) |> Enum.join(".")
        _ ->
          domain
      end
    end

    defp extract_tld(domain) do
      case String.split(domain, ".") |> List.last() do
        nil -> "com"
        tld -> tld
      end
    end

    defp parse_name_from_email(local) do
      local
      |> String.replace(~r/[0-9]+/, "")
      |> String.split(~r/[._-]/)
      |> case do
        [first, last | _] ->
          [String.capitalize(first), String.capitalize(last)]
        [single] ->
          [String.capitalize(single), "User"]
        _ ->
          ["Test", "User"]
      end
    end
  end
end
