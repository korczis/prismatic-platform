+++
title = "Cross-Domain Integration Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "agent", "elixir", "security", "osint"]
source = ".claude/fragments"
source_file = ".claude/fragments/cross-domain-integration-patterns.md"
provider = "any"
variables = ["company_name", "customization_notes", "domain_name", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 4621
use_cases = ["Code snippet integration", "Reusable component", "Elixir module generation", "Test pattern reference"]
related_prompts = ["cross-pollination-matrix", "chatgpt-integration-patterns", "agent-workflow-optimization-patterns", "cross-domain-communication-protocols", "green-beret-tactical-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Overview

This fragment provides comprehensive integration patterns for coordinating work across storage,
analytics, web, and intelligence domains in the Prismatic Platform. It leverages the enhanced agent
workflow optimization and communication protocols to deliver seamless cross-domain functionality.

## Integration Architecture

### 1. **Domain Integration Coordinator**

Central coordination system for managing cross-domain integrations.

```elixir
defmodule PrismaticPlatform.CrossDomainIntegration do
  @moduledoc """
  Cross-domain integration coordinator for the Prismatic Platform.
  Orchestrates complex integrations spanning storage, analytics, web, and intelligence domains.
  """

  use GenServer
  require Logger

  @doc """
  Initialize cross-domain integration for a complex feature.
  """
  def start_integration(integration_spec, opts \\ []) do
    correlation_id = Keyword.get(opts, :correlation_id, generate_correlation_id())

    integration = %{
      id: generate_integration_id(),
      spec: integration_spec,
      correlation_id: correlation_id,
      domains: integration_spec.domains,
      complexity: determine_integration_complexity(integration_spec),
      coordination_pattern: select_coordination_pattern(integration_spec),
      phases: design_integration_phases(integration_spec),
      agents: [],
      status: :initializing,
      started_at: DateTime.utc_now()
    }

    # Start integration coordinator
    GenServer.start_link(__MODULE__, integration, name: {:via, Registry, {PrismaticPlatform.IntegrationRegistry, integration.id}})
  end

  def init(integration) do
    Logger.info("Starting cross-domain integration",
      integration_id: integration.id,
      domains: integration.domains,
      correlation_id: integration.correlation_id
    )

    # Setup domain coordination
    domain_coordinators = setup_domain_coordinators(integration)

    # Create communication channels
    communication_channels = setup_integration_channels(integration)

    # Select and assign agents
    assigned_agents = assign_integration_agents(integration)

    # Initialize telemetry tracking
    setup_integration_telemetry(integration)

    state = %{
      integration: integration,
      domain_coordinators: domain_coordinators,
      communication_channels: communication_channels,
      assigned_agents: assigned_agents,
      current_phase: nil,
      progress: %{},
      issues: []
    }

    # Start first phase
    {:ok, state, {:continue, :start_first_phase}}
  end

  def handle_continue(:start_first_phase, state) do
    first_phase = hd(state.integration.phases)
    {:ok, updated_state} = start_integration_phase(state, first_phase)

    {:noreply, updated_state}
  end

  defp determine_integration_complexity(integration_spec) do
    domain_count = length(integration_spec.domains)
    component_count = length(Map.get(integration_spec, :components, []))
    dependency_count = length(Map.get(integration_spec, :dependencies, []))

    case {domain_count, component_count, dependency_count} do
      {domains, _, _} when domains <= 2 -> :simple
      {domains, components, _} when domains <= 3 and components <= 5 -> :moderate
      {domains, components, deps} when domains <= 4 and components <= 10 and deps <= 5 -> :complex
      _ -> :enterprise
    end
  end

  defp select_coordination_pattern(integration_spec) do
    case {length(integration_spec.domains), integration_spec.type} do
      {2, :data_flow} -> :bilateral_coordination
      {domains, :real_time} when domains > 2 -> :event_driven_coordination
      {domains, :batch_processing} when domains > 2 -> :pipeline_coordination
      {domains, _} when domains > 3 -> :hub_and_spoke_coordination
      _ -> :direct_coordination
    end
  end

  defp design_integration_phases(integration_spec) do
    base_phases = [
      %{
        name: :preparation,
        description: "Prepare integration infrastructure and coordination",
        domains: [:all],
        tasks: [:setup_infrastructure, :validate_prerequisites, :prepare_data_flows],
        duration_estimate: 0.5,
        dependencies: []
      }
    ]

    domain_phases = create_domain_specific_phases(integration_spec)
    integration_phases = create_integration_phases(integration_spec)
    validation_phases = create_validation_phases(integration_spec)

    base_phases ++ domain_phases ++ integration_phases ++ validation_phases
  end

  defp create_domain_specific_phases(integration_spec) do
    Enum.flat_map(integration_spec.domains, fn domain ->
      case domain do
        :storage ->
          [%{
            name: :storage_preparation,
            description: "Prepare storage layer for integration",
            domains: [:storage],
            tasks: [:configure_adapters, :setup_migrations, :validate_schemas],
            duration_estimate: 1.0,
            dependencies: [:preparation]
          }]

        :analytics ->
          [%{
            name: :analytics_preparation,
            description: "Prepare analytics layer for integration",
            domains: [:analytics],
            tasks: [:setup_telemetry, :configure_collectors, :prepare_aggregators],
            duration_estimate: 0.8,
            dependencies: [:preparation, :storage_preparation]
          }]

        :web ->
          [%{
            name: :web_preparation,
            description: "Prepare web layer for integration",
            domains: [:web],
            tasks: [:setup_liveview, :configure_channels, :prepare_ui_components],
            duration_estimate: 1.2,
            dependencies: [:preparation]
          }]

        :intelligence ->
          [%{
            name: :intelligence_preparation,
            description: "Prepare intelligence layer for integration",
            domains: [:intelligence],
            tasks: [:configure_osint_sources, :setup_fusion_engines, :prepare_workflows],
            duration_estimate: 1.5,
            dependencies: [:preparation]
          }]

        _ ->
          []
      end
    end)
  end

  defp create_integration_phases(integration_spec) do
    if length(integration_spec.domains) > 1 do
      [
        %{
          name: :cross_domain_integration,
          description: "Integrate functionality across domains",
          domains: integration_spec.domains,
          tasks: [:establish_data_flows, :configure_event_streams, :setup_coordination],
          duration_estimate: 2.0,
          dependencies: get_domain_preparation_phases(integration_spec)
        },
        %{
          name: :end_to_end_testing,
          description: "Test complete integration workflows",
          domains: integration_spec.domains,
          tasks: [:integration_tests, :performance_tests, :user_acceptance_tests],
          duration_estimate: 1.5,
          dependencies: [:cross_domain_integration]
        }
      ]
    else
      []
    end
  end

  defp create_validation_phases(integration_spec) do
    [
      %{
        name: :final_validation,
        description: "Final validation and deployment preparation",
        domains: [:all],
        tasks: [:security_review, :performance_validation, :documentation_review],
        duration_estimate: 1.0,
        dependencies: [:end_to_end_testing]
      }
    ]
  end

  @doc """
  Execute intelligent data flow coordination across domains.
  """
  def coordinate_data_flows(integration_id, data_flow_spec, correlation_id) do
    Logger.info("Coordinating cross-domain data flows",
      integration_id: integration_id,
      correlation_id: correlation_id
    )

    # Analyze data flow requirements
    flow_analysis = analyze_data_flow_requirements(data_flow_spec)

    # Design optimal data flow architecture
    flow_architecture = design_data_flow_architecture(flow_analysis, correlation_id)

    # Implement data flow coordination
    implementation_result = implement_data_flow_coordination(flow_architecture, correlation_id)

    # Validate data flow performance
    validation_result = validate_data_flow_performance(implementation_result, correlation_id)

    {:ok, %{
      flow_analysis: flow_analysis,
      architecture: flow_architecture,
      implementation: implementation_result,
      validation: validation_result,
      correlation_id: correlation_id
    }}
  end

  @doc """
  Coordinate real-time cross-domain updates.
  """
  def coordinate_real_time_updates(integration_id, update_spec, correlation_id) do
    Logger.info("Coordinating real-time cross-domain updates",
      integration_id: integration_id,
      correlation_id: correlation_id
    )

    # Setup real-time coordination infrastructure
    coordination_infrastructure = setup_real_time_coordination(update_spec, correlation_id)

    # Configure event streaming
    event_streams = configure_cross_domain_event_streams(update_spec, correlation_id)

    # Setup update propagation
    propagation_system = setup_update_propagation(update_spec, correlation_id)

    # Initialize monitoring
    monitoring_system = setup_real_time_monitoring(update_spec, correlation_id)

    {:ok, %{
      infrastructure: coordination_infrastructure,
      event_streams: event_streams,
      propagation: propagation_system,
      monitoring: monitoring_system,
      correlation_id: correlation_id
    }}
  end

  @doc """
  Handle integration error recovery and resilience.
  """
  def handle_integration_errors(integration_id, error_spec, correlation_id) do
    Logger.warn("Handling integration errors",
      integration_id: integration_id,
      error_type: error_spec.type,
      correlation_id: correlation_id
    )

    # Analyze error impact
    error_impact = analyze_error_impact(error_spec, integration_id)

    # Select recovery strategy
    recovery_strategy = select_recovery_strategy(error_impact, error_spec)

    # Execute recovery actions
    recovery_result = execute_recovery_actions(recovery_strategy, integration_id, correlation_id)

    # Update integration state
    update_integration_state(integration_id, recovery_result, correlation_id)

    {:ok, %{
      error_impact: error_impact,
      recovery_strategy: recovery_strategy,
      recovery_result: recovery_result,
      correlation_id: correlation_id
    }}
  end

  # Private implementation functions with stubs for demonstration
  defp generate_correlation_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp generate_integration_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    "integration-#{timestamp}-#{random}"
  end

  defp get_domain_preparation_phases(integration_spec) do
    Enum.map(integration_spec.domains, fn domain ->
      :"#{domain}_preparation"
    end)
  end

  defp setup_domain_coordinators(_integration), do: %{}
  defp setup_integration_channels(_integration), do: []
  defp assign_integration_agents(_integration), do: []
  defp setup_integration_telemetry(_integration), do: :ok
  defp start_integration_phase(state, _phase), do: {:ok, state}
  defp analyze_data_flow_requirements(_spec), do: %{}
  defp design_data_flow_architecture(_analysis, _correlation_id), do: %{}
  defp implement_data_flow_coordination(_architecture, _correlation_id), do: %{}
  defp validate_data_flow_performance(_result, _correlation_id), do: %{}
  defp setup_real_time_coordination(_spec, _correlation_id), do: %{}
  defp configure_cross_domain_event_streams(_spec, _correlation_id), do: %{}
  defp setup_update_propagation(_spec, _correlation_id), do: %{}
  defp setup_real_time_monitoring(_spec, _correlation_id), do: %{}
  defp analyze_error_impact(_error_spec, _integration_id), do: %{}
  defp select_recovery_strategy(_impact, _error_spec), do: :automatic_recovery
  defp execute_recovery_actions(_strategy, _integration_id, _correlation_id), do: %{}
  defp update_integration_state(_integration_id, _result, _correlation_id), do: :ok
end
```

### 2. **Performance Optimization Framework**

Cross-domain performance optimization and monitoring.

```elixir
defmodule PrismaticPlatform.CrossDomainPerformanceOptimizer do
  @moduledoc """
  Performance optimization for cross-domain operations.
  Monitors and optimizes performance across all integrated domains.
  """

  use GenServer
  require Logger

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(opts) do
    Logger.info("Starting cross-domain performance optimizer")

    # Setup performance monitoring for all domains
    domain_monitors = setup_domain_performance_monitors()

    # Initialize optimization algorithms
    optimization_algorithms = initialize_optimization_algorithms()

    # Setup performance metrics collection
    metrics_collectors = setup_metrics_collection()

    state = %{
      domain_monitors: domain_monitors,
      optimization_algorithms: optimization_algorithms,
      metrics_collectors: metrics_collectors,
      performance_baselines: %{},
      optimization_history: [],
      active_optimizations: %{}
    }

    # Schedule periodic performance analysis
    schedule_performance_analysis()

    {:ok, state}
  end

  def handle_info(:analyze_performance, state) do
    # Collect performance metrics from all domains
    current_metrics = collect_cross_domain_metrics(state.domain_monitors)

    # Analyze performance against baselines
    performance_analysis = analyze_cross_domain_performance(current_metrics, state.performance_baselines)

    # Identify optimization opportunities
    optimization_opportunities = identify_optimization_opportunities(performance_analysis)

    # Apply automatic optimizations
    optimization_results = apply_automatic_optimizations(optimization_opportunities, state.optimization_algorithms)

    # Update state with optimization results
    updated_state = update_optimization_state(state, optimization_results)

    # Schedule next analysis
    schedule_performance_analysis()

    {:noreply, updated_state}
  end

  defp setup_domain_performance_monitors do
    %{
      storage: setup_storage_performance_monitor(),
      analytics: setup_analytics_performance_monitor(),
      web: setup_web_performance_monitor(),
      intelligence: setup_intelligence_performance_monitor()
    }
  end

  defp collect_cross_domain_metrics(monitors) do
    %{
      storage_metrics: collect_storage_metrics(monitors.storage),
      analytics_metrics: collect_analytics_metrics(monitors.analytics),
      web_metrics: collect_web_metrics(monitors.web),
      intelligence_metrics: collect_intelligence_metrics(monitors.intelligence),
      cross_domain_metrics: collect_cross_domain_interaction_metrics()
    }
  end

  defp analyze_cross_domain_performance(current_metrics, baselines) do
    %{
      storage_performance: analyze_domain_performance(current_metrics.storage_metrics, Map.get(baselines, :storage, %{})),
      analytics_performance: analyze_domain_performance(current_metrics.analytics_metrics, Map.get(baselines, :analytics, %{})),
      web_performance: analyze_domain_performance(current_metrics.web_metrics, Map.get(baselines, :web, %{})),
      intelligence_performance: analyze_domain_performance(current_metrics.intelligence_metrics, Map.get(baselines, :intelligence, %{})),
      cross_domain_efficiency: analyze_cross_domain_efficiency(current_metrics.cross_domain_metrics),
      bottlenecks: identify_cross_domain_bottlenecks(current_metrics),
      trends: analyze_performance_trends(current_metrics, baselines)
    }
  end

  defp identify_optimization_opportunities(performance_analysis) do
    opportunities = []

    # Check for domain-specific optimization opportunities
    opportunities = if performance_analysis.storage_performance.efficiency < 0.8 do
      [%{type: :storage_optimization, priority: :high, domain: :storage} | opportunities]
    else
      opportunities
    end

    opportunities = if performance_analysis.cross_domain_efficiency < 0.7 do
      [%{type: :cross_domain_optimization, priority: :high, domains: [:all]} | opportunities]
    else
      opportunities
    end

    # Check for communication optimization opportunities
    opportunities = if length(performance_analysis.bottlenecks) > 0 do
      [%{type: :communication_optimization, priority: :medium, bottlenecks: performance_analysis.bottlenecks} | opportunities]
    else
      opportunities
    end

    opportunities
  end

  # Stub implementations for performance monitoring and optimization
  defp setup_storage_performance_monitor, do: %{enabled: true}
  defp setup_analytics_performance_monitor, do: %{enabled: true}
  defp setup_web_performance_monitor, do: %{enabled: true}
  defp setup_intelligence_performance_monitor, do: %{enabled: true}
  defp initialize_optimization_algorithms, do: %{}
  defp setup_metrics_collection, do: %{}
  defp schedule_performance_analysis, do: Process.send_after(self(), :analyze_performance, 60_000)
  defp collect_storage_metrics(_monitor), do: %{efficiency: 0.85}
  defp collect_analytics_metrics(_monitor), do: %{efficiency: 0.90}
  defp collect_web_metrics(_monitor), do: %{efficiency: 0.88}
  defp collect_intelligence_metrics(_monitor), do: %{efficiency: 0.82}
  defp collect_cross_domain_interaction_metrics, do: %{efficiency: 0.75}
  defp analyze_domain_performance(_current, _baseline), do: %{efficiency: 0.85}
  defp analyze_cross_domain_efficiency(_metrics), do: 0.75
  defp identify_cross_domain_bottlenecks(_metrics), do: []
  defp analyze_performance_trends(_current, _baselines), do: %{trend: :stable}
  defp apply_automatic_optimizations(_opportunities, _algorithms), do: %{applied: []}
  defp update_optimization_state(state, _results), do: state
end
```

These cross-domain integration patterns provide a comprehensive framework for coordinating complex
multi-domain operations across the Prismatic Platform, ensuring efficient communication, optimized
performance, and seamless functionality across storage, analytics, web, and intelligence domains.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
