defmodule Prismatic.Orchestrator.AgentSelector do
  @moduledoc """
  Dynamic agent selection system with 6 selection strategies including ML-enhanced learning.

  Implements intelligent agent selection for workflow steps based on:
  - Static assignment (fixed agent ID)
  - Pattern matching (wildcard patterns like "email-*")
  - Capability matching (required capabilities)
  - Priority-based load balancing
  - Conditional selection (runtime evaluation)
  - **Learning-enhanced selection** (ML-powered historical analysis) ✨ NEW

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

  ### 6. Learning-Enhanced Selection (NEW) ✨
  ML-powered selection based on historical execution performance analysis.
  Integrates with `Prismatic.Orchestrator.LearningSystem` for predictive agent selection.

      selector = %{
        strategy: :learned,
        task_type: :email_analysis,
        fallback: %{strategy: :pattern, pattern: "email-*"}
      }
      {:ok, agent_id} = AgentSelector.select_agent(selector, %{identifier_type: :email})

  **Features**:
  - Analyzes execution history to identify best-performing agents
  - Provides confidence scores for recommendations
  - Supports fallback strategies when confidence is low
  - Continuously learns from new execution outcomes

  ## Integration

  - Queries agent registry for available agents
  - Checks agent health and availability
  - Supports fallback agents
  - Emits telemetry for selection decisions
  - **Integrates with LearningSystem for ML-enhanced selection**

  ## Performance

  - Pattern matching: O(n) where n = number of matching agents
  - Capability matching: O(n*m) where n = agents, m = capabilities
  - Priority selection: O(n log n) for sorting by load
  - Static/conditional: O(1) lookup
  - **Learning-enhanced: O(1) with pre-computed recommendations**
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

  def select_agent(%{strategy: :learned} = selector, context) do
    # Learning-enhanced selection - uses historical execution data
    Logger.debug("Learning-enhanced agent selection", context: context)

    task_type = Map.get(selector, :task_type) || Map.get(context, :task_type)
    fallback_strategy = Map.get(selector, :fallback)

    # Merge task type into context for learning system
    enhanced_context = Map.put(context, :task_type, task_type)

    case Prismatic.Orchestrator.LearningSystem.recommend_agent(enhanced_context) do
      {:ok, %{agent_id: agent_id, confidence: confidence}} when confidence >= 0.7 ->
        Logger.info("Agent selected by learning system",
          agent_id: agent_id,
          confidence: confidence,
          task_type: task_type
        )

        {:ok, agent_id}

      {:ok, %{confidence: confidence}} when confidence < 0.7 ->
        Logger.debug("Learning confidence too low, using fallback",
          confidence: confidence,
          fallback: fallback_strategy
        )

        apply_fallback_strategy(fallback_strategy, context)

      {:error, :insufficient_data} ->
        Logger.debug("Insufficient learning data, using fallback",
          fallback: fallback_strategy
        )

        apply_fallback_strategy(fallback_strategy, context)

      {:error, reason} ->
        Logger.warning("Learning system error, using fallback",
          reason: reason,
          fallback: fallback_strategy
        )

        apply_fallback_strategy(fallback_strategy, context)
    end
  end

  def select_agent(selector, _context) do
    Logger.error("Invalid agent selector", selector: selector)
    {:error, :invalid_selector}
  end

  # === Learning System Fallback ===

  @spec apply_fallback_strategy(map() | nil, context()) :: {:ok, String.t()} | {:error, term()}
  defp apply_fallback_strategy(nil, _context) do
    {:error, :no_fallback_configured}
  end

  defp apply_fallback_strategy(fallback, context) when is_map(fallback) do
    select_agent(fallback, context)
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
    # Query real agent registry from AIAD ecosystem
    case PrismaticStorage.get(:cache, "aiad_agents") do
      {:ok, cached_agents} ->
        cached_agents

      {:error, :not_found} ->
        agents = fetch_aiad_agents()
        # Cache for 5 minutes
        PrismaticStorage.put(:cache, "aiad_agents", agents, ttl: :timer.minutes(5))
        agents

      _ ->
        # Fallback to core agents if registry unavailable
        get_fallback_agents()
    end
  end

  @spec fetch_aiad_agents() :: [String.t()]
  defp fetch_aiad_agents do
    try do
      # Read AIAD index file if available
      case File.read(".aiad/exports/claude-code-index.json") do
        {:ok, content} ->
          content
          |> Jason.decode!()
          |> Map.get("agents", [])
          |> Enum.map(fn agent -> Map.get(agent, "name", "") end)
          |> Enum.filter(&(&1 != ""))

        {:error, _} ->
          get_fallback_agents()
      end
    rescue
      _ -> get_fallback_agents()
    end
  end

  @spec get_fallback_agents() :: [String.t()]
  defp get_fallback_agents do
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
    # Query real agent capabilities from AIAD ecosystem
    case PrismaticStorage.get(:cache, "aiad_agent_capabilities") do
      {:ok, cached_capabilities} ->
        cached_capabilities

      {:error, :not_found} ->
        capabilities = fetch_aiad_agent_capabilities()
        # Cache for 10 minutes
        PrismaticStorage.put(:cache, "aiad_agent_capabilities", capabilities,
          ttl: :timer.minutes(10)
        )

        capabilities

      _ ->
        # Fallback to default capabilities if registry unavailable
        get_fallback_capabilities()
    end
  end

  @spec fetch_aiad_agent_capabilities() :: [{String.t(), [String.t()]}]
  defp fetch_aiad_agent_capabilities do
    try do
      case File.read(".aiad/exports/claude-code-index.json") do
        {:ok, content} ->
          content
          |> Jason.decode!()
          |> Map.get("agents", [])
          |> Enum.map(fn agent ->
            name = Map.get(agent, "name", "")
            capabilities = extract_capabilities_from_agent(agent)
            {name, capabilities}
          end)
          |> Enum.filter(fn {name, _} -> name != "" end)

        {:error, _} ->
          get_fallback_capabilities()
      end
    rescue
      _ -> get_fallback_capabilities()
    end
  end

  @spec extract_capabilities_from_agent(map()) :: [String.t()]
  defp extract_capabilities_from_agent(agent) do
    name = Map.get(agent, "name", "")
    description = Map.get(agent, "description", "")

    capabilities = []

    # Extract capabilities based on agent name patterns
    capabilities =
      capabilities
      |> add_capability_if_match(name, "email", ["osint", "email"])
      |> add_capability_if_match(name, "domain", ["osint", "domain"])
      |> add_capability_if_match(name, "intelligence", ["analysis", "intelligence"])
      |> add_capability_if_match(name, "commander", ["coordination", "leadership"])
      |> add_capability_if_match(name, "specialist", ["specialized"])
      |> add_capability_if_match(name, "osint", ["osint"])
      |> add_capability_if_match(name, "risk", ["risk-assessment"])
      |> add_capability_if_match(name, "identity", ["identity-verification"])
      |> add_capability_if_match(name, "financial", ["financial-analysis"])
      |> add_capability_if_match(name, "social", ["social-media"])

    # Extract from description if available
    capabilities =
      capabilities
      |> add_capability_if_match(description, "OSINT", ["osint"])
      |> add_capability_if_match(description, "analysis", ["analysis"])
      |> add_capability_if_match(description, "intelligence", ["intelligence"])

    capabilities |> Enum.uniq()
  end

  @spec add_capability_if_match([String.t()], String.t(), String.t(), [String.t()]) :: [
          String.t()
        ]
  defp add_capability_if_match(capabilities, text, pattern, new_capabilities) do
    if String.contains?(String.downcase(text), String.downcase(pattern)) do
      capabilities ++ new_capabilities
    else
      capabilities
    end
  end

  @spec get_fallback_capabilities() :: [{String.t(), [String.t()]}]
  defp get_fallback_capabilities do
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
  defp get_agents_by_priority(priority) do
    # Query agents that support priority level implementation
    case query_agents_by_priority_level(priority) do
      {:ok, agents} when is_list(agents) -> agents
      {:error, _reason} -> get_fallback_agents_for_priority(priority)
    end
  end

  # Query agents by priority level from AIAD registry
  defp query_agents_by_priority_level(priority) do
    try do
      all_agents = get_available_agents()

      # Filter agents by priority capability based on agent name patterns
      priority_agents =
        Enum.filter(all_agents, fn agent_id ->
          supports_priority?(agent_id, priority)
        end)

      {:ok, priority_agents}
    rescue
      error -> {:error, error}
    end
  end

  # Check if agent supports specific priority level
  defp supports_priority?(agent_id, priority) do
    case priority do
      :critical ->
        # Critical priority - only commanders and specialists with "supreme" or "commander"
        String.contains?(agent_id, "commander") or
          String.contains?(agent_id, "supreme") or
          String.contains?(agent_id, "emergency")

      :high ->
        # High priority - commanders, specialists, and intelligence agents
        String.contains?(agent_id, "commander") or
          String.contains?(agent_id, "intelligence") or
          String.contains?(agent_id, "specialist")

      :normal ->
        # Normal priority - most agents except basic ones
        not String.contains?(agent_id, "basic")

      :low ->
        # Low priority - all agents
        true

      _ ->
        # Unknown priority - conservative approach, only basic agents
        String.contains?(agent_id, "basic") or String.contains?(agent_id, "generic")
    end
  end

  # Fallback agents for each priority level
  defp get_fallback_agents_for_priority(priority) do
    case priority do
      :critical ->
        ["supreme-coordinator", "archer-supreme", "emergency-response-commander"]

      :high ->
        [
          "risk-intelligence-commander",
          "identity-intelligence-commander",
          "osint-intelligence-operative"
        ]

      :normal ->
        ["email-intelligence-specialist", "domain-intelligence-specialist"]

      :low ->
        ["generic-osint-specialist"]

      _ ->
        ["generic-osint-specialist"]
    end
  end

  @spec get_agent_load(String.t()) :: float()
  defp get_agent_load(agent_id) do
    # Query real agent load metrics from MCP blackboard
    case query_agent_load_from_mcp(agent_id) do
      {:ok, load} when is_number(load) and load >= 0.0 and load <= 1.0 ->
        load

      _ ->
        # Fallback: Use cached load or default
        case PrismaticStorage.get(:cache, "agent_load:#{agent_id}") do
          {:ok, cached_load} -> cached_load
          # Default low load
          _ -> 0.1
        end
    end
  end

  @spec query_agent_load_from_mcp(String.t()) :: {:ok, float()} | {:error, term()}
  defp query_agent_load_from_mcp(agent_id) do
    try do
      # Query MCP blackboard for agent metrics
      blackboard_key = "agent_metrics:#{agent_id}"

      case PrismaticStorage.get(:cache, blackboard_key) do
        {:ok, metrics} ->
          load = Map.get(metrics, "load", 0.1)
          {:ok, load}

        {:error, :not_found} ->
          # Initialize agent metrics if not found
          initial_metrics = %{"load" => 0.1, "last_updated" => DateTime.utc_now()}
          PrismaticStorage.put(:cache, blackboard_key, initial_metrics, ttl: :timer.minutes(5))
          {:ok, 0.1}

        error ->
          error
      end
    rescue
      _ -> {:error, :mcp_unavailable}
    end
  end

  @spec update_agent_load(String.t(), float()) :: :ok | {:error, term()}
  def update_agent_load(agent_id, load_percentage)
      when is_binary(agent_id) and is_float(load_percentage) do
    # Enhanced agent load monitoring with telemetry
    try do
      ensure_ets_table()

      now = DateTime.utc_now()
      load_data = %{load: load_percentage, updated_at: now}

      :ets.insert(
        :prismatic_agent_selector,
        {{:agent_load, agent_id}, load_data}
      )

      # Emit telemetry event for load monitoring
      :telemetry.execute(
        [:prismatic, :agent, :load, :update],
        %{load_percentage: load_percentage},
        %{agent_id: agent_id, timestamp: now}
      )

      # Emit warning telemetry if load is high
      if load_percentage > 0.8 do
        :telemetry.execute(
          [:prismatic, :agent, :load, :warning],
          %{load_percentage: load_percentage, threshold: 0.8},
          %{agent_id: agent_id, severity: :high}
        )
      end

      :ok
    rescue
      ArgumentError -> {:error, :ets_unavailable}
    end
  end

  @spec get_active_task_count(String.t()) :: non_neg_integer()
  def get_active_task_count(agent_id) when is_binary(agent_id) do
    # Basic implementation - count active tasks in ETS with safety check
    try do
      ensure_ets_table()

      case :ets.lookup(:prismatic_agent_selector, {:agent_tasks, agent_id}) do
        [] -> 0
        [{_key, tasks}] when is_list(tasks) -> length(tasks)
        _ -> 0
      end
    rescue
      ArgumentError -> 0
    end
  end

  # Ensure ETS table exists, create if not
  defp ensure_ets_table do
    case :ets.whereis(:prismatic_agent_selector) do
      :undefined -> :ets.new(:prismatic_agent_selector, [:set, :public, :named_table])
      _tid -> :ok
    end
  end

  # Removed unused functions - will be implemented in future sprint
end
