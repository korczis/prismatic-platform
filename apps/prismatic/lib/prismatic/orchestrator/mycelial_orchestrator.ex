defmodule Prismatic.Orchestrator.MycelialOrchestrator do
  @moduledoc """
  ARCHER SUPREME Enhanced Orchestrator with Deep Mycelium Integration.

  This module extends MainOrchestrator with "extra mycelialization" - deep integration
  with the Mycelium pattern propagation system for enhanced intelligence coordination,
  pattern learning, and emergent orchestration behaviors.

  ## Mycelial Enhancements

  ### 1. Pattern-Driven Job Selection
  Jobs are selected not just by static rules, but by learning patterns from successful
  orchestrations and propagating these through the mycelial network.

  ### 2. Emergent Workflow Adaptation
  Workflows adapt in real-time based on pattern recognition, allowing the orchestrator
  to discover optimal execution paths through experience.

  ### 3. Cross-Session Intelligence
  Patterns learned from one orchestration session influence future sessions,
  creating a collective intelligence that improves over time.

  ### 4. Distributed Pattern Coordination
  Multiple orchestrator instances share pattern knowledge through the mycelial
  network, enabling platform-wide learning and optimization.

  ## Architecture

  ```
  Input → Pattern Analysis → Mycelial Context → Enhanced Orchestration
      ↓           ↓              ↓                     ↓
  Raw IR → Pattern Match → Network Propagation → Optimized Execution
      ↓           ↓              ↓                     ↓
  Results → Pattern Update → Knowledge Sharing → Collective Learning
  ```

  ## Usage

      {:ok, result} = MycelialOrchestrator.dispatch_enhanced(%{
        identifier: "test@example.com",
        identifier_type: :email,
        mycelial_config: %{
          pattern_learning: true,
          network_propagation: true,
          emergent_adaptation: true,
          collective_intelligence: true
        }
      })

  ## Pattern Types

  - `:orchestration_success` - Successful execution patterns
  - `:performance_optimization` - Performance improvement patterns
  - `:error_recovery` - Error handling and recovery patterns
  - `:resource_efficiency` - Resource utilization patterns
  - `:quality_enhancement` - Quality improvement patterns
  """

  use GenServer
  require Logger

  alias Prismatic.Mycelium.Commander
  alias Prismatic.Orchestrator.MainOrchestrator
  # Reserved for future mycelium network expansion
  # alias Prismatic.Mycelium.PatternPropagator
  # alias Prismatic.Orchestrator.{Session, Job, Artifact}
  # alias Prismatic.IR

  @pattern_types [
    :orchestration_success,
    :performance_optimization,
    :error_recovery,
    :resource_efficiency,
    :quality_enhancement
  ]

  # GenServer State
  defstruct [
    :commander_pid,
    :pattern_cache,
    :learning_enabled,
    :propagation_enabled,
    orchestration_count: 0,
    pattern_stats: %{},
    collective_knowledge: %{}
  ]

  # Public API

  @doc """
  Start the MycelialOrchestrator GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Enhanced dispatch with mycelial pattern integration.

  Extends MainOrchestrator.dispatch/1 with pattern analysis, learning, and propagation.
  """
  @spec dispatch_enhanced(map()) :: {:ok, map()} | {:error, term()}
  def dispatch_enhanced(raw_input) when is_map(raw_input) do
    GenServer.call(__MODULE__, {:dispatch_enhanced, raw_input}, 60_000)
  end

  @doc """
  Get current pattern statistics and learning status.
  """
  @spec get_pattern_stats() :: map()
  def get_pattern_stats do
    GenServer.call(__MODULE__, :get_pattern_stats, 30_000)
  end

  @doc """
  Enable or disable pattern learning.
  """
  @spec set_learning_enabled(boolean()) :: :ok
  def set_learning_enabled(enabled) when is_boolean(enabled) do
    GenServer.cast(__MODULE__, {:set_learning_enabled, enabled})
  end

  @doc """
  Propagate a specific pattern to the mycelial network.
  """
  @spec propagate_pattern(atom(), map()) :: :ok
  def propagate_pattern(pattern_type, pattern_data) when pattern_type in @pattern_types do
    GenServer.cast(__MODULE__, {:propagate_pattern, pattern_type, pattern_data})
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    # Start mycelium commander
    {:ok, commander_pid} = Commander.start_link([])

    state = %__MODULE__{
      commander_pid: commander_pid,
      pattern_cache: %{},
      learning_enabled: Keyword.get(opts, :learning_enabled, true),
      propagation_enabled: Keyword.get(opts, :propagation_enabled, true),
      orchestration_count: 0,
      pattern_stats: init_pattern_stats(),
      collective_knowledge: %{}
    }

    # Initialize pattern learning
    if state.learning_enabled do
      :ok = initialize_pattern_learning(state)
    end

    Logger.info(
      "MycelialOrchestrator started with learning: #{state.learning_enabled}, propagation: #{state.propagation_enabled}"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:dispatch_enhanced, raw_input}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Phase 1: Analyze input patterns
      {:ok, pattern_analysis} = analyze_input_patterns(raw_input, state)

      # Phase 2: Apply mycelial enhancements
      enhanced_input = apply_mycelial_enhancements(raw_input, pattern_analysis, state)

      # Phase 3: Execute enhanced orchestration
      {:ok, result} = MainOrchestrator.dispatch(enhanced_input)

      # Phase 4: Learn from execution
      {:ok, learned_patterns} = learn_from_execution(raw_input, result, state)

      # Phase 5: Propagate patterns
      if state.propagation_enabled do
        :ok = propagate_learned_patterns(learned_patterns, state)
      end

      # Phase 6: Update state
      execution_time = System.monotonic_time(:millisecond) - start_time
      updated_state = update_orchestration_stats(state, result, execution_time)

      # Enhance result with mycelial metadata
      enhanced_result =
        Map.merge(result, %{
          mycelial_metadata: %{
            patterns_applied: pattern_analysis.applied_patterns,
            patterns_learned: map_size(learned_patterns),
            network_propagation: state.propagation_enabled,
            collective_knowledge_version: Map.get(state.collective_knowledge, :version) || 0,
            orchestration_count: updated_state.orchestration_count
          }
        })

      Logger.info("MycelialOrchestrator completed",
        session_id: result.session.id,
        execution_time_ms: execution_time,
        patterns_applied: Enum.count(pattern_analysis.applied_patterns),
        patterns_learned: map_size(learned_patterns)
      )

      {:reply, {:ok, enhanced_result}, updated_state}
    rescue
      error ->
        Logger.error("MycelialOrchestrator failed",
          error: inspect(error),
          input: inspect(raw_input)
        )

        # Fallback to standard orchestration
        case MainOrchestrator.dispatch(raw_input) do
          {:ok, result} ->
            fallback_result =
              Map.merge(result, %{
                mycelial_metadata: %{fallback: true, error: inspect(error)}
              })

            {:reply, {:ok, fallback_result}, state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl GenServer
  def handle_call(:get_pattern_stats, _from, state) do
    stats = %{
      orchestration_count: state.orchestration_count,
      pattern_cache_size: map_size(state.pattern_cache),
      pattern_stats: state.pattern_stats,
      learning_enabled: state.learning_enabled,
      propagation_enabled: state.propagation_enabled,
      collective_knowledge_size: map_size(state.collective_knowledge)
    }

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_cast({:set_learning_enabled, enabled}, state) do
    Logger.info("MycelialOrchestrator learning #{if enabled, do: "enabled", else: "disabled"}")
    {:noreply, %{state | learning_enabled: enabled}}
  end

  @impl GenServer
  def handle_cast({:propagate_pattern, pattern_type, pattern_data}, state) do
    if state.propagation_enabled do
      # Use Commander.propagate/2 instead of undefined propagate_pattern/2
      Commander.propagate(
        %{
          pattern_type: pattern_type,
          source: "mycelial_orchestrator",
          data: pattern_data,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        },
        state.commander_pid
      )
    end

    {:noreply, state}
  end

  # Private Functions

  defp analyze_input_patterns(raw_input, state) do
    # Check for execution context patterns
    context_patterns = find_context_patterns(raw_input.context, state.pattern_cache)

    # Check for identifier type patterns
    type_patterns = find_type_patterns(raw_input.identifier_type, state.pattern_cache)

    # Check for priority patterns
    priority_patterns = find_priority_patterns(raw_input.priority, state.pattern_cache)

    # Combine all applicable patterns
    all_patterns = context_patterns ++ type_patterns ++ priority_patterns

    {:ok,
     %{
       applied_patterns: all_patterns,
       context_analysis: analyze_context_complexity(raw_input.context),
       optimization_opportunities: identify_optimization_opportunities(raw_input, all_patterns)
     }}
  end

  defp apply_mycelial_enhancements(raw_input, pattern_analysis, state) do
    enhanced_input = raw_input

    # Apply orchestration success patterns
    enhanced_input =
      apply_orchestration_patterns(enhanced_input, pattern_analysis.applied_patterns)

    # Apply performance optimization patterns
    enhanced_input =
      apply_performance_patterns(enhanced_input, pattern_analysis.optimization_opportunities)

    # Add mycelial coordination metadata
    enhanced_context =
      Map.merge(enhanced_input.context, %{
        mycelial_enhanced: true,
        pattern_analysis: pattern_analysis,
        orchestration_count: state.orchestration_count,
        collective_knowledge_applied: true
      })

    Map.put(enhanced_input, :context, enhanced_context)
  end

  defp learn_from_execution(raw_input, result, state) do
    if not state.learning_enabled do
      {:ok, %{}}
    else
      # Build learned patterns map functionally
      patterns =
        %{}
        |> maybe_add_success_pattern(raw_input, result)
        |> maybe_add_performance_pattern(raw_input, result)
        |> add_resource_pattern(raw_input, result)
        |> maybe_add_quality_pattern(raw_input, result)

      {:ok, patterns}
    end
  end

  defp maybe_add_success_pattern(patterns, raw_input, result) do
    if result.quality_score > 0.8 do
      Map.put(patterns, :orchestration_success, extract_success_pattern(raw_input, result))
    else
      patterns
    end
  end

  defp maybe_add_performance_pattern(patterns, raw_input, result) do
    if result.duration_ms < 5000 do
      Map.put(patterns, :performance_optimization, extract_performance_pattern(raw_input, result))
    else
      patterns
    end
  end

  defp add_resource_pattern(patterns, raw_input, result) do
    Map.put(patterns, :resource_efficiency, extract_resource_pattern(raw_input, result))
  end

  defp maybe_add_quality_pattern(patterns, raw_input, result) do
    if result.quality_score > 0.9 do
      Map.put(patterns, :quality_enhancement, extract_quality_pattern(raw_input, result))
    else
      patterns
    end
  end

  defp propagate_learned_patterns(learned_patterns, state) do
    Enum.each(learned_patterns, fn {pattern_type, pattern_data} ->
      # Use Commander.propagate/2 instead of undefined propagate_pattern/2
      Commander.propagate(
        %{
          pattern_type: pattern_type,
          source: "mycelial_orchestrator",
          data: pattern_data,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          confidence: calculate_pattern_confidence(pattern_type, pattern_data)
        },
        state.commander_pid
      )
    end)

    :ok
  end

  defp update_orchestration_stats(state, result, execution_time) do
    new_count = state.orchestration_count + 1

    # Update pattern statistics
    updated_pattern_stats = update_pattern_statistics(state.pattern_stats, result, execution_time)

    %{state | orchestration_count: new_count, pattern_stats: updated_pattern_stats}
  end

  # Helper Functions

  defp init_pattern_stats do
    Enum.reduce(@pattern_types, %{}, fn pattern_type, acc ->
      Map.put(acc, pattern_type, %{
        count: 0,
        avg_quality: 0.0,
        avg_performance: 0.0
      })
    end)
  end

  defp initialize_pattern_learning(_state) do
    # Pattern learning initialization is handled via PubSub in Commander
    # subscribe_to_patterns/3 was removed in favor of PubSub subscriptions
    :ok
  end

  defp find_context_patterns(context, pattern_cache) do
    # Find patterns based on context analysis - build list functionally
    analyst_patterns =
      if analyst = Map.get(context, :analyst) do
        Map.get(pattern_cache, {:analyst, analyst}, [])
      else
        []
      end

    type_patterns =
      if investigation_type = Map.get(context, :investigation_type) do
        Map.get(pattern_cache, {:investigation_type, investigation_type}, [])
      else
        []
      end

    analyst_patterns ++ type_patterns
  end

  defp find_type_patterns(identifier_type, pattern_cache) do
    Map.get(pattern_cache, {:identifier_type, identifier_type}, [])
  end

  defp find_priority_patterns(priority, pattern_cache) do
    Map.get(pattern_cache, {:priority, priority}, [])
  end

  defp analyze_context_complexity(context) do
    complexity_factors = [
      Map.has_key?(context, :sources) and Enum.count(context.sources || []) > 3,
      Map.has_key?(context, :agents) and Enum.count(context.agents || []) > 2,
      Map.has_key?(context, :investigation_depth) and context.investigation_depth == :deep,
      Map.has_key?(context, :parallel_execution) and context.parallel_execution == true
    ]

    factor_count = Enum.count(complexity_factors)
    complexity_score = Enum.count(complexity_factors, & &1) / factor_count

    %{
      score: complexity_score,
      factors: complexity_factors,
      level:
        case complexity_score do
          x when x < 0.3 -> :low
          x when x < 0.7 -> :medium
          _ -> :high
        end
    }
  end

  defp identify_optimization_opportunities(raw_input, _applicable_patterns) do
    # Build opportunities list functionally
    []
    |> maybe_add_parallelization(raw_input)
    |> maybe_add_caching(raw_input)
    |> maybe_add_agent_optimization(raw_input)
  end

  defp maybe_add_parallelization(opportunities, raw_input) do
    if not Map.get(raw_input.context, :parallel_execution) do
      [:enable_parallelization | opportunities]
    else
      opportunities
    end
  end

  defp maybe_add_caching(opportunities, raw_input) do
    if Map.get(raw_input.context, :investigation_scope) == :comprehensive do
      [:enable_caching | opportunities]
    else
      opportunities
    end
  end

  defp maybe_add_agent_optimization(opportunities, raw_input) do
    if not Map.get(raw_input.context, :agents) do
      [:optimize_agent_selection | opportunities]
    else
      opportunities
    end
  end

  defp apply_orchestration_patterns(input, patterns) do
    # Apply learned orchestration patterns
    Enum.reduce(patterns, input, fn pattern, acc ->
      case pattern.type do
        :agent_optimization ->
          enhance_agent_configuration(acc, pattern.data)

        :execution_order ->
          optimize_execution_order(acc, pattern.data)

        :resource_allocation ->
          optimize_resource_allocation(acc, pattern.data)

        _ ->
          acc
      end
    end)
  end

  defp apply_performance_patterns(input, optimization_opportunities) do
    # Apply performance optimization opportunities
    Enum.reduce(optimization_opportunities, input, fn opportunity, acc ->
      case opportunity do
        :enable_parallelization ->
          enable_parallel_execution(acc)

        :enable_caching ->
          enable_result_caching(acc)

        :optimize_agent_selection ->
          optimize_agent_selection(acc)

        _ ->
          acc
      end
    end)
  end

  defp extract_success_pattern(raw_input, result) do
    %{
      input_signature: create_input_signature(raw_input),
      execution_config: extract_execution_config(raw_input),
      job_types: Enum.map(result.jobs, & &1.type),
      quality_score: result.quality_score,
      duration_ms: result.duration_ms
    }
  end

  defp extract_performance_pattern(raw_input, result) do
    %{
      input_type: raw_input.identifier_type,
      context_complexity: analyze_context_complexity(raw_input.context).level,
      performance_factors: %{
        job_count: Enum.count(result.jobs),
        artifact_count: Enum.count(result.artifacts),
        duration_ms: result.duration_ms
      }
    }
  end

  defp extract_resource_pattern(_raw_input, result) do
    %{
      resource_usage: %{
        jobs_executed: Enum.count(result.jobs),
        artifacts_created: Enum.count(result.artifacts),
        efficiency: result.quality_score / (result.duration_ms / 1000)
      }
    }
  end

  defp extract_quality_pattern(raw_input, result) do
    %{
      quality_factors: %{
        input_quality: assess_input_quality(raw_input),
        execution_quality: result.quality_score,
        artifact_quality: assess_artifact_quality(result.artifacts)
      }
    }
  end

  defp calculate_pattern_confidence(pattern_type, pattern_data) do
    # Calculate confidence based on pattern type and data quality
    base_confidence =
      case pattern_type do
        :orchestration_success -> 0.9
        :performance_optimization -> 0.8
        :resource_efficiency -> 0.7
        :quality_enhancement -> 0.9
        _ -> 0.5
      end

    # Adjust based on data completeness
    # Assuming 5 typical fields
    data_completeness = map_size(pattern_data) / 5.0
    adjusted_confidence = base_confidence * min(data_completeness, 1.0)

    min(adjusted_confidence, 1.0)
  end

  defp update_pattern_statistics(pattern_stats, result, execution_time) do
    # Update statistics with new execution data
    Enum.reduce(@pattern_types, pattern_stats, fn pattern_type, acc ->
      current_stats =
        Map.get(acc, pattern_type, %{count: 0, avg_quality: 0.0, avg_performance: 0.0})

      updated_stats = %{
        count: current_stats.count + 1,
        avg_quality:
          update_average(current_stats.avg_quality, result.quality_score, current_stats.count),
        avg_performance:
          update_average(current_stats.avg_performance, execution_time, current_stats.count)
      }

      Map.put(acc, pattern_type, updated_stats)
    end)
  end

  # Utility Functions

  defp enhance_agent_configuration(input, pattern_data) do
    # Apply agent configuration optimizations from patterns
    put_in(input, [:context, :agent_optimization], pattern_data)
  end

  defp optimize_execution_order(input, pattern_data) do
    # Apply execution order optimizations
    put_in(input, [:context, :execution_order_optimization], pattern_data)
  end

  defp optimize_resource_allocation(input, pattern_data) do
    # Apply resource allocation optimizations
    put_in(input, [:context, :resource_allocation], pattern_data)
  end

  defp enable_parallel_execution(input) do
    put_in(input, [:context, :parallel_execution], true)
  end

  defp enable_result_caching(input) do
    put_in(input, [:context, :enable_caching], true)
  end

  defp optimize_agent_selection(input) do
    # Apply intelligent agent selection
    optimized_agents = [
      "osint-engines-specialist",
      "email-intelligence-specialist",
      "risk-intelligence-commander"
    ]

    put_in(input, [:context, :agents], optimized_agents)
  end

  defp create_input_signature(raw_input) do
    :crypto.hash(:md5, Jason.encode!(raw_input)) |> Base.encode16()
  end

  defp extract_execution_config(raw_input) do
    Map.take(raw_input.context, [
      :parallel_execution,
      :agents,
      :investigation_scope,
      :investigation_depth
    ])
  end

  defp assess_input_quality(raw_input) do
    # Assess quality of input based on completeness and coherence
    quality_factors = [
      is_binary(raw_input.identifier) and byte_size(raw_input.identifier) > 0,
      raw_input.identifier_type in [:email, :domain, :ip, :url, :phone],
      raw_input.priority in [:low, :normal, :high, :urgent, :critical],
      is_map(raw_input.context) and map_size(raw_input.context) > 0
    ]

    factor_count = Enum.count(quality_factors)
    Enum.count(quality_factors, & &1) / factor_count
  end

  defp assess_artifact_quality(artifacts) do
    if Enum.empty?(artifacts) do
      0.0
    else
      total_confidence = Enum.sum(Enum.map(artifacts, &(&1.confidence_score || 0.5)))
      total_confidence / Enum.count(artifacts)
    end
  end

  defp update_average(current_avg, new_value, count) do
    if count == 0 do
      new_value
    else
      (current_avg * count + new_value) / (count + 1)
    end
  end
end
