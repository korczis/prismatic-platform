+++
title = "Cross-Domain Communication Protocols"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "agent", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/cross-domain-communication-protocols.md"
provider = "any"
variables = ["company_name", "customization_notes", "domain_name", "integration_target", "ip_address", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 5409
use_cases = ["Code snippet integration", "Reusable component", "Elixir module generation"]
related_prompts = ["cross-domain-integration-patterns", "archer-communication-protocols", "tactical-communication-protocols", "cross-pollination-matrix", "cognitive-modeling-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Overview

This fragment defines advanced communication protocols optimized for cross-domain agent coordination
in the Prismatic Platform ecosystem. It provides structured messaging patterns, intelligent routing,
conflict resolution, and performance-optimized communication channels.

## Communication Architecture

### 1. **Message Routing Matrix**

Intelligent message routing based on agent roles and domain expertise.

```elixir
defmodule PrismaticPlatform.MessageRouting do
  @moduledoc """
  Intelligent message routing for cross-domain agent communication.
  Optimizes message delivery based on agent roles, domain expertise, and current workload.
  """

  @doc """
  Route message using intelligent routing algorithms.
  """
  def route_message(message, routing_context \\ %{}) do
    correlation_id = Map.get(routing_context, :correlation_id, generate_correlation_id())

    routing_decision = analyze_routing_requirements(message, routing_context)
    optimized_route = optimize_message_route(routing_decision, correlation_id)

    execute_message_routing(message, optimized_route, correlation_id)
  end

  defp analyze_routing_requirements(message, context) do
    %{
      message_type: message.type,
      priority: message.priority,
      source_domain: determine_source_domain(message.from),
      target_domain: determine_target_domain(message.to),
      cross_domain: is_cross_domain_message(message),
      urgency: calculate_message_urgency(message),
      coordination_needed: requires_coordination(message),
      context: context
    }
  end

  defp optimize_message_route(routing_decision, correlation_id) do
    base_route = %{
      primary_channel: determine_primary_channel(routing_decision),
      backup_channels: determine_backup_channels(routing_decision),
      routing_strategy: select_routing_strategy(routing_decision),
      coordination_points: identify_coordination_points(routing_decision),
      escalation_path: define_escalation_path(routing_decision),
      correlation_id: correlation_id
    }

    # Apply routing optimizations
    apply_performance_optimizations(base_route, routing_decision)
  end

  defp determine_primary_channel(routing_decision) do
    case routing_decision do
      %{cross_domain: true, coordination_needed: true} ->
        "cross_domain:coordination:#{routing_decision.source_domain}:#{routing_decision.target_domain}"

      %{message_type: :urgent_escalation} ->
        "escalation:urgent:#{routing_decision.target_domain}"

      %{message_type: :task_assignment, priority: :high} ->
        "task_assignment:high_priority:#{routing_decision.target_domain}"

      %{message_type: :progress_update} ->
        "progress:#{routing_decision.correlation_id}"

      %{target_domain: domain} when domain != nil ->
        "domain:#{domain}:#{routing_decision.message_type}"

      _ ->
        "general:#{routing_decision.message_type}"
    end
  end

  defp select_routing_strategy(routing_decision) do
    case routing_decision do
      %{urgency: :critical, cross_domain: true} -> :broadcast_with_ack
      %{urgency: :high, coordination_needed: true} -> :coordinated_delivery
      %{cross_domain: true} -> :cross_domain_relay
      %{priority: :low} -> :queued_delivery
      _ -> :direct_delivery
    end
  end

  defp apply_performance_optimizations(route, routing_decision) do
    # Apply batching for low-priority messages
    route = if routing_decision.priority == :low do
      Map.put(route, :batching_enabled, true)
    else
      route
    end

    # Apply compression for large messages
    route = if routing_decision.message_size > 10_000 do
      Map.put(route, :compression_enabled, true)
    else
      route
    end

    # Apply caching for frequently accessed routes
    route = if frequently_used_route?(route, routing_decision) do
      Map.put(route, :caching_enabled, true)
    else
      route
    end

    route
  end

  @doc """
  Create specialized communication channels for different interaction patterns.
  """
  def create_specialized_channels(interaction_pattern, participants, correlation_id) do
    case interaction_pattern do
      :cross_domain_collaboration ->
        create_collaboration_channels(participants, correlation_id)

      :expert_consultation ->
        create_consultation_channels(participants, correlation_id)

      :escalation_chain ->
        create_escalation_channels(participants, correlation_id)

      :consensus_building ->
        create_consensus_channels(participants, correlation_id)

      :knowledge_sharing ->
        create_knowledge_sharing_channels(participants, correlation_id)

      _ ->
        create_standard_channels(participants, correlation_id)
    end
  end

  defp create_collaboration_channels(participants, correlation_id) do
    base_channel = "collaboration:#{correlation_id}"

    channels = [
      # Main coordination channel
      base_channel,

      # Domain-specific sub-channels
      "#{base_channel}:storage",
      "#{base_channel}:analytics",
      "#{base_channel}:web",
      "#{base_channel}:intelligence",

      # Workflow channels
      "#{base_channel}:planning",
      "#{base_channel}:execution",
      "#{base_channel}:review",

      # Status and progress channels
      "#{base_channel}:status",
      "#{base_channel}:decisions",
      "#{base_channel}:resources"
    ]

    # Setup advanced channel features
    channel_config = %{
      message_persistence: true,
      message_ordering: :timestamp,
      access_control: create_participant_access_control(participants),
      message_filtering: true,
      real_time_sync: true,
      conflict_resolution: :automatic
    }

    initialize_channels(channels, channel_config, correlation_id)
  end

  defp create_consultation_channels(participants, correlation_id) do
    base_channel = "consultation:#{correlation_id}"

    # Identify expert and consultees
    {experts, consultees} = classify_consultation_participants(participants)

    channels = [
      # Main consultation channel
      base_channel,

      # Expert-only deliberation channel
      "#{base_channel}:expert_deliberation",

      # Q&A channels
      "#{base_channel}:questions",
      "#{base_channel}:answers",

      # Knowledge transfer channels
      "#{base_channel}:knowledge_base",
      "#{base_channel}:documentation"
    ]

    channel_config = %{
      message_persistence: true,
      expert_priority: true,
      knowledge_indexing: true,
      automatic_summarization: true,
      access_levels: %{
        experts: [:read, :write, :moderate],
        consultees: [:read, :write],
        observers: [:read]
      }
    }

    initialize_channels(channels, channel_config, correlation_id)
  end

  defp create_escalation_channels(participants, correlation_id) do
    base_channel = "escalation:#{correlation_id}"

    # Create hierarchical escalation structure
    escalation_levels = organize_escalation_hierarchy(participants)

    channels = Enum.flat_map(escalation_levels, fn {level, agents} ->
      [
        "#{base_channel}:level_#{level}",
        "#{base_channel}:level_#{level}:urgent",
        "#{base_channel}:level_#{level}:decisions"
      ]
    end) ++ [
      "#{base_channel}:coordination",
      "#{base_channel}:status",
      "#{base_channel}:resolution"
    ]

    channel_config = %{
      message_persistence: true,
      escalation_automation: true,
      time_based_routing: true,
      priority_enforcement: true,
      audit_logging: true,
      automatic_notifications: true
    }

    initialize_channels(channels, channel_config, correlation_id)
  end

  defp create_consensus_channels(participants, correlation_id) do
    base_channel = "consensus:#{correlation_id}"

    channels = [
      # Main consensus channel
      base_channel,

      # Discussion and deliberation
      "#{base_channel}:discussion",
      "#{base_channel}:proposals",

      # Voting and decision making
      "#{base_channel}:voting",
      "#{base_channel}:decisions",

      # Conflict resolution
      "#{base_channel}:conflicts",
      "#{base_channel}:mediation"
    ]

    channel_config = %{
      message_persistence: true,
      voting_mechanisms: [:simple_majority, :unanimous, :weighted],
      conflict_detection: true,
      automatic_summarization: true,
      decision_tracking: true,
      time_boxing: true
    }

    initialize_channels(channels, channel_config, correlation_id)
  end

  @doc """
  Implement intelligent message prioritization and queuing.
  """
  def prioritize_message_queue(message_queue, context \\ %{}) do
    # Analyze queue state and system load
    queue_analysis = analyze_queue_state(message_queue, context)

    # Apply prioritization algorithms
    prioritized_queue = apply_prioritization_algorithms(message_queue, queue_analysis)

    # Optimize for throughput and latency
    optimized_queue = optimize_queue_performance(prioritized_queue, queue_analysis)

    {:ok, optimized_queue}
  end

  defp analyze_queue_state(message_queue, context) do
    %{
      queue_length: length(message_queue),
      average_wait_time: calculate_average_wait_time(message_queue),
      priority_distribution: analyze_priority_distribution(message_queue),
      domain_distribution: analyze_domain_distribution(message_queue),
      agent_load: Map.get(context, :agent_load, %{}),
      system_load: Map.get(context, :system_load, %{}),
      current_time: DateTime.utc_now()
    }
  end

  defp apply_prioritization_algorithms(message_queue, analysis) do
    # Multi-criteria prioritization
    Enum.sort_by(message_queue, fn message ->
      priority_score = calculate_priority_score(message, analysis)
      aging_factor = calculate_aging_factor(message, analysis.current_time)
      resource_availability = calculate_resource_score(message, analysis)

      # Weighted composite score
      {
        -priority_score,  # Negative for descending sort
        -aging_factor,
        -resource_availability
      }
    end)
  end

  defp calculate_priority_score(message, analysis) do
    base_priority = case message.priority do
      :critical -> 1000
      :high -> 800
      :normal -> 500
      :low -> 200
      :background -> 100
    end

    # Apply contextual modifiers
    type_modifier = case message.type do
      :escalation -> 200
      :task_assignment -> 150
      :progress_update -> 100
      :status_inquiry -> 50
      _ -> 0
    end

    # Cross-domain coordination bonus
    cross_domain_bonus = if is_cross_domain_message(message), do: 100, else: 0

    # Urgency factor based on deadlines
    urgency_modifier = calculate_urgency_modifier(message)

    base_priority + type_modifier + cross_domain_bonus + urgency_modifier
  end

  @doc """
  Handle conflict resolution in cross-domain communication.
  """
  def resolve_communication_conflicts(conflict_spec, participants, correlation_id) do
    conflict_analysis = analyze_conflict(conflict_spec, participants)
    resolution_strategy = select_resolution_strategy(conflict_analysis)

    case resolution_strategy do
      :automatic_resolution ->
        execute_automatic_resolution(conflict_spec, correlation_id)

      :expert_mediation ->
        initiate_expert_mediation(conflict_spec, participants, correlation_id)

      :consensus_building ->
        initiate_consensus_process(conflict_spec, participants, correlation_id)

      :escalation ->
        escalate_conflict(conflict_spec, participants, correlation_id)

      :domain_separation ->
        implement_domain_separation(conflict_spec, participants, correlation_id)
    end
  end

  defp analyze_conflict(conflict_spec, participants) do
    %{
      conflict_type: classify_conflict_type(conflict_spec),
      domains_involved: extract_involved_domains(participants),
      authority_levels: analyze_authority_levels(participants),
      technical_complexity: assess_technical_complexity(conflict_spec),
      business_impact: assess_business_impact(conflict_spec),
      resolution_urgency: determine_resolution_urgency(conflict_spec),
      historical_patterns: analyze_historical_patterns(conflict_spec)
    }
  end

  defp select_resolution_strategy(conflict_analysis) do
    case conflict_analysis do
      %{conflict_type: :technical, technical_complexity: :low} ->
        :automatic_resolution

      %{domains_involved: domains, authority_levels: authorities} when length(domains) > 2 and :ultimate in authorities ->
        :expert_mediation

      %{conflict_type: :priority, resolution_urgency: :high} ->
        :escalation

      %{conflict_type: :resource, domains_involved: domains} when length(domains) > 1 ->
        :consensus_building

      %{conflict_type: :domain_boundary} ->
        :domain_separation

      _ ->
        :expert_mediation
    end
  end

  defp execute_automatic_resolution(conflict_spec, correlation_id) do
    resolution_rules = load_resolution_rules(conflict_spec.type)

    case apply_resolution_rules(conflict_spec, resolution_rules) do
      {:ok, resolution} ->
        # Notify participants of automatic resolution
        broadcast_resolution(resolution, correlation_id)
        {:ok, resolution}

      {:error, :no_applicable_rule} ->
        # Fallback to expert mediation
        {:escalate, :expert_mediation}
    end
  end

  @doc """
  Monitor communication performance and optimize channels.
  """
  def monitor_communication_performance(time_window \\ :last_hour) do
    metrics = collect_communication_metrics(time_window)
    performance_analysis = analyze_performance_metrics(metrics)
    optimization_recommendations = generate_optimization_recommendations(performance_analysis)

    # Apply automatic optimizations
    apply_automatic_optimizations(optimization_recommendations)

    %{
      metrics: metrics,
      analysis: performance_analysis,
      recommendations: optimization_recommendations,
      optimizations_applied: true
    }
  end

  defp collect_communication_metrics(time_window) do
    time_range = calculate_time_range(time_window)

    %{
      message_volume: get_message_volume(time_range),
      delivery_latency: get_delivery_latency_stats(time_range),
      channel_utilization: get_channel_utilization(time_range),
      error_rates: get_error_rates(time_range),
      agent_response_times: get_agent_response_times(time_range),
      cross_domain_efficiency: get_cross_domain_metrics(time_range),
      resource_utilization: get_resource_utilization(time_range)
    }
  end

  defp analyze_performance_metrics(metrics) do
    %{
      overall_health: calculate_overall_health(metrics),
      bottlenecks: identify_bottlenecks(metrics),
      efficiency_trends: analyze_efficiency_trends(metrics),
      capacity_utilization: analyze_capacity_utilization(metrics),
      communication_patterns: identify_communication_patterns(metrics),
      optimization_opportunities: identify_optimization_opportunities(metrics)
    }
  end

  defp generate_optimization_recommendations(analysis) do
    recommendations = []

    # Channel optimization recommendations
    recommendations = if analysis.capacity_utilization > 0.8 do
      [%{
        type: :channel_scaling,
        description: "Scale up high-utilization channels",
        priority: :high,
        implementation: :automatic
      } | recommendations]
    else
      recommendations
    end

    # Routing optimization recommendations
    recommendations = if length(analysis.bottlenecks) > 0 do
      [%{
        type: :routing_optimization,
        description: "Optimize routing for identified bottlenecks",
        priority: :high,
        bottlenecks: analysis.bottlenecks,
        implementation: :semi_automatic
      } | recommendations]
    else
      recommendations
    end

    # Message batching recommendations
    recommendations = if analysis.communication_patterns.high_frequency_low_priority > 0.3 do
      [%{
        type: :message_batching,
        description: "Implement batching for high-frequency low-priority messages",
        priority: :medium,
        implementation: :automatic
      } | recommendations]
    else
      recommendations
    end

    recommendations
  end

  # Utility functions
  defp generate_correlation_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp determine_source_domain(agent) do
    agent_classification = PrismaticPlatform.AgentEcosystem.agent_classification()

    Enum.find_value(agent_classification, fn {_category, agents} ->
      case Map.get(agents, agent) do
        nil -> nil
        agent_config -> hd(agent_config.domains)
      end
    end)
  end

  defp determine_target_domain(agent) do
    determine_source_domain(agent)
  end

  defp is_cross_domain_message(message) do
    source_domain = determine_source_domain(message.from)
    target_domain = determine_target_domain(message.to)
    source_domain != target_domain
  end

  defp calculate_message_urgency(message) do
    base_urgency = case message.priority do
      :critical -> :critical
      :high -> :high
      :normal -> :medium
      :low -> :low
      :background -> :minimal
    end

    # Apply time-based modifiers
    time_modifier = case Map.get(message, :deadline) do
      nil -> base_urgency
      deadline ->
        time_to_deadline = DateTime.diff(deadline, DateTime.utc_now(), :minute)
        case time_to_deadline do
          minutes when minutes < 5 -> :critical
          minutes when minutes < 30 -> :high
          minutes when minutes < 120 -> :medium
          _ -> base_urgency
        end
    end

    time_modifier
  end

  defp requires_coordination(message) do
    coordination_types = [
      :task_assignment,
      :cross_domain_request,
      :consensus_required,
      :expert_consultation,
      :resource_allocation
    ]

    message.type in coordination_types or is_cross_domain_message(message)
  end

  defp frequently_used_route?(route, routing_decision) do
    # Mock implementation - would check actual usage statistics
    routing_decision.message_type in [:progress_update, :status_inquiry]
  end

  defp initialize_channels(channels, config, correlation_id) do
    Enum.each(channels, fn channel ->
      # Subscribe to channel
      Phoenix.PubSub.subscribe(Prismatic.PubSub, channel)

      # Setup channel configuration
      setup_channel_config(channel, config, correlation_id)
    end)

    {:ok, channels}
  end

  defp setup_channel_config(channel, config, correlation_id) do
    # Configure channel with specified settings
    Logger.info("Setting up channel configuration",
      channel: channel,
      correlation_id: correlation_id,
      config_keys: Map.keys(config)
    )

    # Apply configuration settings
    if config[:message_persistence] do
      enable_message_persistence(channel)
    end

    if config[:access_control] do
      setup_access_control(channel, config[:access_control])
    end

    if config[:real_time_sync] do
      enable_real_time_sync(channel)
    end
  end

  defp enable_message_persistence(_channel), do: :ok
  defp setup_access_control(_channel, _control), do: :ok
  defp enable_real_time_sync(_channel), do: :ok

  # Additional utility functions for conflict resolution and performance monitoring
  defp classify_conflict_type(_conflict_spec), do: :technical
  defp extract_involved_domains(_participants), do: [:storage, :web]
  defp analyze_authority_levels(_participants), do: [:domain_lead, :specialist]
  defp assess_technical_complexity(_conflict_spec), do: :medium
  defp assess_business_impact(_conflict_spec), do: :medium
  defp determine_resolution_urgency(_conflict_spec), do: :medium
  defp analyze_historical_patterns(_conflict_spec), do: []

  defp load_resolution_rules(_type), do: []
  defp apply_resolution_rules(_spec, _rules), do: {:error, :no_applicable_rule}
  defp broadcast_resolution(_resolution, _correlation_id), do: :ok

  defp calculate_time_range(:last_hour), do: {DateTime.add(DateTime.utc_now(), -3600, :second), DateTime.utc_now()}
  defp get_message_volume(_range), do: 1000
  defp get_delivery_latency_stats(_range), do: %{avg: 50, p95: 120, p99: 200}
  defp get_channel_utilization(_range), do: %{avg: 0.6, peak: 0.85}
  defp get_error_rates(_range), do: %{total: 0.02, timeout: 0.01, routing: 0.005}
  defp get_agent_response_times(_range), do: %{avg: 200, p95: 500}
  defp get_cross_domain_metrics(_range), do: %{efficiency: 0.85, coordination_overhead: 0.15}
  defp get_resource_utilization(_range), do: %{cpu: 0.4, memory: 0.6, network: 0.3}

  defp calculate_overall_health(_metrics), do: :good
  defp identify_bottlenecks(_metrics), do: []
  defp analyze_efficiency_trends(_metrics), do: %{trend: :stable}
  defp analyze_capacity_utilization(_metrics), do: 0.6
  defp identify_communication_patterns(_metrics), do: %{high_frequency_low_priority: 0.2}
  defp identify_optimization_opportunities(_metrics), do: []

  defp apply_automatic_optimizations(_recommendations), do: :ok
end
```

This framework provides comprehensive cross-domain communication protocols that enable efficient,
intelligent, and scalable agent coordination across the Prismatic Platform ecosystem.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
