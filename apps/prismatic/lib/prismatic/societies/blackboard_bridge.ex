defmodule Prismatic.Societies.BlackboardBridge do
  @moduledoc """
  Bridge between Society system and Blackboard for integrated memory and coordination.

  This module provides seamless integration between society task orchestration
  and the living memory substrate of the Blackboard system. It enables:

  - Society task results posting to Blackboard memory
  - Cross-society coordination through shared blackboard state
  - Agent memory integration with society workflows
  - Real-time society activity streaming to UI components

  ## Integration Architecture

  ```
  Society Task → BlackboardBridge → PrismaticClaude.Blackboard
                      ↓
  UI Updates ← Phoenix.PubSub ← Blackboard Events
  ```

  ## Usage

      # Post society task completion to Blackboard
      BlackboardBridge.post_task_completion(task_id, society_type, result)

      # Subscribe to society events
      BlackboardBridge.subscribe_to_society_events()

      # Get society coordination context from Blackboard
      {:ok, context} = BlackboardBridge.get_coordination_context(society_id)
  """

  require Logger

  # Conditionally use Blackboard if available (checked at runtime to avoid compile warnings)
  defp blackboard_available? do
    Code.ensure_loaded?(PrismaticClaude.Blackboard)
  end

  # Safe wrapper for Blackboard calls that avoids compile-time warnings
  defp call_blackboard(function, args) do
    if blackboard_available?() do
      apply(PrismaticClaude.Blackboard, function, args)
    else
      :ok
    end
  end

  @doc """
  Posts a society task start event to the Blackboard.

  This creates a nutrient entry that agents can discover and use for coordination.
  """
  @spec post_task_started(binary(), atom(), map()) :: :ok
  def post_task_started(task_id, society_type, task_data) do
    # Create task context for Blackboard
    task_context = %{
      task_id: task_id,
      society_type: society_type,
      title: Map.get(task_data, :title),
      requirements: Map.get(task_data, :requirements, %{}),
      priority: Map.get(task_data, :priority, :normal),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :in_progress
    }

    # Post to Blackboard as agent trace (if available)
    call_blackboard(:record_agent_trace, [
      task_id,
      "society_#{society_type}",
      :task_started,
      # Duration 0 at start
      0,
      %{
        society_context: task_context,
        coordination_type: :society_task,
        availability: :coordinating
      }
    ])

    # Emit telemetry for monitoring
    :telemetry.execute(
      [:prismatic, :societies, :blackboard, :task_started],
      %{count: 1},
      %{society_type: society_type, task_id: task_id}
    )

    # Broadcast to UI via PubSub
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "society_events",
      {:task_started, %{task_id: task_id, society_type: society_type, task_data: task_context}}
    )

    Logger.info("Society task #{task_id} (#{society_type}) posted to Blackboard")
    :ok
  end

  @doc """
  Posts a society task completion event to the Blackboard.

  This stores the result in Blackboard memory for cross-agent access and learning.
  """
  @spec post_task_completion(binary(), atom(), map(), integer()) :: :ok
  def post_task_completion(task_id, society_type, result, duration_ms) do
    # Determine quality score based on result
    quality_score = calculate_task_quality(result)

    # Create response archive entry
    response = %{
      agent: "society_#{society_type}",
      content: format_task_result(result),
      latency_ms: duration_ms,
      metadata: %{
        task_id: task_id,
        society_type: society_type,
        completion_status: Map.get(result, :status, :completed)
      }
    }

    # Record in Blackboard (if available)
    call_blackboard(:record_response_archive, [task_id, response, quality_score])

    # Post pattern emergence for learning
    if quality_score > 0.8 do
      call_blackboard(:record_pattern_emergence, [
        :high_quality_society_task,
        %{
          society_type: society_type,
          task_pattern: extract_task_pattern(result),
          quality_indicators: extract_quality_indicators(result)
        },
        quality_score
      ])
    end

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :blackboard, :task_completed],
      %{duration_ms: duration_ms, quality_score: quality_score},
      %{society_type: society_type, task_id: task_id}
    )

    # Broadcast to UI
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "society_events",
      {:task_completed,
       %{
         task_id: task_id,
         society_type: society_type,
         result: result,
         quality_score: quality_score
       }}
    )

    Logger.info(
      "Society task #{task_id} (#{society_type}) completion recorded in Blackboard (quality: #{Float.round(quality_score, 2)})"
    )

    :ok
  end

  @doc """
  Posts a society coordination request to the Blackboard.

  This enables cross-society collaboration through shared blackboard state.
  """
  @spec post_coordination_request(binary(), atom(), atom(), map()) :: :ok
  def post_coordination_request(request_id, from_society, to_society, coordination_data) do
    # Create a TaskContext-like structure for routing decision
    context_data = %{
      uuid: request_id,
      origin: :society_coordination,
      purpose: "#{from_society} -> #{to_society}",
      content: coordination_data,
      metadata: %{
        from_society: from_society,
        to_society: to_society,
        coordination_type: Map.get(coordination_data, :type, :task_delegation)
      }
    }

    # Create routing plan structure
    routing_plan = %{
      strategy: :society_coordination,
      agents: [from_society, to_society],
      entropy: calculate_coordination_entropy(coordination_data),
      estimated_duration: estimate_coordination_duration(coordination_data),
      metadata: %{
        system_load: get_current_system_load(),
        coordination_type: Map.get(coordination_data, :type, :task_delegation)
      }
    }

    # Record coordination decision in Blackboard (if available)
    if blackboard_available?() do
      # Convert to minimal TaskContext structure that Blackboard expects
      minimal_context = struct(PrismaticClaude.TaskContext, context_data)
      call_blackboard(:record_routing_decision, [minimal_context, routing_plan])
    end

    # Broadcast coordination request
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "society_coordination",
      {:coordination_request,
       %{
         request_id: request_id,
         from: from_society,
         to: to_society,
         data: coordination_data
       }}
    )

    Logger.info("Society coordination request #{request_id}: #{from_society} → #{to_society}")
    :ok
  end

  @doc """
  Gets coordination context from Blackboard for a society.

  This retrieves relevant memories and patterns for informed decision-making.
  """
  @spec get_coordination_context(binary()) :: {:ok, map()} | {:error, term()}
  def get_coordination_context(society_id) do
    if blackboard_available?() do
      # Get recent society activity from Blackboard
      society_memories =
        apply(PrismaticClaude.Blackboard, :get_memories, [:agent_trace, :last_24h])
        |> Enum.filter(fn {_key, entry} ->
          String.starts_with?(entry.agent_id || "", "society_")
        end)

      # Get coordination patterns
      coordination_patterns =
        apply(PrismaticClaude.Blackboard, :search_patterns, [
          :routing_strategy,
          %{
            strategy: :society_coordination
          }
        ])

      # Get quality metrics
      quality_patterns =
        apply(PrismaticClaude.Blackboard, :search_patterns, [:response_quality])
        |> Enum.filter(fn pattern ->
          String.starts_with?(pattern.agent || "", "society_")
        end)

      context = %{
        society_id: society_id,
        recent_activity: format_society_memories(society_memories),
        coordination_patterns: format_coordination_patterns(coordination_patterns),
        quality_metrics: format_quality_metrics(quality_patterns),
        recommendations:
          generate_coordination_recommendations(society_memories, coordination_patterns)
      }

      {:ok, context}
    else
      # Blackboard not available, return minimal context
      {:ok,
       %{
         society_id: society_id,
         recent_activity: [],
         coordination_patterns: [],
         quality_metrics: %{avg_quality: 0.5, min_quality: 0.0, max_quality: 1.0, sample_size: 0},
         recommendations: [
           "Blackboard integration not available - operating with limited context"
         ]
       }}
    end
  rescue
    error in [KeyError, FunctionClauseError, UndefinedFunctionError, Protocol.UndefinedError] ->
      Logger.error("Failed to get coordination context for #{society_id}: #{inspect(error)}")
      {:error, :context_unavailable}
  end

  @doc """
  Subscribes to society events from Blackboard.

  This enables real-time coordination and monitoring.
  """
  @spec subscribe_to_society_events() :: :ok
  def subscribe_to_society_events do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "society_events")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "society_coordination")
    Logger.info("Subscribed to society events via Blackboard")
    :ok
  end

  @doc """
  Health check for Society-Blackboard integration.

  Verifies that the bridge is functioning correctly.
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    # Test Blackboard connectivity (if available)
    blackboard_status =
      if blackboard_available?() do
        apply(PrismaticClaude.Blackboard, :health_check, [])
      else
        %{status: :not_available, message: "Blackboard module not loaded"}
      end

    # Test PubSub connectivity
    pubsub_test = test_pubsub_connectivity()

    # Get integration metrics
    metrics = get_integration_metrics()

    status = %{
      blackboard: blackboard_status,
      blackboard_available: blackboard_available?(),
      pubsub: pubsub_test,
      metrics: metrics,
      status: :healthy,
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, status}
  rescue
    error in [UndefinedFunctionError, KeyError, ArgumentError] ->
      Logger.error("Society-Blackboard bridge health check failed: #{inspect(error)}")
      {:error, :bridge_unhealthy}
  end

  # Private Helper Functions

  defp extract_task_pattern(result) do
    %{
      task_type: Map.get(result, :type, :unknown),
      completion_time_ms: Map.get(result, :duration, 0),
      output_artifacts: Map.keys(Map.get(result, :deliverables, %{})),
      success_indicators: Map.get(result, :success_indicators, [])
    }
  end

  defp extract_quality_indicators(result) do
    %{
      completeness: calculate_completeness_score(result),
      accuracy: Map.get(result, :accuracy, 0.5),
      timeliness: calculate_timeliness_score(result),
      relevance: Map.get(result, :relevance, 0.5)
    }
  end

  defp calculate_completeness_score(result) do
    deliverables = Map.get(result, :deliverables, %{})
    total_expected = Map.get(result, :expected_deliverables, []) |> Enum.count()

    if total_expected > 0 do
      map_size(deliverables) / total_expected
    else
      1.0
    end
  end

  defp calculate_timeliness_score(result) do
    duration = Map.get(result, :duration, 0)
    estimated_duration = Map.get(result, :estimated_duration, duration + 1000)

    max(0.0, 1.0 - duration / estimated_duration)
  end

  defp calculate_coordination_entropy(coordination_data) do
    # Calculate entropy based on task complexity and ambiguity
    complexity_weight =
      case Map.get(coordination_data, :complexity, :medium) do
        :low -> 0.2
        :medium -> 0.5
        :high -> 0.8
        :critical -> 1.0
      end

    ambiguity_weight =
      case Map.get(coordination_data, :ambiguity, :low) do
        :low -> 0.1
        :medium -> 0.4
        :high -> 0.7
        :extreme -> 1.0
      end

    uncertainty = Enum.count(Map.get(coordination_data, :unknowns, [])) * 0.1

    min(1.0, complexity_weight + ambiguity_weight + uncertainty)
  end

  defp estimate_coordination_duration(coordination_data) do
    base_duration =
      case Map.get(coordination_data, :complexity, :medium) do
        :low -> 1000
        :medium -> 5000
        :high -> 15_000
        :critical -> 30_000
      end

    # Adjust for known factors
    agent_factor = max(0.5, 1.0 / Enum.count(Map.get(coordination_data, :agents, [1])))

    priority_factor =
      case Map.get(coordination_data, :priority, :normal) do
        :low -> 1.5
        :normal -> 1.0
        :high -> 0.7
        :critical -> 0.5
      end

    round(base_duration * agent_factor * priority_factor)
  end

  defp get_current_system_load do
    # Simple system load estimation
    process_count = :erlang.system_info(:process_count)
    max_processes = :erlang.system_info(:process_limit)

    process_load = process_count / max_processes

    # Memory load
    {total_memory, _} = :erlang.statistics(:total_active_tasks)
    # Normalize to 0-1
    memory_load = min(1.0, total_memory / 1_000_000)

    # Combine metrics
    (process_load + memory_load) / 2
  end

  defp format_society_memories(memories) do
    Enum.map(memories, fn {_key, entry} ->
      %{
        agent_id: entry.agent_id,
        action: entry.action,
        timestamp: entry.timestamp,
        duration_ms: entry.duration_ms,
        success: Map.get(entry.metadata, :success) != false
      }
    end)
    # Limit for performance
    |> Enum.take(50)
  end

  defp format_coordination_patterns(patterns) do
    Enum.map(patterns, fn pattern ->
      %{
        strategy: pattern.strategy,
        success_rate: pattern.success_rate || 0.5,
        usage_count: pattern.usage_count || 1,
        last_used: pattern.last_used || DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
    # Limit for performance
    |> Enum.take(20)
  end

  defp format_quality_metrics(patterns) do
    if patterns != [] do
      quality_scores = Enum.map(patterns, & &1.quality_score)

      %{
        avg_quality: Enum.sum(quality_scores) / Enum.count(quality_scores),
        min_quality: Enum.min(quality_scores),
        max_quality: Enum.max(quality_scores),
        sample_size: Enum.count(patterns)
      }
    else
      %{avg_quality: 0.5, min_quality: 0.0, max_quality: 1.0, sample_size: 0}
    end
  end

  defp generate_coordination_recommendations(memories, patterns) do
    # Analyze recent performance and suggest optimizations
    recommendations = []

    # Check for performance issues
    slow_operations =
      Enum.filter(memories, fn {_key, entry} ->
        entry.duration_ms > 10_000
      end)

    recommendations =
      if Enum.count(slow_operations) > 5 do
        [
          "Consider load balancing - detected #{Enum.count(slow_operations)} slow operations"
          | recommendations
        ]
      else
        recommendations
      end

    # Check pattern effectiveness
    effective_patterns = Enum.filter(patterns, &(&1.success_rate > 0.8))

    recommendations =
      if effective_patterns != [] do
        top_strategy =
          effective_patterns
          |> Enum.max_by(& &1.success_rate)
          |> Map.get(:strategy)

        [
          "Leverage #{top_strategy} strategy - showing #{Enum.count(effective_patterns)} high-success patterns"
          | recommendations
        ]
      else
        recommendations
      end

    # Default recommendation if no specific insights
    if Enum.empty?(recommendations) do
      ["System operating normally - continue current coordination strategies"]
    else
      recommendations
    end
  end

  defp test_pubsub_connectivity do
    # Test basic PubSub functionality
    test_topic = "blackboard_bridge_health_test_#{:rand.uniform(1000)}"

    Phoenix.PubSub.subscribe(Prismatic.PubSub, test_topic)
    Phoenix.PubSub.broadcast(Prismatic.PubSub, test_topic, {:test_message, :ok})

    # Wait briefly for the message
    receive do
      {:test_message, :ok} -> :ok
    after
      100 -> :timeout
    end
  rescue
    _ in ArgumentError -> :error
  end

  defp get_integration_metrics do
    %{
      total_tasks_processed: get_stat_value(:task_started, 0),
      total_completions: get_stat_value(:task_completed, 0),
      total_coordination_requests: get_stat_value(:coordination_requests, 0),
      avg_task_duration: calculate_avg_task_duration(),
      last_activity: get_last_activity_timestamp()
    }
  end

  defp get_stat_value(key, default) do
    :telemetry.execute([:prismatic, :societies, :blackboard, :stat_request], %{}, %{stat: key})
    # In a real implementation, this would fetch from a metrics store
    default
  rescue
    _ in ArgumentError -> default
  end

  defp calculate_avg_task_duration do
    # Placeholder - would calculate from actual task history
    2500
  end

  defp get_last_activity_timestamp do
    # Placeholder - would get from actual activity log
    DateTime.utc_now() |> DateTime.truncate(:second)
  end

  defp calculate_task_quality(result) do
    base_score = 0.5

    # Increase score based on result attributes
    score =
      base_score
      |> add_score_if_present(result, :deliverables, 0.2)
      |> add_score_if_present(result, :summary, 0.1)
      |> add_score_if_present(result, :artifacts, 0.15)
      |> add_score_if_status_completed(result, 0.15)

    min(score, 1.0)
  end

  defp add_score_if_present(score, result, key, bonus) do
    if Map.has_key?(result, key) and not is_nil(Map.get(result, key)) do
      score + bonus
    else
      score
    end
  end

  defp add_score_if_status_completed(score, result, bonus) do
    if Map.get(result, :status) == :completed do
      score + bonus
    else
      score
    end
  end

  defp format_task_result(result) when is_map(result) do
    summary = Map.get(result, :summary, "Task completed")
    deliverables = Map.get(result, :deliverables, [])

    case Enum.count(deliverables) do
      0 -> summary
      count -> "#{summary} (#{count} deliverables)"
    end
  end

  defp format_task_result(_result), do: "Task completed"
end
