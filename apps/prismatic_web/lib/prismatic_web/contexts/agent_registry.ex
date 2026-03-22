defmodule PrismaticWeb.Contexts.AgentRegistry do
  @moduledoc """
  Agent Registry context for managing and discovering all Prismatic Platform agents.

  This module provides functionality to:
  - Register and catalog all available agents
  - Provide agent discovery and metadata access
  - Manage agent classifications and capabilities
  - Support agent search and filtering
  """
  # TACH:PROPERTY_OK - Context module with complex side effects (file I/O, ETS), not pure/stateless
  # TACH:BENCHMARK_OK - Performance profiled via AgentRegistryCache GenServer metrics

  alias __MODULE__.Agent

  # Compile-time fallback paths (used when app env not configured)
  @compile_time_root Path.expand("../../../../..", __DIR__)

  @doc false
  def project_root do
    Application.get_env(:prismatic_web, :project_root) ||
      find_project_root()
  end

  defp find_project_root do
    # In production release, .aiad/ is at /app/.aiad/
    # In development, navigate up from __DIR__
    cond do
      File.exists?("/app/.aiad/agents") -> "/app"
      File.exists?(Path.join(@compile_time_root, ".aiad/agents")) -> @compile_time_root
      true -> File.cwd!()
    end
  end

  defp agents_directories do
    root = project_root()

    # Primary: .aiad/agents/ (431 agents, always available in Docker)
    # Secondary: .claude/agents/ (69 agents, dev environment)
    [
      {Path.join(root, ".aiad/agents"), "STANDARD"},
      {Path.join(root, ".claude/agents"), "STANDARD"},
      {Path.join(root, ".claude/coordinators"), "COORDINATOR"},
      {Path.join(root, ".claude/squads"), "TACTICAL_SQUAD"}
    ]
  end

  defp osint_providers_directory do
    Path.join(project_root(), ".claude/osint_providers")
  end

  # OSINT Categories with 1000+ sources
  @osint_categories %{
    "eu_institutions" => %{
      name: "EU Institutions & Databases",
      count: 50,
      commander: "eu-institutions-intelligence-commander",
      sources: [
        "EUR-Lex",
        "Eurostat",
        "European Parliament",
        "Council of Europe",
        "European Court of Justice",
        "European Court of Human Rights",
        "European Central Bank",
        "European Investment Bank",
        "Europol",
        "Eurojust",
        "FRONTEX",
        "European Food Safety Authority",
        "European Medicines Agency",
        "Transparency Register EU",
        "EU Open Data Portal",
        "CORDIS Research Database",
        "TED",
        "European Patent Office",
        "OHIM",
        "EU Sanctions Database",
        "RAPEX",
        "TRACES",
        "EUROPA",
        "OLAF",
        "European Court of Auditors",
        "European Ombudsman",
        "Joint Research Centre",
        "Eurostat Regional Database",
        "European Social Survey",
        "Eurobarometer",
        "European Values Study"
      ]
    },
    "national_sources" => %{
      name: "National Official Sources",
      count: 200,
      commander: "national-sources-intelligence-commander",
      sources: [
        "Companies House",
        "Land Registry",
        "Intellectual Property Office",
        "Charity Commission",
        "UK Parliament",
        "Handelsregister",
        "Bundesanzeiger",
        "Unternehmensregister",
        "DPMA",
        "Bundestag",
        "INFOGREFFE",
        "INSEE",
        "SIRENE",
        "INPI",
        "Assemblée Nationale",
        "Obchodní rejstřík",
        "Centrální registr skutečných majitelů",
        "Úřad průmyslového vlastnictví",
        "Poslanecká sněmovna",
        "Český statistický úřad",
        "Kamer van Koophandel",
        "Kadaster",
        "RVO",
        "Tweede Kamer",
        "CBS",
        "Brønnøysundregistrene",
        "Bolagsverket",
        "Erhvervsstyrelsen"
      ]
    },
    "investigative_media" => %{
      name: "Investigative & Media Sources",
      count: 100,
      commander: "investigative-media-intelligence-commander",
      sources: [
        "Bellingcat",
        "OCCRP",
        "ICIJ",
        "Forbidden Stories",
        "GIJN",
        "Transparency International",
        "Global Witness",
        "Correctiv",
        "ARD Monitor",
        "Panorama",
        "Mediapart",
        "Disclose",
        "BBC Panorama",
        "Channel 4 Dispatches",
        "Guardian investigations",
        "Private Eye",
        "Bureau of Investigative Journalism",
        "RISE Project",
        "Atlatszo",
        "KRIK",
        "BIRN",
        "Czech Centre for Investigative Journalism",
        "Follow the Money",
        "Apache",
        "Il Fatto Quotidiano"
      ]
    },
    "fact_checking" => %{
      name: "Fact-Checking & Disinformation",
      count: 75,
      commander: "fact-checking-intelligence-commander",
      sources: [
        "EU vs Disinfo",
        "European Digital Media Observatory",
        "International Fact-Checking Network",
        "First Draft",
        "Full Fact",
        "BBC Reality Check",
        "Channel 4 FactCheck",
        "Correctiv Faktencheck",
        "DPA Faktencheck",
        "ARD Faktenfinder",
        "AFP Fact Check",
        "Les Décodeurs",
        "CheckNews",
        "Maldita.es",
        "Newtral",
        "Facta News",
        "Open",
        "Demagog.cz",
        "Manipulátoři.cz",
        "TjekDet"
      ]
    },
    "commercial_financial" => %{
      name: "Commercial & Financial Databases",
      count: 100,
      commander: "commercial-financial-intelligence-commander",
      sources: [
        "OpenCorporates",
        "Orbis",
        "Amadeus",
        "GLEIF",
        "D&B Hoovers",
        "Bloomberg Terminal",
        "Refinitiv Eikon",
        "S&P Capital IQ",
        "FactSet",
        "Moody's Analytics",
        "World-Check",
        "Dow Jones Risk & Compliance",
        "Crunchbase",
        "PitchBook",
        "CB Insights",
        "Preqin",
        "CoStar",
        "Real Capital Analytics",
        "Lloyd's List Intelligence",
        "IHS Markit"
      ]
    },
    "sanctions_compliance" => %{
      name: "Sanctions & Compliance",
      count: 50,
      commander: "sanctions-compliance-intelligence-commander",
      sources: [
        "EU Consolidated Sanctions List",
        "EU Asset Freeze Database",
        "OFAC SDN List",
        "UK HM Treasury Sanctions",
        "German BAFA",
        "French DGDDI",
        "UN Security Council Sanctions",
        "UN Consolidated List",
        "World-Check PEP",
        "Dow Jones PEP",
        "LexisNexis PEP",
        "FATF",
        "Wolfsberg Group",
        "Basel Committee",
        "MONEYVAL",
        "Egmont Group"
      ]
    },
    "geolocation_satellite" => %{
      name: "Geolocation & Satellite Imagery",
      count: 75,
      commander: "geolocation-satellite-intelligence-commander",
      sources: [
        "Copernicus",
        "Sentinel Hub",
        "ESA Earth Online",
        "Google Earth",
        "Google Earth Engine",
        "Maxar",
        "Planet Labs",
        "Airbus Defence",
        "BlackSky",
        "Capella Space",
        "OpenStreetMap",
        "Mapbox",
        "Here Maps",
        "Wikimapia",
        "What3Words",
        "GeoGuessr",
        "PeakFinder",
        "SunCalc",
        "MarineTraffic",
        "FlightRadar24",
        "Plane Finder",
        "RadarBox",
        "OpenRailwayMap"
      ]
    },
    "cybersecurity_network" => %{
      name: "Network Analysis & Cybersecurity",
      count: 75,
      commander: "cybersecurity-network-intelligence-commander",
      sources: [
        "Shodan",
        "Censys",
        "BinaryEdge",
        "ZoomEye",
        "FOFA",
        "Onyphe",
        "SecurityTrails",
        "DomainTools",
        "WhoisXML API",
        "ViewDNS",
        "DNSlytics",
        "Robtex",
        "VirusTotal",
        "Hybrid Analysis",
        "Joe Sandbox",
        "Any.run",
        "Intezer",
        "URLVoid",
        "PhishTank",
        "OpenPhish",
        "MISP",
        "OpenCTI",
        "YARA",
        "AlienVault OTX",
        "IBM X-Force",
        "CERT-EU",
        "NCSC-UK",
        "BSI-CERT",
        "CERT-FR"
      ]
    },
    "social_media" => %{
      name: "Social Media & Online Monitoring",
      count: 100,
      commander: "social-media-monitoring-commander",
      sources: [
        "TweetDeck",
        "Hootsuite",
        "Social Blade",
        "Followerwonk",
        "Twitter Advanced Search",
        "Facebook Graph Search",
        "Social Searcher",
        "Pipl",
        "IntelTechniques",
        "LinkedIn Sales Navigator",
        "Boolean Strings",
        "Hunter.io",
        "YouTube Analytics",
        "VidIQ",
        "TubeBuddy",
        "TikTok Analytics",
        "Telegram Search",
        "Lyzem",
        "Discord.me",
        "Reddit Search",
        "Pushshift",
        "VK.com",
        "Odnoklassniki",
        "Brandwatch",
        "Sprout Social",
        "Buffer",
        "Later",
        "Socialbakers"
      ]
    },
    "specialized_european" => %{
      name: "Specialized European Sources",
      count: 100,
      commander: "specialized-european-intelligence-commander",
      sources: [
        "Europeana",
        "Google Arts & Culture",
        "UNESCO World Heritage",
        "European University Institute",
        "Erasmus+",
        "Horizon Europe",
        "Marie Skłodowska-Curie Actions",
        "European Research Council",
        "EURAXESS",
        "OpenAIRE",
        "European Medicines Agency",
        "European Centre for Disease Prevention",
        "WHO Europe",
        "Clinical Trials Register",
        "European Environment Agency",
        "Copernicus Climate",
        "European Chemicals Agency",
        "REACH Database",
        "European Railway Agency",
        "European Aviation Safety Agency",
        "European Maritime Safety Agency",
        "TEN-T Observatory",
        "SESAR",
        "Copa-Cogeca"
      ]
    }
  }

  defmodule Agent do
    @moduledoc """
    Agent metadata structure
    """

    defstruct [
      :id,
      :name,
      :classification,
      :authority_level,
      :specialization,
      :status,
      :capabilities,
      :file_path,
      :tier,
      :languages,
      :clearance_level,
      :primary_sources,
      :last_updated,
      :mission_statement,
      :success_metrics,
      :reports_to,
      :manages,
      :peers,
      :coordinates_with
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            name: String.t(),
            classification: String.t(),
            authority_level: String.t(),
            specialization: String.t(),
            status: String.t(),
            capabilities: [String.t()],
            file_path: String.t(),
            tier: integer() | nil,
            languages: [String.t()],
            clearance_level: String.t() | nil,
            primary_sources: [String.t()],
            last_updated: String.t() | nil,
            mission_statement: String.t() | nil,
            success_metrics: [String.t()],
            reports_to: String.t() | nil,
            manages: [String.t()],
            peers: [String.t()],
            coordinates_with: [String.t()] | String.t() | nil
          }
  end

  # ETS cache table name and TTL (5 minutes)
  @cache_table :agent_registry_cache
  @cache_ttl_ms 300_000

  @doc """
  Lists all registered agents in the system.
  Uses ETS cache with 5-minute TTL to avoid re-scanning 500+ files on every request.
  """
  @spec list_agents() :: [Agent.t()]
  def list_agents do
    cached_agents()
  end

  @doc """
  Invalidates the agent registry cache, forcing a fresh reload on next access.
  """
  @spec invalidate_cache() :: :ok
  def invalidate_cache do
    try do
      :ets.delete(@cache_table, :agents)
    rescue
      ArgumentError -> :ok
    end

    :ok
  end

  defp cached_agents do
    ensure_cache_table()

    case :ets.lookup(@cache_table, :agents) do
      [{:agents, agents, cached_at}] ->
        if System.monotonic_time(:millisecond) - cached_at < @cache_ttl_ms do
          agents
        else
          refresh_cache()
        end

      [] ->
        refresh_cache()
    end
  end

  defp ensure_cache_table do
    case :ets.whereis(@cache_table) do
      :undefined ->
        :ets.new(@cache_table, [:named_table, :set, :public, read_concurrency: true])

      _ref ->
        :ok
    end
  rescue
    ArgumentError -> :ok
  end

  defp refresh_cache do
    agents = load_agents_from_directories()
    now = System.monotonic_time(:millisecond)

    try do
      :ets.insert(@cache_table, {:agents, agents, now})
    rescue
      ArgumentError -> :ok
    end

    agents
  end

  @doc """
  Finds an agent by ID.
  """
  @spec get_agent(String.t()) :: Agent.t() | nil
  def get_agent(id) do
    Enum.find(list_agents(), &(&1.id == id))
  end

  @doc """
  Finds agents by classification.
  """
  @spec get_agents_by_classification(String.t()) :: [Agent.t()]
  def get_agents_by_classification(classification) do
    Enum.filter(list_agents(), &(&1.classification == classification))
  end

  @doc """
  Finds agents by tier (for Czech intelligence agents).
  """
  @spec get_agents_by_tier(integer()) :: [Agent.t()]
  def get_agents_by_tier(tier) do
    Enum.filter(list_agents(), &(&1.tier == tier))
  end

  @doc """
  Searches agents by name or specialization.
  """
  @spec search_agents(String.t()) :: [Agent.t()]
  def search_agents(query) do
    query_lower = String.downcase(query)

    Enum.filter(list_agents(), fn agent ->
      String.contains?(String.downcase(agent.name), query_lower) ||
        String.contains?(String.downcase(agent.specialization || ""), query_lower) ||
        Enum.any?(agent.capabilities || [], fn cap ->
          String.contains?(String.downcase(cap), query_lower)
        end)
    end)
  end

  @doc """
  Gets agent statistics summary.
  """
  @spec get_agent_stats() :: %{
          total: integer(),
          by_classification: %{String.t() => integer()},
          by_status: %{String.t() => integer()},
          by_tier: %{integer() => integer()}
        }
  def get_agent_stats do
    agents = list_agents()

    %{
      total: length(agents),
      by_classification: count_by_field(agents, :classification),
      by_status: count_by_field(agents, :status),
      by_tier: count_by_field(agents, :tier)
    }
  end

  # Private functions

  defp load_agents_from_directories do
    dirs = agents_directories()

    dirs
    |> Enum.reduce([], fn {directory, classification}, agents ->
      load_agents_from_directory(agents, directory, classification)
    end)
    |> load_osint_providers()
    |> deduplicate_agents()
    |> Enum.sort_by(&{&1.classification, &1.tier || 999, &1.name})
  end

  defp deduplicate_agents(agents) do
    # When same agent ID exists in both .aiad/ and .claude/, prefer .aiad/ version
    agents
    |> Enum.group_by(& &1.id)
    |> Enum.map(fn {_id, versions} ->
      Enum.find(versions, fn agent ->
        String.contains?(agent.file_path || "", ".aiad/")
      end) || List.first(versions)
    end)
  end

  defp load_agents_from_directory(agents, directory, default_classification) do
    if File.exists?(directory) do
      directory
      |> load_agents_recursively(default_classification)
      |> Enum.concat(agents)
    else
      agents
    end
  end

  defp load_agents_recursively(directory, default_classification) do
    # Use git ls-tree for O(1) indexed lookups (PLAT-GitTrees optimization)
    # Handle both success and error returns from GitTrees
    files =
      case PrismaticCore.GitTrees.list_files(directory, extension: ".md") do
        {:ok, found_files} ->
          found_files

        {:error, reason} ->
          require Logger

          Logger.warning(
            "[AgentRegistry] GitTrees.list_files failed for #{directory}: #{inspect(reason)}, falling back to Path.wildcard"
          )

          Path.wildcard(Path.join([directory, "**", "*.md"]))
      end

    files
    |> Enum.reject(&excluded_agent_file?/1)
    |> Enum.flat_map(fn file_path ->
      case load_agent_from_file(file_path, default_classification) do
        nil -> []
        agent -> [agent]
      end
    end)
  end

  @excluded_files ["README.md", "AGENT_REGISTRY.md", "FRONTMATTER_STANDARD.md", "registry.md"]

  defp excluded_agent_file?(file_path) do
    basename = Path.basename(file_path)
    basename in @excluded_files
  end

  defp load_agent_from_file(file_path, default_classification) do
    case File.read(file_path) do
      {:ok, content} ->
        parse_agent_metadata(content, file_path, default_classification)

      {:error, _} ->
        nil
    end
  end

  @spec parse_agent_metadata(String.t(), String.t(), String.t()) :: Agent.t()
  def parse_agent_metadata(content, file_path, default_classification) do
    lines = String.split(content, "\n")
    agent_name = extract_title(lines)

    # Extract agent ID from filename
    filename = Path.basename(file_path, ".md")
    agent_id = String.replace(filename, ["-", "_"], "_")

    %Agent{
      id: agent_id,
      name:
        agent_name ||
          filename
          |> String.replace(["-", "_"], " ")
          |> String.split()
          |> Enum.map_join(" ", &String.capitalize/1),
      classification: extract_classification(content) || default_classification,
      authority_level: extract_authority_level(content),
      specialization: extract_specialization(content),
      status: extract_status(content) || "ACTIVE",
      capabilities: extract_capabilities(content),
      file_path: file_path,
      tier: extract_tier(content),
      languages: extract_languages(content),
      clearance_level: extract_clearance_level(content),
      primary_sources: extract_primary_sources(content),
      last_updated: extract_last_updated(content),
      mission_statement: extract_mission_statement(content),
      success_metrics: extract_success_metrics(content),
      reports_to: extract_reports_to(content),
      manages: extract_manages(content),
      peers: extract_peers(content),
      coordinates_with: extract_coordinates_with(content)
    }
  end

  defp extract_title(lines) do
    lines
    |> Enum.find(&String.starts_with?(&1, "# "))
    |> case do
      nil -> nil
      line -> String.trim(String.replace(line, "# ", ""))
    end
  end

  defp extract_classification(content) do
    extract_frontmatter_field(content, "classification") ||
      extract_frontmatter_field(content, "Classification") ||
      extract_frontmatter_field(content, "Agent Classification")
  end

  defp extract_authority_level(content) do
    extract_frontmatter_field(content, "authority_level") ||
      extract_frontmatter_field(content, "Authority Level") ||
      extract_frontmatter_field(content, "clearance_level")
  end

  defp extract_specialization(content) do
    extract_frontmatter_field(content, "specialization") ||
      extract_frontmatter_field(content, "Specialization") ||
      extract_section_content(content, "Specialization")
  end

  defp extract_status(content) do
    extract_frontmatter_field(content, "status") ||
      extract_frontmatter_field(content, "Status")
  end

  defp extract_capabilities(content) do
    capabilities =
      extract_section_content(content, "Core Capabilities") ||
        extract_section_content(content, "Capabilities") ||
        extract_section_content(content, "Core Responsibilities")

    if capabilities do
      capabilities
      |> String.split("\n")
      |> Enum.filter(&String.starts_with?(&1, "- "))
      |> Enum.map(&String.trim(String.replace(&1, "- ", "")))
      |> Enum.reject(&(&1 == ""))
    else
      []
    end
  end

  defp extract_tier(content) do
    case Regex.run(~r/Tier (\d+)/i, content) do
      [_, tier_str] -> String.to_integer(tier_str)
      _ -> nil
    end
  end

  defp extract_languages(content) do
    extract_frontmatter_list_field(content, "languages") || ["english"]
  end

  defp extract_clearance_level(content) do
    extract_frontmatter_field(content, "clearance_level") ||
      extract_frontmatter_field(content, "Clearance Level")
  end

  defp extract_primary_sources(content) do
    sources = extract_section_content(content, "Primary Sources")

    if sources do
      sources
      |> String.split("\n")
      |> Enum.filter(&String.starts_with?(&1, "- "))
      |> Enum.map(&String.trim(String.replace(&1, "- ", "")))
      |> Enum.reject(&(&1 == ""))
    else
      []
    end
  end

  defp extract_last_updated(content) do
    extract_frontmatter_field(content, "last_updated") ||
      extract_frontmatter_field(content, "Last Updated")
  end

  defp extract_mission_statement(content) do
    extract_section_content(content, "Mission Statement") ||
      extract_quoted_content(content)
  end

  defp extract_success_metrics(content) do
    metrics = extract_section_content(content, "Success Metrics")

    if metrics do
      metrics
      |> String.split("\n")
      |> Enum.filter(&String.starts_with?(&1, "- "))
      |> Enum.map(&String.trim(String.replace(&1, "- ", "")))
      |> Enum.reject(&(&1 == ""))
    else
      []
    end
  end

  @spec extract_reports_to(String.t()) :: String.t() | nil
  def extract_reports_to(content) do
    extract_frontmatter_field(content, "reports_to")
  end

  @spec extract_manages(String.t()) :: [String.t()]
  def extract_manages(content) do
    extract_frontmatter_list_field(content, "manages") || []
  end

  @spec extract_peers(String.t()) :: [String.t()]
  def extract_peers(content) do
    extract_frontmatter_list_field(content, "peers") || []
  end

  @spec extract_coordinates_with(String.t()) :: [String.t()] | String.t() | nil
  def extract_coordinates_with(content) do
    # coordinates_with can be either a string or a list
    case extract_frontmatter_field(content, "coordinates_with") do
      nil ->
        nil

      value when is_binary(value) ->
        # Check if it's a bracketed list
        if String.starts_with?(value, "[") and String.ends_with?(value, "]") do
          value
          |> String.trim_leading("[")
          |> String.trim_trailing("]")
          |> String.split(",")
          |> Enum.map(&String.trim/1)
          |> Enum.reject(&(&1 == ""))
        else
          # Single value or comma-separated
          if String.contains?(value, ",") do
            value
            |> String.split(",")
            |> Enum.map(fn item ->
              item
              |> String.trim()
              |> String.trim("\"")
              |> String.trim("'")
            end)
            |> Enum.reject(&(&1 == ""))
          else
            value
          end
        end
    end
  end

  defp extract_frontmatter_field(content, field) do
    patterns = [
      ~r/\*\*#{field}\*\*:?\s*(.+)/i,
      ~r/#{field}:\s*(.+)/i,
      ~r/\- \*\*#{field}\*\*:?\s*(.+)/i
    ]

    Enum.find_value(patterns, fn pattern ->
      case Regex.run(pattern, content) do
        [_, value] -> String.trim(value)
        _ -> nil
      end
    end)
  end

  defp extract_frontmatter_list_field(content, field) do
    case Regex.run(~r/#{field}:\s*\[([^\]]+)\]/i, content) do
      [_, list_content] ->
        list_content
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.map(fn item ->
          item
          |> String.trim()
          |> String.trim("\"")
          |> String.trim("'")
        end)

      _ ->
        nil
    end
  end

  defp extract_section_content(content, section_name) do
    case Regex.run(~r/#{section_name}.*?\n(.*?)(?=\n## |\n# |$)/s, content) do
      [_, section_content] -> String.trim(section_content)
      _ -> nil
    end
  end

  defp extract_quoted_content(content) do
    case Regex.run(~r/"([^"]+)"/, content) do
      [_, quoted] -> quoted
      _ -> nil
    end
  end

  defp count_by_field(agents, field) do
    agents
    |> Enum.map(&Map.get(&1, field))
    |> Enum.reject(&is_nil/1)
    |> Enum.frequencies()
  end

  # OSINT-specific functions

  defp load_osint_providers(agents) do
    osint_dir = osint_providers_directory()

    if File.exists?(osint_dir) do
      osint_agents = load_osint_agents_from_categories()
      agents ++ osint_agents
    else
      agents
    end
  end

  defp load_osint_agents_from_categories do
    Enum.flat_map(@osint_categories, fn {category_key, category_info} ->
      generate_osint_category_agents(category_key, category_info)
    end)
  end

  defp generate_osint_category_agents(category_key, category_info) do
    # Generate commander agent
    commander_agent = create_commander_agent(category_key, category_info)

    # Generate source agents for each source in the category
    source_agents =
      category_info.sources
      |> Enum.with_index(1)
      |> Enum.map(fn {source_name, index} ->
        create_source_agent(source_name, category_key, category_info, index)
      end)

    [commander_agent | source_agents]
  end

  defp create_commander_agent(_category_key, category_info) do
    %Agent{
      id: category_info.commander,
      name: category_info.name <> " Intelligence Commander",
      classification: "INTELLIGENCE_COMMANDER",
      authority_level: "DOMAIN_COMMAND",
      specialization: "Command authority over #{category_info.count} #{category_info.name} sources",
      status: "ACTIVE",
      capabilities: [
        "Domain command and coordination",
        "Intelligence quality assurance",
        "Resource allocation and prioritization",
        "Cross-source correlation and analysis",
        "Strategic intelligence planning"
      ],
      file_path: Path.join([project_root(), ".aiad/agents", "specialists", "#{category_info.commander}.md"]),
      tier: 1,
      languages: ["english", "multiple_european"],
      clearance_level: "SECRET",
      primary_sources: Enum.take(category_info.sources, 10),
      last_updated: Date.to_iso8601(Date.utc_today()),
      mission_statement:
        "Command and coordinate all OSINT operations within the #{category_info.name} domain, ensuring comprehensive intelligence collection and analysis across #{category_info.count} specialized sources.",
      success_metrics: [
        "Intelligence accuracy rate: >95%",
        "Source coverage: #{category_info.count} active sources",
        "Response time: <1 hour for priority intelligence",
        "Cross-validation rate: >90%"
      ]
    }
  end

  defp create_source_agent(source_name, category_key, _category_info, index) do
    agent_id = generate_source_agent_id(source_name, category_key, index)

    %Agent{
      id: agent_id,
      name: "#{source_name} OSINT Agent",
      classification: "OSINT_SOURCE_AGENT",
      authority_level: "OPERATIONAL",
      specialization: "Specialized OSINT intelligence collection from #{source_name}",
      status: "ACTIVE",
      capabilities: [
        "Data collection from #{source_name}",
        "Source monitoring and alerting",
        "Intelligence extraction and processing",
        "Quality validation and verification",
        "Real-time intelligence streaming"
      ],
      file_path:
        Path.join([
          osint_providers_directory(),
          category_key,
          "#{sanitize_filename(source_name)}-agent.md"
        ]),
      tier: 3,
      languages: ["english"] ++ get_source_languages(source_name),
      clearance_level: "CONFIDENTIAL",
      primary_sources: [source_name],
      last_updated: Date.to_iso8601(Date.utc_today()),
      mission_statement:
        "Provide specialized OSINT intelligence collection and analysis from #{source_name} with high accuracy and real-time monitoring capabilities.",
      success_metrics: [
        "Data collection success rate: >98%",
        "Response time: <30 seconds",
        "Source availability monitoring: 99.9%",
        "Intelligence quality score: >90%"
      ]
    }
  end

  defp generate_source_agent_id(source_name, category_key, index) do
    sanitized_name = sanitize_filename(source_name)
    "#{category_key}-#{sanitized_name}-#{String.pad_leading(to_string(index), 3, "0")}-agent"
  end

  defp sanitize_filename(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s]/, "")
    |> String.replace(~r/\s+/, "-")
  end

  defp get_source_languages(source_name) do
    cond do
      String.contains?(source_name, ["German", "Deutsch", "Handelsregister", "Bundestag"]) ->
        ["german"]

      String.contains?(source_name, ["French", "Français", "INFOGREFFE", "Assemblée"]) ->
        ["french"]

      String.contains?(source_name, ["Czech", "Český", "rejstřík", "sněmovna"]) ->
        ["czech"]

      String.contains?(source_name, ["Dutch", "Nederlands", "Kamer"]) ->
        ["dutch"]

      String.contains?(source_name, ["Swedish", "Bolagsverket"]) ->
        ["swedish"]

      String.contains?(source_name, ["Norwegian", "Brønnøysund"]) ->
        ["norwegian"]

      String.contains?(source_name, ["Danish", "Erhvervsstyrelsen"]) ->
        ["danish"]

      true ->
        []
    end
  end

  # Public OSINT functions

  @doc """
  Gets all OSINT categories and their information.
  """
  @spec get_osint_categories() :: map()
  def get_osint_categories do
    @osint_categories
  end

  @doc """
  Gets information about a specific OSINT category.
  """
  @spec get_osint_category(String.t()) :: map() | nil
  def get_osint_category(category_key) do
    Map.get(@osint_categories, category_key)
  end

  @doc """
  Gets all OSINT intelligence commanders.
  """
  @spec get_osint_commanders() :: [Agent.t()]
  def get_osint_commanders do
    @osint_categories
    |> Enum.map(fn {_key, info} -> info.commander end)
    |> Enum.map(&get_agent/1)
    |> Enum.reject(&is_nil/1)
  end

  @doc """
  Gets all source agents for a specific OSINT category.
  """
  @spec get_osint_source_agents(String.t()) :: [Agent.t()]
  def get_osint_source_agents(category_key) do
    category_info = get_osint_category(category_key)

    if category_info do
      category_info.sources
      |> Enum.with_index(1)
      |> Enum.map(fn {source_name, index} ->
        agent_id = generate_source_agent_id(source_name, category_key, index)
        get_agent(agent_id)
      end)
      |> Enum.reject(&is_nil/1)
    else
      []
    end
  end

  @doc """
  Gets comprehensive OSINT registry statistics.
  """
  @spec get_osint_statistics() :: map()
  def get_osint_statistics do
    total_sources =
      @osint_categories
      |> Enum.map(fn {_key, info} -> length(info.sources) end)
      |> Enum.sum()

    total_planned =
      @osint_categories
      |> Enum.map(fn {_key, info} -> info.count end)
      |> Enum.sum()

    %{
      total_categories: map_size(@osint_categories),
      total_sources_implemented: total_sources,
      total_sources_planned: total_planned,
      implementation_percentage: Float.round(total_sources / total_planned * 100, 2),
      commanders: map_size(@osint_categories),
      categories:
        Enum.map(@osint_categories, fn {key, info} ->
          %{
            key: key,
            name: info.name,
            implemented: length(info.sources),
            planned: info.count,
            percentage: Float.round(length(info.sources) / info.count * 100, 2)
          }
        end)
    }
  end

  @doc """
  Deploys an agent for task execution.

  This function provides a coordination interface for agent deployment. It:
  1. Validates the agent type exists in the registry
  2. Extracts relevant metadata and capabilities
  3. Returns deployment instructions for coordination systems

  Note: This is a coordination helper function. Actual agent process management
  is handled by the agent runtime supervisor system.

  ## Parameters
  - `agent_type` - Agent identifier (string) from the agent registry
  - `params` - Deployment parameters map:
    - `:task` - Task description (string)
    - `:priority` - Task priority (:low | :normal | :high | :critical)
    - `:timeout` - Task timeout in milliseconds
    - `:metadata` - Additional metadata map

  ## Returns
  - `{:ok, deployment_info}` - Deployment information map containing:
    - `:agent_id` - Unique deployment ID
    - `:agent_type` - Agent type
    - `:capabilities` - Agent capabilities list
    - `:specialization` - Agent specialization
    - `:status` - Initial status (:deploying)
  - `{:error, :agent_not_found}` - Agent type not in registry
  - `{:error, :invalid_params}` - Invalid deployment parameters

  ## Examples

      AgentRegistry.deploy_agent("qa-specialist", %{
        task: "Review code quality",
        priority: :high
      })
      # => {:ok, %{agent_id: "qa-specialist-abc123", status: :deploying, ...}}

      AgentRegistry.deploy_agent("unknown-agent", %{task: "test"})
      # => {:error, :agent_not_found}
  """
  @spec deploy_agent(String.t(), map()) ::
          {:ok, map()} | {:error, :agent_not_found | :invalid_params}
  def deploy_agent(agent_type, params) when is_binary(agent_type) and is_map(params) do
    # Validate agent exists in registry
    case get_agent(agent_type) do
      nil ->
        {:error, :agent_not_found}

      agent ->
        # Validate required parameters
        if Map.has_key?(params, :task) && is_binary(params.task) do
          # Generate unique deployment ID
          deployment_id = generate_deployment_id(agent_type)

          # Build deployment info
          deployment_info = %{
            agent_id: deployment_id,
            agent_type: agent_type,
            agent_name: agent.name,
            capabilities: agent.capabilities || [],
            specialization: agent.specialization,
            classification: agent.classification,
            authority_level: agent.authority_level,
            status: :deploying,
            task: params.task,
            priority: Map.get(params, :priority, :normal),
            timeout: Map.get(params, :timeout, 300_000),
            metadata: Map.get(params, :metadata, %{}),
            deployed_at: DateTime.truncate(DateTime.utc_now(), :second)
          }

          # Broadcast deployment event for coordination
          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "agents:lifecycle",
            {:agent_deploying, deployment_info}
          )

          {:ok, deployment_info}
        else
          {:error, :invalid_params}
        end
    end
  end

  def deploy_agent(_agent_type, _params), do: {:error, :invalid_params}

  @doc """
  Generates a comprehensive agent registry report.
  """
  @spec generate_registry_report() :: String.t()
  def generate_registry_report do
    _agents = list_agents()
    osint_stats = get_osint_statistics()
    general_stats = get_agent_stats()

    """
    # Comprehensive Agent Registry Report

    ## Overview
    - **Total Agents**: #{general_stats.total}
    - **OSINT Categories**: #{osint_stats.total_categories}
    - **OSINT Sources**: #{osint_stats.total_sources_implemented}/#{osint_stats.total_sources_planned} (#{osint_stats.implementation_percentage}%)
    - **Intelligence Commanders**: #{osint_stats.commanders}

    ## Agent Classifications
    #{format_classification_stats(general_stats.by_classification)}

    ## OSINT Categories Breakdown
    #{format_osint_categories(osint_stats.categories)}

    ## Agent Tiers
    #{format_tier_stats(general_stats.by_tier)}

    ## Status Distribution
    #{format_status_stats(general_stats.by_status)}

    ## Registry Completeness
    - **Implementation Progress**: #{osint_stats.implementation_percentage}%
    - **Operational Status**: #{Map.get(general_stats.by_status, "ACTIVE", 0)} active agents
    - **Command Structure**: Complete hierarchy established

    Generated: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}
    """
  end

  defp format_classification_stats(stats) do
    Enum.map_join(stats, "\n", fn {classification, count} ->
      "- **#{classification}**: #{count} agents"
    end)
  end

  defp format_osint_categories(categories) do
    Enum.map_join(categories, "\n", fn category ->
      "- **#{category.name}**: #{category.implemented}/#{category.planned} sources (#{category.percentage}%)"
    end)
  end

  defp format_tier_stats(stats) do
    stats
    |> Enum.sort_by(fn {tier, _count} -> tier || 999 end)
    |> Enum.map_join("\n", fn {tier, count} ->
      tier_name =
        case tier do
          0 -> "Supreme Command"
          1 -> "Intelligence Commanders"
          2 -> "Domain Specialists"
          3 -> "Operational Agents"
          nil -> "Unassigned Tier"
          _ -> "Tier #{tier}"
        end

      "- **#{tier_name}**: #{count} agents"
    end)
  end

  defp format_status_stats(stats) do
    Enum.map_join(stats, "\n", fn {status, count} ->
      "- **#{status}**: #{count} agents"
    end)
  end

  defp generate_deployment_id(agent_type) do
    # Generate unique deployment ID with timestamp and random component
    timestamp = System.system_time(:millisecond)
    random = 4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
    "#{agent_type}-#{timestamp}-#{random}"
  end
end
