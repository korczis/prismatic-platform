defmodule HawkeyeTest.RegionProvider do
  @moduledoc """
  Behaviour for region-specific data providers.

  Each region (country) implements this behaviour to provide:
  - Company data from local business registries
  - Realistic person names (locale-specific)
  - Corporate IP ranges
  - ISP information
  - Cultural browsing patterns

  ## Example Implementation

      defmodule HawkeyeTest.Regions.CzechRepublic do
        @behaviour HawkeyeTest.RegionProvider

        @impl true
        def region_code, do: "CZ"

        @impl true
        def region_name, do: "Czech Republic"

        # ... implement other callbacks
      end

  ## Usage

      # Get all available regions
      regions = HawkeyeTest.RegionRegistry.list_regions()

      # Load specific region
      provider = HawkeyeTest.RegionRegistry.get_provider("CZ")

      # Generate test data
      companies = provider.get_companies(industry: "SaaS")
      person = provider.generate_person()
  """

  alias HawkeyeTest.Types.{Company, Person, IPRange, ISP}

  # ============================================================================
  # REGION METADATA
  # ============================================================================

  @doc """
  ISO 3166-1 alpha-2 country code (e.g., "CZ", "SK", "DE", "US")
  """
  @callback region_code() :: String.t()

  @doc """
  Human-readable region name (e.g., "Czech Republic")
  """
  @callback region_name() :: String.t()

  @doc """
  Primary language locale (e.g., "cs", "sk", "de", "en")
  """
  @callback locale() :: String.t()

  @doc """
  Currency code (e.g., "CZK", "EUR", "USD")
  """
  @callback currency() :: String.t()

  @doc """
  Timezone (e.g., "Europe/Prague", "America/New_York")
  """
  @callback timezone() :: String.t()

  # ============================================================================
  # COMPANY DATA
  # ============================================================================

  @doc """
  Get real companies from local business registry.

  ## Options
  - `:industry` - Filter by industry (e.g., "SaaS", "E-commerce")
  - `:size` - Company size (e.g., :startup, :smb, :enterprise)
  - `:limit` - Maximum number of companies to return

  ## Example

      provider.get_companies(industry: "SaaS", size: :enterprise, limit: 10)
  """
  @callback get_companies(opts :: keyword()) :: [Company.t()]

  @doc """
  Get a random company from the registry.
  """
  @callback random_company(opts :: keyword()) :: Company.t()

  @doc """
  Get industries available in this region.

  ## Example

      ["SaaS", "E-commerce", "Fintech", "Cybersecurity"]
  """
  @callback industries() :: [String.t()]

  # ============================================================================
  # PERSON DATA
  # ============================================================================

  @doc """
  Generate a realistic person with region-specific name.

  ## Options
  - `:gender` - :male, :female, or :random (default)
  - `:age_range` - Age range tuple (e.g., {25, 45})

  ## Example

      %Person{
        first_name: "Jan",
        last_name: "Novák",
        gender: :male,
        locale: "cs"
      }
  """
  @callback generate_person(opts :: keyword()) :: Person.t()

  @doc """
  Get most common first names in this region.

  ## Example

      %{
        male: ["Jan", "Petr", "Tomáš"],
        female: ["Jana", "Eva", "Anna"]
      }
  """
  @callback common_names() :: %{male: [String.t()], female: [String.t()]}

  @doc """
  Get most common last names (surnames) in this region.

  ## Example

      ["Novák", "Svoboda", "Dvořák", "Černý"]
  """
  @callback common_surnames() :: [String.t()]

  # ============================================================================
  # IP & NETWORK DATA
  # ============================================================================

  @doc """
  Get corporate IP ranges for a specific company.

  Looks up ASN (Autonomous System Number) data for company networks.

  ## Example

      [
        %IPRange{cidr: "185.225.16.0/22", asn: "AS43541", org: "Avast Software"},
        %IPRange{cidr: "217.75.64.0/20", asn: "AS43541", org: "Avast Software"}
      ]
  """
  @callback get_ip_ranges(company :: Company.t()) :: [IPRange.t()]

  @doc """
  Get major ISPs (Internet Service Providers) in this region.

  Used for generating residential/home office IP addresses.

  ## Example

      [
        %ISP{name: "O2 Czech Republic", type: :residential, asn: "AS5610"},
        %ISP{name: "T-Mobile CZ", type: :mobile, asn: "AS13092"}
      ]
  """
  @callback isps() :: [ISP.t()]

  @doc """
  Generate a random residential IP address from local ISPs.
  """
  @callback generate_residential_ip() :: String.t()

  @doc """
  Generate a random mobile IP address from local carriers.
  """
  @callback generate_mobile_ip() :: String.t()

  # ============================================================================
  # EMAIL PATTERNS
  # ============================================================================

  @doc """
  Generate a corporate email address following regional patterns.

  Different regions have different email conventions:
  - Czech: firstname.lastname@company.cz
  - US: firstname.lastname@company.com or flastname@company.com
  - Germany: vorname.nachname@firma.de

  ## Example

      generate_email("Jan", "Novák", %Company{domain: "avast.com"})
      # => "jan.novak@avast.com"
  """
  @callback generate_email(
              first_name :: String.t(),
              last_name :: String.t(),
              company :: Company.t()
            ) :: String.t()

  # ============================================================================
  # CULTURAL PATTERNS
  # ============================================================================

  @doc """
  Get typical business hours for this region.

  ## Example

      %{
        weekdays: 9..17,
        timezone: "Europe/Prague",
        lunch_break: {12, 13}
      }
  """
  @callback business_hours() :: map()

  @doc """
  Get browsing pattern preferences for this region.

  Different cultures have different browsing behaviors:
  - US: Fast-paced, quick decisions
  - Germany: Thorough research, detail-oriented
  - Czech: Price-conscious, comparison shopping

  ## Example

      %{
        avg_pages_per_session: 5.2,
        avg_time_on_site: 180,  # seconds
        bounce_rate: 0.35,
        prefers_native_language: true
      }
  """
  @callback browsing_patterns() :: map()

  # ============================================================================
  # DATA SOURCES
  # ============================================================================

  @doc """
  Get the business registry API client for this region.

  Each region has its own business registry:
  - Czech Republic: justice.cz (OR SR)
  - Slovakia: orsr.sk
  - Germany: handelsregister.de
  - US: Multiple state registries + SEC

  ## Example

      registry = provider.business_registry()
      company_data = registry.lookup_ico("12345678")
  """
  @callback business_registry() :: module()

  @doc """
  Optional: Get OSINT sources specific to this region.

  Some regions have local data sources:
  - Czech: HlidacStatu.cz, ISIR.cz
  - US: SEC, Better Business Bureau

  Returns list of module names implementing OSINT source behavior.
  """
  @callback regional_osint_sources() :: [module()]

  # ============================================================================
  # VALIDATION
  # ============================================================================

  @doc """
  Validate that this provider has all required data files.

  Returns :ok or {:error, missing_files}
  """
  @callback validate() :: :ok | {:error, [String.t()]}
end
