defmodule AIAD.IntelligenceSelector do
  @moduledoc """
  Intelligent component selection with relevance scoring for AIAD knowledge transfer.

  This module implements the core selection algorithms for choosing appropriate
  agents, commands, workflows, and protocols based on project analysis.

  ## Scoring Algorithm

  Components are scored on a 0-1 scale based on four weighted factors:
  - Language Match (40%): How well language aligns
  - Framework Match (30%): Framework compatibility
  - Domain Match (20%): Domain-specific needs
  - Capability Match (10%): Project capabilities

  ## Selection Process

  1. Load all available components from registries
  2. Score each component for relevance
  3. Apply selection threshold (default: 0.5)
  4. Resolve dependencies
  5. Assign priorities (P0-P4)
  6. Generate selection reasoning

  ## Examples

      iex> analysis = %{language: :nodejs, framework: :express, ...}
      iex> {:ok, selection} = AIAD.IntelligenceSelector.select_components(analysis)
      iex> length(selection.agents)
      12
  """

  require Logger

  # 0.0 to 1.0
  @type score :: float()
  @type priority :: :p0 | :p1 | :p2 | :p3 | :p4
  @type agent_id :: String.t()
  @type component_type :: :agent | :command | :workflow | :protocol

  @type selection :: %{
          agents: [agent_id()],
          commands: [String.t()],
          workflows: [String.t()],
          protocols: [String.t()],
          reasoning: String.t()
        }

  # Core agents always included (P0)
  @core_agents ["commit-coordinator", "session-context-synthesizer"]

  # Selection thresholds
  @default_threshold 0.5
  @default_max_agents 20

  # Scoring weights
  @language_weight 0.4
  @framework_weight 0.3
  @domain_weight 0.2
  @capability_weight 0.1

  @doc """
  Select components based on project analysis.

  ## Options

  - `:threshold` - Minimum relevance score (default: 0.5)
  - `:max_agents` - Maximum number of agents (default: 20)
  - `:include_optional` - Include optional components (default: true)

  ## Examples

      iex> analysis = %{language: :nodejs, framework: :express, structure: %{has_api: true}}
      iex> {:ok, selection} = AIAD.IntelligenceSelector.select_components(analysis)
      {:ok, %{agents: [...], commands: [...], workflows: [...], reasoning: "..."}}
  """
  @spec select_components(map(), keyword()) :: {:ok, selection()} | {:error, term()}
  def select_components(analysis, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, @default_threshold)
    max_agents = Keyword.get(opts, :max_agents, @default_max_agents)

    with {:ok, all_agents} <- load_agent_registry(),
         {:ok, agents} <- select_agents(analysis, all_agents, threshold, max_agents),
         {:ok, commands} <- select_commands(analysis, agents),
         {:ok, workflows} <- select_workflows(analysis),
         {:ok, protocols} <- select_protocols(analysis) do
      reasoning = generate_reasoning(analysis, agents, commands, workflows, protocols)

      selection = %{
        agents: agents,
        commands: commands,
        workflows: workflows,
        protocols: protocols,
        reasoning: reasoning
      }

      {:ok, selection}
    end
  end

  # Load agent registry from .aiad/agents/registry.jsonl
  @spec load_agent_registry() :: {:ok, [map()]} | {:error, term()}
  defp load_agent_registry do
    registry_path = Path.join([File.cwd!(), ".aiad", "agents", "registry.jsonl"])

    if File.exists?(registry_path) do
      agents =
        File.stream!(registry_path)
        |> Stream.map(&String.trim/1)
        |> Stream.reject(&(&1 == ""))
        |> Stream.map(&Jason.decode!/1)
        |> Enum.to_list()

      {:ok, agents}
    else
      Logger.warning("Agent registry not found at #{registry_path}")
      {:ok, []}
    end
  end

  # Select agents based on scoring and dependencies
  @spec select_agents(map(), [map()], float(), non_neg_integer()) ::
          {:ok, [agent_id()]} | {:error, term()}
  defp select_agents(analysis, all_agents, threshold, max_agents) do
    # Score all agents
    scored_agents =
      Enum.map(all_agents, fn agent ->
        score = calculate_relevance_score(agent, analysis)
        priority = determine_priority(agent, analysis)
        {agent, score, priority}
      end)

    # Separate core agents (always included)
    core_agents =
      Enum.filter(scored_agents, fn {agent, _score, _priority} ->
        Map.get(agent, "name") in @core_agents
      end)

    # Select other agents above threshold
    other_agents =
      scored_agents
      |> Enum.reject(fn {agent, _score, _priority} -> Map.get(agent, "name") in @core_agents end)
      |> Enum.filter(fn {_agent, score, _priority} -> score >= threshold end)
      |> Enum.sort_by(fn {_agent, score, _priority} -> score end, :desc)
      |> Enum.take(max_agents - length(core_agents))

    selected = core_agents ++ other_agents

    # Resolve dependencies
    with_deps = resolve_dependencies(selected, all_agents)

    # Extract agent IDs
    agent_ids = Enum.map(with_deps, fn {agent, _score, _priority} -> Map.get(agent, "name") end)

    {:ok, agent_ids}
  end

  # Calculate relevance score for an agent
  @spec calculate_relevance_score(map(), map()) :: score()
  defp calculate_relevance_score(agent, analysis) do
    language_score = score_language_match(agent, analysis.language) * @language_weight
    framework_score = score_framework_match(agent, analysis.framework) * @framework_weight
    domain_score = score_domain_match(agent, analysis.structure) * @domain_weight
    capability_score = score_capability_match(agent, analysis.capabilities) * @capability_weight

    language_score + framework_score + domain_score + capability_score
  end

  # Score language match (0.0 to 1.0)
  defp score_language_match(agent, language) do
    agent_domains = Map.get(agent, "primary_domains", [])
    agent_capabilities = Map.get(agent, "capabilities", [])
    agent_name = Map.get(agent, "name", "")

    cond do
      # Exact language match in name or domains
      String.contains?(agent_name, to_string(language)) or
          Enum.any?(agent_domains, &String.contains?(&1, to_string(language))) ->
        1.0

      # Generic/polyglot agent
      Enum.any?(agent_domains, &String.contains?(&1, "Generic")) or
          Enum.any?(
            agent_capabilities,
            &(is_map(&1) and String.contains?(Map.get(&1, "name", ""), "Polyglot"))
          ) ->
        0.5

      # No language match
      true ->
        0.0
    end
  end

  # Score framework match (0.0 to 1.0)
  defp score_framework_match(_agent, framework) when framework == :unknown, do: 0.5

  defp score_framework_match(agent, framework) do
    agent_domains = Map.get(agent, "primary_domains", [])
    agent_name = Map.get(agent, "name", "")

    cond do
      # Exact framework match
      String.contains?(agent_name, to_string(framework)) or
          Enum.any?(agent_domains, &String.contains?(&1, to_string(framework))) ->
        1.0

      # Generic framework capability
      Enum.any?(agent_domains, &String.contains?(&1, "Framework")) ->
        0.5

      # No framework match
      true ->
        0.0
    end
  end

  # Score domain match (0.0 to 1.0)
  defp score_domain_match(agent, structure) do
    agent_domains = Map.get(agent, "primary_domains", [])

    scores = [
      if(structure.has_api, do: domain_contains?(agent_domains, "API"), else: 0.0),
      if(structure.has_tests, do: domain_contains?(agent_domains, "Testing"), else: 0.0),
      if(structure.has_database, do: domain_contains?(agent_domains, "Database"), else: 0.0),
      if(structure.has_ci_cd, do: domain_contains?(agent_domains, "CI"), else: 0.0),
      if(structure.has_docker, do: domain_contains?(agent_domains, "Docker"), else: 0.0)
    ]

    scores
    |> Enum.reject(&(&1 == 0.0))
    |> case do
      [] -> 0.0
      non_zero -> Enum.sum(non_zero) / length(non_zero)
    end
  end

  defp domain_contains?(domains, term) do
    if Enum.any?(domains, &String.contains?(&1, term)), do: 1.0, else: 0.0
  end

  # Score capability match (0.0 to 1.0)
  defp score_capability_match(_agent, capabilities) when capabilities == [], do: 0.5
  defp score_capability_match(_agent, _capabilities), do: 0.8

  # Determine priority for agent
  @spec determine_priority(map(), map()) :: priority()
  defp determine_priority(agent, analysis) do
    agent_name = Map.get(agent, "name", "")

    cond do
      # P0: Core agents
      agent_name in @core_agents ->
        :p0

      # P1: Language-specific agents
      String.contains?(agent_name, "#{analysis.language}-core") ->
        :p1

      # P2: Framework-specific agents
      analysis.framework != :unknown and
          String.contains?(agent_name, to_string(analysis.framework)) ->
        :p2

      # P3: Domain-specific agents
      is_domain_specialist?(agent, analysis) ->
        :p3

      # P4: Optional agents
      true ->
        :p4
    end
  end

  defp is_domain_specialist?(agent, analysis) do
    agent_domains = Map.get(agent, "primary_domains", [])

    (analysis.structure.has_api and Enum.any?(agent_domains, &String.contains?(&1, "API"))) or
      (analysis.structure.has_tests and Enum.any?(agent_domains, &String.contains?(&1, "Testing"))) or
      (analysis.structure.has_database and
         Enum.any?(agent_domains, &String.contains?(&1, "Database")))
  end

  # Resolve agent dependencies
  @spec resolve_dependencies([{map(), score(), priority()}], [map()]) ::
          [{map(), score(), priority()}]
  defp resolve_dependencies(selected, all_agents) do
    # Resolve agent dependencies by checking metadata and adding required agents
    selected_ids = MapSet.new(selected, fn {agent, _, _} -> Map.get(agent, "id") end)

    # Find missing dependencies
    missing_deps =
      selected
      |> Enum.flat_map(fn {agent, _, _} ->
        agent
        |> get_in(["metadata", "dependencies"])
        |> case do
          deps when is_list(deps) -> deps
          _ -> []
        end
      end)
      |> Enum.uniq()
      |> Enum.reject(&MapSet.member?(selected_ids, &1))

    # Add missing dependency agents with lower priority
    additional =
      all_agents
      |> Enum.filter(fn agent -> Map.get(agent, "id") in missing_deps end)
      |> Enum.map(fn agent -> {agent, 0.5, :low} end)

    selected ++ additional
  end

  # Select commands based on analysis and selected agents
  @spec select_commands(map(), [agent_id()]) :: {:ok, [String.t()]} | {:error, term()}
  defp select_commands(analysis, agents) do
    core_commands = ["/code", "/fix", "/test", "/review", "/refactor", "/doc", "/inject"]

    optional_commands =
      []
      |> maybe_add_command(analysis.structure.has_api, "/security-audit")
      |> maybe_add_command(analysis.structure.has_ci_cd, "/deploy")
      |> maybe_add_command(length(agents) > 10, "/orchestrate")

    {:ok, Enum.uniq(core_commands ++ optional_commands)}
  end

  defp maybe_add_command(commands, true, command), do: [command | commands]
  defp maybe_add_command(commands, false, _command), do: commands

  # Select workflows based on analysis
  @spec select_workflows(map()) :: {:ok, [String.t()]} | {:error, term()}
  defp select_workflows(analysis) do
    core_workflows = ["development-workflow", "code-review-workflow"]

    optional_workflows =
      []
      |> maybe_add_workflow(analysis.structure.has_tests, "testing-workflow")
      |> maybe_add_workflow(analysis.structure.has_ci_cd, "deployment-workflow")

    {:ok, Enum.uniq(core_workflows ++ optional_workflows)}
  end

  defp maybe_add_workflow(workflows, true, workflow), do: [workflow | workflows]
  defp maybe_add_workflow(workflows, false, _workflow), do: workflows

  # Select protocols based on analysis
  @spec select_protocols(map()) :: {:ok, [String.t()]} | {:error, term()}
  defp select_protocols(_analysis) do
    # Core protocols always included
    {:ok, ["context-management", "quality-gates"]}
  end

  # Generate selection reasoning report
  @spec generate_reasoning(map(), [agent_id()], [String.t()], [String.t()], [String.t()]) ::
          String.t()
  defp generate_reasoning(analysis, agents, commands, workflows, protocols) do
    """
    # Component Selection Report

    **Project**: #{analysis.project_name || "Unknown"}
    **Language**: #{format_language(analysis.language)} (confidence: #{trunc(analysis.language_confidence * 100)}%)
    **Framework**: #{format_framework(analysis.framework)} (confidence: #{trunc(analysis.framework_confidence * 100)}%)
    **Type**: #{analysis.project_type}

    ## Selected Components

    ### Agents (#{length(agents)})
    #{Enum.map_join(agents, "\n", &"- #{&1}")}

    ### Commands (#{length(commands)})
    #{Enum.map_join(commands, "\n", &"- #{&1}")}

    ### Workflows (#{length(workflows)})
    #{Enum.map_join(workflows, "\n", &"- #{&1}")}

    ### Protocols (#{length(protocols)})
    #{Enum.map_join(protocols, "\n", &"- #{&1}")}

    ## Selection Criteria

    - Language Match: Core #{analysis.language} agents selected
    - Framework Match: #{if analysis.framework != :unknown, do: "#{analysis.framework} specialists included", else: "No framework-specific agents"}
    - Domain Match: #{if analysis.structure.has_api, do: "API specialists included", else: "No API agents"}
    - Testing: #{if analysis.structure.has_tests, do: "Testing workflow included", else: "Basic testing only"}
    - CI/CD: #{if analysis.structure.has_ci_cd, do: "Deployment workflow included", else: "Manual deployment"}
    """
  end

  defp format_language(:elixir), do: "Elixir"
  defp format_language(:python), do: "Python"
  defp format_language(:nodejs), do: "Node.js"
  defp format_language(:rust), do: "Rust"
  defp format_language(:go), do: "Go"
  defp format_language(:ruby), do: "Ruby"
  defp format_language(:java), do: "Java"
  defp format_language(:unknown), do: "Unknown"
  defp format_language(lang), do: "#{lang}"

  defp format_framework(:phoenix), do: "Phoenix"
  defp format_framework(:django), do: "Django"
  defp format_framework(:express), do: "Express.js"
  defp format_framework(:react), do: "React"
  defp format_framework(:nextjs), do: "Next.js"
  defp format_framework(:rails), do: "Rails"
  defp format_framework(:spring_boot), do: "Spring Boot"
  defp format_framework(:unknown), do: "Unknown"
  defp format_framework(framework), do: "#{framework}"
end
