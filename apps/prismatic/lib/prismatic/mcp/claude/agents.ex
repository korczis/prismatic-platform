defmodule Prismatic.MCP.Claude.Agents do
  @moduledoc """
  MCP tools for .claude/agents registry integration.

  Provides programmatic access to 550+ specialized agents defined in
  `.claude/agents/**/*.md` files. Enables agent discovery, inspection,
  and AI-powered matching for specific tasks.

  ## Agent Classifications

  - `supreme` - Ultimate authority agents (ARCHER Supreme, Supreme Commander)
  - `strategic` - Strategic command level
  - `tactical` - Tactical command level
  - `specialist` - Domain specialists
  - `domain` - Domain-specific agents (Storage, LLM, Web, Analytics)
  - `czech-intel` - Czech intelligence operations

  ## Agent Domains

  - `osint` - Open-source intelligence
  - `llm` - Language model integration
  - `storage` - Storage operations
  - `web` - Web interface
  - `analytics` - Analytics and BI
  - `security` - Security operations

  ## Examples

      iex> Agents.list(%{classification: "specialist", domain: "osint"})
      {:ok, %{
        agents: [
          %{
            id: "osint_intelligence_operative",
            name: "OSINT Intelligence Operative",
            classification: "specialist",
            domain: "osint",
            authority_level: "high",
            capabilities: ["multi-source-correlation", "threat-intelligence"]
          }
        ],
        total: 25
      }}

      iex> Agents.discover(%{
        task_description: "Search Czech business registry for company data",
        max_agents: 5
      })
      {:ok, %{
        agents: [...],
        match_scores: [0.95, 0.89, 0.82, ...],
        reasoning: "..."
      }}
  """

  require Logger

  @agents_path ".claude/agents"
  @cache_ttl :timer.minutes(5)

  # Agent classifications (used for validation)
  # @classifications [
  #   "supreme",
  #   "strategic",
  #   "tactical",
  #   "specialist",
  #   "domain",
  #   "czech-intel"
  # ]

  # Agent domains (used for validation)
  # @domains [
  #   "osint",
  #   "llm",
  #   "storage",
  #   "web",
  #   "analytics",
  #   "security",
  #   "crawler",
  #   "agent-coordination"
  # ]

  @doc """
  List all agents with optional filtering.

  ## Parameters

  - `classification` - Filter by classification (supreme, strategic, tactical, specialist, domain, czech-intel)
  - `domain` - Filter by domain (osint, llm, storage, web, analytics, security)
  - `authority_level` - Filter by authority (supreme, high, medium, standard)
  - `status` - Filter by status (active, idle, standby)
  - `capabilities` - Filter by capabilities (list of capability keywords)
  - `limit` - Maximum results to return (default: 50)

  ## Examples

      iex> list(%{classification: "specialist", domain: "osint"})
      {:ok, %{agents: [...], total: 25}}

      iex> list(%{authority_level: "supreme"})
      {:ok, %{agents: [...], total: 3}}
  """
  @spec list(map()) :: {:ok, map()} | {:error, term()}
  def list(params \\ %{}) do
    agents =
      get_all_agents()
      |> filter_by_classification(Map.get(params, :classification))
      |> filter_by_domain(Map.get(params, :domain))
      |> filter_by_authority(Map.get(params, :authority_level))
      |> filter_by_status(Map.get(params, :status))
      |> filter_by_capabilities(Map.get(params, :capabilities))
      |> limit_results(Map.get(params, :limit, 50))

    {:ok,
     %{
       agents: agents,
       total: length(agents)
     }}
  rescue
    error ->
      Logger.error("Failed to list agents: #{inspect(error)}")
      {:error, :list_failed}
  end

  @doc """
  Get detailed agent specification.

  ## Parameters

  - `agent_id` - Agent identifier (e.g., "osint_intelligence_operative")

  ## Examples

      iex> get("osint_intelligence_operative")
      {:ok, %{
        id: "osint_intelligence_operative",
        name: "OSINT Intelligence Operative",
        classification: "specialist",
        capabilities: [...],
        coordination: %{...},
        usage_examples: [...]
      }}
  """
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(agent_id) do
    case find_agent_file(agent_id) do
      {:ok, file_path} ->
        parse_agent_file(file_path)

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  AI-powered agent discovery for specific tasks.

  Uses semantic matching and capability analysis to find the best
  agents for a given task description.

  ## Parameters

  - `task_description` - Natural language task description (required)
  - `max_agents` - Maximum agents to return (default: 8)
  - `domain_hint` - Optional domain hint to narrow search
  - `min_authority` - Minimum authority level filter

  ## Examples

      iex> discover(%{
        task_description: "Analyze Czech court cases for fraud patterns",
        max_agents: 5
      })
      {:ok, %{
        agents: [
          %{id: "czech_legal_intelligence_operative", match_score: 0.95},
          %{id: "municipal_court_specialist", match_score: 0.89},
          ...
        ],
        reasoning: "Selected based on Czech legal domain expertise...",
        total_candidates: 25
      }}
  """
  @spec discover(map()) :: {:ok, map()} | {:error, term()}
  def discover(%{task_description: task} = params) do
    agents = get_all_agents()

    # Filter by domain hint if provided
    agents =
      if Map.get(params, :domain_hint) do
        filter_by_domain(agents, Map.get(params, :domain_hint))
      else
        agents
      end

    # Filter by minimum authority if provided
    agents =
      if Map.get(params, :min_authority) do
        filter_by_authority(agents, Map.get(params, :min_authority))
      else
        agents
      end

    # Calculate match scores
    scored_agents =
      agents
      |> Enum.map(&calculate_match_score(&1, task))
      |> Enum.sort_by(fn {_agent, score} -> score end, :desc)
      |> Enum.take(Map.get(params, :max_agents, 8))

    # Extract agents and scores
    matched_agents =
      Enum.map(scored_agents, fn {agent, score} ->
        Map.put(agent, :match_score, score)
      end)

    match_scores = Enum.map(scored_agents, fn {_agent, score} -> score end)

    {:ok,
     %{
       agents: matched_agents,
       match_scores: match_scores,
       reasoning: generate_reasoning(matched_agents, task),
       total_candidates: length(agents)
     }}
  rescue
    error ->
      Logger.error("Failed to discover agents: #{inspect(error)}")
      {:error, :discovery_failed}
  end

  @doc """
  Get agent statistics and metadata.

  ## Examples

      iex> get_stats()
      %{
        total_agents: 14,  # dynamically computed from .claude/agents/**/*.md, not a fixed value
        by_classification: %{
          "supreme" => 3,
          "strategic" => 5,
          "tactical" => 8,
          "specialist" => 120,
          "domain" => 30,
          "czech-intel" => 14
        },
        by_domain: %{
          "osint" => 60,
          "llm" => 15,
          "storage" => 10,
          "web" => 12,
          "analytics" => 8,
          "security" => 20
        }
      }
  """
  @spec get_stats() :: map()
  def get_stats do
    agents = get_all_agents()

    %{
      total_agents: length(agents),
      by_classification: count_by_field(agents, :classification),
      by_domain: count_by_field(agents, :domain),
      by_authority: count_by_field(agents, :authority_level),
      active_count: Enum.count(agents, &(&1.status == "active"))
    }
  end

  @doc """
  Warm cache by loading all agent metadata.
  Called on application startup.
  """
  @spec warm_cache() :: :ok
  def warm_cache do
    Logger.info("Warming .claude agents cache...")
    start_time = System.monotonic_time()

    agents = get_all_agents()

    duration = System.monotonic_time() - start_time
    duration_ms = System.convert_time_unit(duration, :native, :millisecond)

    Logger.info("Loaded #{length(agents)} agents in #{duration_ms}ms")
    :ok
  end

  # Private functions

  defp get_all_agents do
    ensure_cache_table()

    case :ets.lookup(:mcp_claude_cache, :agents) do
      [{:agents, agents, cached_at}] ->
        if System.monotonic_time(:millisecond) - cached_at < @cache_ttl do
          agents
        else
          load_and_cache_agents()
        end

      [] ->
        load_and_cache_agents()
    end
  end

  defp ensure_cache_table do
    case :ets.whereis(:mcp_claude_cache) do
      :undefined -> :ets.new(:mcp_claude_cache, [:set, :public, :named_table])
      _ref -> :ok
    end
  rescue
    ArgumentError -> :ok
  end

  defp load_and_cache_agents do
    agents = scan_agent_files()
    cached_at = System.monotonic_time(:millisecond)

    :ets.insert(:mcp_claude_cache, {:agents, agents, cached_at})

    agents
  end

  defp scan_agent_files do
    # Use GitTrees for O(1) indexed lookup instead of O(n) filesystem traversal
    {:ok, files} = PrismaticCore.GitTrees.list_files(@agents_path, extension: ".md")

    Logger.info("Loading #{length(files)} agent files from #{@agents_path}")

    files
    |> Enum.map(&extract_agent_metadata/1)
    |> Enum.reject(&is_nil/1)
  rescue
    _error ->
      Logger.warning("GitTrees failed to load agents, falling back to filesystem scan")
      fallback_scan_agent_files()
  end

  # GitTrees.list_files/2 returns paths relative to the git repo root (e.g.
  # ".claude/agents/foo.md"), but File.read!/1 resolves relative paths
  # against the OS process cwd. Under `mix test` for an umbrella app, that
  # cwd is the app directory (e.g. apps/prismatic/), not the repo root, so
  # reading those paths as-is silently raises File.Error{reason: :enoent}
  # for every file — each caught by the per-file rescue clause and dropped,
  # collapsing the whole scan to an empty list with no visible error.
  # Anchoring to the repo root here keeps reads correct regardless of the
  # caller's cwd.
  defp absolute_path(path) do
    if Path.type(path) == :absolute do
      path
    else
      Path.join(PrismaticCore.GitTrees.repo_root(), path)
    end
  end

  defp fallback_scan_agent_files do
    case File.ls(@agents_path) do
      {:ok, entries} ->
        agent_files =
          entries
          |> Enum.filter(&String.ends_with?(&1, ".md"))
          |> Enum.map(&Path.join(@agents_path, &1))
          |> scan_directories_recursive()

        Logger.info("Fallback scan loaded #{length(agent_files)} agent files")

        agent_files
        |> Enum.map(&extract_agent_metadata/1)
        |> Enum.reject(&is_nil/1)

      {:error, :enoent} ->
        Logger.warning("Agents directory #{@agents_path} not found, creating empty agent list")
        []

      {:error, reason} ->
        Logger.error("Failed to scan agents directory #{@agents_path}: #{inspect(reason)}")
        []
    end
  end

  defp scan_directories_recursive(paths) do
    paths
    |> Enum.flat_map(fn path ->
      case File.stat(path) do
        {:ok, %{type: :directory}} ->
          case File.ls(path) do
            {:ok, entries} ->
              entries
              |> Enum.map(&Path.join(path, &1))
              |> scan_directories_recursive()

            _ ->
              []
          end

        {:ok, %{type: :regular}} ->
          if String.ends_with?(path, ".md"), do: [path], else: []

        _ ->
          []
      end
    end)
  end

  defp extract_agent_metadata(file_path) do
    content = File.read!(absolute_path(file_path))
    filename = Path.basename(file_path, ".md")

    # Extract YAML frontmatter if present
    metadata =
      case Regex.run(~r/^---\n(.+?)\n---/s, content) do
        [_, yaml] -> parse_yaml_metadata(yaml)
        _ -> %{}
      end

    # Extract from markdown if YAML not available
    agent_id = Map.get(metadata, :id) || filename_to_id(filename)
    name = Map.get(metadata, :name) || extract_title(content) || humanize_filename(filename)
    description = Map.get(metadata, :description) || extract_description(content)

    %{
      id: agent_id,
      name: name,
      filename: filename,
      description: description,
      classification:
        Map.get(metadata, :classification) || infer_classification(filename, content),
      domain: Map.get(metadata, :domain) || infer_domain(filename, content),
      authority_level: Map.get(metadata, :authority_level) || "standard",
      status: Map.get(metadata, :status) || "active",
      capabilities: Map.get(metadata, :capabilities) || extract_capabilities(content),
      tools: Map.get(metadata, :tools) || extract_tools(content),
      coordination_type: Map.get(metadata, :coordination_type),
      file_path: file_path
    }
  rescue
    error in File.Error ->
      if error.reason == :enoent do
        # Broken symlink in .claude/agents/ pointing at .aiad/agents/*.agent.md
        # that's not on disk. Optional agent — skip silently.
        nil
      else
        Logger.warning("Failed to parse agent file #{file_path}: #{inspect(error)}")
        nil
      end

    error ->
      Logger.warning("Failed to parse agent file #{file_path}: #{inspect(error)}")
      nil
  end

  # Known YAML metadata keys (bounded set)
  @known_yaml_keys ~w(id type name description capabilities category priority version)a

  defp parse_yaml_metadata(yaml) do
    # Simple YAML parsing - keeps keys as strings to avoid unbounded atom creation
    yaml
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.reduce(%{}, fn line, acc ->
      case String.split(line, ":", parts: 2) do
        [key, value] ->
          key_clean = key |> String.trim() |> String.downcase()
          value_clean = value |> String.trim() |> String.trim("\"")

          # Try to convert to existing atom if in whitelist, otherwise keep as string
          key_final =
            try do
              key_atom = String.to_existing_atom(key_clean)
              if key_atom in @known_yaml_keys, do: key_atom, else: key_clean
            rescue
              ArgumentError -> key_clean
            end

          Map.put(acc, key_final, value_clean)

        _ ->
          acc
      end
    end)
  end

  defp filename_to_id(filename) do
    filename
    |> String.replace("-", "_")
    |> String.downcase()
  end

  defp humanize_filename(filename) do
    filename
    |> String.split("-")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp extract_title(content) do
    case Regex.run(~r/^#\s+(.+)$/m, content) do
      [_, title] -> String.trim(title)
      _ -> nil
    end
  end

  defp extract_description(content) do
    case Regex.run(~r/^#[^\n]+\n+(.+?)(?:\n\n|\n#)/s, content) do
      [_, desc] -> desc |> String.trim() |> String.slice(0, 250)
      _ -> ""
    end
  end

  defp infer_classification(filename, content) do
    cond do
      String.contains?(filename, "supreme") ->
        "supreme"

      String.contains?(filename, "strategic") or String.contains?(content, "Strategic Command") ->
        "strategic"

      String.contains?(filename, "tactical") or String.contains?(content, "Tactical") ->
        "tactical"

      String.contains?(filename, "czech") ->
        "czech-intel"

      String.contains?(filename, "specialist") ->
        "specialist"

      true ->
        "domain"
    end
  end

  defp infer_domain(filename, content) do
    cond do
      String.contains?(filename, "osint") or String.contains?(content, "OSINT") -> "osint"
      String.contains?(filename, "llm") -> "llm"
      String.contains?(filename, "storage") -> "storage"
      String.contains?(filename, "web") or String.contains?(filename, "ui") -> "web"
      String.contains?(filename, "analytics") -> "analytics"
      String.contains?(filename, "security") -> "security"
      String.contains?(filename, "crawler") -> "crawler"
      true -> "general"
    end
  end

  defp extract_capabilities(content) do
    # Extract from capabilities section
    case Regex.run(~r/##\s+(?:Capabilities|Core Capabilities)\s+(.+?)(?=\n##|\z)/s, content) do
      [_, caps_text] ->
        Regex.scan(~r/^[-*]\s+(.+)$/m, caps_text)
        |> Enum.map(fn [_, cap] -> cap |> String.trim() |> String.downcase() end)

      _ ->
        []
    end
  end

  defp extract_tools(content) do
    # Extract from tools section
    case Regex.run(~r/##\s+Tools\s+(.+?)(?=\n##|\z)/s, content) do
      [_, tools_text] ->
        Regex.scan(~r/^[-*]\s+(.+)$/m, tools_text)
        |> Enum.map(fn [_, tool] -> String.trim(tool) end)

      _ ->
        []
    end
  end

  defp filter_by_classification(agents, nil), do: agents

  defp filter_by_classification(agents, classification) do
    Enum.filter(agents, fn agent -> agent.classification == classification end)
  end

  defp filter_by_domain(agents, nil), do: agents

  defp filter_by_domain(agents, domain) do
    Enum.filter(agents, fn agent -> agent.domain == domain end)
  end

  defp filter_by_authority(agents, nil), do: agents

  defp filter_by_authority(agents, authority) do
    authority_order = %{"supreme" => 4, "high" => 3, "medium" => 2, "standard" => 1}
    min_level = authority_order[authority] || 1

    Enum.filter(agents, fn agent ->
      (authority_order[agent.authority_level] || 1) >= min_level
    end)
  end

  defp filter_by_status(agents, nil), do: agents

  defp filter_by_status(agents, status) do
    Enum.filter(agents, fn agent -> agent.status == status end)
  end

  defp filter_by_capabilities(agents, nil), do: agents

  defp filter_by_capabilities(agents, capabilities) when is_list(capabilities) do
    capabilities_lower = Enum.map(capabilities, &String.downcase/1)

    Enum.filter(agents, fn agent ->
      agent_caps_lower = Enum.map(agent.capabilities, &String.downcase/1)

      Enum.any?(capabilities_lower, fn cap ->
        Enum.any?(agent_caps_lower, &String.contains?(&1, cap))
      end)
    end)
  end

  defp limit_results(agents, limit) do
    Enum.take(agents, limit)
  end

  defp find_agent_file(agent_id) do
    # Try exact match first
    filename = String.replace(agent_id, "_", "-") <> ".md"

    # Use GitTrees for O(1) indexed lookup instead of O(n) filesystem traversal
    {:ok, files} = PrismaticCore.GitTrees.list_files(@agents_path, extension: ".md")

    case Enum.find(files, &String.ends_with?(&1, "/" <> filename)) do
      nil -> {:error, :not_found}
      file_path -> {:ok, file_path}
    end
  end

  defp parse_agent_file(file_path) do
    content = File.read!(absolute_path(file_path))
    metadata = extract_agent_metadata(file_path)

    # Extract additional sections
    sections = extract_sections(content)

    {:ok,
     Map.merge(metadata, %{
       usage_examples: extract_examples(content),
       coordination: extract_coordination(content),
       reporting: extract_reporting(content),
       sections: sections,
       raw_content: content
     })}
  rescue
    error in File.Error ->
      if error.reason == :enoent do
        # Broken symlink — return :enoent so the caller filters out without logging.
        {:error, :enoent}
      else
        Logger.error("Failed to parse agent file #{file_path}: #{inspect(error)}")
        {:error, :parse_failed}
      end

    error ->
      Logger.error("Failed to parse agent file #{file_path}: #{inspect(error)}")
      {:error, :parse_failed}
  end

  defp extract_sections(content) do
    Regex.split(~r/^##\s+(.+)$/m, content, include_captures: true, trim: true)
    |> Enum.chunk_every(2)
    |> Enum.reduce(%{}, fn
      [heading, content], acc ->
        heading_text = String.trim(heading)
        Map.put(acc, heading_text, String.trim(content))

      [content], acc ->
        Map.put(acc, "_intro", String.trim(content))
    end)
  end

  defp extract_examples(content) do
    Regex.scan(~r/```(?:bash|elixir|javascript)?\n(.+?)```/s, content)
    |> Enum.map(fn [_, code] -> String.trim(code) end)
  end

  defp extract_coordination(content) do
    case Regex.run(~r/##\s+Coordination\s+(.+?)(?=\n##|\z)/s, content) do
      [_, coord_text] -> String.trim(coord_text)
      _ -> nil
    end
  end

  defp extract_reporting(content) do
    case Regex.run(~r/##\s+Reporting\s+(.+?)(?=\n##|\z)/s, content) do
      [_, report_text] -> String.trim(report_text)
      _ -> nil
    end
  end

  defp calculate_match_score(agent, task_description) do
    task_lower = String.downcase(task_description)
    score = 0.0

    # Domain match (30%)
    score = score + if String.contains?(task_lower, agent.domain), do: 0.3, else: 0.0

    # Capability match (40%)
    cap_matches =
      Enum.count(agent.capabilities, fn cap ->
        String.contains?(task_lower, String.downcase(cap))
      end)

    score = score + min(cap_matches * 0.1, 0.4)

    # Authority bonus (10%)
    authority_bonus =
      case agent.authority_level do
        "supreme" -> 0.1
        "high" -> 0.08
        "medium" -> 0.05
        _ -> 0.0
      end

    score = score + authority_bonus

    # Classification bonus (10%)
    class_bonus =
      case agent.classification do
        "supreme" -> 0.1
        "strategic" -> 0.08
        "tactical" -> 0.06
        "specialist" -> 0.04
        _ -> 0.0
      end

    score = score + class_bonus

    # Name/description match (10%)
    score =
      if String.contains?(task_lower, String.downcase(agent.name)) or
           String.contains?(String.downcase(agent.description), task_lower) do
        score + 0.1
      else
        score
      end

    {agent, Float.round(score, 2)}
  end

  defp generate_reasoning([], task) do
    "No agents matched for task: \"#{task}\""
  end

  defp generate_reasoning(agents, task) do
    top_agent = hd(agents)

    """
    Selected #{length(agents)} agents for task: "#{task}"

    Top match: #{top_agent.name} (score: #{top_agent.match_score})
    - Classification: #{top_agent.classification}
    - Domain: #{top_agent.domain}
    - Authority: #{top_agent.authority_level}
    - Key capabilities: #{Enum.take(top_agent.capabilities, 3) |> Enum.join(", ")}

    Selection criteria:
    - Domain relevance (30% weight)
    - Capability match (40% weight)
    - Authority level (10% weight)
    - Classification (10% weight)
    - Name/description match (10% weight)
    """
  end

  defp count_by_field(agents, field) do
    agents
    |> Enum.group_by(&Map.get(&1, field))
    |> Enum.map(fn {key, agents} -> {key, length(agents)} end)
    |> Enum.into(%{})
  end
end
