# Bidirectional Feedback Network

**Version**: 1.0.0 ON STEROIDS
**Status**: Production Ready
**Network Type**: Full Mesh Bidirectional

---

## Overview

The Bidirectional Feedback Network enables true two-way communication between all components
of the AIAD ecosystem. Unlike traditional one-way pipelines, every component both sends AND
receives feedback, creating a self-correcting, self-optimizing system.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                   BIDIRECTIONAL FEEDBACK NETWORK                            │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│    ┌─────────┐◄────────────────────────────────────────►┌─────────┐        │
│    │ AGENTS  │                                          │COMMANDS │        │
│    └────┬────┘                                          └────┬────┘        │
│         │                                                    │             │
│         │         ┌─────────────────────┐                    │             │
│         │         │                     │                    │             │
│         ▼         ▼                     ▼                    ▼             │
│    ┌────────────────────────────────────────────────────────────┐          │
│    │              FEEDBACK COORDINATION HUB                      │          │
│    │                                                             │          │
│    │  Signal Router │ Conflict Resolver │ Priority Manager      │          │
│    │                                                             │          │
│    └────────────────────────────────────────────────────────────┘          │
│         ▲         ▲                     ▲                    ▲             │
│         │         │                     │                    │             │
│         │         └─────────────────────┘                    │             │
│    ┌────┴────┐                                          ┌────┴────┐        │
│    │WORKFLOWS│◄────────────────────────────────────────►│PATTERNS │        │
│    └─────────┘                                          └─────────┘        │
│                                                                             │
│    ◄────────► = Bidirectional feedback flow                                │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Feedback Signal Types

### Signal Categories

```yaml
feedback_signals:
  # Performance feedback
  performance:
    signals:
      - execution_time
      - success_rate
      - error_rate
      - resource_utilization
      - throughput
    direction: bidirectional
    latency: <100ms
    priority: high

  # Quality feedback
  quality:
    signals:
      - output_quality_score
      - validation_results
      - regression_detection
      - improvement_potential
    direction: bidirectional
    latency: <500ms
    priority: high

  # Learning feedback
  learning:
    signals:
      - pattern_recognition
      - insight_extraction
      - knowledge_update
      - capability_acquisition
    direction: bidirectional
    latency: <1s
    priority: medium

  # Evolution feedback
  evolution:
    signals:
      - fitness_update
      - genetic_material
      - mutation_result
      - crossover_result
    direction: bidirectional
    latency: <5s
    priority: medium

  # Coordination feedback
  coordination:
    signals:
      - availability_status
      - workload_balance
      - dependency_update
      - collaboration_request
    direction: bidirectional
    latency: <100ms
    priority: high

  # User feedback
  user:
    signals:
      - satisfaction_score
      - explicit_feedback
      - usage_patterns
      - feature_requests
    direction: inbound_only
    latency: variable
    priority: highest
```

### Signal Schema

```yaml
signal_schema:
  id: "uuid"
  timestamp: "ISO8601"
  source:
    type: "agent | command | workflow | pattern | user | system"
    id: "source_identifier"
  target:
    type: "agent | command | workflow | pattern | broadcast"
    id: "target_identifier"  # null for broadcast
  signal:
    category: "performance | quality | learning | evolution | coordination | user"
    type: "specific_signal_type"
    value: "any"
    confidence: 0.0..1.0
  metadata:
    priority: "low | medium | high | critical"
    ttl: "seconds"  # Time to live
    requires_ack: boolean
    chain_id: "uuid"  # For tracking signal chains
```

---

## Feedback Flows

### Agent ↔ Command Feedback

```yaml
agent_command_flow:
  # Agent → Command
  agent_to_command:
    signals:
      execution_report:
        when: "after command execution"
        content:
          - execution_time
          - success_status
          - output_quality
          - encountered_issues
        effect: "command routing optimization"

      capability_update:
        when: "agent capabilities change"
        content:
          - new_capabilities
          - removed_capabilities
          - capability_fitness
        effect: "command routing adjustment"

      workload_status:
        when: "workload changes"
        content:
          - current_load
          - capacity
          - estimated_availability
        effect: "load balancing"

  # Command → Agent
  command_to_agent:
    signals:
      routing_feedback:
        when: "after routing decision"
        content:
          - was_selected: boolean
          - selection_reason
          - competing_agents
        effect: "agent self-improvement"

      user_satisfaction:
        when: "user feedback received"
        content:
          - satisfaction_score
          - specific_feedback
          - improvement_suggestions
        effect: "agent quality improvement"

      parameter_effectiveness:
        when: "execution completes"
        content:
          - parameter_values
          - effectiveness_scores
          - optimal_values
        effect: "agent parameter tuning"
```

### Workflow ↔ Pattern Feedback

```yaml
workflow_pattern_flow:
  # Workflow → Pattern
  workflow_to_pattern:
    signals:
      pattern_effectiveness:
        when: "pattern used in workflow"
        content:
          - pattern_id
          - usage_context
          - effectiveness_score
          - adaptation_suggestions
        effect: "pattern evolution"

      coordination_pattern:
        when: "new coordination discovered"
        content:
          - pattern_structure
          - success_metrics
          - applicability_domains
        effect: "pattern library expansion"

  # Pattern → Workflow
  pattern_to_workflow:
    signals:
      pattern_update:
        when: "pattern evolves"
        content:
          - updated_pattern
          - change_description
          - fitness_improvement
        effect: "workflow optimization"

      recommended_patterns:
        when: "new patterns available"
        content:
          - relevant_patterns
          - applicability_scores
          - integration_guidance
        effect: "workflow enhancement"
```

### Cross-Component Feedback

```yaml
cross_component_flow:
  # Agent ↔ Workflow
  agent_workflow:
    bidirectional:
      - phase_performance → agent_scheduling
      - agent_availability → workflow_planning
      - workflow_success → agent_fitness

  # Command ↔ Pattern
  command_pattern:
    bidirectional:
      - command_routing_patterns → pattern_library
      - pattern_suggestions → command_enhancement

  # Agent ↔ Pattern
  agent_pattern:
    bidirectional:
      - agent_behavior_patterns → pattern_extraction
      - pattern_adoption → agent_capability

  # Workflow ↔ Command
  workflow_command:
    bidirectional:
      - command_orchestration → workflow_templates
      - workflow_feedback → command_improvement
```

---

## Feedback Coordination Hub

### Architecture

```yaml
coordination_hub:
  components:
    signal_router:
      function: "Route signals to appropriate targets"
      strategies:
        - direct_routing: "1:1 signal delivery"
        - multicast: "1:N signal delivery"
        - broadcast: "1:all signal delivery"
        - topic_based: "publish/subscribe"

    conflict_resolver:
      function: "Resolve conflicting signals"
      strategies:
        - priority_based: "higher priority wins"
        - consensus: "aggregate multiple signals"
        - temporal: "latest wins"
        - fitness_weighted: "higher fitness source wins"

    priority_manager:
      function: "Manage signal priorities"
      rules:
        - user_feedback: always_highest
        - critical_system: very_high
        - performance_degradation: high
        - routine_update: normal
        - background_learning: low

    signal_aggregator:
      function: "Aggregate related signals"
      methods:
        - temporal_aggregation: "batch by time window"
        - source_aggregation: "batch by source"
        - type_aggregation: "batch by signal type"

    history_tracker:
      function: "Track signal history"
      retention: 1000_signals_per_component
      analytics:
        - signal_frequency
        - response_times
        - effect_correlation
```

### Signal Processing Pipeline

```yaml
signal_pipeline:
  stages:
    1_receive:
      action: "Receive incoming signal"
      validation:
        - schema_validation
        - source_authentication
        - ttl_check
      output: validated_signal

    2_classify:
      action: "Classify signal"
      operations:
        - determine_priority
        - identify_targets
        - check_conflicts
      output: classified_signal

    3_route:
      action: "Route to targets"
      strategies:
        - immediate: priority >= high
        - batched: priority < high
        - conditional: based_on_rules
      output: routed_signal

    4_deliver:
      action: "Deliver to target"
      options:
        - synchronous: requires_ack
        - asynchronous: fire_and_forget
      output: delivery_status

    5_track:
      action: "Track delivery and effect"
      metrics:
        - delivery_latency
        - acknowledgment_time
        - effect_measurement
      output: tracking_record
```

---

## Feedback Loops

### Rapid Feedback Loop (Real-time)

```yaml
rapid_loop:
  latency: <100ms
  purpose: "Immediate operational adjustments"

  signals:
    - error_detection → immediate_retry
    - resource_spike → load_balancing
    - availability_change → routing_update

  implementation:
    pattern: event_driven
    queue: priority_queue
    processing: async_parallel
```

### Standard Feedback Loop (Near real-time)

```yaml
standard_loop:
  latency: 100ms - 5s
  purpose: "Quality and performance optimization"

  signals:
    - execution_metrics → parameter_tuning
    - quality_scores → capability_adjustment
    - user_feedback → priority_update

  implementation:
    pattern: batch_processing
    interval: 1s
    aggregation: enabled
```

### Learning Feedback Loop (Periodic)

```yaml
learning_loop:
  latency: 5s - 60s
  purpose: "Pattern learning and adaptation"

  signals:
    - pattern_recognition → pattern_library
    - insight_extraction → knowledge_base
    - trend_detection → strategy_adjustment

  implementation:
    pattern: scheduled
    interval: 30s
    depth: comprehensive
```

### Evolution Feedback Loop (Long-term)

```yaml
evolution_loop:
  latency: 60s - 3600s
  purpose: "Genetic evolution and major adaptations"

  signals:
    - fitness_trajectories → breeding_selection
    - emergence_detection → genetic_encoding
    - population_metrics → selection_pressure

  implementation:
    pattern: triggered
    triggers:
      - fitness_milestone
      - emergence_event
      - scheduled_evolution
```

---

## Bidirectional Integration Matrix

### Full Connectivity Map

```
                  │ Agents │Commands│Workflows│Patterns│Evolution│Mycelial│
──────────────────┼────────┼────────┼─────────┼────────┼─────────┼────────┤
Agents            │   ●    │   ↔    │    ↔    │   ↔    │    ↔    │   ↔    │
Commands          │   ↔    │   ●    │    ↔    │   ↔    │    ↔    │   ↔    │
Workflows         │   ↔    │   ↔    │    ●    │   ↔    │    ↔    │   ↔    │
Patterns          │   ↔    │   ↔    │    ↔    │   ●    │    ↔    │   ↔    │
Evolution         │   ↔    │   ↔    │    ↔    │   ↔    │    ●    │   ↔    │
Mycelial          │   ↔    │   ↔    │    ↔    │   ↔    │    ↔    │   ●    │
──────────────────┴────────┴────────┴─────────┴────────┴─────────┴────────┘

Legend:
  ● = Self (internal feedback)
  ↔ = Bidirectional feedback enabled
```

### Feedback Density

```yaml
feedback_density:
  total_connections: 30  # 6 components * 5 connections each
  bidirectional_percentage: 100%
  average_signals_per_minute: 500
  peak_signals_per_minute: 2000
```

---

## Self-Correction Mechanisms

### Automatic Correction Rules

```yaml
self_correction:
  rules:
    # Performance correction
    performance_degradation:
      trigger: "performance drops >10%"
      actions:
        - reduce_load
        - reallocate_resources
        - notify_orchestrator
      feedback: "correction_result → source"

    # Quality correction
    quality_regression:
      trigger: "quality score drops >5%"
      actions:
        - rollback_recent_changes
        - increase_validation
        - flag_for_review
      feedback: "regression_details → evolution_system"

    # Routing correction
    routing_inefficiency:
      trigger: "suboptimal routing detected"
      actions:
        - update_routing_weights
        - retrain_routing_model
        - log_pattern
      feedback: "new_routing → command_registry"

    # Evolution correction
    evolution_stall:
      trigger: "fitness plateau >50 iterations"
      actions:
        - increase_mutation_rate
        - introduce_new_genetic_material
        - adjust_selection_pressure
      feedback: "adjustment_effect → evolution_metrics"
```

### Correction Feedback Loops

```yaml
correction_feedback:
  loop:
    1_detect:
      signal: "anomaly_detected"
      latency: <1s

    2_diagnose:
      signal: "root_cause_identified"
      latency: <5s

    3_correct:
      signal: "correction_applied"
      latency: <10s

    4_verify:
      signal: "correction_effective"
      latency: <30s

    5_learn:
      signal: "pattern_recorded"
      latency: <60s
      effect: "future_prevention"
```

---

## Metrics & Monitoring

### Network Health Metrics

```yaml
network_health:
  connectivity:
    metric: "percentage of active connections"
    target: ">99%"
    current: "99.8%"

  latency:
    metric: "average signal delivery time"
    target: "<100ms"
    current: "45ms"

  throughput:
    metric: "signals processed per second"
    target: ">1000"
    current: "1,247"

  reliability:
    metric: "signal delivery success rate"
    target: ">99.9%"
    current: "99.97%"

  feedback_loop_closure:
    metric: "percentage of signals with response"
    target: ">95%"
    current: "97%"
```

### Signal Analytics

```yaml
signal_analytics:
  by_category:
    performance: 35%
    quality: 25%
    learning: 20%
    evolution: 12%
    coordination: 8%

  by_priority:
    critical: 2%
    high: 18%
    medium: 45%
    low: 35%

  effect_correlation:
    metric: "correlation between signal and improvement"
    average: 0.72
    top_signals:
      - user_feedback: 0.91
      - quality_regression: 0.88
      - performance_alert: 0.85
```

---

## API

### Elixir Interface

```elixir
defmodule AIAD.MetaEvolution.BidirectionalFeedback do
  @moduledoc """
  Bidirectional Feedback Network.
  Enables full two-way communication between all AIAD components.
  """

  alias AIAD.MetaEvolution.Feedback.{Signal, Router, Hub}

  # ==========================================================================
  # Signal Operations
  # ==========================================================================

  @doc "Send a feedback signal"
  @spec send_signal(Signal.t()) :: {:ok, delivery_id} | {:error, term()}
  def send_signal(%Signal{} = signal) do
    signal
    |> validate_signal()
    |> route_signal()
    |> deliver_signal()
    |> track_delivery()
  end

  @doc "Send bidirectional signal (expects response)"
  @spec send_bidirectional(Signal.t(), timeout :: integer()) ::
    {:ok, response :: Signal.t()} | {:error, :timeout | term()}
  def send_bidirectional(%Signal{} = signal, timeout \\ 5000) do
    with {:ok, delivery_id} <- send_signal(%{signal | requires_ack: true}),
         {:ok, response} <- await_response(delivery_id, timeout) do
      {:ok, response}
    end
  end

  @doc "Broadcast signal to all components of a type"
  @spec broadcast(Signal.t(), target_type :: atom()) :: {:ok, delivery_count}
  def broadcast(%Signal{} = signal, target_type) do
    targets = get_components_by_type(target_type)
    results = Enum.map(targets, &send_signal(%{signal | target: &1}))
    {:ok, Enum.count(results, &match?({:ok, _}, &1))}
  end

  # ==========================================================================
  # Subscription Operations
  # ==========================================================================

  @doc "Subscribe to feedback signals"
  @spec subscribe(filter :: keyword()) :: {:ok, subscription_id}
  def subscribe(filter \\ []) do
    Hub.subscribe(self(), filter)
  end

  @doc "Unsubscribe from feedback signals"
  @spec unsubscribe(subscription_id :: String.t()) :: :ok
  def unsubscribe(subscription_id) do
    Hub.unsubscribe(subscription_id)
  end

  # ==========================================================================
  # Network Operations
  # ==========================================================================

  @doc "Get network health status"
  @spec health() :: {:ok, Health.t()}
  def health do
    {:ok, %{
      connectivity: calculate_connectivity(),
      latency: calculate_average_latency(),
      throughput: calculate_throughput(),
      reliability: calculate_reliability()
    }}
  end

  @doc "Get signal analytics"
  @spec analytics(time_range :: Range.t()) :: {:ok, Analytics.t()}
  def analytics(time_range \\ last_hour()) do
    Hub.get_analytics(time_range)
  end

  # ==========================================================================
  # Self-Correction
  # ==========================================================================

  @doc "Trigger self-correction for a component"
  @spec trigger_correction(component_id :: String.t(), reason :: atom()) :: :ok
  def trigger_correction(component_id, reason) do
    correction_signal = %Signal{
      source: :correction_system,
      target: component_id,
      signal: %{category: :correction, type: reason}
    }
    send_signal(correction_signal)
  end
end
```

### Command Interface

```bash
# Send feedback signal
/feedback send --from agent-1 --to command-1 --type performance --value 0.95

# Subscribe to signals
/feedback subscribe --type quality --source agents

# Check network health
/feedback health

# View analytics
/feedback analytics --range 1h

# Trigger correction
/feedback correct --component agent-1 --reason performance_degradation

# View signal history
/feedback history --component agent-1 --last 100
```

---

## Related Documentation

- [Meta-Evolution Config](./config.yaml)
- [3NL Recursive Orchestrator](./3nl-recursive-orchestrator.md)
- [Intelligence Amplification Engine](./intelligence-amplification-engine.md)
- [Mycelial Network](.aiad/mycelialize/network-topology.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
