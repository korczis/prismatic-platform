defmodule PrismaticAgents.Tooling.AgentDiscovery do
  @moduledoc """
  Intelligent agent discovery and selection system.

  Provides advanced agent discovery capabilities including:
  - Capability-based search and filtering
  - Multi-dimensional agent scoring algorithms
  - Coordination relationship mapping
  - Performance-based recommendations
  - Dynamic agent composition

  ## Architecture

  The discovery system operates on a multi-layered approach:

  1. **Static Analysis Layer**: Parses agent frontmatter for capabilities
  2. **Scoring Layer**: Calculates multi-dimensional fitness scores
  3. **Relationship Layer**: Maps coordination patterns and dependencies
  4. **Recommendation Layer**: Suggests optimal agent selection

  ## Usage

      # Discover agents by capability
      {:ok, agents} = AgentDiscovery.discover_by_capability("osint")

      # Find best agent for task
      {:ok, agent} = AgentDiscovery.select_best_agent(
        capabilities: ["legal-intelligence", "czech-courts"],
        context: %{urgency: :high, complexity: :medium}
      )

      # Get coordination graph
      {:ok, graph} = AgentDiscovery.coordination_graph(agent_id)

  ## Scoring Algorithm

  Agent selection score calculated as weighted sum:

      Score = 0.40 × Domain_Match +
              0.30 × Capability_Match +
              0.15 × Authority_Level +
              0.10 × Coordination_Fit +
              0.05 × Availability

  """

  require Logger

  @type agent_id :: String.t()
  @type capability :: String.t()
  @type domain :: String.t()
  @type score :: float()

  @type agent_metadata :: %{
          agent_id: agent_id(),
          name: String.t(),
          type: String.t(),
          hierarchy_level: String.t(),
          capabilities: [capability()],
          domains: [domain()],
          coordination_patterns: [String.t()],
          score: score()
        }

  @type discovery_options :: %{
          optional(:capabilities) => [capability()],
          optional(:domains) => [domain()],
          optional(:hierarchy_level) => String.t(),
          optional(:min_score) => float(),
          optional(:limit) => pos_integer(),
          optional(:context) => map()
        }

  # Scoring weights (sum to 1.0)
  @domain_weight 0.40
  @capability_weight 0.30
  @authority_weight 0.15
  @coordination_weight 0.10
  @availability_weight 0.05

  @doc """
  Discovers agents matching the given criteria.

  ## Options

  - `:capabilities` - List of required capabilities
  - `:domains` - List of required domains
  - `:hierarchy_level` - Filter by hierarchy (L0, L1, L2, L3, L4)
  - `:min_score` - Minimum fitness score (0.0 - 1.0)
  - `:limit` - Maximum number of results
  - `:context` - Additional context for scoring

  ## Examples

      # Find OSINT specialists
      {:ok, agents} = discover(%{capabilities: ["osint"], limit: 5})

      # Find strategic coordinators
      {:ok, agents} = discover(%{
        hierarchy_level: "L2",
        capabilities: ["strategic-planning"],
        min_score: 0.7
      })

  """
  @spec discover(discovery_options()) :: {:ok, [agent_metadata()]} | {:error, term()}
  def discover(opts \\ %{}) do
    with {:ok, all_agents} <- load_all_agents(),
         filtered_agents <- filter_agents(all_agents, opts),
         scored_agents <- score_agents(filtered_agents, opts),
         sorted_agents <- Enum.sort_by(scored_agents, &Map.get(&1, :score), :desc),
         limited_agents <- limit_results(sorted_agents, opts) do
      {:ok, limited_agents}
    end
  end

  @doc """
  Selects the best agent for a given task based on comprehensive scoring.

  ## Options

  Same as `discover/1` plus:
  - `:context` - Task context for enhanced scoring (urgency, complexity, etc.)

  ## Examples

      {:ok, agent} = select_best_agent(%{
        capabilities: ["legal-intelligence", "czech-courts"],
        context: %{urgency: :high, complexity: :medium}
      })

  """
  @spec select_best_agent(discovery_options()) :: {:ok, agent_metadata()} | {:error, term()}
  def select_best_agent(opts) do
    case discover(Map.put(opts, :limit, 1)) do
      {:ok, [agent | _]} -> {:ok, agent}
      {:ok, []} -> {:error, :no_matching_agents}
      error -> error
    end
  end

  @doc """
  Discovers agents by specific capability.

  ## Examples

      {:ok, agents} = discover_by_capability("osint")
      {:ok, agents} = discover_by_capability("neural-coordination")

  """
  @spec discover_by_capability(capability()) :: {:ok, [agent_metadata()]} | {:error, term()}
  def discover_by_capability(capability) do
    discover(%{capabilities: [capability]})
  end

  @doc """
  Discovers agents by domain expertise.

  ## Examples

      {:ok, agents} = discover_by_domain("legal-intelligence")
      {:ok, agents} = discover_by_domain("financial-analysis")

  """
  @spec discover_by_domain(domain()) :: {:ok, [agent_metadata()]} | {:error, term()}
  def discover_by_domain(domain) do
    discover(%{domains: [domain]})
  end

  @doc """
  Gets the coordination graph for an agent showing all coordination relationships.

  Returns a graph structure with:
  - Direct coordination partners
  - Coordination patterns used
  - Communication protocols
  - Dependency relationships

  ## Examples

      {:ok, graph} = coordination_graph("supreme-coordinator")

  """
  @spec coordination_graph(agent_id()) :: {:ok, map()} | {:error, term()}
  def coordination_graph(agent_id) do
    with {:ok, agent} <- load_agent(agent_id),
         {:ok, all_agents} <- load_all_agents() do
      graph = %{
        agent_id: agent_id,
        coordinates_with: extract_coordination_partners(agent, all_agents),
        coordination_patterns: Map.get(agent, :coordination_patterns) || [],
        dependencies: extract_dependencies(agent, all_agents),
        reports_to: extract_reports_to(agent),
        commands: extract_commands(agent)
      }

      {:ok, graph}
    end
  end

  @doc """
  Gets the capability matrix showing all agents and their capabilities.

  Returns a matrix where rows are agents and columns are capabilities.

  ## Examples

      {:ok, matrix} = capability_matrix()
      # Returns: %{
      #   agents: [%{id: "agent-1", name: "..."}],
      #   capabilities: ["osint", "legal", ...],
      #   matrix: [[true, false, ...], ...]
      # }

  """
  @spec capability_matrix() :: {:ok, map()} | {:error, term()}
  def capability_matrix do
    with {:ok, agents} <- load_all_agents() do
      all_capabilities =
        agents
        |> Enum.flat_map(&(Map.get(&1, :capabilities) || []))
        |> Enum.uniq()
        |> Enum.sort()

      matrix =
        Enum.map(agents, fn agent ->
          agent_caps = Map.get(agent, :capabilities) || []
          Enum.map(all_capabilities, &(&1 in agent_caps))
        end)

      {:ok,
       %{
         agents: Enum.map(agents, &Map.take(&1, [:agent_id, :name, :type])),
         capabilities: all_capabilities,
         matrix: matrix
       }}
    end
  end

  # Private Functions

  defp load_all_agents do
    agents_dir = Path.join([File.cwd!(), ".claude", "agents"])

    case File.dir?(agents_dir) do
      true ->
        # Recursively find all agent files in subdirectories
        agent_files = find_all_agent_files_recursive(agents_dir)

        agents =
          agent_files
          |> Enum.map(&load_agent_file/1)
          |> Enum.filter(&match?({:ok, _}, &1))
          |> Enum.map(fn {:ok, agent} -> agent end)

        {:ok, agents}

      false ->
        {:error, :agents_directory_not_found}
    end
  end

  defp find_all_agent_files_recursive(directory) do
    # Get all .md files in current directory (excluding documentation)
    current_files =
      Path.join(directory, "*.md")
      |> Path.wildcard()
      |> Enum.filter(&File.regular?/1)
      |> Enum.filter(&is_agent_definition_file?/1)

    # Get all subdirectories
    subdirs =
      Path.join(directory, "*")
      |> Path.wildcard()
      |> Enum.filter(&File.dir?/1)

    # Recursively get files from subdirectories
    subdir_files =
      subdirs
      |> Enum.flat_map(&find_all_agent_files_recursive/1)

    current_files ++ subdir_files
  end

  defp is_agent_definition_file?(file_path) do
    # Exclude non-agent files (documentation, guides, templates, etc.)
    basename = Path.basename(file_path)

    # Exclude files that are clearly not agent specifications
    not Enum.any?(
      [
        # Documentation files
        "README",
        "GUIDE",
        "INDEX",
        "CATALOG",
        "TEMPLATE",
        "_MIGRATION",

        # Registry and meta files
        "REGISTRY",
        "FRONTMATTER",
        "STANDARD",

        # Architecture and planning docs
        "ARCHITECTURE",
        "DEPLOYMENT",
        "OPTIMIZATION",
        "COORDINATION",
        "IMPLEMENTATION",

        # Completion and status files
        "COMPLETION",
        "SUMMARY",
        "PHASE",
        "SPECIFICATION",

        # Mendel-specific docs (not agent specs)
        "MENDEL_DEPLOYMENT_GUIDE",
        "MENDEL_FILES_INDEX"
      ],
      fn excluded_pattern ->
        String.contains?(String.upcase(basename), excluded_pattern)
      end
    )
  end

  defp load_agent(agent_id) do
    agents_dir = Path.join([File.cwd!(), ".claude", "agents"])
    file_path = Path.join(agents_dir, "#{agent_id}.md")

    case File.exists?(file_path) do
      true -> load_agent_file(file_path)
      false -> {:error, :agent_not_found}
    end
  end

  defp load_agent_file(file_path) do
    with {:ok, content} <- File.read(file_path),
         {:ok, frontmatter} <- extract_frontmatter(content) do
      {:ok, Map.put(frontmatter, :file_path, file_path)}
    end
  end

  defp extract_frontmatter(content) do
    case Regex.run(~r/^---\n(.*?)\n---/s, content) do
      [_, yaml] ->
        # Simple YAML parser for frontmatter
        # In production, use a proper YAML library
        parse_frontmatter_yaml(yaml)

      nil ->
        {:error, :no_frontmatter}
    end
  end

  defp parse_frontmatter_yaml(yaml) do
    # Simplified YAML parsing - handles basic key: value pairs and lists
    lines = String.split(yaml, "\n")

    # SAFETY: Keep YAML keys as strings to prevent memory exhaustion from arbitrary file content
    # Agent spec files could contain any keys, creating atoms would exhaust atom table
    frontmatter =
      Enum.reduce(lines, %{}, fn line, acc ->
        cond do
          String.contains?(line, ": ") ->
            [key, value] = String.split(line, ": ", parts: 2)
            key = String.trim(key)  # Keep as string - SAFE
            value = String.trim(value) |> parse_yaml_value()
            Map.put(acc, key, value)

          String.starts_with?(line, "  - ") ->
            # List item
            value = String.trim_leading(line, "  - ")
            # Append to last key (proper YAML list parsing)
            case List.last(Map.keys(acc)) do
              nil ->
                acc
              last_key ->
                current_value = Map.get(acc, last_key, [])
                list_value = if is_list(current_value), do: current_value ++ [value], else: [value]
                Map.put(acc, last_key, list_value)
            end

          true ->
            acc
        end
      end)

    {:ok, frontmatter}
  end

  defp parse_yaml_value(value) do
    cond do
      value == "true" -> true
      value == "false" -> false
      String.starts_with?(value, "[") -> parse_yaml_list(value)
      true -> value
    end
  end

  defp parse_yaml_list(value) do
    value
    |> String.trim_leading("[")
    |> String.trim_trailing("]")
    |> String.split(",")
    |> Enum.map(&String.trim/1)
  end

  defp filter_agents(agents, opts) do
    agents
    |> filter_by_capabilities(Map.get(opts, :capabilities))
    |> filter_by_domains(Map.get(opts, :domains))
    |> filter_by_hierarchy(Map.get(opts, :hierarchy_level))
  end

  defp filter_by_capabilities(agents, nil), do: agents

  defp filter_by_capabilities(agents, required_caps) do
    Enum.filter(agents, fn agent ->
      agent_caps = Map.get(agent, :capabilities) || []
      Enum.all?(required_caps, &(&1 in agent_caps))
    end)
  end

  defp filter_by_domains(agents, nil), do: agents

  defp filter_by_domains(agents, required_domains) do
    Enum.filter(agents, fn agent ->
      agent_domains = Map.get(agent, :primary_domains) || []
      Enum.any?(required_domains, &(&1 in agent_domains))
    end)
  end

  defp filter_by_hierarchy(agents, nil), do: agents

  defp filter_by_hierarchy(agents, level) do
    Enum.filter(agents, fn agent ->
      Map.get(agent, :hierarchy_level) == level
    end)
  end

  defp score_agents(agents, opts) do
    Enum.map(agents, fn agent ->
      score = calculate_agent_score(agent, opts)

      Map.merge(agent, %{
        score: score,
        score_breakdown: %{
          domain: calculate_domain_score(agent, opts),
          capability: calculate_capability_score(agent, opts),
          authority: calculate_authority_score(agent),
          coordination: calculate_coordination_score(agent, opts),
          availability: calculate_availability_score(agent)
        }
      })
    end)
  end

  defp calculate_agent_score(agent, opts) do
    @domain_weight * calculate_domain_score(agent, opts) +
      @capability_weight * calculate_capability_score(agent, opts) +
      @authority_weight * calculate_authority_score(agent) +
      @coordination_weight * calculate_coordination_score(agent, opts) +
      @availability_weight * calculate_availability_score(agent)
  end

  defp calculate_domain_score(agent, opts) do
    required_domains = Map.get(opts, :domains) || []

    if Enum.empty?(required_domains) do
      1.0
    else
      agent_domains = Map.get(agent, :primary_domains) || []
      matches = Enum.count(required_domains, &(&1 in agent_domains))
      matches / length(required_domains)
    end
  end

  defp calculate_capability_score(agent, opts) do
    required_caps = Map.get(opts, :capabilities) || []

    if Enum.empty?(required_caps) do
      1.0
    else
      agent_caps = Map.get(agent, :capabilities) || []
      matches = Enum.count(required_caps, &(&1 in agent_caps))
      matches / length(required_caps)
    end
  end

  defp calculate_authority_score(agent) do
    case Map.get(agent, :hierarchy_level) do
      "L0" -> 1.0
      "L1" -> 0.9
      "L2" -> 0.7
      "L3" -> 0.5
      "L4" -> 0.3
      _ -> 0.5
    end
  end

  defp calculate_coordination_score(_agent, _opts) do
    # Placeholder: In production, analyze coordination patterns
    0.8
  end

  defp calculate_availability_score(_agent) do
    # Placeholder: In production, check agent load/availability
    1.0
  end

  defp limit_results(agents, opts) do
    case Map.get(opts, :limit) do
      nil -> agents
      limit -> Enum.take(agents, limit)
    end
  end

  defp extract_coordination_partners(agent, all_agents) do
    # Extract from coordination_patterns field
    patterns = Map.get(agent, :coordination_patterns) || []

    all_agents
    |> Enum.filter(fn other ->
      other_id = Map.get(other, :agent_id)
      other_id != Map.get(agent, :agent_id) && Enum.any?(patterns, &String.contains?(&1, other_id))
    end)
    |> Enum.map(&Map.get(&1, :agent_id))
  end

  defp extract_dependencies(agent, all_agents) do
    # Extract from dependencies field
    deps = Map.get(agent, :dependencies) || []

    all_agents
    |> Enum.filter(fn other ->
      Map.get(other, :agent_id) in deps
    end)
    |> Enum.map(&Map.get(&1, :agent_id))
  end

  defp extract_reports_to(agent) do
    Map.get(agent, :command_authority)
  end

  defp extract_commands(agent) do
    Map.get(agent, :supported_commands) || []
  end
end
