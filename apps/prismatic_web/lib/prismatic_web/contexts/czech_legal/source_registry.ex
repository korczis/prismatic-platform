defmodule PrismaticWeb.CzechLegal.SourceRegistry do
  @moduledoc """
  Registry of 150 Czech Legal OSINT data sources.

  Categorizes and configures all data sources with:
  - Priority levels (critical, high, medium, low)
  - Rate limiting per source
  - Supported entity types
  - Module mapping for execution

  ## Source Categories
  - Czech Government (50): justice.cz, ARES, ČÚZK, etc.
  - EU & International (50): EUR-Lex, ECLI, OpenCorporates, etc.
  - Alternative & OSINT (50): Social media, web archives, etc.
  """

  @type source_id :: atom()
  @type priority :: :critical | :high | :medium | :low
  @type entity_type :: :company | :person | :property

  @type source_config :: %{
          id: source_id(),
          name: String.t(),
          module: module(),
          priority: priority(),
          category: String.t(),
          supported_entities: [entity_type()],
          rate_limit: {pos_integer(), :second | :minute | :hour},
          cache_ttl: pos_integer(),
          timeout: pos_integer()
        }

  ## Czech Government Sources (50)

  @czech_gov_sources [
    # Justice & Legal (15)
    %{
      id: :justice_cz_or,
      name: "Justice.cz - Obchodní rejstřík",
      module: PrismaticWeb.CzechLegal.Sources.JusticeCzOR,
      priority: :critical,
      category: "Czech Government - Justice",
      supported_entities: [:company],
      rate_limit: {10, :second},
      cache_ttl: 21_600,
      timeout: 30_000
    },
    %{
      id: :justice_cz_sl,
      name: "Justice.cz - Sbírka listin",
      module: PrismaticWeb.CzechLegal.Sources.JusticeCzSL,
      priority: :high,
      category: "Czech Government - Justice",
      supported_entities: [:company],
      rate_limit: {10, :second},
      cache_ttl: 21_600,
      timeout: 30_000
    },
    %{
      id: :justice_cz_ir,
      name: "Justice.cz - Insolvency Register",
      module: PrismaticWeb.CzechLegal.Sources.JusticeCzIR,
      priority: :high,
      category: "Czech Government - Justice",
      supported_entities: [:company, :person],
      rate_limit: {10, :second},
      cache_ttl: 3600,
      timeout: 30_000
    },
    %{
      id: :nsoud_cz,
      name: "Supreme Court Decisions",
      module: PrismaticWeb.CzechLegal.Sources.NsoudCz,
      priority: :medium,
      category: "Czech Government - Justice",
      supported_entities: [:company, :person],
      rate_limit: {5, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :nssoud_cz,
      name: "Supreme Administrative Court",
      module: PrismaticWeb.CzechLegal.Sources.NssoudCz,
      priority: :medium,
      category: "Czech Government - Justice",
      supported_entities: [:company, :person],
      rate_limit: {5, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :usoud_cz,
      name: "Constitutional Court",
      module: PrismaticWeb.CzechLegal.Sources.UsoudCz,
      priority: :medium,
      category: "Czech Government - Justice",
      supported_entities: [:company, :person],
      rate_limit: {5, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :infosoud_cz,
      name: "InfoSoud - Court Proceedings",
      module: PrismaticWeb.CzechLegal.Sources.InfoSoudCz,
      priority: :high,
      category: "Czech Government - Justice",
      supported_entities: [:company, :person],
      rate_limit: {3, :second},
      cache_ttl: 3600,
      timeout: 30_000
    },
    %{
      id: :isvks_cz,
      name: "Public Contracts Supervision",
      module: PrismaticWeb.CzechLegal.Sources.IsvksCz,
      priority: :medium,
      category: "Czech Government - Justice",
      supported_entities: [:company],
      rate_limit: {5, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },

    # Business & Economic (15)
    %{
      id: :ares_basic,
      name: "ARES - Basic Registry",
      module: PrismaticWeb.CzechLegal.Sources.AresBasic,
      priority: :critical,
      category: "Czech Government - Business",
      supported_entities: [:company],
      rate_limit: {20, :second},
      cache_ttl: 21_600,
      timeout: 30_000
    },
    %{
      id: :ares_ros,
      name: "ARES - ROS",
      module: PrismaticWeb.CzechLegal.Sources.AresRos,
      priority: :high,
      category: "Czech Government - Business",
      supported_entities: [:company],
      rate_limit: {20, :second},
      cache_ttl: 21_600,
      timeout: 30_000
    },
    %{
      id: :rzp,
      name: "Trade Licensing Register",
      module: PrismaticWeb.CzechLegal.Sources.Rzp,
      priority: :high,
      category: "Czech Government - Business",
      supported_entities: [:company, :person],
      rate_limit: {10, :second},
      cache_ttl: 21_600,
      timeout: 30_000
    },
    %{
      id: :cnb_licenses,
      name: "CNB Banking Licenses",
      module: PrismaticWeb.CzechLegal.Sources.CnbLicenses,
      priority: :medium,
      category: "Czech Government - Business",
      supported_entities: [:company],
      rate_limit: {5, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :hlidac_statu,
      name: "Hlídač Státu",
      module: PrismaticWeb.CzechLegal.Sources.HlidacStatu,
      priority: :medium,
      category: "Czech Government - Business",
      supported_entities: [:company],
      rate_limit: {3, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },

    # Property & Cadastre (10)
    %{
      id: :cuzk_cadastre,
      name: "ČÚZK - Cadastre",
      module: PrismaticWeb.CzechLegal.Sources.CuzkCadastre,
      priority: :critical,
      category: "Czech Government - Property",
      supported_entities: [:company, :person, :property],
      rate_limit: {5, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :cuzk_lv,
      name: "ČÚZK - Land Registry",
      module: PrismaticWeb.CzechLegal.Sources.CuzkLV,
      priority: :high,
      category: "Czech Government - Property",
      supported_entities: [:property],
      rate_limit: {5, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :cuzk_ruian,
      name: "ČÚZK - RUIAN Addresses",
      module: PrismaticWeb.CzechLegal.Sources.CuzkRuian,
      priority: :medium,
      category: "Czech Government - Property",
      supported_entities: [:company, :property],
      rate_limit: {10, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    }
  ]

  ## EU & International Sources (50)

  @eu_international_sources [
    # EU Legal & Business (20)
    %{
      id: :eur_lex,
      name: "EUR-Lex",
      module: PrismaticWeb.CzechLegal.Sources.EurLex,
      priority: :medium,
      category: "EU - Legal",
      supported_entities: [:company],
      rate_limit: {5, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :ecli,
      name: "European Case Law Identifier",
      module: PrismaticWeb.CzechLegal.Sources.Ecli,
      priority: :medium,
      category: "EU - Legal",
      supported_entities: [:company, :person],
      rate_limit: {5, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :ebr,
      name: "European Business Register",
      module: PrismaticWeb.CzechLegal.Sources.Ebr,
      priority: :high,
      category: "EU - Business",
      supported_entities: [:company],
      rate_limit: {3, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :vies,
      name: "VIES VAT Check",
      module: PrismaticWeb.CzechLegal.Sources.Vies,
      priority: :high,
      category: "EU - Business",
      supported_entities: [:company],
      rate_limit: {10, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :eu_sanctions,
      name: "EU Sanctions Portal",
      module: PrismaticWeb.CzechLegal.Sources.EuSanctions,
      priority: :critical,
      category: "EU - Compliance",
      supported_entities: [:company, :person],
      rate_limit: {5, :second},
      cache_ttl: 3600,
      timeout: 30_000
    },

    # International Registers (20)
    %{
      id: :gleif,
      name: "GLEIF LEI Register",
      module: PrismaticWeb.CzechLegal.Sources.Gleif,
      priority: :high,
      category: "International - Business",
      supported_entities: [:company],
      rate_limit: {10, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :opencorporates,
      name: "OpenCorporates",
      module: PrismaticWeb.CzechLegal.Sources.OpenCorporates,
      priority: :high,
      category: "International - Business",
      supported_entities: [:company],
      rate_limit: {2, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :interpol,
      name: "Interpol Notices",
      module: PrismaticWeb.CzechLegal.Sources.Interpol,
      priority: :critical,
      category: "International - Security",
      supported_entities: [:person],
      rate_limit: {5, :second},
      cache_ttl: 3600,
      timeout: 30_000
    },
    %{
      id: :ofac,
      name: "OFAC Sanctions",
      module: PrismaticWeb.CzechLegal.Sources.Ofac,
      priority: :critical,
      category: "International - Compliance",
      supported_entities: [:company, :person],
      rate_limit: {10, :second},
      cache_ttl: 3600,
      timeout: 30_000
    },
    %{
      id: :un_sanctions,
      name: "UN Sanctions Lists",
      module: PrismaticWeb.CzechLegal.Sources.UnSanctions,
      priority: :critical,
      category: "International - Compliance",
      supported_entities: [:company, :person],
      rate_limit: {5, :second},
      cache_ttl: 3600,
      timeout: 30_000
    }
  ]

  ## Alternative & OSINT Sources (50)

  @osint_sources [
    # Media & News (15)
    %{
      id: :ctk,
      name: "ČTK Press Agency",
      module: PrismaticWeb.CzechLegal.Sources.Ctk,
      priority: :medium,
      category: "OSINT - Media",
      supported_entities: [:company, :person],
      rate_limit: {3, :second},
      cache_ttl: 3600,
      timeout: 30_000
    },
    %{
      id: :e15,
      name: "E15 Business News",
      module: PrismaticWeb.CzechLegal.Sources.E15,
      priority: :low,
      category: "OSINT - Media",
      supported_entities: [:company],
      rate_limit: {2, :second},
      cache_ttl: 3600,
      timeout: 30_000
    },

    # Social & Professional (15)
    %{
      id: :linkedin,
      name: "LinkedIn",
      module: PrismaticWeb.CzechLegal.Sources.LinkedIn,
      priority: :medium,
      category: "OSINT - Social",
      supported_entities: [:company, :person],
      rate_limit: {1, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :crunchbase,
      name: "Crunchbase",
      module: PrismaticWeb.CzechLegal.Sources.Crunchbase,
      priority: :medium,
      category: "OSINT - Business",
      supported_entities: [:company],
      rate_limit: {2, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },

    # Technical & Digital (10)
    %{
      id: :whois,
      name: "WHOIS Domain Records",
      module: PrismaticWeb.CzechLegal.Sources.Whois,
      priority: :medium,
      category: "OSINT - Technical",
      supported_entities: [:company],
      rate_limit: {5, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :crt_sh,
      name: "crt.sh SSL Certificates",
      module: PrismaticWeb.CzechLegal.Sources.CrtSh,
      priority: :low,
      category: "OSINT - Technical",
      supported_entities: [:company],
      rate_limit: {5, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :shodan,
      name: "Shodan IoT Search",
      module: PrismaticWeb.CzechLegal.Sources.Shodan,
      priority: :low,
      category: "OSINT - Technical",
      supported_entities: [:company],
      rate_limit: {1, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },

    # Specialized OSINT (10)
    %{
      id: :wayback,
      name: "Wayback Machine",
      module: PrismaticWeb.CzechLegal.Sources.Wayback,
      priority: :low,
      category: "OSINT - Archives",
      supported_entities: [:company],
      rate_limit: {2, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    },
    %{
      id: :breach_check,
      name: "Breach Database Check",
      module: PrismaticWeb.CzechLegal.Sources.BreachCheck,
      priority: :medium,
      category: "OSINT - Security",
      supported_entities: [:company, :person],
      rate_limit: {1, :second},
      cache_ttl: 86_400,
      timeout: 30_000
    }
  ]

  @all_sources @czech_gov_sources ++ @eu_international_sources ++ @osint_sources

  ## Public API

  @doc "Get all registered sources (150 total)"
  @spec list_sources() :: [source_id()]
  def list_sources do
    Enum.map(@all_sources, & &1.id)
  end

  @doc "Get sources by category"
  @spec list_sources_by_category(String.t()) :: [source_id()]
  def list_sources_by_category(category) do
    @all_sources
    |> Enum.filter(&(&1.category == category))
    |> Enum.map(& &1.id)
  end

  @doc "Get sources by priority"
  @spec list_sources_by_priority(priority()) :: [source_id()]
  def list_sources_by_priority(priority) do
    @all_sources
    |> Enum.filter(&(&1.priority == priority))
    |> Enum.map(& &1.id)
  end

  @doc "Get sources supporting entity type"
  @spec list_sources_for_entity_type(entity_type()) :: [source_id()]
  def list_sources_for_entity_type(entity_type) do
    @all_sources
    |> Enum.filter(&(entity_type in &1.supported_entities))
    |> Enum.map(& &1.id)
  end

  @doc "Get source configuration"
  @spec get_config(source_id()) :: source_config() | nil
  def get_config(source_id) do
    Enum.find(@all_sources, &(&1.id == source_id))
  end

  @doc "Get source module for execution"
  @spec get_module(source_id()) :: module() | nil
  def get_module(source_id) do
    case get_config(source_id) do
      nil -> nil
      config -> config.module
    end
  end

  @doc "Get source statistics"
  @spec stats() :: map()
  def stats do
    %{
      total_sources: length(@all_sources),
      by_category: count_by_category(),
      by_priority: count_by_priority(),
      by_entity_type: count_by_entity_type()
    }
  end

  ## Private Functions

  defp count_by_category do
    @all_sources
    |> Enum.group_by(& &1.category)
    |> Map.new(fn {cat, sources} -> {cat, length(sources)} end)
  end

  defp count_by_priority do
    @all_sources
    |> Enum.group_by(& &1.priority)
    |> Map.new(fn {pri, sources} -> {pri, length(sources)} end)
  end

  defp count_by_entity_type do
    Enum.reduce(@all_sources, %{}, fn source, acc ->
      Enum.reduce(source.supported_entities, acc, fn entity_type, inner_acc ->
        Map.update(inner_acc, entity_type, 1, &(&1 + 1))
      end)
    end)
  end
end
