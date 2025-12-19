defmodule HawkeyeTest.Regions.CzechRepublic do
  @moduledoc """
  Czech Republic region provider for HAWKEYE testing.

  Provides realistic test data based on Czech companies, names, and browsing patterns.

  ## Data Sources

  - **Companies**: Real Czech companies from justice.cz (Commercial Register)
  - **Names**: Common Czech first/last names
  - **IP Ranges**: ASN data for Czech corporate networks
  - **ISPs**: O2, T-Mobile, Vodafone, UPC (now Vodafone)

  ## Usage

      provider = HawkeyeTest.Regions.CzechRepublic

      # Get SaaS companies
      companies = provider.get_companies(industry: "SaaS", size: :enterprise)

      # Generate Czech person
      person = provider.generate_person(gender: :male)
      # => %Person{first_name: "Jan", last_name: "Novák", ...}

      # Get IP ranges for Avast
      avast = provider.random_company(name: "Avast")
      ip_ranges = provider.get_ip_ranges(avast)
  """

  @behaviour HawkeyeTest.RegionProvider

  alias HawkeyeTest.Types.{Company, Person, IPRange, ISP}

  @data_dir Path.join([__DIR__, "..", "..", "data", "czech_republic"])

  # ============================================================================
  # REGION METADATA
  # ============================================================================

  @impl true
  def region_code, do: "CZ"

  @impl true
  def region_name, do: "Czech Republic"

  @impl true
  def locale, do: "cs"

  @impl true
  def currency, do: "CZK"

  @impl true
  def timezone, do: "Europe/Prague"

  # ============================================================================
  # COMPANY DATA
  # ============================================================================

  @impl true
  def get_companies(opts \\ []) do
    all_companies = load_companies_data()

    all_companies
    |> maybe_filter_by_industry(opts[:industry])
    |> maybe_filter_by_size(opts[:size])
    |> maybe_limit(opts[:limit])
  end

  @impl true
  def random_company(opts \\ []) do
    companies = get_companies(opts)

    if Enum.empty?(companies) do
      raise "No companies found matching criteria: #{inspect(opts)}"
    end

    Enum.random(companies)
  end

  @impl true
  def industries do
    [
      "SaaS",
      "E-commerce",
      "Fintech",
      "Cybersecurity",
      "Martech",
      "EdTech",
      "HealthTech",
      "DeepTech"
    ]
  end

  # ============================================================================
  # PERSON DATA
  # ============================================================================

  @impl true
  def generate_person(opts \\ []) do
    gender = Keyword.get(opts, :gender, Enum.random([:male, :female]))
    names_data = load_names_data()

    first_name =
      case gender do
        :male -> Enum.random(names_data.male_first_names)
        :female -> Enum.random(names_data.female_first_names)
      end

    last_name = Enum.random(names_data.surnames)

    %Person{
      first_name: first_name,
      last_name: last_name,
      full_name: "#{first_name} #{last_name}",
      gender: gender,
      locale: "cs",
      region_code: "CZ"
    }
  end

  @impl true
  def common_names do
    names_data = load_names_data()

    %{
      male: names_data.male_first_names,
      female: names_data.female_first_names
    }
  end

  @impl true
  def common_surnames do
    load_names_data().surnames
  end

  # ============================================================================
  # IP & NETWORK DATA
  # ============================================================================

  @impl true
  def get_ip_ranges(company) do
    # Look up real IP ranges from ASN database
    # For now, return mock data based on company
    case company.name do
      "Avast Software" ->
        [
          %IPRange{
            cidr: "185.225.16.0/22",
            asn: "AS43541",
            org: "Avast Software s.r.o.",
            type: :corporate,
            country_code: "CZ"
          },
          %IPRange{
            cidr: "217.75.64.0/20",
            asn: "AS43541",
            org: "Avast Software s.r.o.",
            type: :corporate,
            country_code: "CZ"
          }
        ]

      "Productboard" ->
        [
          %IPRange{
            cidr: "46.234.96.0/21",
            asn: "AS29134",
            org: "Productboard, Inc.",
            type: :corporate,
            country_code: "CZ"
          }
        ]

      _ ->
        # Generic corporate IP for testing
        [
          %IPRange{
            cidr: "#{random_ip()}/24",
            asn: "AS#{:rand.uniform(60000)}",
            org: company.name,
            type: :corporate,
            country_code: "CZ"
          }
        ]
    end
  end

  @impl true
  def isps do
    [
      %ISP{
        name: "O2 Czech Republic",
        type: :residential,
        asn: "AS5610",
        country_code: "CZ",
        ip_ranges: [],
        market_share: 0.35
      },
      %ISP{
        name: "T-Mobile Czech Republic",
        type: :mobile,
        asn: "AS13092",
        country_code: "CZ",
        ip_ranges: [],
        market_share: 0.28
      },
      %ISP{
        name: "Vodafone Czech Republic",
        type: :mobile,
        asn: "AS16019",
        country_code: "CZ",
        ip_ranges: [],
        market_share: 0.22
      },
      %ISP{
        name: "CETIN (UPC)",
        type: :residential,
        asn: "AS6830",
        country_code: "CZ",
        ip_ranges: [],
        market_share: 0.15
      }
    ]
  end

  @impl true
  def generate_residential_ip do
    # O2 Czech Republic IP range
    "#{78 + :rand.uniform(10)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end

  @impl true
  def generate_mobile_ip do
    # T-Mobile CZ IP range
    "#{188 + :rand.uniform(5)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end

  # ============================================================================
  # EMAIL PATTERNS
  # ============================================================================

  @impl true
  def generate_email(first_name, last_name, company) do
    # Czech pattern: firstname.lastname@company.domain
    # Remove diacritics
    first = normalize_czech_name(first_name)
    last = normalize_czech_name(last_name)

    "#{first}.#{last}@#{company.domain}"
    |> String.downcase()
  end

  # ============================================================================
  # CULTURAL PATTERNS
  # ============================================================================

  @impl true
  def business_hours do
    %{
      weekdays: 9..17,
      timezone: "Europe/Prague",
      lunch_break: {12, 13}
    }
  end

  @impl true
  def browsing_patterns do
    %{
      avg_pages_per_session: 4.8,
      avg_time_on_site: 165,
      # seconds
      bounce_rate: 0.42,
      prefers_native_language: true,
      # Czechs prefer content in Czech
      price_sensitive: true # Czech market is price-conscious
    }
  end

  # ============================================================================
  # DATA SOURCES
  # ============================================================================

  @impl true
  def business_registry do
    # Return module for Czech Commercial Register client
    # Prismatic.OSINT.CzechLegal.Clients.JusticeCz
    nil
  end

  @impl true
  def regional_osint_sources do
    [
      # Prismatic.OSINT.CzechLegal.Clients.HlidacStatu,
      # Prismatic.OSINT.CzechLegal.Clients.ISIR
    ]
  end

  # ============================================================================
  # VALIDATION
  # ============================================================================

  @impl true
  def validate do
    required_files = [
      Path.join(@data_dir, "companies.yaml"),
      Path.join(@data_dir, "names.yaml")
    ]

    missing =
      required_files
      |> Enum.reject(&File.exists?/1)

    if Enum.empty?(missing) do
      :ok
    else
      {:error, Enum.map(missing, &"Missing file: #{&1}")}
    end
  end

  # ============================================================================
  # PRIVATE - Data Loading
  # ============================================================================

  defp load_companies_data do
    # For now, return hard-coded Czech companies
    # TODO: Load from YAML file
    [
      %Company{
        name: "Avast Software",
        legal_name: "Avast Software s.r.o.",
        domain: "avast.com",
        ico: "28115902",
        industry: "Cybersecurity",
        size: :enterprise,
        employee_count: 1800,
        city: "Prague",
        country: "Czech Republic",
        country_code: "CZ",
        latitude: 50.0755,
        longitude: 14.4378,
        timezone: "Europe/Prague",
        tech_stack: ["C++", "JavaScript", "Python"],
        region_code: "CZ",
        data_source: "justice.cz"
      },
      %Company{
        name: "Productboard",
        legal_name: "Productboard, Inc.",
        domain: "productboard.com",
        ico: "24290262",
        industry: "SaaS",
        size: :mid_market,
        employee_count: 450,
        city: "Prague",
        country: "Czech Republic",
        country_code: "CZ",
        latitude: 50.0875,
        longitude: 14.4213,
        timezone: "Europe/Prague",
        tech_stack: ["React", "Node.js", "PostgreSQL"],
        region_code: "CZ",
        data_source: "justice.cz"
      },
      %Company{
        name: "Rohlik.cz",
        legal_name: "Velká Pecka s.r.o.",
        domain: "rohlik.cz",
        ico: "03483452",
        industry: "E-commerce",
        size: :enterprise,
        employee_count: 3500,
        city: "Prague",
        country: "Czech Republic",
        country_code: "CZ",
        latitude: 50.0596,
        longitude: 14.4656,
        timezone: "Europe/Prague",
        tech_stack: ["Java", "Kotlin", "React"],
        region_code: "CZ",
        data_source: "justice.cz"
      },
      %Company{
        name: "Alza.cz",
        legal_name: "Alza.cz a.s.",
        domain: "alza.cz",
        ico: "27082440",
        industry: "E-commerce",
        size: :enterprise,
        employee_count: 5000,
        city: "Prague",
        country: "Czech Republic",
        country_code: "CZ",
        latitude: 50.0897,
        longitude: 14.4522,
        timezone: "Europe/Prague",
        tech_stack: [".NET", "C#", "SQL Server"],
        region_code: "CZ",
        data_source: "justice.cz"
      },
      %Company{
        name: "GoodData",
        legal_name: "GoodData Corporation",
        domain: "gooddata.com",
        ico: "28344499",
        industry: "SaaS",
        size: :mid_market,
        employee_count: 600,
        city: "Prague",
        country: "Czech Republic",
        country_code: "CZ",
        latitude: 50.0825,
        longitude: 14.4118,
        timezone: "Europe/Prague",
        tech_stack: ["Java", "Scala", "Python", "React"],
        region_code: "CZ",
        data_source: "justice.cz"
      },
      %Company{
        name: "Kentico",
        legal_name: "Kentico Software s.r.o.",
        domain: "kentico.com",
        ico: "26196395",
        industry: "SaaS",
        size: :smb,
        employee_count: 200,
        city: "Brno",
        country: "Czech Republic",
        country_code: "CZ",
        latitude: 49.1951,
        longitude: 16.6068,
        timezone: "Europe/Prague",
        tech_stack: [".NET", "C#", "React"],
        region_code: "CZ",
        data_source: "justice.cz"
      }
    ]
  end

  defp load_names_data do
    # For now, return hard-coded Czech names
    # TODO: Load from YAML file
    %{
      male_first_names: [
        "Jan",
        "Petr",
        "Tomáš",
        "Pavel",
        "Jiří",
        "Martin",
        "Michal",
        "David",
        "Lukáš",
        "Jakub"
      ],
      female_first_names: [
        "Jana",
        "Marie",
        "Eva",
        "Anna",
        "Hana",
        "Petra",
        "Lucie",
        "Kateřina",
        "Lenka",
        "Martina"
      ],
      surnames: [
        "Novák",
        "Svoboda",
        "Novotný",
        "Dvořák",
        "Černý",
        "REDACTED",
        "Kučera",
        "Veselý",
        "Horák",
        "Němec",
        "Pokorný",
        "Marek",
        "Pospíšil",
        "Hájek",
        "Král"
      ]
    }
  end

  # ============================================================================
  # HELPERS
  # ============================================================================

  defp maybe_filter_by_industry(companies, nil), do: companies

  defp maybe_filter_by_industry(companies, industry) do
    Enum.filter(companies, fn company ->
      String.downcase(company.industry) == String.downcase(industry)
    end)
  end

  defp maybe_filter_by_size(companies, nil), do: companies

  defp maybe_filter_by_size(companies, size) do
    Enum.filter(companies, &(&1.size == size))
  end

  defp maybe_limit(companies, nil), do: companies
  defp maybe_limit(companies, limit), do: Enum.take(companies, limit)

  defp normalize_czech_name(name) do
    name
    |> String.replace("á", "a")
    |> String.replace("č", "c")
    |> String.replace("ď", "d")
    |> String.replace("é", "e")
    |> String.replace("ě", "e")
    |> String.replace("í", "i")
    |> String.replace("ň", "n")
    |> String.replace("ó", "o")
    |> String.replace("ř", "r")
    |> String.replace("š", "s")
    |> String.replace("ť", "t")
    |> String.replace("ú", "u")
    |> String.replace("ů", "u")
    |> String.replace("ý", "y")
    |> String.replace("ž", "z")
  end

  defp random_ip do
    "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end
end
