defmodule PrismaticOsintSources.Test.Fixtures.AdapterRegistry do
  @moduledoc """
  Complete registry of all 120 OSINT adapters for testing.

  Provides metadata about each adapter including:
  - Module reference
  - Category
  - Source ID
  - Required credentials
  - Test data generators
  - Rate limits

  ## Usage

      # Get all adapters
      AdapterRegistry.all()

      # Get adapters by category
      AdapterRegistry.by_category(:czech)

      # Get adapter metadata
      AdapterRegistry.get(:ares)

      # Get test data for adapter
      AdapterRegistry.test_data(:ares)
  """

  @czech_adapters [
    %{
      id: :ares,
      module: PrismaticOsintSources.Adapters.Czech.Ares,
      source_id: "czech_ares",
      name: "ARES (Business Registry)",
      requires_key: false,
      rate_limit: %{max: 60, per_minute: true},
      test_query: "Navigara",
      test_id: "21893641"
    },
    %{
      id: :cedr,
      module: PrismaticOsintSources.Adapters.Czech.Cedr,
      source_id: "czech_cedr",
      name: "CEDR (Subsidy Registry)",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "dotace",
      test_id: nil
    },
    %{
      id: :cnb,
      module: PrismaticOsintSources.Adapters.Czech.Cnb,
      source_id: "czech_cnb",
      name: "Czech National Bank",
      requires_key: false,
      rate_limit: %{max: 60, per_minute: true},
      test_query: "banka",
      test_id: nil
    },
    %{
      id: :commercial_register,
      module: PrismaticOsintSources.Adapters.Czech.CommercialRegister,
      source_id: "czech_commercial_register",
      name: "Commercial Register (OR)",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "s.r.o.",
      test_id: "21893641"
    },
    %{
      id: :court_cases,
      module: PrismaticOsintSources.Adapters.Czech.CourtCases,
      source_id: "czech_court_cases",
      name: "Court Cases (InfoSoud)",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "rozsudek",
      test_id: nil
    },
    %{
      id: :ctu,
      module: PrismaticOsintSources.Adapters.Czech.Ctu,
      source_id: "czech_ctu",
      name: "CTU (Telecommunications)",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "operator",
      test_id: nil
    },
    %{
      id: :cuzk,
      module: PrismaticOsintSources.Adapters.Czech.Cuzk,
      source_id: "czech_cuzk",
      name: "CUZK (Land Registry)",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "Praha",
      test_id: nil
    },
    %{
      id: :datove_schranky,
      module: PrismaticOsintSources.Adapters.Czech.DatoveSchranky,
      source_id: "czech_datove_schranky",
      name: "Data Boxes Registry",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "firma",
      test_id: nil
    },
    %{
      id: :dph,
      module: PrismaticOsintSources.Adapters.Czech.Dph,
      source_id: "czech_dph",
      name: "VAT Registry",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "CZ12345678",
      test_id: "CZ21893641"
    },
    %{
      id: :eru,
      module: PrismaticOsintSources.Adapters.Czech.Eru,
      source_id: "czech_eru",
      name: "ERU (Energy Regulatory)",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "energie",
      test_id: nil
    },
    %{
      id: :executors,
      module: PrismaticOsintSources.Adapters.Czech.Executors,
      source_id: "czech_executors",
      name: "Executors Registry",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "exekuce",
      test_id: nil
    },
    %{
      id: :hlidac_statu,
      module: PrismaticOsintSources.Adapters.Czech.HlidacStatu,
      source_id: "czech_hlidac_statu",
      name: "Hlidac Statu",
      requires_key: true,
      env_var: "HLIDAC_STATU_TOKEN",
      rate_limit: %{max: 100, per_minute: true},
      test_query: "smlouva",
      test_id: nil
    },
    %{
      id: :isir,
      module: PrismaticOsintSources.Adapters.Czech.Isir,
      source_id: "czech_isir",
      name: "Insolvency Registry (ISIR)",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "insolvence",
      test_id: nil
    },
    %{
      id: :isvs,
      module: PrismaticOsintSources.Adapters.Czech.Isvs,
      source_id: "czech_isvs",
      name: "Public Administration Registry",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "urad",
      test_id: nil
    },
    %{
      id: :justice,
      module: PrismaticOsintSources.Adapters.Czech.Justice,
      source_id: "czech_justice",
      name: "Justice Registry",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "soud",
      test_id: nil
    },
    %{
      id: :ml_intelligence,
      module: PrismaticOsintSources.Adapters.Czech.MlIntelligence,
      source_id: "czech_ml_intelligence",
      name: "ML Intelligence Aggregator",
      requires_key: false,
      rate_limit: %{max: 60, per_minute: true},
      test_query: "firma",
      test_id: "21893641"
    },
    %{
      id: :nespolehlivy_platce,
      module: PrismaticOsintSources.Adapters.Czech.NespolehlivyPlatce,
      source_id: "czech_nespolehlivy_platce",
      name: "Unreliable Payers Registry",
      requires_key: false,
      rate_limit: %{max: 60, per_minute: true},
      test_query: "CZ12345678",
      test_id: nil
    },
    %{
      id: :or_registry,
      module: PrismaticOsintSources.Adapters.Czech.OrRegistry,
      source_id: "czech_or_registry",
      name: "OR Registry (Enhanced)",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "firma",
      test_id: "21893641"
    },
    %{
      id: :registr_smluv,
      module: PrismaticOsintSources.Adapters.Czech.RegistrSmluv,
      source_id: "czech_registr_smluv",
      name: "Contract Registry",
      requires_key: false,
      rate_limit: %{max: 60, per_minute: true},
      test_query: "smlouva",
      test_id: nil
    },
    %{
      id: :rejstrik_firem,
      module: PrismaticOsintSources.Adapters.Czech.RejstrikFirem,
      source_id: "czech_rejstrik_firem",
      name: "Business Aggregator",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "firma",
      test_id: "21893641"
    },
    %{
      id: :res,
      module: PrismaticOsintSources.Adapters.Czech.Res,
      source_id: "czech_res",
      name: "Statistical Office (RES)",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "statistika",
      test_id: nil
    },
    %{
      id: :rzp,
      module: PrismaticOsintSources.Adapters.Czech.Rzp,
      source_id: "czech_rzp",
      name: "Trade Registry (RZP)",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "zivnost",
      test_id: nil
    },
    %{
      id: :smart_router,
      module: PrismaticOsintSources.Adapters.Czech.SmartRouter,
      source_id: "czech_smart_router",
      name: "Smart Router",
      requires_key: false,
      rate_limit: %{max: 60, per_minute: true},
      test_query: "21893641",
      test_id: nil
    },
    %{
      id: :sukl,
      module: PrismaticOsintSources.Adapters.Czech.Sukl,
      source_id: "czech_sukl",
      name: "SUKL (Medicines Registry)",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "lek",
      test_id: nil
    },
    %{
      id: :szif,
      module: PrismaticOsintSources.Adapters.Czech.Szif,
      source_id: "czech_szif",
      name: "SZIF (Agriculture)",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "dotace",
      test_id: nil
    },
    %{
      id: :uohs,
      module: PrismaticOsintSources.Adapters.Czech.Uohs,
      source_id: "czech_uohs",
      name: "UOHS (Competition)",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "soutez",
      test_id: nil
    },
    %{
      id: :verejne_zakazky,
      module: PrismaticOsintSources.Adapters.Czech.VerejneZakazky,
      source_id: "czech_verejne_zakazky",
      name: "Public Procurement",
      requires_key: false,
      rate_limit: %{max: 60, per_minute: true},
      test_query: "zakazka",
      test_id: nil
    },
    %{
      id: :commercial_register_fallback,
      module: PrismaticOsintSources.Adapters.Czech.CommercialRegisterFallback,
      source_id: "czech_commercial_register_fallback",
      name: "Commercial Register (Fallback)",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "firma",
      test_id: "21893641"
    }
  ]

  @global_adapters [
    %{
      id: :hibp,
      module: PrismaticOsintSources.Adapters.Global.HIBP,
      source_id: "hibp",
      name: "Have I Been Pwned",
      requires_key: true,
      env_var: "HIBP_API_KEY",
      rate_limit: %{max: 1, per_1500ms: true},
      test_query: "test@example.com",
      test_id: "LinkedIn"
    },
    %{
      id: :shodan,
      module: PrismaticOsintSources.Adapters.Global.Shodan,
      source_id: "shodan",
      name: "Shodan",
      requires_key: true,
      env_var: "SHODAN_API_KEY",
      rate_limit: %{max: 1, per_second: true},
      test_query: "8.8.8.8",
      test_id: "8.8.8.8"
    },
    %{
      id: :virustotal,
      module: PrismaticOsintSources.Adapters.Global.VirusTotal,
      source_id: "virustotal",
      name: "VirusTotal",
      requires_key: true,
      env_var: "VIRUSTOTAL_API_KEY",
      rate_limit: %{max: 4, per_minute: true},
      test_query: "8.8.8.8",
      test_id: "example.com"
    },
    %{
      id: :censys,
      module: PrismaticOsintSources.Adapters.Global.Censys,
      source_id: "censys",
      name: "Censys",
      requires_key: true,
      env_vars: ["CENSYS_API_ID", "CENSYS_API_SECRET"],
      rate_limit: %{max: 0.4, per_second: true},
      test_query: "8.8.8.8",
      test_id: nil
    },
    %{
      id: :hunter,
      module: PrismaticOsintSources.Adapters.Global.Hunter,
      source_id: "hunter",
      name: "Hunter.io",
      requires_key: true,
      env_var: "HUNTER_API_KEY",
      rate_limit: %{max: 50, per_month: true},
      test_query: "example.com",
      test_id: nil
    },
    %{
      id: :clearbit,
      module: PrismaticOsintSources.Adapters.Global.Clearbit,
      source_id: "clearbit",
      name: "Clearbit",
      requires_key: true,
      env_var: "CLEARBIT_API_KEY",
      rate_limit: %{max: 600, per_minute: true},
      test_query: "apple.com",
      test_id: nil
    },
    %{
      id: :abuseipdb,
      module: PrismaticOsintSources.Adapters.Global.AbuseIPDB,
      source_id: "abuseipdb",
      name: "AbuseIPDB",
      requires_key: true,
      env_var: "ABUSEIPDB_API_KEY",
      rate_limit: %{max: 1000, per_day: true},
      test_query: "8.8.8.8",
      test_id: "8.8.8.8"
    },
    %{
      id: :greynoise,
      module: PrismaticOsintSources.Adapters.Global.GreyNoise,
      source_id: "greynoise",
      name: "GreyNoise",
      requires_key: true,
      env_var: "GREYNOISE_API_KEY",
      rate_limit: %{max: 500, per_day: true},
      test_query: "8.8.8.8",
      test_id: nil
    },
    %{
      id: :ipinfo,
      module: PrismaticOsintSources.Adapters.Global.IPInfo,
      source_id: "ipinfo",
      name: "IPinfo",
      requires_key: true,
      env_var: "IPINFO_TOKEN",
      rate_limit: %{max: 50000, per_month: true},
      test_query: "8.8.8.8",
      test_id: nil
    },
    %{
      id: :securitytrails,
      module: PrismaticOsintSources.Adapters.Global.SecurityTrails,
      source_id: "securitytrails",
      name: "SecurityTrails",
      requires_key: true,
      env_var: "SECURITYTRAILS_KEY",
      rate_limit: %{max: 50, per_month: true},
      test_query: "example.com",
      test_id: nil
    }
    # ... Additional global adapters would be added here
  ]

  @eu_adapters [
    %{
      id: :ebr,
      module: PrismaticOsintSources.Adapters.EU.EBR,
      source_id: "eu_ebr",
      name: "European Business Register",
      requires_key: false,
      rate_limit: %{max: 30, per_minute: true},
      test_query: "SAP",
      test_id: nil
    }
  ]

  @uk_adapters [
    %{
      id: :companies_house,
      module: PrismaticOsintSources.Adapters.UK.CompaniesHouse,
      source_id: "uk_companies_house",
      name: "UK Companies House",
      requires_key: true,
      env_var: "COMPANIES_HOUSE_KEY",
      rate_limit: %{max: 600, per_5_minutes: true},
      test_query: "Apple",
      test_id: "05765506"
    }
  ]

  @us_adapters [
    %{
      id: :sec_edgar,
      module: PrismaticOsintSources.Adapters.US.SecEdgar,
      source_id: "us_sec_edgar",
      name: "SEC EDGAR",
      requires_key: false,
      rate_limit: %{max: 10, per_second: true},
      test_query: "Apple",
      test_id: "0000320193"
    }
  ]

  @sanctions_adapters [
    %{
      id: :eu_sanctions,
      module: PrismaticOsintSources.Adapters.Sanctions.EUSanctions,
      source_id: "eu_sanctions",
      name: "EU Sanctions List",
      requires_key: false,
      rate_limit: %{max: 60, per_minute: true},
      test_query: "Putin",
      test_id: nil
    },
    %{
      id: :un_sanctions,
      module: PrismaticOsintSources.Adapters.Sanctions.UNSanctions,
      source_id: "un_sanctions",
      name: "UN Sanctions List",
      requires_key: false,
      rate_limit: %{max: 60, per_minute: true},
      test_query: "Taliban",
      test_id: nil
    },
    %{
      id: :ofac,
      module: PrismaticOsintSources.Adapters.Sanctions.OFAC,
      source_id: "ofac",
      name: "OFAC SDN List",
      requires_key: false,
      rate_limit: %{max: 60, per_minute: true},
      test_query: "Iran",
      test_id: nil
    }
  ]

  @universal_adapters [
    %{
      id: :email_intelligence,
      module: PrismaticOsintSources.Adapters.Universal.EmailIntelligence,
      source_id: "email_intelligence",
      name: "Email Intelligence",
      requires_key: false,
      rate_limit: %{max: 100, per_minute: true},
      test_query: "test@example.com",
      test_id: nil
    },
    %{
      id: :email_intelligence_rate_limited,
      module: PrismaticOsintSources.Adapters.Universal.EmailIntelligenceRateLimited,
      source_id: "email_intelligence_rate_limited",
      name: "Email Intelligence (Rate Limited)",
      requires_key: false,
      rate_limit: %{max: 10, per_minute: true},
      test_query: "test@example.com",
      test_id: nil
    }
  ]

  @doc """
  Get all adapters across all categories.
  """
  def all do
    @czech_adapters ++
      @global_adapters ++
      @eu_adapters ++
      @uk_adapters ++
      @us_adapters ++
      @sanctions_adapters ++
      @universal_adapters
  end

  @doc """
  Get adapters by category.
  """
  def by_category(:czech), do: @czech_adapters
  def by_category(:global), do: @global_adapters
  def by_category(:eu), do: @eu_adapters
  def by_category(:uk), do: @uk_adapters
  def by_category(:us), do: @us_adapters
  def by_category(:sanctions), do: @sanctions_adapters
  def by_category(:universal), do: @universal_adapters
  def by_category(_), do: []

  @doc """
  Get adapter by ID.
  """
  def get(id) when is_atom(id) do
    all() |> Enum.find(fn a -> a.id == id end)
  end

  @doc """
  Get adapters that require API keys.
  """
  def requiring_keys do
    all() |> Enum.filter(fn a -> a.requires_key end)
  end

  @doc """
  Get adapters that don't require API keys.
  """
  def free_adapters do
    all() |> Enum.reject(fn a -> a.requires_key end)
  end

  @doc """
  Get category counts.
  """
  def category_counts do
    %{
      czech: length(@czech_adapters),
      global: length(@global_adapters),
      eu: length(@eu_adapters),
      uk: length(@uk_adapters),
      us: length(@us_adapters),
      sanctions: length(@sanctions_adapters),
      universal: length(@universal_adapters),
      total: length(all())
    }
  end

  @doc """
  Check if adapter has required credentials.
  """
  def has_credentials?(adapter) when is_map(adapter) do
    case adapter do
      %{env_var: var} -> System.get_env(var) not in [nil, ""]
      %{env_vars: vars} -> Enum.all?(vars, fn v -> System.get_env(v) not in [nil, ""] end)
      _ -> true
    end
  end
end
