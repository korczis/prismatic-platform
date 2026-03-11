defmodule PrismaticLiveIntelligence.AdaptiveWorkflow do
  @moduledoc """
  Adaptive workflow orchestration for dynamic workflow modification based on live events.

  Features:
  - Dynamic workflow adaptation based on correlation patterns
  - Event-driven workflow triggers and escalations
  - Workflow routing optimization
  - Performance-based workflow learning
  - Integration with Intelligence Fusion for workflow execution
  """

  use GenServer, restart: :permanent
  require Logger

  @workflow_adaptation_threshold 3  # Number of similar patterns to trigger adaptation

  defstruct [
    :workflow_templates,
    :adaptation_history,
    :performance_metrics,
    :active_workflows,
    :start_time,
    :adaptations_made
  ]

  ## Public API

  @doc """
  Start adaptive workflow coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Process event for workflow adaptation.
  """
  @spec process_event(String.t(), map()) :: :ok
  def process_event(session_id, event) do
    GenServer.cast(__MODULE__, {:process_event, session_id, event})
  end

  @doc """
  Adapt workflow based on new events.
  """
  @spec adapt(String.t(), list(map())) :: {:ok, map()} | {:error, term()}
  def adapt(session_id, events) do
    GenServer.call(__MODULE__, {:adapt_workflow, session_id, events})
  end

  @doc """
  Get workflow recommendations for session.
  """
  @spec get_recommendations(String.t()) :: {:ok, list(map())} | {:error, term()}
  def get_recommendations(session_id) do
    GenServer.call(__MODULE__, {:get_recommendations, session_id})
  end

  @doc """
  Get adaptive workflow statistics.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics)
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    # Initialize workflow templates
    workflow_templates = initialize_workflow_templates()

    Logger.info("Adaptive Workflow coordinator started with #{length(workflow_templates)} templates")

    state = %__MODULE__{
      workflow_templates: workflow_templates,
      adaptation_history: %{},
      performance_metrics: %{},
      active_workflows: %{},
      start_time: System.system_time(:millisecond),
      adaptations_made: 0
    }

    {:ok, state}
  end

  @impl true
  def handle_cast({:process_event, session_id, event}, state) do
    # Check if event triggers workflow adaptation
    adaptation_triggers = identify_adaptation_triggers(event, state.workflow_templates)

    if length(adaptation_triggers) > 0 do
      # Record adaptation opportunity
      updated_history = record_adaptation_opportunity(
        state.adaptation_history,
        session_id,
        event,
        adaptation_triggers
      )

      # Check if we should trigger adaptation
      if should_trigger_adaptation?(session_id, updated_history) do
        # Trigger workflow adaptation
        adapted_workflow = create_adapted_workflow(session_id, event, adaptation_triggers, state)

        # Execute adapted workflow
        execute_adapted_workflow(session_id, adapted_workflow)

        # Update state
        new_state = %{
          state |
          adaptation_history: updated_history,
          active_workflows: Map.put(state.active_workflows, session_id, adapted_workflow),
          adaptations_made: state.adaptations_made + 1
        }

        # Publish adaptation event
        publish_adaptation_event(session_id, adapted_workflow, event)

        Logger.info("Triggered workflow adaptation for session: #{session_id}")

        {:noreply, new_state}
      else
        {:noreply, %{state | adaptation_history: updated_history}}
      end
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_call({:adapt_workflow, session_id, events}, _from, state) do
    try do
      # Analyze events for adaptation opportunities
      adaptation_analysis = analyze_events_for_adaptation(events, state.workflow_templates)

      # Create optimized workflow
      adapted_workflow = create_optimized_workflow(session_id, adaptation_analysis, state)

      # Update active workflows
      new_active_workflows = Map.put(state.active_workflows, session_id, adapted_workflow)

      # Execute workflow
      execution_result = execute_adapted_workflow(session_id, adapted_workflow)

      new_state = %{
        state |
        active_workflows: new_active_workflows,
        adaptations_made: state.adaptations_made + 1
      }

      {:reply, {:ok, Map.merge(adapted_workflow, execution_result)}, new_state}
    rescue
      error ->
        Logger.error("Error adapting workflow: #{inspect(error)}")
        {:reply, {:error, :adaptation_failed}, state}
    end
  end

  @impl true
  def handle_call({:get_recommendations, session_id}, _from, state) do
    recommendations = generate_workflow_recommendations(session_id, state)
    {:reply, {:ok, recommendations}, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats = %{
      adaptations_made: state.adaptations_made,
      active_workflows: map_size(state.active_workflows),
      workflow_templates: length(state.workflow_templates),
      adaptation_opportunities: count_adaptation_opportunities(state.adaptation_history),
      uptime_ms: System.system_time(:millisecond) - state.start_time,
      average_adaptation_effectiveness: calculate_average_effectiveness(state.performance_metrics)
    }

    {:reply, {:ok, stats}, state}
  end

  ## Private Functions

  defp initialize_workflow_templates do
    [
      %{
        name: "high_threat_escalation",
        description: "Escalate high-severity threats immediately",
        trigger_conditions: [
          %{type: :security_threat_detected, severity: [:high, :critical]},
          %{type: :sanctions_alert, severity: :critical}
        ],
        workflow_steps: [
          %{action: :immediate_notification, priority: :critical},
          %{action: :trigger_security_investigation, tools: ["threat-hunter", "malware-analyzer"]},
          %{action: :create_academy_case, type: :threat_response},
          %{action: :generate_incident_report, format: :executive_summary}
        ],
        adaptation_rules: [
          %{condition: "threat_confidence > 0.9", modification: "add_automated_response"},
          %{condition: "multiple_entities_affected", modification: "scale_investigation"}
        ]
      },

      %{
        name: "entity_deep_dive",
        description: "Comprehensive entity investigation workflow",
        trigger_conditions: [
          %{type: :osint_tool_completed, finding_count: ">5"},
          %{type: :dd_entity_created, risk_score: ">7.0"}
        ],
        workflow_steps: [
          %{action: :trigger_additional_osint, tools: ["social-media-osint", "email-intelligence"]},
          %{action: :enhanced_dd_processing, sources: ["financial", "compliance", "ownership"]},
          %{action: :cross_reference_sanctions, databases: ["eu", "ofac", "un"]},
          %{action: :create_academy_case, type: :comprehensive_investigation}
        ],
        adaptation_rules: [
          %{condition: "high_correlation_confidence", modification: "expand_search_scope"},
          %{condition: "multiple_stream_matches", modification: "priority_escalation"}
        ]
      },

      %{
        name: "market_intelligence_response",
        description: "Respond to significant market intelligence",
        trigger_conditions: [
          %{type: :market_intelligence, impact: [:high, :critical]},
          %{type: :competitive_move, significance: :major}
        ],
        workflow_steps: [
          %{action: :market_impact_analysis, scope: :comprehensive},
          %{action: :competitor_monitoring, duration: "24h"},
          %{action: :stakeholder_notification, urgency: :high},
          %{action: :create_academy_case, type: :market_analysis}
        ],
        adaptation_rules: [
          %{condition: "financial_impact > 1000000", modification: "executive_briefing"},
          %{condition: "regulatory_implications", modification: "compliance_review"}
        ]
      },

      %{
        name: "cross_system_correlation",
        description: "Handle multi-system correlations",
        trigger_conditions: [
          %{type: :correlation_detected, confidence: ">0.8"},
          %{type: :pattern_detected, significance: :high}
        ],
        workflow_steps: [
          %{action: :validate_correlation, method: :independent_verification},
          %{action: :expand_investigation, scope: :all_related_entities},
          %{action: :intelligence_fusion, mode: :comprehensive},
          %{action: :predictive_analysis, horizon: "7d"}
        ],
        adaptation_rules: [
          %{condition: "correlation_strength > 0.95", modification: "automated_actions"},
          %{condition: "temporal_clustering", modification: "real_time_monitoring"}
        ]
      },

      %{
        name: "rapid_response",
        description: "Quick response for time-sensitive intelligence",
        trigger_conditions: [
          %{type: :darkweb_threat_mention, urgency: :immediate},
          %{type: :vulnerability_alert, exploitability: :high}
        ],
        workflow_steps: [
          %{action: :immediate_assessment, time_limit: "5m"},
          %{action: :stakeholder_alert, channels: ["slack", "email", "sms"]},
          %{action: :defensive_measures, automation: true},
          %{action: :incident_tracking, system: :jira}
        ],
        adaptation_rules: [
          %{condition: "response_time > target", modification: "increase_automation"},
          %{condition: "false_positive_rate > 0.1", modification: "improve_filtering"}
        ]
      }
    ]
  end

  defp identify_adaptation_triggers(event, workflow_templates) do
    Enum.filter(workflow_templates, fn template ->
      Enum.any?(template.trigger_conditions, fn condition ->
        event_matches_condition?(event, condition)
      end)
    end)
  end

  defp event_matches_condition?(event, condition) do
    type_matches = Map.get(event, :type) == Map.get(condition, :type)

    if type_matches do
      # Check additional conditions
      Enum.all?(Map.delete(condition, :type), fn {key, expected_value} ->
        actual_value = get_nested_value(event, key)
        condition_matches?(actual_value, expected_value)
      end)
    else
      false
    end
  end

  defp condition_matches?(actual, expected) when is_list(expected) do
    actual in expected
  end

  defp condition_matches?(actual, ">" <> threshold) when is_number(actual) do
    {threshold_num, _} = Float.parse(threshold)
    actual > threshold_num
  end

  defp condition_matches?(actual, expected) do
    actual == expected
  end

  defp get_nested_value(map, key) when is_atom(key) do
    Map.get(map, key)
  end

  defp get_nested_value(map, key) when is_binary(key) do
    get_nested_value(map, String.to_existing_atom(key))
  rescue
    ArgumentError -> nil
  end

  defp record_adaptation_opportunity(history, session_id, event, triggers) do
    timestamp = System.system_time(:millisecond)

    opportunity = %{
      event: event,
      triggers: triggers,
      timestamp: timestamp
    }

    session_history = Map.get(history, session_id, [])
    updated_session_history = [opportunity | Enum.take(session_history, 9)]  # Keep last 10

    Map.put(history, session_id, updated_session_history)
  end

  defp should_trigger_adaptation?(session_id, adaptation_history) do
    session_history = Map.get(adaptation_history, session_id, [])

    # Check if we have enough similar patterns
    recent_opportunities = Enum.take(session_history, @workflow_adaptation_threshold)

    if length(recent_opportunities) >= @workflow_adaptation_threshold do
      # Check if opportunities are similar and recent
      similar_triggers = count_similar_triggers(recent_opportunities)
      time_window_check = recent_opportunities_in_window?(recent_opportunities, 300_000)  # 5 minutes

      similar_triggers >= 2 && time_window_check
    else
      false
    end
  end

  defp count_similar_triggers(opportunities) do
    trigger_names = Enum.flat_map(opportunities, fn opp ->
      Enum.map(opp.triggers, & &1.name)
    end)

    trigger_counts = Enum.frequencies(trigger_names)
    Map.values(trigger_counts) |> Enum.max()
  end

  defp recent_opportunities_in_window?(opportunities, window_ms) do
    current_time = System.system_time(:millisecond)

    Enum.all?(opportunities, fn opp ->
      current_time - opp.timestamp <= window_ms
    end)
  end

  defp create_adapted_workflow(session_id, trigger_event, triggers, _state) do
    # Select the most relevant workflow template
    primary_template = select_primary_template(triggers)

    # Apply adaptations based on event characteristics
    adapted_steps = adapt_workflow_steps(primary_template.workflow_steps, trigger_event, primary_template)

    # Calculate workflow metadata
    priority = calculate_workflow_priority(trigger_event, triggers)
    estimated_duration = estimate_workflow_duration(adapted_steps)

    %{
      session_id: session_id,
      workflow_name: "#{primary_template.name}_adapted",
      description: "#{primary_template.description} (adapted)",
      trigger_event: trigger_event,
      workflow_steps: adapted_steps,
      priority: priority,
      estimated_duration_ms: estimated_duration,
      created_at: System.system_time(:millisecond),
      adaptations_applied: extract_adaptations_applied(primary_template, trigger_event)
    }
  end

  defp analyze_events_for_adaptation(events, workflow_templates) do
    # Analyze event patterns
    event_types = Enum.frequencies(Enum.map(events, & &1[:type]))
    threat_levels = extract_threat_levels(events)
    correlation_strength = calculate_correlation_strength(events)
    temporal_patterns = analyze_temporal_patterns(events)

    %{
      event_frequencies: event_types,
      threat_distribution: threat_levels,
      correlation_strength: correlation_strength,
      temporal_patterns: temporal_patterns,
      recommended_template: recommend_template_for_events(events, workflow_templates),
      adaptation_suggestions: generate_adaptation_suggestions(events)
    }
  end

  defp create_optimized_workflow(session_id, analysis, _state) do
    template = analysis.recommended_template

    optimized_steps = optimize_workflow_steps(
      template.workflow_steps,
      analysis.adaptation_suggestions
    )

    %{
      session_id: session_id,
      workflow_name: "#{template.name}_optimized",
      description: "#{template.description} (AI-optimized)",
      workflow_steps: optimized_steps,
      optimization_applied: analysis.adaptation_suggestions,
      priority: determine_priority_from_analysis(analysis),
      estimated_duration_ms: estimate_workflow_duration(optimized_steps),
      created_at: System.system_time(:millisecond)
    }
  end

  defp execute_adapted_workflow(session_id, workflow) do
    Logger.info("Executing adapted workflow: #{workflow.workflow_name} for session: #{session_id}")

    # Execute workflow steps
    execution_results = Enum.map(workflow.workflow_steps, fn step ->
      execute_workflow_step(session_id, step)
    end)

    # Publish workflow execution events
    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:session:#{session_id}",
      {:workflow_executed, workflow, execution_results}
    )

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:workflows",
      {:workflow_executed, session_id, workflow, execution_results}
    )

    %{
      execution_results: execution_results,
      executed_at: System.system_time(:millisecond),
      status: :completed
    }
  end

  defp execute_workflow_step(session_id, step) do
    case step.action do
      :immediate_notification ->
        execute_notification_step(session_id, step)

      :trigger_security_investigation ->
        execute_security_investigation_step(session_id, step)

      :trigger_additional_osint ->
        execute_osint_step(session_id, step)

      :enhanced_dd_processing ->
        execute_dd_processing_step(session_id, step)

      :create_academy_case ->
        execute_academy_case_step(session_id, step)

      :market_impact_analysis ->
        execute_market_analysis_step(session_id, step)

      :immediate_assessment ->
        execute_assessment_step(session_id, step)

      _ ->
        execute_generic_step(session_id, step)
    end
  end

  defp generate_workflow_recommendations(session_id, state) do
    # Get current session context
    session_workflow = Map.get(state.active_workflows, session_id)
    adaptation_history = Map.get(state.adaptation_history, session_id, [])

    # Generate recommendations based on patterns
    recommendations = []

    recommendations = if session_workflow do
      recommendations ++ generate_workflow_optimization_recommendations(session_workflow)
    else
      recommendations
    end

    recommendations = if length(adaptation_history) > 0 do
      recommendations ++ generate_pattern_based_recommendations(adaptation_history)
    else
      recommendations
    end

    # Add general best practice recommendations
    recommendations ++ generate_general_recommendations(session_id, state)
  end

  # Helper functions for workflow execution
  defp execute_notification_step(_session_id, step) do
    # Simulate immediate notification
    %{
      action: step.action,
      status: :completed,
      result: "Notification sent with priority: #{step[:priority] || :medium}",
      execution_time_ms: 100
    }
  end

  defp execute_security_investigation_step(_session_id, step) do
    # Simulate security investigation trigger
    tools = step[:tools] || ["security-analyzer"]

    %{
      action: step.action,
      status: :completed,
      result: "Security investigation triggered with tools: #{Enum.join(tools, ", ")}",
      execution_time_ms: 2000
    }
  end

  defp execute_osint_step(_session_id, step) do
    # Simulate OSINT tool triggering
    tools = step[:tools] || ["osint-analyzer"]

    %{
      action: step.action,
      status: :completed,
      result: "OSINT tools triggered: #{Enum.join(tools, ", ")}",
      execution_time_ms: 5000
    }
  end

  defp execute_dd_processing_step(_session_id, step) do
    # Simulate DD processing
    sources = step[:sources] || ["standard"]

    %{
      action: step.action,
      status: :completed,
      result: "DD processing initiated with sources: #{Enum.join(sources, ", ")}",
      execution_time_ms: 3000
    }
  end

  defp execute_academy_case_step(_session_id, step) do
    # Simulate Academy case creation
    case_type = Map.get(step, :type, :investigation)

    %{
      action: step.action,
      status: :completed,
      result: "Academy case created: #{case_type}",
      execution_time_ms: 1000
    }
  end

  defp execute_market_analysis_step(_session_id, step) do
    # Simulate market analysis
    scope = Map.get(step, :scope, :standard)

    %{
      action: step.action,
      status: :completed,
      result: "Market analysis initiated with scope: #{scope}",
      execution_time_ms: 4000
    }
  end

  defp execute_assessment_step(_session_id, step) do
    # Simulate rapid assessment
    time_limit = step[:time_limit] || "10m"

    %{
      action: step.action,
      status: :completed,
      result: "Rapid assessment completed within: #{time_limit}",
      execution_time_ms: 500
    }
  end

  defp execute_generic_step(_session_id, step) do
    # Generic step execution
    %{
      action: step.action,
      status: :completed,
      result: "Generic step executed",
      execution_time_ms: 1000
    }
  end

  # Additional helper functions
  defp select_primary_template(triggers) do
    # Select template with highest priority or most specific match
    Enum.max_by(triggers, fn template ->
      length(template.trigger_conditions)
    end)
  end

  defp adapt_workflow_steps(steps, trigger_event, template) do
    # Apply adaptation rules based on trigger event
    Enum.map(steps, fn step ->
      apply_adaptations_to_step(step, trigger_event, template.adaptation_rules)
    end)
  end

  defp apply_adaptations_to_step(step, trigger_event, adaptation_rules) do
    # Apply relevant adaptation rules to step
    applicable_rules = Enum.filter(adaptation_rules, fn rule ->
      evaluate_adaptation_condition(rule.condition, trigger_event)
    end)

    Enum.reduce(applicable_rules, step, fn rule, acc_step ->
      apply_adaptation_modification(acc_step, rule.modification)
    end)
  end

  defp evaluate_adaptation_condition(condition, event) do
    # Simplified condition evaluation
    cond do
      String.contains?(condition, "threat_confidence") ->
        confidence = get_nested_value(event, :confidence) || 0.5
        confidence > 0.9

      String.contains?(condition, "multiple_entities") ->
        # Check if multiple entities are referenced
        event_str = inspect(event)
        String.contains?(event_str, "entity") && String.length(event_str) > 500

      true ->
        false
    end
  end

  defp apply_adaptation_modification(step, modification) do
    case modification do
      "add_automated_response" ->
        Map.put(step, :automation, true)

      "scale_investigation" ->
        Map.put(step, :scale, :expanded)

      "priority_escalation" ->
        Map.put(step, :priority, :critical)

      _ ->
        step
    end
  end

  defp calculate_workflow_priority(trigger_event, triggers) do
    base_priority = case trigger_event[:severity] || Map.get(trigger_event, :impact) do
      :critical -> 1.0
      :high -> 0.8
      :medium -> 0.6
      :low -> 0.4
      _ -> 0.5
    end

    # Adjust based on number of triggers
    trigger_bonus = min(length(triggers) * 0.1, 0.3)

    min(base_priority + trigger_bonus, 1.0)
  end

  defp estimate_workflow_duration(steps) do
    # Estimate duration based on step types
    Enum.reduce(steps, 0, fn step, acc ->
      step_duration = case step.action do
        :immediate_notification -> 1000
        :immediate_assessment -> 5000
        :trigger_additional_osint -> 30_000
        :enhanced_dd_processing -> 60_000
        :market_impact_analysis -> 120_000
        _ -> 10_000
      end

      acc + step_duration
    end)
  end

  defp extract_adaptations_applied(template, trigger_event) do
    Enum.filter(template.adaptation_rules, fn rule ->
      evaluate_adaptation_condition(rule.condition, trigger_event)
    end)
    |> Enum.map(& &1.modification)
  end

  defp extract_threat_levels(events) do
    threat_levels = events
    |> Enum.map(& &1[:severity] || &1[:impact] || :unknown)
    |> Enum.frequencies()

    Map.new(threat_levels)
  end

  defp calculate_correlation_strength(events) do
    # Simplified correlation strength calculation
    if length(events) > 1 do
      # Check for entity overlap
      entities = events
      |> Enum.map(&extract_entity_identifier/1)
      |> Enum.reject(&is_nil/1)

      unique_entities = Enum.uniq(entities)

      if length(unique_entities) > 0 do
        (length(entities) - length(unique_entities)) / length(entities)
      else
        0.0
      end
    else
      0.0
    end
  end

  defp analyze_temporal_patterns(events) do
    timestamps = events
    |> Enum.map(& &1[:timestamp] || &1[:correlation_timestamp] || 0)
    |> Enum.sort()

    if length(timestamps) > 1 do
      intervals = Enum.zip(timestamps, Enum.drop(timestamps, 1))
      |> Enum.map(fn {t1, t2} -> t2 - t1 end)

      %{
        total_duration: List.last(timestamps) - List.first(timestamps),
        average_interval: Enum.sum(intervals) / length(intervals),
        event_frequency: length(events) / max(List.last(timestamps) - List.first(timestamps), 1) * 1000
      }
    else
      %{total_duration: 0, average_interval: 0, event_frequency: 0}
    end
  end

  defp recommend_template_for_events(events, templates) do
    # Score each template based on event match
    template_scores = Enum.map(templates, fn template ->
      score = score_template_for_events(template, events)
      {template, score}
    end)

    {best_template, _score} = Enum.max_by(template_scores, fn {_, score} -> score end)
    best_template
  end

  defp score_template_for_events(template, events) do
    # Count matching conditions
    matching_conditions = Enum.count(template.trigger_conditions, fn condition ->
      Enum.any?(events, &event_matches_condition?(&1, condition))
    end)

    matching_conditions / length(template.trigger_conditions)
  end

  defp generate_adaptation_suggestions(events) do
    suggestions = []

    # Add parallelization suggestion for many events
    suggestions = if length(events) > 10 do
      suggestions ++ ["parallelize_execution"]
    else
      suggestions
    end

    # Add prioritization suggestion for mixed severity
    threat_levels = extract_threat_levels(events)
    suggestions = if map_size(threat_levels) > 2 do
      suggestions ++ ["prioritize_by_severity"]
    else
      suggestions
    end

    suggestions
  end

  defp optimize_workflow_steps(steps, suggestions) do
    Enum.reduce(suggestions, steps, fn suggestion, acc_steps ->
      apply_optimization_suggestion(acc_steps, suggestion)
    end)
  end

  defp apply_optimization_suggestion(steps, suggestion) do
    case suggestion do
      "parallelize_execution" ->
        Enum.map(steps, &Map.put(&1, :parallel, true))

      "prioritize_by_severity" ->
        Enum.sort_by(steps, &Map.get(&1, :priority, :medium), &severity_compare/2)

      _ ->
        steps
    end
  end

  defp severity_compare(:critical, _), do: true
  defp severity_compare(:high, :critical), do: false
  defp severity_compare(:high, _), do: true
  defp severity_compare(:medium, level) when level in [:critical, :high], do: false
  defp severity_compare(:medium, _), do: true
  defp severity_compare(_, _), do: false

  defp determine_priority_from_analysis(analysis) do
    threat_levels = analysis.threat_distribution

    cond do
      Map.get(threat_levels, :critical, 0) > 0 -> :critical
      Map.get(threat_levels, :high, 0) > 0 -> :high
      Map.get(threat_levels, :medium, 0) > 2 -> :high
      true -> :medium
    end
  end

  defp generate_workflow_optimization_recommendations(workflow) do
    [
      %{
        type: :optimization,
        title: "Workflow Performance Analysis",
        description: "Current workflow has #{length(workflow.workflow_steps)} steps",
        suggestion: "Consider parallelizing independent steps for faster execution"
      }
    ]
  end

  defp generate_pattern_based_recommendations(adaptation_history) do
    recent_patterns = Enum.take(adaptation_history, 5)

    [
      %{
        type: :pattern,
        title: "Adaptation Pattern Detected",
        description: "#{length(recent_patterns)} recent adaptation opportunities found",
        suggestion: "Consider creating a custom workflow template for this pattern"
      }
    ]
  end

  defp generate_general_recommendations(_session_id, _state) do
    [
      %{
        type: :general,
        title: "Workflow Monitoring",
        description: "Active workflow monitoring enabled",
        suggestion: "Review workflow performance metrics regularly for optimization opportunities"
      }
    ]
  end

  defp count_adaptation_opportunities(adaptation_history) do
    Map.values(adaptation_history)
    |> Enum.map(&length/1)
    |> Enum.sum()
  end

  defp calculate_average_effectiveness(performance_metrics) do
    if map_size(performance_metrics) > 0 do
      effectiveness_scores = Map.values(performance_metrics)
      |> Enum.map(&Map.get(&1, :effectiveness, 0.5))

      Enum.sum(effectiveness_scores) / length(effectiveness_scores)
    else
      0.0
    end
  end

  defp publish_adaptation_event(session_id, workflow, trigger_event) do
    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:session:#{session_id}",
      {:workflow_adapted, workflow, trigger_event}
    )

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:adaptations",
      {:workflow_adapted, session_id, workflow, trigger_event}
    )
  end

  defp extract_entity_identifier(event) do
    cond do
      Map.get(event, :entity) && event[:entity][:identifier] -> event.entity.identifier
      Map.get(event, :result) && event[:result][:query] -> event.result.query
      Map.get(event, :data) && event[:data][:entity] -> event.data.entity
      true -> nil
    end
  end
end