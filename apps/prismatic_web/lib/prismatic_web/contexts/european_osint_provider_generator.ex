# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Fixture/seed data generator — stdout progress output is intentional.
defmodule PrismaticWeb.Contexts.EuropeanOSINTProviderGenerator do
  @moduledoc """
  European OSINT Provider Generator - Creates 27,000 European OSINT providers.

  This module generates exactly 1,000 specialized OSINT providers for each of the 27 EU countries,
  creating a comprehensive European intelligence network with 27,000 total providers.
  """

  @eu_countries %{
    austria: %{
      name: "Austria",
      flag: "🇦🇹",
      code: "AT",
      language: "German",
      currency: "EUR",
      capital: "Vienna",
      domains: [".at"],
      registries: ["firmenbuch.at", "unternehmensregister.at"],
      media: ["derstandard.at", "orf.at", "krone.at"]
    },
    belgium: %{
      name: "Belgium",
      flag: "🇧🇪",
      code: "BE",
      language: "Dutch/French",
      currency: "EUR",
      capital: "Brussels",
      domains: [".be"],
      registries: ["kbo-bce.be", "ejustice.just.fgov.be"],
      media: ["hln.be", "vrt.be", "rtbf.be"]
    },
    bulgaria: %{
      name: "Bulgaria",
      flag: "🇧🇬",
      code: "BG",
      language: "Bulgarian",
      currency: "BGN",
      capital: "Sofia",
      domains: [".bg"],
      registries: ["registryagency.bg", "brra.bg"],
      media: ["bnt.bg", "nova.bg", "dir.bg"]
    },
    croatia: %{
      name: "Croatia",
      flag: "🇭🇷",
      code: "HR",
      language: "Croatian",
      currency: "EUR",
      capital: "Zagreb",
      domains: [".hr"],
      registries: ["sudreg.pravosudje.hr", "fina.hr"],
      media: ["index.hr", "jutarnji.hr", "hrt.hr"]
    },
    cyprus: %{
      name: "Cyprus",
      flag: "🇨🇾",
      code: "CY",
      language: "Greek/Turkish",
      currency: "EUR",
      capital: "Nicosia",
      domains: [".cy"],
      registries: ["companies.gov.cy", "mcit.gov.cy"],
      media: ["cybc.com.cy", "philenews.com", "sigma.com.cy"]
    },
    czech_republic: %{
      name: "Czech Republic",
      flag: "🇨🇿",
      code: "CZ",
      language: "Czech",
      currency: "CZK",
      capital: "Prague",
      domains: [".cz"],
      registries: ["ares.gov.cz", "justice.cz", "czso.cz"],
      media: ["idnes.cz", "novinky.cz", "blesk.cz"]
    },
    denmark: %{
      name: "Denmark",
      flag: "🇩🇰",
      code: "DK",
      language: "Danish",
      currency: "DKK",
      capital: "Copenhagen",
      domains: [".dk"],
      registries: ["datacvr.virk.dk", "webreg.dk"],
      media: ["dr.dk", "tv2.dk", "bt.dk"]
    },
    estonia: %{
      name: "Estonia",
      flag: "🇪🇪",
      code: "EE",
      language: "Estonian",
      currency: "EUR",
      capital: "Tallinn",
      domains: [".ee"],
      registries: ["ariregister.rik.ee", "rik.ee"],
      media: ["err.ee", "postimees.ee", "delfi.ee"]
    },
    finland: %{
      name: "Finland",
      flag: "🇫🇮",
      code: "FI",
      language: "Finnish",
      currency: "EUR",
      capital: "Helsinki",
      domains: [".fi"],
      registries: ["ytj.fi", "prh.fi"],
      media: ["yle.fi", "hs.fi", "iltalehti.fi"]
    },
    france: %{
      name: "France",
      flag: "🇫🇷",
      code: "FR",
      language: "French",
      currency: "EUR",
      capital: "Paris",
      domains: [".fr"],
      registries: ["infogreffe.fr", "bodacc.fr", "insee.fr"],
      media: ["france24.com", "lefigaro.fr", "lemonde.fr"]
    },
    germany: %{
      name: "Germany",
      flag: "🇩🇪",
      code: "DE",
      language: "German",
      currency: "EUR",
      capital: "Berlin",
      domains: [".de"],
      registries: ["handelsregister.de", "unternehmensregister.de"],
      media: ["spiegel.de", "bild.de", "zeit.de"]
    },
    greece: %{
      name: "Greece",
      flag: "🇬🇷",
      code: "GR",
      language: "Greek",
      currency: "EUR",
      capital: "Athens",
      domains: [".gr"],
      registries: ["gemi.gov.gr", "businessregistry.gr"],
      media: ["skai.gr", "iefimerida.gr", "kathimerini.gr"]
    },
    hungary: %{
      name: "Hungary",
      flag: "🇭🇺",
      code: "HU",
      language: "Hungarian",
      currency: "HUF",
      capital: "Budapest",
      domains: [".hu"],
      registries: ["e-cegjegyzek.hu", "opten.hu"],
      media: ["index.hu", "origo.hu", "rtl.hu"]
    },
    ireland: %{
      name: "Ireland",
      flag: "🇮🇪",
      code: "IE",
      language: "English",
      currency: "EUR",
      capital: "Dublin",
      domains: [".ie"],
      registries: ["cro.ie", "rte.ie"],
      media: ["rte.ie", "thejournal.ie", "independent.ie"]
    },
    italy: %{
      name: "Italy",
      flag: "🇮🇹",
      code: "IT",
      language: "Italian",
      currency: "EUR",
      capital: "Rome",
      domains: [".it"],
      registries: ["registroimprese.it", "telemaco.infocamere.it"],
      media: ["corriere.it", "repubblica.it", "gazzetta.it"]
    },
    latvia: %{
      name: "Latvia",
      flag: "🇱🇻",
      code: "LV",
      language: "Latvian",
      currency: "EUR",
      capital: "Riga",
      domains: [".lv"],
      registries: ["ur.gov.lv", "lursoft.lv"],
      media: ["lsm.lv", "delfi.lv", "tvnet.lv"]
    },
    lithuania: %{
      name: "Lithuania",
      flag: "🇱🇹",
      code: "LT",
      language: "Lithuanian",
      currency: "EUR",
      capital: "Vilnius",
      domains: [".lt"],
      registries: ["registrucentras.lt", "rekvizitai.vz.lt"],
      media: ["lrt.lt", "delfi.lt", "15min.lt"]
    },
    luxembourg: %{
      name: "Luxembourg",
      flag: "🇱🇺",
      code: "LU",
      language: "Luxembourgish/French/German",
      currency: "EUR",
      capital: "Luxembourg City",
      domains: [".lu"],
      registries: ["rcsl.lu", "lbr.lu"],
      media: ["rtl.lu", "wort.lu", "tageblatt.lu"]
    },
    malta: %{
      name: "Malta",
      flag: "🇲🇹",
      code: "MT",
      language: "Maltese/English",
      currency: "EUR",
      capital: "Valletta",
      domains: [".mt"],
      registries: ["registry.mfsa.com.mt", "roi.gov.mt"],
      media: ["timesofmalta.com", "tvm.com.mt", "independent.com.mt"]
    },
    netherlands: %{
      name: "Netherlands",
      flag: "🇳🇱",
      code: "NL",
      language: "Dutch",
      currency: "EUR",
      capital: "Amsterdam",
      domains: [".nl"],
      registries: ["kvk.nl", "handelsregister.nl"],
      media: ["nos.nl", "nu.nl", "rtl.nl"]
    },
    poland: %{
      name: "Poland",
      flag: "🇵🇱",
      code: "PL",
      language: "Polish",
      currency: "PLN",
      capital: "Warsaw",
      domains: [".pl"],
      registries: ["krs-online.com.pl", "biznes.gov.pl"],
      media: ["tvp.pl", "onet.pl", "wp.pl"]
    },
    portugal: %{
      name: "Portugal",
      flag: "🇵🇹",
      code: "PT",
      language: "Portuguese",
      currency: "EUR",
      capital: "Lisbon",
      domains: [".pt"],
      registries: ["rnpc.mj.pt", "racius.com"],
      media: ["rtp.pt", "publico.pt", "dn.pt"]
    },
    romania: %{
      name: "Romania",
      flag: "🇷🇴",
      code: "RO",
      language: "Romanian",
      currency: "RON",
      capital: "Bucharest",
      domains: [".ro"],
      registries: ["onrc.gov.ro", "listafirme.ro"],
      media: ["digi24.ro", "antena3.ro", "hotnews.ro"]
    },
    slovakia: %{
      name: "Slovakia",
      flag: "🇸🇰",
      code: "SK",
      language: "Slovak",
      currency: "EUR",
      capital: "Bratislava",
      domains: [".sk"],
      registries: ["orsr.sk", "finstat.sk"],
      media: ["rtvs.sk", "sme.sk", "aktuality.sk"]
    },
    slovenia: %{
      name: "Slovenia",
      flag: "🇸🇮",
      code: "SI",
      language: "Slovene",
      currency: "EUR",
      capital: "Ljubljana",
      domains: [".si"],
      registries: ["ajpes.si", "prs.si"],
      media: ["rtvslo.si", "24ur.com", "dnevnik.si"]
    },
    spain: %{
      name: "Spain",
      flag: "🇪🇸",
      code: "ES",
      language: "Spanish",
      currency: "EUR",
      capital: "Madrid",
      domains: [".es"],
      registries: ["rmc.es", "einforma.com"],
      media: ["rtve.es", "elpais.com", "elmundo.es"]
    },
    sweden: %{
      name: "Sweden",
      flag: "🇸🇪",
      code: "SE",
      language: "Swedish",
      currency: "SEK",
      capital: "Stockholm",
      domains: [".se"],
      registries: ["bolagsverket.se", "allabolag.se"],
      media: ["svt.se", "aftonbladet.se", "expressen.se"]
    }
  }

  @provider_categories %{
    business_intelligence: %{
      count: 100,
      tier: 1,
      capabilities: [
        "Corporate registry analysis",
        "Financial statement forensics",
        "Market intelligence gathering",
        "Competitive analysis",
        "Due diligence investigation",
        "Business network mapping",
        "Corporate ownership tracking",
        "Financial performance assessment",
        "Industry trend analysis",
        "Merger and acquisition intelligence",
        "Regulatory compliance monitoring",
        "Business risk assessment"
      ]
    },
    legal_intelligence: %{
      count: 100,
      tier: 1,
      capabilities: [
        "Court proceedings analysis",
        "Legal case tracking",
        "Regulatory compliance assessment",
        "Litigation risk evaluation",
        "Legal precedent research",
        "Contract analysis",
        "Intellectual property tracking",
        "Administrative decisions monitoring",
        "Legal news analysis",
        "Judicial system navigation",
        "Legal risk profiling",
        "Compliance gap analysis"
      ]
    },
    property_intelligence: %{
      count: 100,
      tier: 1,
      capabilities: [
        "Real estate market analysis",
        "Property ownership tracking",
        "Cadastral data analysis",
        "Property valuation assessment",
        "Development project monitoring",
        "Land use analysis",
        "Property transaction tracking",
        "Asset portfolio mapping",
        "Zoning compliance monitoring",
        "Construction permit tracking",
        "Environmental impact assessment",
        "Property risk evaluation"
      ]
    },
    media_intelligence: %{
      count: 100,
      tier: 1,
      capabilities: [
        "News media monitoring",
        "Social media intelligence",
        "Reputation analysis",
        "Crisis communication tracking",
        "Media sentiment analysis",
        "Influence mapping",
        "Digital footprint analysis",
        "Public opinion monitoring",
        "Brand perception tracking",
        "Viral content analysis",
        "Media bias assessment",
        "Information warfare detection"
      ]
    },
    financial_intelligence: %{
      count: 50,
      tier: 2,
      capabilities: [
        "Banking system analysis",
        "Financial fraud detection",
        "Money laundering investigation",
        "Credit risk assessment",
        "Investment analysis",
        "Financial crime investigation",
        "Economic indicator analysis",
        "Financial network mapping",
        "Transaction pattern analysis",
        "Financial regulatory monitoring",
        "Market manipulation detection",
        "Financial threat assessment"
      ]
    },
    technology_intelligence: %{
      count: 50,
      tier: 2,
      capabilities: [
        "Technology trend analysis",
        "Patent intelligence",
        "Innovation tracking",
        "Cybersecurity intelligence",
        "Digital transformation monitoring",
        "Tech startup analysis",
        "R&D intelligence",
        "Technology transfer tracking",
        "Digital infrastructure analysis",
        "Emerging technology assessment",
        "Technology risk evaluation",
        "Tech talent mapping"
      ]
    },
    academic_research: %{
      count: 50,
      tier: 2,
      capabilities: [
        "Academic publication analysis",
        "Research funding tracking",
        "University intelligence",
        "Scientific collaboration mapping",
        "Research impact assessment",
        "Expert identification",
        "Academic network analysis",
        "Knowledge transfer tracking",
        "Research misconduct detection",
        "Academic career analysis",
        "Citation network analysis",
        "Research trend identification"
      ]
    },
    industry_analysis: %{
      count: 50,
      tier: 2,
      capabilities: [
        "Sector performance analysis",
        "Industry trend monitoring",
        "Supply chain intelligence",
        "Market share analysis",
        "Industry regulation tracking",
        "Competitive landscape mapping",
        "Value chain analysis",
        "Industry risk assessment",
        "Market entry analysis",
        "Industry consolidation tracking",
        "Regulatory impact analysis",
        "Industry disruption monitoring"
      ]
    },
    international_relations: %{
      count: 50,
      tier: 2,
      capabilities: [
        "Diplomatic intelligence",
        "Trade relationship analysis",
        "International law monitoring",
        "Cross-border business tracking",
        "Foreign investment analysis",
        "International partnership assessment",
        "Geopolitical risk analysis",
        "Trade compliance monitoring",
        "International sanctions tracking",
        "Bilateral relationship analysis",
        "Multilateral organization monitoring",
        "International treaty analysis"
      ]
    },
    government_relations: %{
      count: 50,
      tier: 2,
      capabilities: [
        "Government contract tracking",
        "Public policy analysis",
        "Regulatory change monitoring",
        "Public procurement intelligence",
        "Government official tracking",
        "Political risk assessment",
        "Lobbying activity monitoring",
        "Public spending analysis",
        "Government decision tracking",
        "Administrative process monitoring",
        "Public consultation tracking",
        "Policy impact assessment"
      ]
    },
    digital_forensics: %{
      count: 50,
      tier: 3,
      capabilities: [
        "Digital evidence analysis",
        "Data recovery operations",
        "Network forensics",
        "Malware analysis",
        "Email investigation",
        "Social media forensics",
        "Mobile device analysis",
        "Cloud forensics",
        "Cryptocurrency tracking",
        "Digital timeline reconstruction",
        "Metadata analysis",
        "Deleted data recovery"
      ]
    },
    cybersecurity_intelligence: %{
      count: 50,
      tier: 3,
      capabilities: [
        "Threat intelligence gathering",
        "Vulnerability assessment",
        "Attack pattern analysis",
        "Cybercriminal tracking",
        "Dark web monitoring",
        "Security incident analysis",
        "Threat actor profiling",
        "Cyber risk assessment",
        "Security breach investigation",
        "Malicious domain tracking",
        "Phishing campaign analysis",
        "Cyber threat hunting"
      ]
    },
    network_infrastructure: %{
      count: 50,
      tier: 3,
      capabilities: [
        "Network topology mapping",
        "Infrastructure vulnerability analysis",
        "Traffic pattern analysis",
        "Network performance monitoring",
        "DNS intelligence",
        "IP address tracking",
        "Domain registration analysis",
        "SSL certificate monitoring",
        "BGP routing analysis",
        "CDN infrastructure mapping",
        "Network security assessment",
        "Bandwidth analysis"
      ]
    },
    data_mining: %{
      count: 50,
      tier: 3,
      capabilities: [
        "Large dataset analysis",
        "Pattern recognition",
        "Data correlation analysis",
        "Predictive analytics",
        "Machine learning operations",
        "Statistical analysis",
        "Data visualization",
        "Anomaly detection",
        "Trend identification",
        "Data quality assessment",
        "Information extraction",
        "Knowledge discovery"
      ]
    },
    rapid_response: %{
      count: 25,
      tier: 4,
      capabilities: [
        "Emergency intelligence gathering",
        "Crisis response coordination",
        "Real-time monitoring",
        "Urgent threat assessment",
        "Emergency communication analysis",
        "Crisis timeline reconstruction",
        "Rapid source verification",
        "Emergency contact tracing",
        "Crisis impact assessment",
        "Emergency decision support",
        "Rapid deployment protocols",
        "Crisis intelligence fusion"
      ]
    },
    precision_targeting: %{
      count: 25,
      tier: 4,
      capabilities: [
        "High-value target profiling",
        "Precision intelligence gathering",
        "Target behavior analysis",
        "Surveillance coordination",
        "Target network mapping",
        "Activity pattern analysis",
        "Risk assessment for high-value targets",
        "Counter-surveillance detection",
        "Target verification",
        "Precision operation planning",
        "Target priority assessment",
        "Surgical intelligence operations"
      ]
    },
    deep_web_intelligence: %{
      count: 25,
      tier: 4,
      capabilities: [
        "Dark web monitoring",
        "Hidden service tracking",
        "Cryptocurrency analysis",
        "Anonymity network analysis",
        "Underground market intelligence",
        "Illicit content detection",
        "Deep web navigation",
        "Encrypted communication analysis",
        "Anonymous forum monitoring",
        "Hidden infrastructure detection",
        "Deep web threat assessment",
        "Underground network mapping"
      ]
    },
    emergency_response: %{
      count: 25,
      tier: 4,
      capabilities: [
        "Emergency situation assessment",
        "Disaster response coordination",
        "Emergency communication monitoring",
        "Evacuation planning support",
        "Emergency resource tracking",
        "Crisis communication analysis",
        "Emergency infrastructure monitoring",
        "Disaster impact assessment",
        "Emergency contact coordination",
        "Crisis management support",
        "Emergency intelligence coordination",
        "Disaster recovery intelligence"
      ]
    }
  }

  @provider_template """
  # {{ provider_name }}

  **Provider Classification**: {{ classification }} - {{ specialization }}
  **Country**: {{ country_name }} {{ country_flag }}
  **Authority Level**: {{ authority_level }}
  **Specialization**: {{ detailed_specialization }}
  **Provider ID**: {{ provider_id }}
  **Tier**: {{ tier }}

  ## Core Responsibilities
  {{ core_responsibilities }}

  ## Mission Statement
  "{{ mission_statement }}"

  ## Primary Sources
  {{ primary_sources }}

  ## Success Metrics
  {{ success_metrics }}

  ## Capabilities
  {{ capabilities }}

  ## Coverage Areas
  {{ coverage_areas }}

  ## Language Proficiency
  - **Primary**: {{ primary_language }}
  - **Secondary**: English (OSINT Standard)
  {{ additional_languages }}

  ## Technical Infrastructure
  {{ technical_infrastructure }}

  ## Quality Assurance
  - **Verification Standard**: {{ verification_standard }}
  - **Update Frequency**: {{ update_frequency }}
  - **Accuracy Threshold**: {{ accuracy_threshold }}
  - **Response Time**: {{ response_time }}

  ## Provider Metadata
  - **Creation Date**: {{ creation_date }}
  - **Last Updated**: {{ last_updated }}
  - **Provider Version**: {{ provider_version }}
  - **Operational Status**: {{ operational_status }}
  """

  @spec generate_all_european_providers() :: term()
  def generate_all_european_providers do
    IO.puts("🌍 Starting European OSINT Provider Generation...")
    IO.puts("Target: 27,000 providers across 27 EU countries")

    start_time = System.monotonic_time()

    providers =
      @eu_countries
      |> Enum.map(fn {country_key, country_data} ->
        IO.puts("🚀 Generating 1,000 providers for #{country_data.name} #{country_data.flag}")
        generate_country_providers(country_key, country_data)
      end)
      |> List.flatten()

    end_time = System.monotonic_time()
    duration = System.convert_time_unit(end_time - start_time, :native, :second)

    IO.puts("✅ Generation Complete!")
    IO.puts("📊 Generated: #{length(providers)} providers")
    IO.puts("⏱️  Duration: #{duration} seconds")
    IO.puts("🚀 Rate: #{Float.round(length(providers) / duration, 2)} providers/second")

    providers
  end

  @spec generate_country_providers(term(), term()) :: term()
  def generate_country_providers(country_key, country_data) do
    @provider_categories
    |> Enum.map(fn {category, category_data} ->
      generate_category_providers(country_key, country_data, category, category_data)
    end)
    |> List.flatten()
  end

  @spec generate_category_providers(term(), term(), term(), term()) :: term()
  def generate_category_providers(country_key, country_data, category, category_data) do
    Enum.map(1..category_data.count, fn index ->
      generate_single_provider(country_key, country_data, category, category_data, index)
    end)
  end

  @spec generate_single_provider(term(), term(), term(), term(), term()) :: term()
  def generate_single_provider(country_key, country_data, category, category_data, index) do
    provider_id = "#{country_key}_#{category}_#{String.pad_leading(to_string(index), 3, "0")}"

    provider_data = %{
      provider_id: provider_id,
      provider_name: generate_provider_name(country_data, category, index),
      country_key: country_key,
      country_name: country_data.name,
      country_flag: country_data.flag,
      country_code: country_data.code,
      category: category,
      tier: category_data.tier,
      index: index,
      classification: determine_classification(category_data.tier),
      authority_level: determine_authority_level(category_data.tier),
      specialization: generate_specialization(category, index),
      detailed_specialization: generate_detailed_specialization(country_data, category, index),
      core_responsibilities: generate_core_responsibilities(category, country_data),
      mission_statement: generate_mission_statement(category, country_data, index),
      primary_sources: generate_primary_sources(category, country_data),
      success_metrics: generate_success_metrics(category),
      capabilities: Enum.take(Enum.shuffle(category_data.capabilities), 10),
      coverage_areas: generate_coverage_areas(country_data, category),
      primary_language: country_data.language,
      additional_languages: generate_additional_languages(country_data),
      technical_infrastructure: generate_technical_infrastructure(category),
      verification_standard: generate_verification_standard(category_data.tier),
      update_frequency: generate_update_frequency(category_data.tier),
      accuracy_threshold: generate_accuracy_threshold(category_data.tier),
      response_time: generate_response_time(category_data.tier),
      creation_date: Date.to_iso8601(Date.utc_today()),
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      provider_version: "1.0.0",
      operational_status: "ACTIVE"
    }

    {provider_id, generate_provider_content(provider_data)}
  end

  defp generate_provider_name(country_data, category, index) do
    category_name =
      category
      |> Atom.to_string()
      |> String.replace("_", " ")
      |> String.split()
      |> Enum.map_join(" ", &String.capitalize/1)

    "#{country_data.name} #{category_name} Specialist #{String.pad_leading(to_string(index), 3, "0")}"
  end

  defp determine_classification(tier) do
    case tier do
      1 -> "PRIMARY INTELLIGENCE"
      2 -> "SPECIALIZED INTELLIGENCE"
      3 -> "TECHNICAL INTELLIGENCE"
      4 -> "TACTICAL INTELLIGENCE"
    end
  end

  defp determine_authority_level(tier) do
    case tier do
      1 -> "MAXIMUM"
      2 -> "HIGH"
      3 -> "ELEVATED"
      4 -> "TACTICAL"
    end
  end

  defp generate_specialization(category, index) do
    base =
      category
      |> Atom.to_string()
      |> String.replace("_", " ")
      |> String.split()
      |> Enum.map_join(" ", &String.capitalize/1)

    "#{base} Operations Unit #{index}"
  end

  defp generate_detailed_specialization(country_data, category, index) do
    country_specific =
      case category do
        :business_intelligence ->
          "#{country_data.name} corporate intelligence and business analysis"

        :legal_intelligence ->
          "#{country_data.name} legal system navigation and compliance monitoring"

        :property_intelligence ->
          "#{country_data.name} real estate market and property ownership analysis"

        :media_intelligence ->
          "#{country_data.name} media landscape monitoring and reputation analysis"

        :financial_intelligence ->
          "#{country_data.name} financial system and economic intelligence"

        :technology_intelligence ->
          "#{country_data.name} technology sector and innovation monitoring"

        :academic_research ->
          "#{country_data.name} academic institutions and research intelligence"

        :industry_analysis ->
          "#{country_data.name} industry sectors and market analysis"

        :international_relations ->
          "#{country_data.name} international partnerships and diplomatic intelligence"

        :government_relations ->
          "#{country_data.name} government operations and public policy analysis"

        :digital_forensics ->
          "#{country_data.name} digital evidence and forensic analysis"

        :cybersecurity_intelligence ->
          "#{country_data.name} cybersecurity threats and digital risk assessment"

        :network_infrastructure ->
          "#{country_data.name} network infrastructure and digital communications analysis"

        :data_mining ->
          "#{country_data.name} large-scale data analysis and pattern recognition"

        :rapid_response ->
          "#{country_data.name} emergency intelligence and crisis response"

        :precision_targeting ->
          "#{country_data.name} high-value target analysis and precision intelligence"

        :deep_web_intelligence ->
          "#{country_data.name} deep web monitoring and underground network analysis"

        :emergency_response ->
          "#{country_data.name} emergency situations and disaster response intelligence"
      end

    "Advanced specialist in #{country_specific} with focus on unit #{index} operational protocols"
  end

  defp generate_core_responsibilities(category, country_data) do
    base_responsibilities = Enum.take(@provider_categories[category].capabilities, 5)

    country_specific = [
      "Monitor #{country_data.name}-specific intelligence sources",
      "Analyze local #{String.downcase(country_data.language)} language content",
      "Maintain expertise in #{country_data.name} regulatory environment",
      "Coordinate with #{country_data.name} institutional sources"
    ]

    Enum.map_join(base_responsibilities ++ country_specific, "\n", &("- " <> &1))
  end

  defp generate_mission_statement(category, country_data, index) do
    category_mission =
      case category do
        :business_intelligence ->
          "Provide comprehensive business intelligence and corporate analysis"

        :legal_intelligence ->
          "Deliver expert legal intelligence and compliance monitoring"

        :property_intelligence ->
          "Execute precise property intelligence and real estate analysis"

        :media_intelligence ->
          "Conduct advanced media monitoring and reputation intelligence"

        :financial_intelligence ->
          "Perform sophisticated financial intelligence and economic analysis"

        :technology_intelligence ->
          "Monitor technology trends and innovation intelligence"

        :academic_research ->
          "Track academic developments and research intelligence"

        :industry_analysis ->
          "Analyze industry sectors and market intelligence"

        :international_relations ->
          "Monitor international relationships and diplomatic intelligence"

        :government_relations ->
          "Track government operations and policy intelligence"

        :digital_forensics ->
          "Conduct digital forensic analysis and evidence recovery"

        :cybersecurity_intelligence ->
          "Provide cybersecurity intelligence and threat analysis"

        :network_infrastructure ->
          "Analyze network infrastructure and digital communications"

        :data_mining ->
          "Execute large-scale data mining and pattern analysis"

        :rapid_response ->
          "Deliver rapid response intelligence and crisis analysis"

        :precision_targeting ->
          "Conduct precision targeting and high-value intelligence"

        :deep_web_intelligence ->
          "Monitor deep web activities and underground networks"

        :emergency_response ->
          "Provide emergency response intelligence and disaster analysis"
      end

    "#{category_mission} for #{country_data.name} with operational excellence in unit #{index} specialized protocols, ensuring maximum intelligence value and strategic advantage for all stakeholders."
  end

  defp generate_primary_sources(category, country_data) do
    base_sources =
      case category do
        :business_intelligence ->
          country_data.registries

        :legal_intelligence ->
          [
            "#{country_data.code.downcase()}-legal-database",
            "court-records-#{country_data.code.downcase()}"
          ]

        :property_intelligence ->
          [
            "cadastral-#{country_data.code.downcase()}",
            "property-registry-#{country_data.code.downcase()}"
          ]

        :media_intelligence ->
          country_data.media

        _ ->
          [
            "#{category}-sources-#{country_data.code.downcase()}",
            "official-#{country_data.code.downcase()}-database"
          ]
      end

    additional_sources = [
      "government-#{country_data.code.downcase()}.official",
      "statistics-#{country_data.code.downcase()}.gov",
      "#{country_data.code.downcase()}-professional-networks",
      "regional-#{country_data.code.downcase()}-databases",
      "#{country_data.code.downcase()}-industry-associations"
    ]

    (base_sources ++ additional_sources)
    |> Enum.take(7)
    |> Enum.map_join("\n", &("- " <> &1))
  end

  defp generate_success_metrics(category) do
    base_metrics = [
      "Intelligence accuracy rate: >95%",
      "Response time: <2 hours for standard requests",
      "Source verification: 100% of critical intelligence",
      "Update frequency: Real-time for high-priority intelligence"
    ]

    category_specific =
      case category do
        :business_intelligence ->
          ["Corporate database coverage: >90%", "Financial analysis accuracy: >98%"]

        :legal_intelligence ->
          ["Legal precedent coverage: >85%", "Regulatory compliance tracking: 100%"]

        :property_intelligence ->
          ["Property record accuracy: >99%", "Market analysis precision: >95%"]

        :media_intelligence ->
          ["Media coverage completeness: >95%", "Sentiment analysis accuracy: >90%"]

        _ ->
          ["Category-specific accuracy: >93%", "Specialized source coverage: >88%"]
      end

    Enum.map_join(base_metrics ++ category_specific, "\n", &("- " <> &1))
  end

  defp generate_coverage_areas(country_data, category) do
    national_coverage = [
      "National #{country_data.name} territory",
      "#{country_data.capital} metropolitan area",
      "Major #{country_data.name} cities and regions"
    ]

    category_coverage =
      case category do
        :business_intelligence ->
          [
            "All registered companies in #{country_data.name}",
            "#{country_data.name} financial markets"
          ]

        :legal_intelligence ->
          ["#{country_data.name} court system", "#{country_data.name} regulatory bodies"]

        :property_intelligence ->
          ["#{country_data.name} property markets", "#{country_data.name} real estate sector"]

        :media_intelligence ->
          ["#{country_data.name} media landscape", "#{country_data.name} digital platforms"]

        _ ->
          ["#{category} sector in #{country_data.name}", "Related #{category} activities"]
      end

    Enum.map_join(national_coverage ++ category_coverage, "\n", &("- " <> &1))
  end

  defp generate_additional_languages(country_data) do
    additional =
      case country_data.code do
        "BE" -> "\n- **Additional**: Dutch, French, German"
        "LU" -> "\n- **Additional**: French, German, Luxembourgish"
        "MT" -> "\n- **Additional**: Maltese, Italian"
        "CY" -> "\n- **Additional**: Greek, Turkish"
        _ -> "\n- **Additional**: Regional dialects, EU languages"
      end

    additional
  end

  defp generate_technical_infrastructure(category) do
    base_infrastructure = [
      "Secure communication protocols",
      "Advanced data analytics platforms",
      "Multi-source intelligence aggregation",
      "Real-time monitoring systems"
    ]

    category_specific =
      case category do
        :digital_forensics ->
          ["Digital forensics laboratory", "Evidence processing systems"]

        :cybersecurity_intelligence ->
          ["Threat intelligence platforms", "Security monitoring infrastructure"]

        :data_mining ->
          ["High-performance computing clusters", "Machine learning frameworks"]

        _ ->
          ["Category-specific analysis tools", "Specialized monitoring systems"]
      end

    Enum.map_join(base_infrastructure ++ category_specific, "\n", &("- " <> &1))
  end

  defp generate_verification_standard(tier) do
    case tier do
      1 -> "Triple-source verification with documented chain of custody"
      2 -> "Dual-source verification with quality assurance protocols"
      3 -> "Technical verification with automated validation systems"
      4 -> "Rapid verification with immediate quality control"
    end
  end

  defp generate_update_frequency(tier) do
    case tier do
      1 -> "Real-time monitoring with hourly intelligence updates"
      2 -> "4-hour update cycles with priority alerts"
      3 -> "8-hour update cycles with technical analysis"
      4 -> "Continuous monitoring with immediate tactical updates"
    end
  end

  defp generate_accuracy_threshold(tier) do
    case tier do
      1 -> "99.5% accuracy requirement with zero tolerance for critical errors"
      2 -> "98.0% accuracy requirement with rigorous quality control"
      3 -> "96.5% accuracy requirement with technical validation"
      4 -> "95.0% accuracy requirement with rapid verification protocols"
    end
  end

  defp generate_response_time(tier) do
    case tier do
      1 -> "Sub-1-hour for critical intelligence, 2-hour standard response"
      2 -> "Sub-2-hour for priority intelligence, 4-hour standard response"
      3 -> "Sub-4-hour for technical analysis, 8-hour standard response"
      4 -> "Sub-15-minutes for tactical intelligence, 1-hour standard response"
    end
  end

  defp generate_provider_content(data) do
    @provider_template
    |> String.replace("{{ provider_name }}", data.provider_name)
    |> String.replace("{{ classification }}", data.classification)
    |> String.replace("{{ specialization }}", data.specialization)
    |> String.replace("{{ country_name }}", data.country_name)
    |> String.replace("{{ country_flag }}", data.country_flag)
    |> String.replace("{{ authority_level }}", data.authority_level)
    |> String.replace("{{ detailed_specialization }}", data.detailed_specialization)
    |> String.replace("{{ provider_id }}", data.provider_id)
    |> String.replace("{{ tier }}", to_string(data.tier))
    |> String.replace("{{ core_responsibilities }}", data.core_responsibilities)
    |> String.replace("{{ mission_statement }}", data.mission_statement)
    |> String.replace("{{ primary_sources }}", data.primary_sources)
    |> String.replace("{{ success_metrics }}", data.success_metrics)
    |> String.replace("{{ capabilities }}", Enum.map_join(data.capabilities, "\n", &("- " <> &1)))
    |> String.replace("{{ coverage_areas }}", data.coverage_areas)
    |> String.replace("{{ primary_language }}", data.primary_language)
    |> String.replace("{{ additional_languages }}", data.additional_languages)
    |> String.replace("{{ technical_infrastructure }}", data.technical_infrastructure)
    |> String.replace("{{ verification_standard }}", data.verification_standard)
    |> String.replace("{{ update_frequency }}", data.update_frequency)
    |> String.replace("{{ accuracy_threshold }}", data.accuracy_threshold)
    |> String.replace("{{ response_time }}", data.response_time)
    |> String.replace("{{ creation_date }}", data.creation_date)
    |> String.replace("{{ last_updated }}", data.last_updated)
    |> String.replace("{{ provider_version }}", data.provider_version)
    |> String.replace("{{ operational_status }}", data.operational_status)
  end

  @spec save_providers_to_files(term()) :: term()
  def save_providers_to_files(providers) do
    IO.puts("💾 Saving 27,000 providers to file system...")

    # Create base directory
    base_dir = ".claude/osint_providers/eu_countries"
    File.mkdir_p!(base_dir)

    # Group providers by country
    providers_by_country =
      Enum.group_by(providers, fn {provider_id, _content} ->
        provider_id |> String.split("_") |> hd()
      end)

    Enum.each(providers_by_country, fn {country, country_providers} ->
      country_dir = Path.join(base_dir, country)
      File.mkdir_p!(country_dir)

      # Group by category
      providers_by_category =
        Enum.group_by(country_providers, fn {provider_id, _content} ->
          provider_id |> String.split("_") |> Enum.at(1)
        end)

      Enum.each(providers_by_category, fn {category, category_providers} ->
        category_dir = Path.join(country_dir, category)
        File.mkdir_p!(category_dir)

        Enum.each(category_providers, fn {provider_id, content} ->
          filename = "#{provider_id}.md"
          filepath = Path.join(category_dir, filename)
          File.write!(filepath, content)
        end)
      end)
    end)

    IO.puts("✅ All 27,000 providers saved to file system!")
    IO.puts("📁 Directory structure: #{base_dir}")
  end

  @spec generate_statistics(term()) :: term()
  def generate_statistics(providers) do
    %{
      total_providers: length(providers),
      countries: @eu_countries |> Map.keys() |> length(),
      categories: @provider_categories |> Map.keys() |> length(),
      providers_per_country: 1000,
      generation_date: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      validation_status: "COMPLETE"
    }
  end
end
