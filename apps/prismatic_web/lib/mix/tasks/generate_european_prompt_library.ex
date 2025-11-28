defmodule Mix.Tasks.GenerateEuropeanPromptLibrary do
  @shortdoc "Generate 27,000 European OSINT structured prompts"

  @moduledoc """
  Mix task to generate 27,000 structured European OSINT prompts.

  Generates exactly 27,000 prompts organized as:
  27 countries × 10 categories × 10 subcategories × 10 specific prompts = 27,000 total prompts

  ## Usage

      mix generate_european_prompt_library

  ## Options

      --country COUNTRY    Generate prompts for specific country only
      --category CATEGORY  Generate prompts for specific category only
      --dry-run           Show generation plan without creating files
      --stats-only        Generate statistics only

  ## Examples

      # Generate all 27,000 prompts
      mix generate_european_prompt_library

      # Generate Czech Republic prompts only (1,000 prompts)
      mix generate_european_prompt_library --country czech_republic

      # Generate business intelligence prompts only (2,700 prompts)
      mix generate_european_prompt_library --category business_intelligence

      # Show generation plan
      mix generate_european_prompt_library --dry-run
  """

  use Mix.Task

  @eu_countries [
    :austria,
    :belgium,
    :bulgaria,
    :croatia,
    :cyprus,
    :czech_republic,
    :denmark,
    :estonia,
    :finland,
    :france,
    :germany,
    :greece,
    :hungary,
    :ireland,
    :italy,
    :latvia,
    :lithuania,
    :luxembourg,
    :malta,
    :netherlands,
    :poland,
    :portugal,
    :romania,
    :slovakia,
    :slovenia,
    :spain,
    :sweden
  ]

  @country_data %{
    austria: %{name: "Austria", flag: "🇦🇹", code: "AT", language: "German", tld: ".at"},
    belgium: %{name: "Belgium", flag: "🇧🇪", code: "BE", language: "Dutch/French", tld: ".be"},
    bulgaria: %{name: "Bulgaria", flag: "🇧🇬", code: "BG", language: "Bulgarian", tld: ".bg"},
    croatia: %{name: "Croatia", flag: "🇭🇷", code: "HR", language: "Croatian", tld: ".hr"},
    cyprus: %{name: "Cyprus", flag: "🇨🇾", code: "CY", language: "Greek/Turkish", tld: ".cy"},
    czech_republic: %{
      name: "Czech Republic",
      flag: "🇨🇿",
      code: "CZ",
      language: "Czech",
      tld: ".cz"
    },
    denmark: %{name: "Denmark", flag: "🇩🇰", code: "DK", language: "Danish", tld: ".dk"},
    estonia: %{name: "Estonia", flag: "🇪🇪", code: "EE", language: "Estonian", tld: ".ee"},
    finland: %{name: "Finland", flag: "🇫🇮", code: "FI", language: "Finnish", tld: ".fi"},
    france: %{name: "France", flag: "🇫🇷", code: "FR", language: "French", tld: ".fr"},
    germany: %{name: "Germany", flag: "🇩🇪", code: "DE", language: "German", tld: ".de"},
    greece: %{name: "Greece", flag: "🇬🇷", code: "GR", language: "Greek", tld: ".gr"},
    hungary: %{name: "Hungary", flag: "🇭🇺", code: "HU", language: "Hungarian", tld: ".hu"},
    ireland: %{name: "Ireland", flag: "🇮🇪", code: "IE", language: "English", tld: ".ie"},
    italy: %{name: "Italy", flag: "🇮🇹", code: "IT", language: "Italian", tld: ".it"},
    latvia: %{name: "Latvia", flag: "🇱🇻", code: "LV", language: "Latvian", tld: ".lv"},
    lithuania: %{name: "Lithuania", flag: "🇱🇹", code: "LT", language: "Lithuanian", tld: ".lt"},
    luxembourg: %{
      name: "Luxembourg",
      flag: "🇱🇺",
      code: "LU",
      language: "Luxembourgish",
      tld: ".lu"
    },
    malta: %{name: "Malta", flag: "🇲🇹", code: "MT", language: "Maltese/English", tld: ".mt"},
    netherlands: %{name: "Netherlands", flag: "🇳🇱", code: "NL", language: "Dutch", tld: ".nl"},
    poland: %{name: "Poland", flag: "🇵🇱", code: "PL", language: "Polish", tld: ".pl"},
    portugal: %{name: "Portugal", flag: "🇵🇹", code: "PT", language: "Portuguese", tld: ".pt"},
    romania: %{name: "Romania", flag: "🇷🇴", code: "RO", language: "Romanian", tld: ".ro"},
    slovakia: %{name: "Slovakia", flag: "🇸🇰", code: "SK", language: "Slovak", tld: ".sk"},
    slovenia: %{name: "Slovenia", flag: "🇸🇮", code: "SI", language: "Slovene", tld: ".si"},
    spain: %{name: "Spain", flag: "🇪🇸", code: "ES", language: "Spanish", tld: ".es"},
    sweden: %{name: "Sweden", flag: "🇸🇪", code: "SE", language: "Swedish", tld: ".se"}
  }

  @categories %{
    business_intelligence: %{
      name: "Business Intelligence",
      subcategories: [
        :corporate_registry,
        :financial_analysis,
        :market_intelligence,
        :competitive_analysis,
        :due_diligence,
        :ownership_mapping,
        :business_networks,
        :regulatory_compliance,
        :risk_assessment,
        :industry_trends
      ]
    },
    legal_intelligence: %{
      name: "Legal Intelligence",
      subcategories: [
        :court_proceedings,
        :legal_cases,
        :regulatory_matters,
        :compliance_monitoring,
        :litigation_risk,
        :intellectual_property,
        :administrative_decisions,
        :legal_precedents,
        :contract_analysis,
        :legal_news
      ]
    },
    property_intelligence: %{
      name: "Property Intelligence",
      subcategories: [
        :real_estate_market,
        :property_ownership,
        :cadastral_data,
        :property_valuation,
        :development_projects,
        :land_use,
        :property_transactions,
        :zoning_compliance,
        :construction_permits,
        :environmental_impact
      ]
    },
    media_intelligence: %{
      name: "Media Intelligence",
      subcategories: [
        :news_monitoring,
        :social_media,
        :reputation_analysis,
        :crisis_communication,
        :sentiment_analysis,
        :influence_mapping,
        :digital_footprint,
        :public_opinion,
        :brand_perception,
        :viral_content
      ]
    },
    financial_intelligence: %{
      name: "Financial Intelligence",
      subcategories: [
        :banking_analysis,
        :fraud_detection,
        :money_laundering,
        :credit_assessment,
        :investment_analysis,
        :financial_crime,
        :economic_indicators,
        :transaction_patterns,
        :market_manipulation,
        :financial_threats
      ]
    },
    technology_intelligence: %{
      name: "Technology Intelligence",
      subcategories: [
        :tech_trends,
        :patent_analysis,
        :innovation_tracking,
        :cybersecurity,
        :digital_transformation,
        :startup_ecosystem,
        :research_development,
        :tech_transfer,
        :digital_infrastructure,
        :emerging_technologies
      ]
    },
    government_intelligence: %{
      name: "Government Intelligence",
      subcategories: [
        :public_procurement,
        :policy_analysis,
        :regulatory_changes,
        :government_contracts,
        :political_risk,
        :lobbying_activities,
        :public_spending,
        :administrative_processes,
        :public_consultations,
        :policy_impact
      ]
    },
    international_intelligence: %{
      name: "International Intelligence",
      subcategories: [
        :diplomatic_relations,
        :trade_relationships,
        :cross_border_business,
        :foreign_investment,
        :international_partnerships,
        :geopolitical_risk,
        :trade_compliance,
        :sanctions_monitoring,
        :bilateral_agreements,
        :multilateral_organizations
      ]
    },
    cyber_intelligence: %{
      name: "Cyber Intelligence",
      subcategories: [
        :threat_intelligence,
        :vulnerability_assessment,
        :attack_patterns,
        :cybercriminal_tracking,
        :dark_web_monitoring,
        :security_incidents,
        :threat_actors,
        :cyber_risks,
        :malicious_domains,
        :digital_forensics
      ]
    },
    academic_intelligence: %{
      name: "Academic Intelligence",
      subcategories: [
        :research_publications,
        :funding_tracking,
        :university_intelligence,
        :scientific_collaboration,
        :research_impact,
        :expert_identification,
        :academic_networks,
        :knowledge_transfer,
        :research_misconduct,
        :citation_analysis
      ]
    }
  }

  @prompt_template """
  # {{ prompt_title }}

  **Country**: {{ country_name }} {{ country_flag }}
  **Category**: {{ category_name }}
  **Subcategory**: {{ subcategory_name }}
  **Prompt ID**: {{ prompt_id }}
  **Language**: {{ language }}

  ## Prompt Description
  {{ prompt_description }}

  ## Investigation Objective
  {{ investigation_objective }}

  ## OSINT Sources
  {{ osint_sources }}

  ## Analysis Framework
  {{ analysis_framework }}

  ## Expected Deliverables
  {{ expected_deliverables }}

  ## Quality Criteria
  {{ quality_criteria }}

  ## Country-Specific Context
  {{ country_context }}

  ## Risk Considerations
  {{ risk_considerations }}

  ## Automation Potential
  {{ automation_potential }}

  ## Success Metrics
  {{ success_metrics }}

  ---
  **Generated**: {{ creation_date }}
  **Prompt Structure**: {{ country_code }}_{{ category }}_{{ subcategory }}_{{ prompt_number }}
  **Classification**: European OSINT Prompt Library
  """

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {options, _, _} =
      OptionParser.parse(args,
        switches: [
          country: :string,
          category: :string,
          dry_run: :boolean,
          stats_only: :boolean
        ]
      )

    case options do
      [dry_run: true] -> show_generation_plan()
      [stats_only: true] -> show_statistics()
      [country: country] -> generate_country_prompts(country)
      [category: category] -> generate_category_prompts(category)
      _ -> generate_all_prompts()
    end
  end

  defp show_generation_plan do
    IO.puts("""
    🌍 EUROPEAN PROMPT LIBRARY GENERATION PLAN
    ═══════════════════════════════════════════

    📊 TARGET STRUCTURE:
    • Countries: 27 EU member states
    • Categories per Country: 10
    • Subcategories per Category: 10
    • Prompts per Subcategory: 10
    • TOTAL PROMPTS: 27,000

    🗂️ MATHEMATICAL BREAKDOWN:
    27 countries × 10 categories × 10 subcategories × 10 prompts = 27,000 prompts

    📁 DIRECTORY STRUCTURE:
    .claude/prompts/european_library/
    ├── austria/ (1,000 prompts)
    │   ├── business_intelligence/ (100 prompts)
    │   │   ├── corporate_registry/ (10 prompts)
    │   │   ├── financial_analysis/ (10 prompts)
    │   │   └── ... (10 subcategories)
    │   ├── legal_intelligence/ (100 prompts)
    │   └── ... (10 categories)
    ├── belgium/ (1,000 prompts)
    └── ... (27 countries)

    🎯 CATEGORIES (10):
    1. Business Intelligence (2,700 prompts)
    2. Legal Intelligence (2,700 prompts)
    3. Property Intelligence (2,700 prompts)
    4. Media Intelligence (2,700 prompts)
    5. Financial Intelligence (2,700 prompts)
    6. Technology Intelligence (2,700 prompts)
    7. Government Intelligence (2,700 prompts)
    8. International Intelligence (2,700 prompts)
    9. Cyber Intelligence (2,700 prompts)
    10. Academic Intelligence (2,700 prompts)

    ⏱️ ESTIMATED GENERATION:
    • Generation Rate: ~5,000 prompts/minute
    • Total Time: ~5-6 minutes
    • File Creation: ~2 minutes
    • Total: ~8 minutes

    💡 Ready to execute? Run without --dry-run flag.
    """)
  end

  defp show_statistics do
    IO.puts("""
    📊 EUROPEAN PROMPT LIBRARY STATISTICS
    ═══════════════════════════════════════

    🌍 SCOPE:
    • Total Countries: 27
    • Total Categories: 10
    • Total Subcategories: 270 (10 per category)
    • Total Prompts: 27,000
    • Prompts per Country: 1,000
    • Prompts per Category: 2,700
    • Prompts per Subcategory: 100

    📈 DISTRIBUTION:
    • Western Europe: 7 countries (7,000 prompts)
    • Central/Eastern Europe: 11 countries (11,000 prompts)
    • Southern Europe: 6 countries (6,000 prompts)
    • Northern Europe: 3 countries (3,000 prompts)

    🔧 TECHNICAL SPECIFICATIONS:
    • File Format: Markdown (.md)
    • Naming Convention: {country}_{category}_{subcategory}_{number}.md
    • Unique IDs: 27,000 unique prompt identifiers
    • Languages: Native language + English for each country

    💾 STORAGE ESTIMATE:
    • Average Prompt Size: ~2KB
    • Total Library Size: ~54MB
    • Directory Structure: 297 directories
    • File Count: 27,000 files
    """)
  end

  # Allowed country codes (bounded set)
  @allowed_countries ~w(de fr it es pl nl be cz at se dk fi no pt gr ie hu ro bg sk hr si ee lv lt lu mt cy)a

  defp generate_country_prompts(country) do
    # Validate country is in allowed list before converting to atom
    country_atom =
      case country do
        c
        when c in [
               "de",
               "fr",
               "it",
               "es",
               "pl",
               "nl",
               "be",
               "cz",
               "at",
               "se",
               "dk",
               "fi",
               "no",
               "pt",
               "gr",
               "ie",
               "hu",
               "ro",
               "bg",
               "sk",
               "hr",
               "si",
               "ee",
               "lv",
               "lt",
               "lu",
               "mt",
               "cy"
             ] ->
          String.to_existing_atom(c)

        _ ->
          raise ArgumentError, "Invalid country code: #{country}. Must be one of: #{inspect(@allowed_countries)}"
      end

    IO.puts("🚀 GENERATING PROMPTS FOR: #{String.upcase(country)}")
    IO.puts("Target: 1,000 prompts (10 categories × 10 subcategories × 10 prompts)")

    start_time = System.monotonic_time()

    prompts = generate_prompts_for_country(country_atom)

    end_time = System.monotonic_time()
    duration = System.convert_time_unit(end_time - start_time, :native, :second)

    IO.puts("✅ Generation Complete!")
    IO.puts("📊 Generated: #{length(prompts)} prompts")
    IO.puts("⏱️  Duration: #{duration} seconds")

    save_country_prompts(country, prompts)
    IO.puts("💾 Prompts saved to: .claude/prompts/european_library/#{country}/")
  end

  # ARCHER SUPREME: Safe category lookup using existing atom keys (memory safety)
  defp generate_category_prompts(category) do
    # Convert string to atom only if it matches a valid category key
    category_atom =
      @categories
      |> Map.keys()
      |> Enum.find(fn k -> Atom.to_string(k) == category end)
      |> case do
        nil -> raise "Invalid category: #{category}. Valid categories: #{inspect(Map.keys(@categories))}"
        atom -> atom
      end

    IO.puts("🚀 GENERATING PROMPTS FOR CATEGORY: #{String.upcase(category)}")
    IO.puts("Target: 2,700 prompts (27 countries × 10 subcategories × 10 prompts)")

    start_time = System.monotonic_time()

    prompts =
      Enum.flat_map(@eu_countries, fn country ->
        generate_prompts_for_category(country, category_atom)
      end)

    end_time = System.monotonic_time()
    duration = System.convert_time_unit(end_time - start_time, :native, :second)

    IO.puts("✅ Generation Complete!")
    IO.puts("📊 Generated: #{length(prompts)} prompts")
    IO.puts("⏱️  Duration: #{duration} seconds")

    save_category_prompts(category, prompts)
    IO.puts("💾 Prompts saved across all countries for category: #{category}")
  end

  defp generate_all_prompts do
    IO.puts("""
    🌍 STARTING EUROPEAN PROMPT LIBRARY GENERATION
    ═══════════════════════════════════════════

    🎯 MISSION: Generate 27,000 European OSINT Prompts
    📊 Structure: 27 × 10 × 10 × 10 = 27,000
    🚀 Initiating full-scale generation...
    """)

    start_time = System.monotonic_time()

    total_prompts =
      @eu_countries
      |> Enum.map(fn country ->
        IO.puts("🔄 Processing #{@country_data[country].name} #{@country_data[country].flag} (1,000 prompts)")

        prompts = generate_prompts_for_country(country)
        save_country_prompts(Atom.to_string(country), prompts)
        length(prompts)
      end)
      |> Enum.sum()

    end_time = System.monotonic_time()
    duration = System.convert_time_unit(end_time - start_time, :native, :second)

    IO.puts("""
    ✅ GENERATION COMPLETE!
    ═══════════════════════════════════════════

    📊 RESULTS:
    • Total Prompts Generated: #{format_number(total_prompts)}
    • Countries Processed: 27 EU member states
    • Categories per Country: 10
    • Subcategories per Category: 10
    • Prompts per Subcategory: 10
    • Generation Time: #{duration} seconds
    • Generation Rate: #{Float.round(total_prompts / duration, 2)} prompts/second

    🎉 MISSION ACCOMPLISHED!
    ═══════════════════════════════════════════

    ✅ 27,000 European OSINT Prompts Successfully Generated
    ✅ Complete directory structure created
    ✅ All countries covered: 27
    ✅ All categories implemented: 10
    ✅ All subcategories created: 270

    📁 Prompt Library: .claude/prompts/european_library/
    📊 Total Prompts: #{format_number(total_prompts)} ready for use
    🌍 Coverage: Complete European Union prompt library

    🚀 European OSINT Prompt Library is now OPERATIONAL!
    """)
  end

  defp generate_prompts_for_country(country) do
    country_data = @country_data[country]

    Enum.flat_map(@categories, fn {category, category_info} ->
      Enum.flat_map(category_info.subcategories, fn subcategory ->
        Enum.map(1..10, fn prompt_number ->
          generate_single_prompt(country, country_data, category, subcategory, prompt_number)
        end)
      end)
    end)
  end

  defp generate_prompts_for_category(country, category) do
    country_data = @country_data[country]
    category_info = @categories[category]

    Enum.flat_map(category_info.subcategories, fn subcategory ->
      Enum.map(1..10, fn prompt_number ->
        generate_single_prompt(country, country_data, category, subcategory, prompt_number)
      end)
    end)
  end

  defp generate_single_prompt(country, country_data, category, subcategory, prompt_number) do
    prompt_id =
      "#{country}_#{category}_#{subcategory}_#{String.pad_leading(to_string(prompt_number), 2, "0")}"

    prompt_data = %{
      prompt_id: prompt_id,
      country: country,
      country_name: country_data.name,
      country_flag: country_data.flag,
      country_code: country_data.code,
      language: country_data.language,
      category: category,
      category_name: @categories[category].name,
      subcategory: subcategory,
      subcategory_name: format_subcategory_name(subcategory),
      prompt_number: prompt_number,
      prompt_title: generate_prompt_title(country_data, category, subcategory, prompt_number),
      prompt_description: generate_prompt_description(country_data, category, subcategory, prompt_number),
      investigation_objective: generate_investigation_objective(country_data, category, subcategory),
      osint_sources: generate_osint_sources(country_data, category, subcategory),
      analysis_framework: generate_analysis_framework(category, subcategory),
      expected_deliverables: generate_expected_deliverables(category, subcategory),
      quality_criteria: generate_quality_criteria(category),
      country_context: generate_country_context(country_data, category, subcategory),
      risk_considerations: generate_risk_considerations(category, subcategory),
      automation_potential: generate_automation_potential(category, subcategory),
      success_metrics: generate_success_metrics(category, subcategory),
      creation_date: Date.to_iso8601(Date.utc_today())
    }

    content = generate_prompt_content(prompt_data)
    {prompt_id, content, category, subcategory}
  end

  defp format_subcategory_name(subcategory) do
    subcategory
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp generate_prompt_title(country_data, category, subcategory, prompt_number) do
    category_name = @categories[category].name
    subcategory_name = format_subcategory_name(subcategory)

    "#{country_data.name} #{category_name} - #{subcategory_name} Investigation #{prompt_number}"
  end

  defp generate_prompt_description(country_data, category, subcategory, _prompt_number) do
    base_descriptions = %{
      business_intelligence: "Conduct comprehensive business intelligence analysis focusing on",
      legal_intelligence: "Perform detailed legal intelligence investigation targeting",
      property_intelligence: "Execute thorough property intelligence assessment covering",
      media_intelligence: "Analyze media intelligence and reputation factors involving",
      financial_intelligence: "Investigate financial intelligence patterns and risks in",
      technology_intelligence: "Research technology intelligence trends and innovations within",
      government_intelligence: "Monitor government intelligence activities and policy developments in",
      international_intelligence:
        "Assess international intelligence relationships and cross-border activities affecting",
      cyber_intelligence: "Evaluate cyber intelligence threats and digital security landscape of",
      academic_intelligence: "Study academic intelligence networks and research developments in"
    }

    subcategory_focus =
      case subcategory do
        :corporate_registry ->
          "corporate registry data and business entity relationships"

        :financial_analysis ->
          "financial performance metrics and economic indicators"

        :market_intelligence ->
          "market dynamics, competitive positioning, and industry trends"

        :court_proceedings ->
          "judicial proceedings, legal cases, and court decisions"

        :regulatory_matters ->
          "regulatory compliance, policy changes, and administrative actions"

        :real_estate_market ->
          "property markets, real estate transactions, and valuation trends"

        :news_monitoring ->
          "news coverage, media narrative analysis, and information flow"

        :social_media ->
          "social media presence, digital engagement, and online reputation"

        :banking_analysis ->
          "banking sector developments, financial institution activities"

        :tech_trends ->
          "technology adoption patterns, innovation ecosystems, and digital transformation"

        :public_procurement ->
          "government procurement processes, public contract awards"

        :diplomatic_relations ->
          "diplomatic activities, international cooperation, and bilateral relations"

        :threat_intelligence ->
          "cybersecurity threats, attack vectors, and digital risk assessment"

        :research_publications ->
          "academic research output, scientific publications, and knowledge production"

        _ ->
          "specialized intelligence analysis and strategic assessment"
      end

    "#{base_descriptions[category]} #{subcategory_focus} within #{country_data.name}'s operational environment. This investigation focuses on systematic data collection, analysis, and intelligence synthesis to provide actionable insights for strategic decision-making."
  end

  defp generate_investigation_objective(country_data, category, subcategory) do
    objectives = %{
      business_intelligence: "Identify key business entities, financial relationships, and market positions",
      legal_intelligence: "Map legal landscape, regulatory compliance status, and litigation risks",
      property_intelligence: "Assess property ownership patterns, market values, and development activities",
      media_intelligence: "Monitor media coverage, reputation trends, and public perception dynamics",
      financial_intelligence: "Detect financial irregularities, assess economic stability, and identify risks",
      technology_intelligence: "Track technology adoption, innovation patterns, and digital capabilities",
      government_intelligence: "Monitor policy developments, regulatory changes, and government activities",
      international_intelligence: "Analyze cross-border relationships, trade patterns, and diplomatic activities",
      cyber_intelligence: "Identify cyber threats, assess digital vulnerabilities, and monitor security incidents",
      academic_intelligence: "Map research networks, track knowledge production, and identify expert communities"
    }

    "#{objectives[category]} within #{country_data.name}, providing comprehensive intelligence assessment with focus on #{format_subcategory_name(subcategory)} to support strategic planning and risk management decisions."
  end

  defp generate_osint_sources(country_data, category, _subcategory) do
    common_sources = [
      "#{country_data.name} government official websites and databases",
      "#{country_data.name} regulatory authority publications",
      "Local #{country_data.language} language media outlets",
      "#{country_data.name} professional and industry associations",
      "European Union institutional databases",
      "International organization reports on #{country_data.name}"
    ]

    category_sources =
      case category do
        :business_intelligence ->
          [
            "#{country_data.name} company registry and commercial databases",
            "Financial reporting platforms and business directories",
            "Industry analysis reports and market research publications",
            "Trade association databases and membership directories"
          ]

        :legal_intelligence ->
          [
            "#{country_data.name} court system databases and legal registries",
            "Legal publication platforms and case law databases",
            "Regulatory compliance monitoring services",
            "Professional legal association resources"
          ]

        :property_intelligence ->
          [
            "#{country_data.name} cadastral and land registry systems",
            "Real estate transaction databases and property portals",
            "Construction permit databases and planning authorities",
            "Property valuation services and market analysis platforms"
          ]

        _ ->
          [
            "Specialized #{category} databases and information systems",
            "Professional networks and expert communities",
            "Industry-specific publications and research platforms",
            "International #{category} monitoring services"
          ]
      end

    (common_sources ++ category_sources)
    |> Enum.take(8)
    |> Enum.with_index(1)
    |> Enum.map_join("\n", fn {source, index} -> "#{index}. #{source}" end)
  end

  defp generate_analysis_framework(category, subcategory) do
    "Systematic #{@categories[category].name} analysis framework focusing on #{format_subcategory_name(subcategory)} utilizing:\n\n1. **Data Collection Phase**: Comprehensive source identification and information gathering\n2. **Verification Phase**: Multi-source cross-verification and data validation\n3. **Analysis Phase**: Pattern recognition, trend analysis, and intelligence synthesis\n4. **Assessment Phase**: Risk evaluation, impact analysis, and strategic implications\n5. **Reporting Phase**: Intelligence product creation and stakeholder communication\n\nEach phase includes quality checkpoints, verification protocols, and continuous feedback loops to ensure accuracy and relevance of intelligence outputs."
  end

  defp generate_expected_deliverables(category, subcategory) do
    base_deliverables = [
      "Comprehensive intelligence report with executive summary",
      "Visual data analysis including charts, graphs, and relationship maps",
      "Risk assessment matrix with probability and impact scoring",
      "Actionable recommendations with implementation timeline",
      "Source verification documentation and confidence ratings"
    ]

    category_specific =
      case category do
        :business_intelligence ->
          [
            "Corporate structure analysis and ownership mapping",
            "Financial performance assessment and trend analysis"
          ]

        :legal_intelligence ->
          [
            "Legal risk assessment and compliance status report",
            "Regulatory landscape analysis and impact evaluation"
          ]

        :property_intelligence ->
          [
            "Property portfolio analysis and market valuation",
            "Development pipeline assessment and zoning analysis"
          ]

        _ ->
          [
            "#{@categories[category].name} specific analysis and insights",
            "Strategic implications assessment for #{format_subcategory_name(subcategory)}"
          ]
      end

    (base_deliverables ++ category_specific)
    |> Enum.with_index(1)
    |> Enum.map_join("\n", fn {deliverable, index} -> "#{index}. #{deliverable}" end)
  end

  defp generate_quality_criteria(category) do
    "- **Accuracy**: 95%+ verification rate through multiple independent sources\n- **Completeness**: Comprehensive coverage of all relevant #{@categories[category].name} aspects\n- **Timeliness**: Information currency within 30 days of collection\n- **Relevance**: Direct alignment with investigation objectives and stakeholder needs\n- **Reliability**: Source credibility assessment and confidence rating documentation\n- **Objectivity**: Unbiased analysis with clear distinction between facts and assessments"
  end

  defp generate_country_context(country_data, category, _subcategory) do
    "This investigation operates within #{country_data.name}'s specific regulatory, cultural, and operational environment. Key contextual factors include:\n\n- **Language**: Analysis conducted in #{country_data.language} with English translation\n- **Legal Framework**: #{country_data.name} national legislation and EU regulatory compliance\n- **Cultural Considerations**: Local business practices and communication norms\n- **Data Protection**: GDPR compliance and national privacy regulations\n- **Source Accessibility**: #{country_data.name} public information access protocols\n- **Verification Standards**: #{country_data.name} official source validation requirements\n\nAll #{@categories[category].name} activities must align with #{country_data.name} legal requirements and cultural sensitivity standards."
  end

  defp generate_risk_considerations(category, _subcategory) do
    "- **Legal Risk**: Compliance with #{@categories[category].name} regulations and privacy laws\n- **Operational Risk**: Information accuracy and source reliability challenges\n- **Reputational Risk**: Ethical intelligence gathering and professional standards\n- **Security Risk**: Data protection and secure information handling protocols\n- **Quality Risk**: Information verification and analysis accuracy standards\n- **Timeline Risk**: Source availability and information access timing constraints"
  end

  defp generate_automation_potential(category, _subcategory) do
    automation_levels = %{
      business_intelligence: "High - Financial data analysis, registry monitoring, automated reporting",
      legal_intelligence: "Medium - Case law analysis, regulatory monitoring, alert systems",
      property_intelligence: "High - Property database monitoring, valuation tracking, transaction analysis",
      media_intelligence: "Very High - News monitoring, sentiment analysis, social media tracking",
      financial_intelligence: "High - Transaction monitoring, pattern recognition, risk scoring",
      technology_intelligence: "High - Patent tracking, technology monitoring, innovation analysis",
      government_intelligence: "Medium - Policy monitoring, procurement tracking, regulatory alerts",
      international_intelligence: "Medium - Trade monitoring, diplomatic activity tracking",
      cyber_intelligence: "Very High - Threat monitoring, vulnerability scanning, attack detection",
      academic_intelligence: "High - Publication tracking, citation analysis, collaboration mapping"
    }

    level = automation_levels[category]

    "**Automation Level**: #{level}\n\n**Automated Components**:\n- Data collection from structured sources\n- Pattern recognition and trend analysis\n- Alert generation for significant changes\n- Basic report template population\n- Quality control and verification checks\n\n**Manual Components**:\n- Expert analysis and interpretation\n- Strategic assessment and recommendations\n- Cultural context and nuance evaluation\n- Stakeholder communication and briefings"
  end

  defp generate_success_metrics(_category, subcategory) do
    "1. **Intelligence Accuracy**: >95% verified information through independent sources\n2. **Completeness Score**: 100% coverage of defined #{format_subcategory_name(subcategory)} scope\n3. **Timeliness**: Delivery within agreed timeframe with real-time updates\n4. **Stakeholder Satisfaction**: >90% approval rating from intelligence consumers\n5. **Actionability**: >80% of recommendations implemented by decision makers\n6. **Source Diversity**: Minimum 5 independent source categories utilized\n7. **Quality Rating**: Peer review score >4.5/5.0 for analysis depth and insights\n8. **Risk Mitigation**: Identified risks addressed within 30 days of reporting"
  end

  defp generate_prompt_content(data) do
    @prompt_template
    |> String.replace("{{ prompt_title }}", data.prompt_title)
    |> String.replace("{{ country_name }}", data.country_name)
    |> String.replace("{{ country_flag }}", data.country_flag)
    |> String.replace("{{ category_name }}", data.category_name)
    |> String.replace("{{ subcategory_name }}", data.subcategory_name)
    |> String.replace("{{ prompt_id }}", data.prompt_id)
    |> String.replace("{{ language }}", data.language)
    |> String.replace("{{ prompt_description }}", data.prompt_description)
    |> String.replace("{{ investigation_objective }}", data.investigation_objective)
    |> String.replace("{{ osint_sources }}", data.osint_sources)
    |> String.replace("{{ analysis_framework }}", data.analysis_framework)
    |> String.replace("{{ expected_deliverables }}", data.expected_deliverables)
    |> String.replace("{{ quality_criteria }}", data.quality_criteria)
    |> String.replace("{{ country_context }}", data.country_context)
    |> String.replace("{{ risk_considerations }}", data.risk_considerations)
    |> String.replace("{{ automation_potential }}", data.automation_potential)
    |> String.replace("{{ success_metrics }}", data.success_metrics)
    |> String.replace("{{ creation_date }}", data.creation_date)
    |> String.replace("{{ country_code }}", data.country_code)
    |> String.replace("{{ category }}", Atom.to_string(data.category))
    |> String.replace("{{ subcategory }}", Atom.to_string(data.subcategory))
    |> String.replace(
      "{{ prompt_number }}",
      String.pad_leading(to_string(data.prompt_number), 2, "0")
    )
  end

  defp save_country_prompts(country, prompts) do
    base_dir = ".claude/prompts/european_library"
    country_dir = Path.join(base_dir, country)
    File.mkdir_p!(country_dir)

    # Group prompts by category and subcategory using the tuple structure
    prompts_by_category =
      Enum.group_by(prompts, fn {_prompt_id, _content, category, _subcategory} ->
        Atom.to_string(category)
      end)

    Enum.each(prompts_by_category, fn {category, category_prompts} ->
      category_dir = Path.join(country_dir, category)
      File.mkdir_p!(category_dir)

      prompts_by_subcategory =
        Enum.group_by(category_prompts, fn {_prompt_id, _content, _category, subcategory} ->
          Atom.to_string(subcategory)
        end)

      Enum.each(prompts_by_subcategory, fn {subcategory, subcategory_prompts} ->
        subcategory_dir = Path.join(category_dir, subcategory)
        File.mkdir_p!(subcategory_dir)

        Enum.each(subcategory_prompts, fn {prompt_id, content, _category, _subcategory} ->
          filename = "#{prompt_id}.md"
          filepath = Path.join(subcategory_dir, filename)
          File.write!(filepath, content)
        end)
      end)
    end)
  end

  defp save_category_prompts(_category, prompts) do
    _base_dir = ".claude/prompts/european_library"

    prompts_by_country =
      Enum.group_by(prompts, fn {prompt_id, _content, _category, _subcategory} ->
        parts = String.split(prompt_id, "_")

        if length(parts) >= 1 do
          [country | _rest] = parts
          country
        else
          "unknown"
        end
      end)

    Enum.each(prompts_by_country, fn {country, country_prompts} ->
      save_country_prompts(country, country_prompts)
    end)
  end

  defp format_number(number) do
    number
    |> to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.map_join(",", &Enum.join/1)
    |> String.reverse()
  end
end
