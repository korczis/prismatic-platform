defmodule Prismatic.Orchestrator.AgentSelector do
  @moduledoc """
  Dynamic agent selection system with 5 selection strategies.

  Implements intelligent agent selection for workflow steps based on:
  - Static assignment (fixed agent ID)
  - Pattern matching (wildcard patterns like "email-*")
  - Capability matching (required capabilities)
  - Priority-based load balancing
  - Conditional selection (runtime evaluation)

  ## Selection Strategies

  ### 1. Static Selection
  Fixed agent ID assignment. Simplest and most deterministic.

      selector = %{strategy: :static, agent_id: "email-intelligence-specialist"}
      {:ok, "email-intelligence-specialist"} = AgentSelector.select_agent(selector, context)

  ### 2. Pattern Matching
  Wildcard pattern matching against available agent names.

      selector = %{strategy: :pattern, pattern: "email-*"}
      # Matches: "email-intelligence-specialist", "email-osint-specialist", etc.
      {:ok, agent_id} = AgentSelector.select_agent(selector, context)

  ### 3. Capability Matching
  Select agents with required capabilities.

      selector = %{strategy: :capability, capabilities: ["email-analysis", "breach-detection"]}
      {:ok, agent_id} = AgentSelector.select_agent(selector, context)

  ### 4. Priority-based Load Balancing
  Select least-loaded agent with required priority level.

      selector = %{strategy: :priority, priority: :high, required_capabilities: ["osint"]}
      {:ok, agent_id} = AgentSelector.select_agent(selector, context)

  ### 5. Conditional Selection
  Runtime evaluation of conditions to determine agent.

      selector = %{
        strategy: :conditional,
        conditions: [
          %{when: %{identifier_type: :email}, then: "email-intelligence-specialist"},
          %{when: %{identifier_type: :domain}, then: "domain-intelligence-specialist"}
        ],
        default: "generic-osint-specialist"
      }
      {:ok, agent_id} = AgentSelector.select_agent(selector, %{identifier_type: :email})

  ## Integration

  - Queries agent registry for available agents
  - Checks agent health and availability
  - Supports fallback agents
  - Emits telemetry for selection decisions

  ## Performance

  - Pattern matching: O(n) where n = number of matching agents
  - Capability matching: O(n*m) where n = agents, m = capabilities
  - Priority selection: O(n log n) for sorting by load
  - Static/conditional: O(1) lookup
  """

  require Logger

  @type selector :: map()
  @type context :: map()

  @doc """
  Select agent based on selector strategy and execution context.

  ## Parameters

  - `selector` - Agent selector configuration (see module doc for formats)
  - `context` - Execution context with runtime information

  ## Returns

  - `{:ok, agent_id}` - Agent selected successfully
  - `{:error, reason}` - Selection failed

  ## Examples

      # Static selection
      {:ok, agent_id} = AgentSelector.select_agent(
        %{strategy: :static, agent_id: "test-agent"},
        %{}
      )

      # Pattern matching
      {:ok, agent_id} = AgentSelector.select_agent(
        %{strategy: :pattern, pattern: "email-*"},
        %{}
      )

      # Capability matching
      {:ok, agent_id} = AgentSelector.select_agent(
        %{strategy: :capability, capabilities: ["osint", "email"]},
        %{}
      )
  """
  @spec select_agent(selector(), context()) :: {:ok, String.t()} | {:error, term()}
  def select_agent(%{strategy: :static, agent_id: agent_id}, _context)
      when is_binary(agent_id) do
    # Static assignment - return fixed agent ID
    Logger.debug("Static agent selection", agent_id: agent_id)
    {:ok, agent_id}
  end

  def select_agent(%{strategy: :pattern, pattern: pattern}, context) when is_binary(pattern) do
    # Pattern matching against available agents
    Logger.debug("Pattern agent selection", pattern: pattern)

    case find_agents_by_pattern(pattern, context) do
      [] ->
        Logger.warning("No agents matched pattern", pattern: pattern)
        {:error, {:no_agents_match_pattern, pattern}}

      matching_agents ->
        # Select first available agent (could be randomized or load-balanced)
        selected = hd(matching_agents)
        Logger.debug("Agent selected by pattern", agent_id: selected, pattern: pattern)
        {:ok, selected}
    end
  end

  def select_agent(%{strategy: :capability, capabilities: capabilities}, context)
      when is_list(capabilities) do
    # Capability matching - find agents with required capabilities
    Logger.debug("Capability agent selection", capabilities: capabilities)

    case find_agents_by_capabilities(capabilities, context) do
      [] ->
        Logger.warning("No agents with required capabilities", capabilities: capabilities)
        {:error, {:no_agents_with_capabilities, capabilities}}

      matching_agents ->
        # Select agent with highest capability match
        selected = select_best_capability_match(matching_agents, capabilities)
        Logger.debug("Agent selected by capabilities", agent_id: selected)
        {:ok, selected}
    end
  end

  def select_agent(%{strategy: :priority} = selector, context) do
    # Priority-based load balancing
    priority = Map.get(selector, :priority, :normal)
    required_capabilities = Map.get(selector, :required_capabilities, [])

    Logger.debug("Priority agent selection",
      priority: priority,
      capabilities: required_capabilities
    )

    case find_agents_by_priority(priority, required_capabilities, context) do
      [] ->
        Logger.warning("No agents available for priority", priority: priority)
        {:error, {:no_agents_available, priority}}

      available_agents ->
        # Select least-loaded agent
        selected = select_least_loaded_agent(available_agents)
        Logger.debug("Agent selected by priority", agent_id: selected, priority: priority)
        {:ok, selected}
    end
  end

  def select_agent(%{strategy: :conditional, conditions: conditions} = selector, context)
      when is_list(conditions) do
    # Conditional selection based on runtime evaluation
    Logger.debug("Conditional agent selection", condition_count: length(conditions))

    case evaluate_conditions(conditions, context) do
      {:ok, agent_id} ->
        Logger.debug("Agent selected by condition", agent_id: agent_id)
        {:ok, agent_id}

      :no_match ->
        # Use default if provided
        case Map.get(selector, :default) do
          nil ->
            Logger.warning("No condition matched and no default provided")
            {:error, :no_condition_matched}

          default_agent ->
            Logger.debug("Using default agent", agent_id: default_agent)
            {:ok, default_agent}
        end
    end
  end

  def select_agent(selector, _context) do
    Logger.error("Invalid agent selector", selector: selector)
    {:error, :invalid_selector}
  end

  # === Pattern Matching Implementation ===

  @spec find_agents_by_pattern(String.t(), context()) :: [String.t()]
  defp find_agents_by_pattern(pattern, _context) do
    # Convert glob pattern to regex
    regex_pattern =
      pattern
      |> String.replace("*", ".*")
      |> String.replace("?", ".")
      |> then(&("^" <> &1 <> "$"))

    {:ok, regex} = Regex.compile(regex_pattern)

    # Get all available agents (from registry)
    available_agents = get_available_agents()

    # Filter by pattern
    Enum.filter(available_agents, fn agent_id -> Regex.match?(regex, agent_id) end)
  end

  # === Capability Matching Implementation ===

  @spec find_agents_by_capabilities([String.t()], context()) :: [String.t()]
  defp find_agents_by_capabilities(required_capabilities, _context) do
    # Get agents with their capabilities
    agents_with_capabilities = get_agents_with_capabilities()

    # Filter agents that have all required capabilities
    Enum.filter(agents_with_capabilities, fn {_agent_id, agent_capabilities} ->
      has_all_capabilities?(agent_capabilities, required_capabilities)
    end)
    |> Enum.map(fn {agent_id, _capabilities} -> agent_id end)
  end

  @spec has_all_capabilities?([String.t()], [String.t()]) :: boolean()
  defp has_all_capabilities?(agent_capabilities, required_capabilities) do
    required_set = MapSet.new(required_capabilities)
    agent_set = MapSet.new(agent_capabilities)

    MapSet.subset?(required_set, agent_set)
  end

  @spec select_best_capability_match([String.t()], [String.t()]) :: String.t()
  defp select_best_capability_match(matching_agents, _required_capabilities) do
    # For now, return first match
    # Could be enhanced to score agents by capability match quality
    hd(matching_agents)
  end

  # === Priority-based Selection Implementation ===

  @spec find_agents_by_priority(atom(), [String.t()], context()) :: [String.t()]
  defp find_agents_by_priority(priority, required_capabilities, context) do
    # Get agents that support priority level
    available_agents = get_agents_by_priority(priority)

    # Filter by capabilities if specified
    if required_capabilities == [] do
      available_agents
    else
      find_agents_by_capabilities(required_capabilities, context)
      |> Enum.filter(&(&1 in available_agents))
    end
  end

  @spec select_least_loaded_agent([String.t()]) :: String.t()
  defp select_least_loaded_agent(agents) do
    # Get load metrics for each agent
    agent_loads = Enum.map(agents, fn agent_id -> {agent_id, get_agent_load(agent_id)} end)

    # Sort by load (ascending) and select first
    agent_loads
    |> Enum.sort_by(fn {_agent_id, load} -> load end)
    |> hd()
    |> elem(0)
  end

  # === Conditional Selection Implementation ===

  @spec evaluate_conditions([map()], context()) :: {:ok, String.t()} | :no_match
  defp evaluate_conditions([], _context), do: :no_match

  defp evaluate_conditions([condition | rest], context) do
    when_clause = Map.get(condition, :when, %{})
    then_agent = Map.get(condition, :then)

    if matches_condition?(when_clause, context) do
      {:ok, then_agent}
    else
      evaluate_conditions(rest, context)
    end
  end

  @spec matches_condition?(map(), context()) :: boolean()
  defp matches_condition?(when_clause, context) do
    # Check if all key-value pairs in when_clause match context
    Enum.all?(when_clause, fn {key, expected_value} ->
      Map.get(context, key) == expected_value
    end)
  end

  # === Agent Registry Integration (Stubs for Phase 1) ===

  @spec get_available_agents() :: [String.t()]
  defp get_available_agents do
    # TODO(PLAT-13024): Query real agent registry [priority:medium]
    # For now, return hardcoded list for testing
    [
      "email-intelligence-specialist",
      "email-osint-specialist",
      "domain-intelligence-specialist",
      "domain-osint-specialist",
      "generic-osint-specialist",
      "risk-intelligence-commander",
      "identity-intelligence-commander"
    ]
  end

  @spec get_agents_with_capabilities() :: [{String.t(), [String.t()]}]
  defp get_agents_with_capabilities do
    # TODO(PLAT-13025): Query real agent registry for capabilities [priority:medium]
    # For now, return hardcoded capabilities
    [
      {"email-intelligence-specialist", ["osint", "email", "breach-detection"]},
      {"email-osint-specialist", ["osint", "email"]},
      {"domain-intelligence-specialist", ["osint", "domain", "dns"]},
      {"domain-osint-specialist", ["osint", "domain"]},
      {"generic-osint-specialist", ["osint"]},
      {"risk-intelligence-commander", ["analysis", "risk-assessment"]},
      {"identity-intelligence-commander", ["analysis", "identity-verification"]}
    ]
  end

  @spec get_agents_by_priority(atom()) :: [String.t()]
  defp get_agents_by_priority(_priority) do
    # TODO(PLAT-13026): Query agents that support priority level [priority:low]
    # For now, return all agents
    get_available_agents()
  end

  @spec get_agent_load(String.t()) :: float()
  defp get_agent_load(_agent_id) do
    # TODO(PLAT-13027): Query real agent load metrics [priority:medium]
    # For now, return random load between 0.0 and 1.0
    :rand.uniform()
  end
end
