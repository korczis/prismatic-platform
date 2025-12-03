defmodule PrismaticAgents.Coordination.QueryRefinementCoordinator do
  @moduledoc """
  Advanced multi-agent coordination system for intelligent query refinement.

  Implements sophisticated coordination strategies for /brainstorm, /code, and /orchestrate
  commands, featuring:

  - **Capability-based agent selection** with relevance scoring
  - **Parallel vs sequential consultation** optimization
  - **Consensus building** from diverse agent perspectives
  - **Conflict resolution** through weighted voting and synthesis
  - **Iterative refinement** with user-in-the-loop feedback
  - **Performance optimization** for multi-agent orchestration

  ## Architecture

  The coordinator operates in four phases:

  1. **Query Analysis** - Parse intent, extract requirements, classify complexity
  2. **Agent Selection** - Score and rank agents by relevance and capability
  3. **Execution Strategy** - Determine parallel/sequential execution plan
  4. **Synthesis** - Merge insights, resolve conflicts, build consensus

  ## Coordination Modes

  ### Brainstorm Mode
  - Parallel consultation for maximum diversity
  - Creativity-weighted scoring
  - Divergent thinking encouragement
  - Synthesis through thematic clustering

  ### Code Mode
  - Sequential refinement for technical precision
  - Expertise-weighted scoring
  - Implementation feasibility focus
  - Synthesis through architectural coherence

  ### Orchestrate Mode
  - Hybrid parallel-sequential execution
  - Authority-weighted scoring
  - Cross-domain integration
  - Synthesis through strategic alignment

  ## Example

      # Refine a complex query with multi-agent coordination
      query = %{
        command: :brainstorm,
        original: "How to implement real-time analytics?",
        context: %{domain: "web_analytics", scale: "enterprise"},
        user_preferences: %{detail_level: :high, focus: :implementation}
      }

      {:ok, result} = QueryRefinementCoordinator.refine(query)

      # Result contains:
      # - refined_query: Enhanced query with agent insights
      # - agent_contributions: Individual agent perspectives
      # - consensus_score: Agreement level (0-100)
      # - recommendations: Prioritized action items
      # - conflicts_resolved: How disagreements were handled
  """

  use GenServer
  require Logger

  alias PrismaticAgents.Registry
  alias PrismaticAgents.Coordination.TaskRouter

  @type query_command :: :brainstorm | :code | :orchestrate
  @type coordination_mode :: :parallel | :sequential | :hybrid
  @type agent_score :: %{
          agent_id: String.t(),
          relevance_score: float(),
          capability_match: float(),
          expertise_score: float(),
          availability_score: float(),
          total_score: float()
        }

  @type refinement_result :: %{
          refined_query: String.t(),
          agent_contributions: list(map()),
          consensus_score: float(),
          recommendations: list(String.t()),
          conflicts_resolved: list(map()),
          execution_metadata: map()
        }

  # Scoring weights for different commands
  @brainstorm_weights %{
    relevance: 0.25,
    capability: 0.20,
    expertise: 0.15,
    creativity: 0.25,
    availability: 0.15
  }

  @code_weights %{
    relevance: 0.20,
    capability: 0.30,
    expertise: 0.35,
    creativity: 0.05,
    availability: 0.10
  }

  @orchestrate_weights %{
    relevance: 0.25,
    capability: 0.25,
    expertise: 0.25,
    authority: 0.15,
    availability: 0.10
  }

  # Agent selection thresholds
  @min_agents 3
  @max_agents_parallel 8
  @max_agents_sequential 5
  @min_consensus_score 0.70

  ## Client API

  @doc """
  Starts the Query Refinement Coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, :ok, Keyword.put_new(opts, :name, __MODULE__))
  end

  @doc """
  Refines a query using multi-agent coordination.

  ## Parameters

  - `query` - Query specification map containing:
    - `:command` - Command type (:brainstorm, :code, :orchestrate)
    - `:original` - Original query string
    - `:context` - Domain context and metadata
    - `:user_preferences` - User preferences for refinement
    - `:iteration` - Refinement iteration number (default: 0)

  ## Options

  - `:mode` - Coordination mode (:parallel, :sequential, :hybrid, :auto)
  - `:max_agents` - Maximum number of agents to consult
  - `:min_consensus` - Minimum consensus score required
  - `:timeout` - Maximum execution time in milliseconds
  - `:allow_user_feedback` - Enable user-in-the-loop refinement

  ## Returns

  `{:ok, refinement_result}` or `{:error, reason}`
  """
  @spec refine(map(), keyword()) :: {:ok, refinement_result()} | {:error, term()}
  def refine(query, opts \\ []) do
    GenServer.call(__MODULE__, {:refine, query, opts}, :timer.minutes(10))
  end

  @doc """
  Selects optimal agents for a given query.

  Returns ranked list of agents with relevance scores.
  """
  @spec select_agents(map()) :: {:ok, list(agent_score())} | {:error, term()}
  def select_agents(query) do
    GenServer.call(__MODULE__, {:select_agents, query}, 30_000)
  end

  @doc """
  Determines optimal coordination strategy for query.

  Analyzes query complexity and returns recommended execution mode.
  """
  @spec determine_strategy(map()) :: {:ok, coordination_mode()} | {:error, term()}
  def determine_strategy(query) do
    GenServer.call(__MODULE__, {:determine_strategy, query}, 30_000)
  end

  @doc """
  Gets refinement statistics and performance metrics.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 30_000)
  end

  ## Server Callbacks

  @impl true
  def init(:ok) do
    Logger.info("Query Refinement Coordinator started")

    state = %{
      total_refinements: 0,
      successful_refinements: 0,
      failed_refinements: 0,
      average_consensus_score: 0.0,
      average_agents_consulted: 0.0,
      refinement_history: [],
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    :telemetry.execute(
      [:prismatic_agents, :query_refinement, :started],
      %{count: 1},
      %{}
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:refine, query, opts}, _from, state) do
    Logger.info("Starting query refinement for: #{inspect(query.command)}")

    start_time = System.monotonic_time(:millisecond)

    result =
      with {:ok, analyzed_query} <- analyze_query(query),
           {:ok, selected_agents} <- select_agents_internal(analyzed_query, opts),
           {:ok, strategy} <- determine_strategy_internal(analyzed_query, selected_agents, opts),
           {:ok, agent_results} <- execute_consultation(selected_agents, analyzed_query, strategy, opts),
           {:ok, refined_result} <- synthesize_results(agent_results, analyzed_query, opts) do
        {:ok, refined_result}
      else
        {:error, reason} = error ->
          Logger.error("Query refinement failed: #{inspect(reason)}")
          error
      end

    duration = System.monotonic_time(:millisecond) - start_time

    # Update state and emit telemetry
    new_state = update_refinement_stats(state, result, duration, query)

    event_name =
      case result do
        {:ok, _} -> [:prismatic_agents, :query_refinement, :success]
        {:error, _} -> [:prismatic_agents, :query_refinement, :failure]
      end

    :telemetry.execute(
      event_name,
      %{duration: duration},
      %{command: query.command}
    )

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:select_agents, query}, _from, state) do
    result = select_agents_internal(query, [])
    {:reply, result, state}
  end

  @impl true
  def handle_call({:determine_strategy, query}, _from, state) do
    with {:ok, analyzed_query} <- analyze_query(query),
         {:ok, selected_agents} <- select_agents_internal(analyzed_query, []),
         {:ok, strategy} <- determine_strategy_internal(analyzed_query, selected_agents, []) do
      {:reply, {:ok, strategy}, state}
    else
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    uptime = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at)

    stats = %{
      total_refinements: state.total_refinements,
      successful_refinements: state.successful_refinements,
      failed_refinements: state.failed_refinements,
      success_rate:
        if(state.total_refinements > 0,
          do: state.successful_refinements / state.total_refinements * 100.0,
          else: 0.0
        ),
      average_consensus_score: state.average_consensus_score,
      average_agents_consulted: state.average_agents_consulted,
      uptime_seconds: uptime
    }

    {:reply, {:ok, stats}, state}
  end

  ## Private Functions - Query Analysis

  defp analyze_query(query) do
    analyzed = %{
      original: query,
      command: Map.get(query, :command, :brainstorm),
      intent: extract_intent(query),
      domain: extract_domain(query),
      complexity: assess_complexity(query),
      requirements: extract_requirements(query),
      context: Map.get(query, :context, %{}),
      user_preferences: Map.get(query, :user_preferences, %{}),
      iteration: Map.get(query, :iteration, 0)
    }

    {:ok, analyzed}
  end

  defp extract_intent(query) do
    original = Map.get(query, :original, "")

    cond do
      String.contains?(original, ["how to", "implement", "build", "create"]) -> :implementation
      String.contains?(original, ["why", "explain", "understand", "concept"]) -> :understanding
      String.contains?(original, ["optimize", "improve", "enhance", "better"]) -> :optimization
      String.contains?(original, ["debug", "fix", "solve", "resolve"]) -> :problem_solving
      String.contains?(original, ["design", "architecture", "structure"]) -> :design
      String.contains?(original, ["explore", "discover", "brainstorm", "ideas"]) -> :exploration
      true -> :general
    end
  end

  defp extract_domain(query) do
    context = Map.get(query, :context, %{})
    domain = Map.get(context, :domain)

    if domain do
      domain
    else
      # Infer from query text
      original = Map.get(query, :original, "")

      cond do
        String.contains?(original, ["database", "sql", "postgres", "ecto"]) -> :database
        String.contains?(original, ["web", "http", "api", "phoenix"]) -> :web
        String.contains?(original, ["osint", "intelligence", "reconnaissance"]) -> :osint
        String.contains?(original, ["analytics", "metrics", "dashboard"]) -> :analytics
        String.contains?(original, ["storage", "cache", "persistence"]) -> :storage
        String.contains?(original, ["agent", "coordination", "multi-agent"]) -> :agent_systems
        true -> :general
      end
    end
  end

  defp assess_complexity(query) do
    original = Map.get(query, :original, "")
    requirements = extract_requirements(query)

    # Complexity scoring
    word_count = original |> String.split() |> length()
    requirement_count = length(requirements)
    has_constraints = String.contains?(original, ["must", "require", "need", "should"])
    multi_domain = requirement_count > 3

    score =
      cond do
        word_count > 50 or requirement_count > 5 or multi_domain -> :high
        word_count > 20 or requirement_count > 2 or has_constraints -> :medium
        true -> :low
      end

    score
  end

  defp extract_requirements(query) do
    original = Map.get(query, :original, "")
    context = Map.get(query, :context, %{})

    # Extract explicit requirements from context
    explicit_reqs = Map.get(context, :requirements, [])

    # Infer requirements from query text
    inferred_reqs =
      []
      |> maybe_add_requirement(String.contains?(original, ["real-time", "live"]), "real_time")
      |> maybe_add_requirement(String.contains?(original, ["scalable", "scale"]), "scalability")
      |> maybe_add_requirement(String.contains?(original, ["secure", "security"]), "security")
      |> maybe_add_requirement(String.contains?(original, ["fast", "performance"]), "performance")
      |> maybe_add_requirement(String.contains?(original, ["test", "testing"]), "testing")
      |> maybe_add_requirement(String.contains?(original, ["deploy", "production"]), "deployment")

    Enum.uniq(explicit_reqs ++ inferred_reqs)
  end

  defp maybe_add_requirement(reqs, condition, requirement) do
    if condition, do: [requirement | reqs], else: reqs
  end

  ## Private Functions - Agent Selection

  defp select_agents_internal(query, opts) do
    command = query.command
    max_agents = Keyword.get(opts, :max_agents, get_max_agents_for_command(command))

    # Get all available agents
    {:ok, all_agents} = Registry.list_all_agents()

    # Score each agent for relevance to query
    scored_agents =
      all_agents
      |> Enum.map(&score_agent(&1, query))
      |> Enum.filter(&(&1.total_score > 0.3)) # Minimum threshold
      |> Enum.sort_by(& &1.total_score, :desc)
      |> Enum.take(max_agents)

    if length(scored_agents) >= @min_agents do
      {:ok, scored_agents}
    else
      {:error, :insufficient_capable_agents}
    end
  end

  defp score_agent(agent, query) do
    weights = get_scoring_weights(query.command)

    relevance_score = calculate_relevance_score(agent, query)
    capability_score = calculate_capability_score(agent, query)
    expertise_score = calculate_expertise_score(agent, query)
    availability_score = calculate_availability_score(agent)
    command_specific_score = calculate_command_specific_score(agent, query)

    total_score =
      relevance_score * weights.relevance +
        capability_score * weights.capability +
        expertise_score * weights.expertise +
        availability_score * weights.availability +
        command_specific_score * get_command_specific_weight(weights)

    %{
      agent_id: agent.id,
      agent_name: agent.name,
      relevance_score: relevance_score,
      capability_match: capability_score,
      expertise_score: expertise_score,
      availability_score: availability_score,
      command_specific_score: command_specific_score,
      total_score: total_score,
      metadata: %{
        domain: agent.domain,
        capabilities: agent.capabilities,
        authority_level: Map.get(agent, :authority_level, :standard)
      }
    }
  end

  defp calculate_relevance_score(agent, query) do
    # Check if agent domain matches query domain
    domain_match = agent.domain == query.domain
    subdomain_match = domain_related?(agent.domain, query.domain)

    # Check if agent capabilities match query requirements
    capability_overlap =
      MapSet.intersection(
        MapSet.new(agent.capabilities),
        MapSet.new(query.requirements)
      )
      |> MapSet.size()

    capability_ratio =
      if length(query.requirements) > 0 do
        capability_overlap / length(query.requirements)
      else
        0.5
      end

    score =
      cond do
        domain_match -> 1.0
        subdomain_match -> 0.7
        capability_ratio > 0.5 -> 0.6
        capability_ratio > 0 -> 0.4
        true -> 0.2
      end

    score
  end

  defp calculate_capability_score(agent, query) do
    # Score based on how well agent capabilities match requirements
    required_caps = MapSet.new(query.requirements)
    agent_caps = MapSet.new(agent.capabilities)

    matched = MapSet.intersection(required_caps, agent_caps) |> MapSet.size()
    total = MapSet.size(required_caps)

    if total > 0, do: matched / total, else: 0.5
  end

  defp calculate_expertise_score(agent, query) do
    # Score based on agent authority level and specialization
    authority_score =
      case Map.get(agent, :authority_level, :standard) do
        :supreme -> 1.0
        :strategic -> 0.9
        :tactical -> 0.8
        :specialist -> 0.7
        :standard -> 0.5
      end

    # Boost for complexity match
    complexity_match =
      case {query.complexity, authority_score} do
        {:high, score} when score >= 0.8 -> 1.0
        {:medium, score} when score >= 0.6 -> 1.0
        {:low, _} -> 1.0
        _ -> 0.7
      end

    authority_score * complexity_match
  end

  defp calculate_availability_score(agent) do
    case agent.status do
      :idle -> 1.0
      :available -> 0.9
      :busy -> 0.5
      :unavailable -> 0.0
      _ -> 0.7
    end
  end

  defp calculate_command_specific_score(agent, query) do
    case query.command do
      :brainstorm ->
        # Favor agents with creative/exploratory capabilities
        if "creative_thinking" in agent.capabilities or "brainstorming" in agent.capabilities do
          1.0
        else
          0.5
        end

      :code ->
        # Favor agents with implementation expertise
        if "implementation" in agent.capabilities or "code_generation" in agent.capabilities do
          1.0
        else
          0.5
        end

      :orchestrate ->
        # Favor high-authority agents
        case Map.get(agent, :authority_level, :standard) do
          :supreme -> 1.0
          :strategic -> 0.9
          :tactical -> 0.7
          _ -> 0.4
        end

      _ ->
        0.5
    end
  end

  defp domain_related?(agent_domain, query_domain) do
    # Define domain relationships
    related_domains = %{
      database: [:storage, :analytics],
      storage: [:database, :cache],
      web: [:api, :frontend, :backend],
      osint: [:intelligence, :reconnaissance],
      analytics: [:database, :business_intelligence]
    }

    related = Map.get(related_domains, agent_domain, [])
    query_domain in related
  end

  defp get_scoring_weights(:brainstorm), do: @brainstorm_weights
  defp get_scoring_weights(:code), do: @code_weights
  defp get_scoring_weights(:orchestrate), do: @orchestrate_weights
  defp get_scoring_weights(_), do: @brainstorm_weights

  defp get_command_specific_weight(weights) do
    Map.get(weights, :creativity, Map.get(weights, :authority, 0.15))
  end

  defp get_max_agents_for_command(:brainstorm), do: @max_agents_parallel
  defp get_max_agents_for_command(:code), do: @max_agents_sequential
  defp get_max_agents_for_command(:orchestrate), do: @max_agents_parallel
  defp get_max_agents_for_command(_), do: @min_agents

  ## Private Functions - Strategy Determination

  defp determine_strategy_internal(query, agents, opts) do
    mode = Keyword.get(opts, :mode, :auto)

    strategy =
      case mode do
        :auto -> auto_determine_strategy(query, agents)
        explicit_mode -> explicit_mode
      end

    {:ok, strategy}
  end

  defp auto_determine_strategy(query, agents) do
    # Determine optimal strategy based on query and agents
    case {query.command, query.complexity, length(agents)} do
      {:brainstorm, _, _} -> :parallel
      {:code, :high, n} when n > 3 -> :hybrid
      {:code, _, _} -> :sequential
      {:orchestrate, _, n} when n > 5 -> :hybrid
      {:orchestrate, _, _} -> :parallel
      {_, :high, n} when n > 4 -> :hybrid
      {_, _, n} when n > 6 -> :parallel
      _ -> :sequential
    end
  end

  ## Private Functions - Consultation Execution

  defp execute_consultation(agents, query, strategy, opts) do
    timeout = Keyword.get(opts, :timeout, :timer.minutes(5))

    case strategy do
      :parallel ->
        execute_parallel_consultation(agents, query, timeout)

      :sequential ->
        execute_sequential_consultation(agents, query, timeout)

      :hybrid ->
        execute_hybrid_consultation(agents, query, timeout)
    end
  end

  defp execute_parallel_consultation(agents, query, timeout) do
    Logger.info("Executing parallel consultation with #{length(agents)} agents")

    # Execute all agents in parallel
    tasks =
      Enum.map(agents, fn agent ->
        Task.async(fn ->
          consult_agent(agent, query, timeout)
        end)
      end)

    # Wait for all results
    results =
      Task.await_many(tasks, timeout)
      |> Enum.filter(&match?({:ok, _}, &1))
      |> Enum.map(fn {:ok, result} -> result end)

    if length(results) >= @min_agents do
      {:ok, results}
    else
      {:error, :insufficient_responses}
    end
  end

  defp execute_sequential_consultation(agents, query, timeout) do
    Logger.info("Executing sequential consultation with #{length(agents)} agents")

    # Build context iteratively
    initial_context = %{
      query: query,
      refinements: [],
      insights: []
    }

    results =
      Enum.reduce_while(agents, {:ok, initial_context}, fn agent, {:ok, context} ->
        # Each agent builds on previous agent insights
        enriched_query = enrich_query_with_context(query, context)

        case consult_agent(agent, enriched_query, timeout) do
          {:ok, result} ->
            updated_context = %{
              context
              | refinements: [result.refinement | context.refinements],
                insights: context.insights ++ result.insights
            }

            {:cont, {:ok, updated_context}}

          {:error, _reason} ->
            # Continue with remaining agents even if one fails
            {:cont, {:ok, context}}
        end
      end)

    case results do
      {:ok, final_context} ->
        # Convert context to agent results format
        agent_results =
          final_context.refinements
          |> Enum.reverse()
          |> Enum.with_index()
          |> Enum.map(fn {refinement, idx} ->
            %{
              agent_id: Enum.at(agents, idx).agent_id,
              refinement: refinement,
              insights: Enum.slice(final_context.insights, idx * 2, 2)
            }
          end)

        {:ok, agent_results}

      error ->
        error
    end
  end

  defp execute_hybrid_consultation(agents, query, timeout) do
    Logger.info("Executing hybrid consultation with #{length(agents)} agents")

    # Split agents into groups: high-priority (sequential), others (parallel)
    {priority_agents, regular_agents} =
      Enum.split_with(agents, fn agent ->
        agent.total_score > 0.8 or agent.metadata.authority_level in [:supreme, :strategic]
      end)

    # Phase 1: Sequential consultation with priority agents
    phase1_result =
      if length(priority_agents) > 0 do
        execute_sequential_consultation(priority_agents, query, div(timeout, 2))
      else
        {:ok, []}
      end

    case phase1_result do
      {:ok, priority_results} ->
        # Phase 2: Parallel consultation with regular agents using priority insights
        context = build_context_from_results(priority_results)
        enriched_query = enrich_query_with_context(query, context)

        phase2_result =
          if length(regular_agents) > 0 do
            execute_parallel_consultation(regular_agents, enriched_query, div(timeout, 2))
          else
            {:ok, []}
          end

        case phase2_result do
          {:ok, regular_results} ->
            {:ok, priority_results ++ regular_results}

          error ->
            # Return priority results even if phase 2 fails
            if length(priority_results) >= @min_agents do
              {:ok, priority_results}
            else
              error
            end
        end

      error ->
        error
    end
  end

  defp consult_agent(agent, query, timeout) do
    Logger.debug("Consulting agent: #{agent.agent_id}")

    # Prepare agent-specific task
    task = %{
      type: "query_refinement",
      command: query.command,
      query: query.original,
      context: query.context,
      requirements: query.requirements,
      agent_role: determine_agent_role(agent, query)
    }

    # Execute via TaskRouter
    case TaskRouter.route_and_execute(task, timeout: timeout, agent_id: agent.agent_id) do
      {:ok, result} ->
        {:ok,
         %{
           agent_id: agent.agent_id,
           agent_name: agent.agent_name,
           refinement: extract_refinement(result),
           insights: extract_insights(result),
           confidence: extract_confidence(result),
           metadata: agent.metadata
         }}

      error ->
        Logger.warning("Agent #{agent.agent_id} consultation failed: #{inspect(error)}")
        error
    end
  end

  defp determine_agent_role(_agent, query) do
    case query.command do
      :brainstorm -> "idea_contributor"
      :code -> "implementation_expert"
      :orchestrate -> "strategic_advisor"
      _ -> "consultant"
    end
  end

  defp enrich_query_with_context(query, context) do
    previous_insights = Map.get(context, :insights, [])
    previous_refinements = Map.get(context, :refinements, [])

    enriched_context =
      Map.merge(query.context, %{
        previous_insights: previous_insights,
        previous_refinements: previous_refinements
      })

    %{query | context: enriched_context}
  end

  defp build_context_from_results(results) do
    %{
      insights: Enum.flat_map(results, & &1.insights),
      refinements: Enum.map(results, & &1.refinement)
    }
  end

  defp extract_refinement(result) do
    Map.get(result, :refinement, Map.get(result, :output, ""))
  end

  defp extract_insights(result) do
    Map.get(result, :insights, [])
  end

  defp extract_confidence(result) do
    Map.get(result, :confidence, 0.75)
  end

  ## Private Functions - Result Synthesis

  defp synthesize_results(agent_results, query, opts) do
    Logger.info("Synthesizing results from #{length(agent_results)} agents")

    min_consensus = Keyword.get(opts, :min_consensus, @min_consensus_score)

    # Extract all refinements and insights
    refinements = Enum.map(agent_results, & &1.refinement)
    _all_insights = Enum.flat_map(agent_results, & &1.insights)

    # Build consensus
    {refined_query, consensus_score} = build_consensus(refinements, agent_results, query)

    # Identify and resolve conflicts
    conflicts = identify_conflicts(agent_results, query)
    resolved_conflicts = resolve_conflicts(conflicts, agent_results)

    # Generate recommendations
    recommendations = generate_recommendations(agent_results, query)

    # Check if consensus meets threshold
    if consensus_score >= min_consensus do
      result = %{
        refined_query: refined_query,
        agent_contributions: agent_results,
        consensus_score: consensus_score,
        recommendations: recommendations,
        conflicts_resolved: resolved_conflicts,
        execution_metadata: %{
          agents_consulted: length(agent_results),
          consensus_threshold: min_consensus,
          query_complexity: query.complexity,
          iteration: query.iteration
        }
      }

      {:ok, result}
    else
      # Insufficient consensus - may need user input
      {:error,
       {:insufficient_consensus,
        %{
          achieved: consensus_score,
          required: min_consensus,
          partial_result: %{
            refinements: refinements,
            conflicts: conflicts,
            recommendations: recommendations
          }
        }}}
    end
  end

  defp build_consensus(refinements, agent_results, query) do
    # Use weighted voting based on agent scores and confidence
    _weighted_refinements =
      agent_results
      |> Enum.map(fn result ->
        weight = result.confidence * result.metadata.authority_weight
        {result.refinement, weight}
      end)

    # Find most common themes/elements
    common_elements = extract_common_elements(refinements)

    # Synthesize into unified refinement
    synthesized_query = synthesize_unified_query(common_elements, refinements, query)

    # Calculate consensus score
    consensus_score = calculate_consensus_score(refinements, synthesized_query)

    {synthesized_query, consensus_score}
  end

  defp extract_common_elements(refinements) do
    # Extract common themes, requirements, suggestions
    all_words =
      refinements
      |> Enum.flat_map(&String.split(&1, ~r/\s+/))
      |> Enum.map(&String.downcase/1)
      |> Enum.frequencies()

    # Find words/phrases mentioned by multiple refinements
    common_threshold = max(2, div(length(refinements), 2))

    all_words
    |> Enum.filter(fn {_word, count} -> count >= common_threshold end)
    |> Enum.map(fn {word, _count} -> word end)
  end

  defp synthesize_unified_query(common_elements, _refinements, original_query) do
    # Combine original query with common insights
    base = original_query.original

    # Add most common suggestions
    enhancements =
      common_elements
      |> Enum.take(5)
      |> Enum.join(", ")

    if String.length(enhancements) > 0 do
      "#{base} (considering: #{enhancements})"
    else
      base
    end
  end

  defp calculate_consensus_score(refinements, synthesized_query) do
    # Calculate how well synthesized query represents all refinements
    if Enum.empty?(refinements) do
      0.0
    else
      similarities =
        Enum.map(refinements, fn ref ->
          calculate_similarity(ref, synthesized_query)
        end)

      Enum.sum(similarities) / length(similarities)
    end
  end

  defp calculate_similarity(text1, text2) do
    # Simple word overlap similarity
    words1 = text1 |> String.downcase() |> String.split() |> MapSet.new()
    words2 = text2 |> String.downcase() |> String.split() |> MapSet.new()

    intersection = MapSet.intersection(words1, words2) |> MapSet.size()
    union = MapSet.union(words1, words2) |> MapSet.size()

    if union > 0, do: intersection / union, else: 0.0
  end

  defp identify_conflicts(agent_results, _query) do
    # Find contradicting recommendations or insights
    # Group by similar insights and find disagreements
    insights_by_topic =
      agent_results
      |> Enum.flat_map(fn result ->
        Enum.map(result.insights, &{&1, result.agent_id})
      end)
      |> Enum.group_by(fn {insight, _agent} ->
        # Simple topic extraction
        insight |> String.split() |> Enum.take(3) |> Enum.join(" ")
      end)

    # Find topics with conflicting views
    conflicts =
      insights_by_topic
      |> Enum.filter(fn {_topic, insights} -> length(insights) >= 2 end)
      |> Enum.filter(fn {_topic, insights} ->
        # Check if insights contradict
        has_contradiction?(insights)
      end)
      |> Enum.map(fn {topic, insights} ->
        %{
          topic: topic,
          conflicting_views: insights,
          severity: calculate_conflict_severity(insights)
        }
      end)

    conflicts
  end

  defp has_contradiction?(insights) do
    # Simple contradiction detection - check for opposing keywords
    opposing_pairs = [
      {"should", "should not"},
      {"yes", "no"},
      {"use", "avoid"},
      {"recommended", "not recommended"}
    ]

    texts = Enum.map(insights, fn {text, _agent} -> String.downcase(text) end)

    Enum.any?(opposing_pairs, fn {word1, word2} ->
      Enum.any?(texts, &String.contains?(&1, word1)) and
        Enum.any?(texts, &String.contains?(&1, word2))
    end)
  end

  defp calculate_conflict_severity(insights) do
    # Higher severity if high-authority agents disagree
    # For now, simple count-based severity
    case length(insights) do
      n when n >= 4 -> :high
      n when n >= 2 -> :medium
      _ -> :low
    end
  end

  defp resolve_conflicts(conflicts, agent_results) do
    # Resolve conflicts using weighted voting
    Enum.map(conflicts, fn conflict ->
      resolution = resolve_single_conflict(conflict, agent_results)

      %{
        topic: conflict.topic,
        severity: conflict.severity,
        conflicting_views: conflict.conflicting_views,
        resolution: resolution
      }
    end)
  end

  defp resolve_single_conflict(conflict, agent_results) do
    # Weight votes by agent authority and confidence
    view_weights =
      conflict.conflicting_views
      |> Enum.map(fn {view, agent_id} ->
        agent = Enum.find(agent_results, &(&1.agent_id == agent_id))

        weight =
          if agent do
            authority_weight =
              case agent.metadata.authority_level do
                :supreme -> 3.0
                :strategic -> 2.5
                :tactical -> 2.0
                :specialist -> 1.5
                _ -> 1.0
              end

            confidence_weight = agent.confidence
            authority_weight * confidence_weight
          else
            1.0
          end

        {view, weight}
      end)

    # Select view with highest total weight
    {winning_view, _weight} = Enum.max_by(view_weights, fn {_view, weight} -> weight end)

    winning_view
  end

  defp generate_recommendations(agent_results, _query) do
    # Extract and prioritize recommendations from all agents
    all_recommendations =
      agent_results
      |> Enum.flat_map(fn result ->
        insights = result.insights

        Enum.map(insights, fn insight ->
          %{
            recommendation: insight,
            agent_id: result.agent_id,
            confidence: result.confidence,
            authority: get_authority_score(result.metadata.authority_level)
          }
        end)
      end)

    # Score and rank recommendations
    all_recommendations
    |> Enum.map(fn rec ->
      score = rec.confidence * rec.authority
      {rec.recommendation, score}
    end)
    |> Enum.sort_by(fn {_rec, score} -> score end, :desc)
    |> Enum.take(10)
    |> Enum.map(fn {rec, _score} -> rec end)
  end

  defp get_authority_score(level) do
    case level do
      :supreme -> 3.0
      :strategic -> 2.5
      :tactical -> 2.0
      :specialist -> 1.5
      _ -> 1.0
    end
  end

  ## Private Functions - State Management

  defp update_refinement_stats(state, result, duration, query) do
    {successful, failed} =
      case result do
        {:ok, _refinement_result} ->
          {state.successful_refinements + 1, state.failed_refinements}

        {:error, _} ->
          {state.successful_refinements, state.failed_refinements + 1}
      end

    total = state.total_refinements + 1

    new_avg_consensus =
      case result do
        {:ok, refinement_result} ->
          (state.average_consensus_score * state.total_refinements + refinement_result.consensus_score) /
            total

        _ ->
          state.average_consensus_score
      end

    new_avg_agents =
      case result do
        {:ok, refinement_result} ->
          (state.average_agents_consulted * state.total_refinements +
             refinement_result.execution_metadata.agents_consulted) / total

        _ ->
          state.average_agents_consulted
      end

    # Keep limited history
    history_entry = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      command: query.command,
      success: match?({:ok, _}, result),
      duration: duration
    }

    new_history = [history_entry | Enum.take(state.refinement_history, 99)]

    %{
      state
      | total_refinements: total,
        successful_refinements: successful,
        failed_refinements: failed,
        average_consensus_score: new_avg_consensus,
        average_agents_consulted: new_avg_agents,
        refinement_history: new_history
    }
  end
end
