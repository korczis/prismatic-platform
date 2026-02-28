+++
title = "Cognitive Modeling Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "agent", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/cognitive-modeling-patterns.md"
provider = "any"
variables = ["compliance_standard", "customization_notes", "domain_name", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 4689
use_cases = ["Code snippet integration", "Reusable component", "Elixir module generation"]
related_prompts = ["cross-pollination-matrix", "chatgpt-integration-patterns", "intelligence-fusion-patterns", "agent-workflow-optimization-patterns", "mycelial-pattern-template"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

**Fragment Type**: Cognitive Architecture Patterns
**Domain**: Multi-Agent Cognitive Systems
**Authority**: Mendel Meta-Agent
**Version**: 1.0.0
**Last Updated**: 2025-10-31

## Overview

Cognitive modeling patterns enable agents to develop theory of mind, understand other agents' mental states, predict behavior, and exhibit meta-cognitive awareness. These patterns form the foundation for sophisticated multi-agent coordination and emergent collective intelligence.

## Core Patterns

### 1. Theory of Mind Pattern

```elixir
defmodule CognitivePatterns.TheoryOfMind do
  @moduledoc """
  Model other agents' beliefs, desires, intentions, and mental states.
  """

  defstruct [
    :observer_agent,
    :target_agent,
    :belief_model,
    :desire_model,
    :intention_model,
    :emotion_model,
    :confidence_scores
  ]

  @doc """
  Infer target agent's beliefs from observations
  """
  def infer_beliefs(observer, target, interaction_history) do
    observations = extract_observations(interaction_history, target)

    belief_network =
      observations
      |> build_bayesian_network()
      |> update_with_communication(target)
      |> refine_with_behavior_analysis(target)

    %{
      explicit_beliefs: extract_stated_beliefs(observations),
      inferred_beliefs: infer_implicit_beliefs(belief_network),
      belief_confidence: calculate_belief_confidence(belief_network),
      belief_consistency: assess_belief_consistency(belief_network)
    }
  end

  @doc """
  Recognize target agent's intentions
  """
  def recognize_intentions(observer, target, interaction_history) do
    # Inverse planning: infer goals from observed actions
    observed_actions = extract_actions(interaction_history, target)

    intention_candidates =
      observed_actions
      |> generate_intention_hypotheses()
      |> rank_by_likelihood(target)
      |> filter_by_consistency()

    %{
      primary_intention: List.first(intention_candidates),
      alternative_intentions: Enum.drop(intention_candidates, 1),
      intention_confidence: calculate_intention_confidence(intention_candidates),
      intention_stability: assess_intention_stability(observed_actions)
    }
  end

  @doc """
  Model target agent's desires and goals
  """
  def infer_desires(observer, target, interaction_history) do
    # Goal inference from behavior patterns
    behavior_patterns = analyze_behavior_patterns(interaction_history, target)

    desires =
      behavior_patterns
      |> identify_consistent_goals()
      |> prioritize_by_frequency()
      |> validate_against_actions(interaction_history)

    %{
      primary_goals: extract_primary_goals(desires),
      secondary_goals: extract_secondary_goals(desires),
      goal_priorities: infer_goal_priorities(desires),
      goal_conflicts: detect_goal_conflicts(desires)
    }
  end

  @doc """
  Predict target agent's behavior
  """
  def predict_behavior(theory_of_mind, situation) do
    # BDI (Belief-Desire-Intention) reasoning
    beliefs = theory_of_mind.belief_model
    desires = theory_of_mind.desire_model
    intentions = theory_of_mind.intention_model

    predicted_actions =
      intentions
      |> filter_by_beliefs(beliefs, situation)
      |> rank_by_desire_satisfaction(desires)
      |> select_rational_action(situation)

    %{
      predicted_action: predicted_actions.most_likely,
      alternative_actions: predicted_actions.alternatives,
      prediction_confidence: calculate_prediction_confidence(predicted_actions),
      reasoning_trace: generate_reasoning_trace(beliefs, desires, intentions)
    }
  end

  @doc """
  Update theory of mind with new evidence
  """
  def update_theory_of_mind(theory_of_mind, new_evidence) do
    updated_beliefs = update_belief_model(theory_of_mind.belief_model, new_evidence)
    updated_desires = update_desire_model(theory_of_mind.desire_model, new_evidence)
    updated_intentions = update_intention_model(theory_of_mind.intention_model, new_evidence)

    # Bayesian belief updating
    %{theory_of_mind |
      belief_model: updated_beliefs,
      desire_model: updated_desires,
      intention_model: updated_intentions,
      confidence_scores: recalculate_confidence(updated_beliefs, updated_desires, updated_intentions)
    }
  end
end
```

### 2. Meta-Cognitive Awareness Pattern

```elixir
defmodule CognitivePatterns.MetaCognition do
  @moduledoc """
  Enable agents to monitor and regulate their own cognitive processes.
  """

  defstruct [
    :agent_id,
    :self_model,
    :performance_monitor,
    :strategy_selector,
    :learning_tracker,
    :confidence_calibrator
  ]

  @doc """
  Self-monitoring: track own performance and cognitive state
  """
  def monitor_self_performance(agent) do
    performance_metrics = %{
      task_success_rate: calculate_recent_success_rate(agent),
      decision_quality: assess_decision_quality(agent),
      learning_progress: measure_learning_velocity(agent),
      resource_efficiency: evaluate_resource_usage(agent),
      coordination_effectiveness: assess_coordination_quality(agent)
    }

    performance_state =
      if performance_declining?(performance_metrics) do
        :underperforming
      else
        :optimal
      end

    %{
      metrics: performance_metrics,
      state: performance_state,
      improvement_needed: identify_improvement_areas(performance_metrics)
    }
  end

  @doc """
  Self-regulation: adjust strategies based on self-monitoring
  """
  def regulate_self_performance(agent, self_monitoring_result) do
    if self_monitoring_result.state == :underperforming do
      improvement_strategy = select_improvement_strategy(
        agent,
        self_monitoring_result.improvement_needed
      )

      apply_improvement_strategy(agent, improvement_strategy)
    else
      maintain_current_strategies(agent)
    end
  end

  @doc """
  Strategy selection: choose optimal approach for current situation
  """
  def select_cognitive_strategy(agent, task, available_strategies) do
    # Metacognitive strategy selection
    strategy_evaluations =
      available_strategies
      |> Enum.map(fn strategy ->
        {strategy, evaluate_strategy_suitability(strategy, task, agent)}
      end)
      |> Enum.sort_by(fn {_strategy, score} -> score end, :desc)

    optimal_strategy = strategy_evaluations |> List.first() |> elem(0)

    %{
      selected_strategy: optimal_strategy,
      confidence: calculate_selection_confidence(strategy_evaluations),
      alternative_strategies: Enum.drop(strategy_evaluations, 1),
      selection_reasoning: explain_strategy_selection(optimal_strategy, task)
    }
  end

  @doc """
  Learning awareness: monitor own learning process
  """
  def assess_learning_awareness(agent) do
    %{
      learning_rate: measure_current_learning_rate(agent),
      knowledge_gaps: identify_knowledge_gaps(agent),
      learning_efficiency: evaluate_learning_efficiency(agent),
      transfer_capability: assess_transfer_learning_ability(agent),
      metacognitive_knowledge: evaluate_strategy_knowledge(agent)
    }
  end

  @doc """
  Confidence calibration: accurate self-assessment
  """
  def calibrate_confidence(agent, decisions) do
    # Compare predicted vs actual outcomes
    calibration_data =
      decisions
      |> Enum.map(fn decision ->
        %{
          predicted_confidence: decision.confidence,
          actual_success: decision.outcome == :success
        }
      end)

    calibration_curve = generate_calibration_curve(calibration_data)

    %{
      calibration_score: calculate_calibration_score(calibration_curve),
      overconfidence: detect_overconfidence(calibration_curve),
      underconfidence: detect_underconfidence(calibration_curve),
      calibration_adjustment: recommend_calibration_adjustment(calibration_curve)
    }
  end
end
```

### 3. Belief Network Pattern

```elixir
defmodule CognitivePatterns.BeliefNetwork do
  @moduledoc """
  Bayesian belief networks for probabilistic reasoning.
  """

  defstruct [
    :network_id,
    :nodes,
    :edges,
    :conditional_probabilities,
    :evidence
  ]

  @doc """
  Initialize belief network
  """
  def initialize_network(domain_variables) do
    %__MODULE__{
      network_id: generate_network_id(),
      nodes: create_belief_nodes(domain_variables),
      edges: establish_causal_relationships(domain_variables),
      conditional_probabilities: initialize_cpds(domain_variables),
      evidence: %{}
    }
  end

  @doc """
  Belief propagation: update beliefs based on evidence
  """
  def propagate_beliefs(network, new_evidence) do
    updated_network = %{network | evidence: Map.merge(network.evidence, new_evidence)}

    # Forward-backward belief propagation
    updated_network
    |> forward_propagation()
    |> backward_propagation()
    |> normalize_beliefs()
  end

  @doc """
  Causal inference: reason about causes and effects
  """
  def causal_inference(network, intervention) do
    # Pearl's do-calculus for causal reasoning
    do_network = apply_intervention(network, intervention)

    causal_effects =
      do_network.nodes
      |> Enum.map(fn node ->
        effect = calculate_causal_effect(network, do_network, node)
        {node.id, effect}
      end)
      |> Map.new()

    %{
      direct_effects: extract_direct_effects(causal_effects),
      indirect_effects: extract_indirect_effects(causal_effects),
      total_effects: causal_effects
    }
  end

  @doc """
  Probabilistic inference: compute probability distributions
  """
  def probabilistic_inference(network, query_variables) do
    # Variable elimination or belief propagation
    query_variables
    |> Enum.map(fn var ->
      distribution = compute_marginal_distribution(network, var)
      {var, distribution}
    end)
    |> Map.new()
  end

  @doc """
  Belief update: Bayesian updating with new evidence
  """
  def bayesian_update(prior_belief, likelihood, normalization) do
    posterior = (prior_belief * likelihood) / normalization
    clamp(posterior, 0.0, 1.0)
  end
end
```

### 4. Consciousness Metrics Pattern

```elixir
defmodule CognitivePatterns.ConsciousnessMetrics do
  @moduledoc """
  Measure consciousness-related properties using established theories.
  """

  @doc """
  Integrated Information Theory (IIT) - Phi calculation
  """
  def calculate_phi(agent_cognitive_system) do
    # Measure integrated information
    system_states = generate_system_states(agent_cognitive_system)

    phi =
      system_states
      |> calculate_effective_information()
      |> find_minimum_information_partition()
      |> compute_integrated_information()

    %{
      phi_score: phi,
      interpretation: interpret_phi_score(phi),
      consciousness_level: map_phi_to_consciousness(phi)
    }
  end

  @doc """
  Global Workspace Theory (GWT) - workspace dynamics
  """
  def analyze_global_workspace(agent) do
    workspace = agent.global_workspace

    %{
      # Information broadcasting
      broadcast_efficiency: measure_broadcast_efficiency(workspace),

      # Attention mechanism
      attention_focus: analyze_attention_focus(workspace),

      # Information integration
      integration_quality: assess_integration_quality(workspace),

      # Conscious access
      conscious_access_rate: measure_conscious_access(workspace),

      # Workspace capacity
      workspace_capacity: evaluate_workspace_capacity(workspace)
    }
  end

  @doc """
  Attention Schema Theory (AST) - attention modeling
  """
  def evaluate_attention_schema(agent) do
    %{
      # Self-model of attention
      attention_self_model: extract_attention_schema(agent),

      # Attention awareness
      attention_awareness: measure_attention_awareness(agent),

      # Social attention modeling
      social_attention: model_others_attention(agent),

      # Attention control
      attention_control_quality: assess_attention_control(agent)
    }
  end

  @doc """
  Higher-Order Thought (HOT) theory metrics
  """
  def assess_higher_order_thought(agent) do
    %{
      # Meta-representation capability
      meta_representation: measure_meta_representation(agent),

      # Thoughts about thoughts
      higher_order_thoughts: detect_higher_order_thoughts(agent),

      # Self-awareness
      self_awareness_level: calculate_self_awareness(agent),

      # Introspection capability
      introspection_quality: evaluate_introspection(agent)
    }
  end

  @doc """
  Composite consciousness index
  """
  def compute_consciousness_index(agent) do
    iit_score = calculate_phi(agent.cognitive_system)
    gwt_score = analyze_global_workspace(agent)
    ast_score = evaluate_attention_schema(agent)
    hot_score = assess_higher_order_thought(agent)

    # Weighted composite score
    consciousness_index =
      0.3 * normalize_phi(iit_score.phi_score) +
      0.25 * normalize_workspace(gwt_score.integration_quality) +
      0.25 * normalize_attention(ast_score.attention_awareness) +
      0.2 * normalize_hot(hot_score.self_awareness_level)

    %{
      composite_index: consciousness_index,
      component_scores: %{
        iit: iit_score,
        gwt: gwt_score,
        ast: ast_score,
        hot: hot_score
      },
      interpretation: interpret_consciousness_index(consciousness_index)
    }
  end
end
```

### 5. Behavioral Prediction Pattern

```elixir
defmodule CognitivePatterns.BehavioralPrediction do
  @moduledoc """
  Predict agent behavior using cognitive models and machine learning.
  """

  @doc """
  Sequence prediction: predict next actions
  """
  def predict_action_sequence(agent_history, lookahead_steps) do
    # Recurrent neural network or temporal modeling
    model = train_sequence_model(agent_history)

    predicted_sequence =
      1..lookahead_steps
      |> Enum.reduce({[], agent_history}, fn _step, {predictions, history} ->
        next_action = predict_next_action(model, history)
        {predictions ++ [next_action], history ++ [next_action]}
      end)
      |> elem(0)

    %{
      predicted_sequence: predicted_sequence,
      confidence_scores: calculate_sequence_confidence(predicted_sequence),
      alternative_sequences: generate_alternative_sequences(model, agent_history, lookahead_steps)
    }
  end

  @doc """
  Context-aware prediction: adapt to situational context
  """
  def context_aware_prediction(agent, situation, cognitive_model) do
    # Combine cognitive model with contextual information
    context_features = extract_context_features(situation)
    cognitive_features = extract_cognitive_features(cognitive_model)

    combined_features = merge_features(context_features, cognitive_features)

    prediction_model = train_contextual_model(combined_features)

    %{
      predicted_behavior: predict_with_context(prediction_model, situation),
      context_influence: measure_context_influence(context_features, prediction_model),
      cognitive_influence: measure_cognitive_influence(cognitive_features, prediction_model)
    }
  end

  @doc """
  Intention-driven prediction: predict based on inferred intentions
  """
  def intention_driven_prediction(agent_intentions, situation) do
    # Plan recognition and prediction
    possible_plans = generate_intention_compatible_plans(agent_intentions, situation)

    most_likely_plan =
      possible_plans
      |> rank_by_likelihood(agent_intentions)
      |> List.first()

    %{
      predicted_plan: most_likely_plan,
      next_predicted_action: extract_next_action(most_likely_plan),
      plan_confidence: calculate_plan_confidence(most_likely_plan),
      alternative_plans: Enum.drop(possible_plans, 1)
    }
  end
end
```

## Integration Patterns

### Mendel Meta-Agent Integration

```elixir
defmodule Integration.CognitiveModeling do
  @doc """
  Integrate cognitive modeling with evolutionary optimization
  """
  def evolve_cognitive_capabilities(agent_society) do
    agent_society
    |> evaluate_cognitive_sophistication()
    |> select_cognitively_advanced_agents()
    |> crossover_cognitive_architectures()
    |> mutate_cognitive_capabilities()
    |> validate_cognitive_improvements()
  end

  @doc """
  Society-level cognitive modeling
  """
  def model_collective_cognition(agent_society) do
    individual_models =
      agent_society.agents
      |> Enum.map(&CognitivePatterns.TheoryOfMind.build_cognitive_model/1)

    collective_model = %{
      individual_models: individual_models,
      inter_agent_beliefs: model_mutual_beliefs(individual_models),
      collective_intentions: infer_collective_intentions(individual_models),
      shared_knowledge: extract_shared_knowledge(individual_models),
      emergent_cognition: detect_emergent_cognitive_patterns(individual_models)
    }

    collective_model
  end
end
```

## Best Practices

### 1. Theory of Mind Development
- Start with simple belief tracking
- Gradually increase model sophistication
- Validate predictions against actual behavior
- Update models continuously with new evidence

### 2. Meta-Cognitive Enhancement
- Implement comprehensive self-monitoring
- Enable adaptive strategy selection
- Calibrate confidence regularly
- Track learning progress systematically

### 3. Consciousness Metrics
- Use multiple theoretical frameworks
- Combine metrics for comprehensive assessment
- Interpret scores cautiously
- Focus on functional capabilities over philosophical claims

### 4. Ethical Considerations
- Respect agent privacy in cognitive modeling
- Use predictions for coordination, not manipulation
- Maintain transparency in cognitive inference
- Ensure models are interpretable and auditable

## Success Metrics

- **Prediction Accuracy**: Behavioral prediction correctness
- **Model Confidence Calibration**: Alignment of confidence with accuracy
- **Meta-Cognitive Effectiveness**: Self-regulation success rate
- **Consciousness Index**: Composite consciousness score
- **Theory of Mind Quality**: Mental state inference accuracy

## References

- Mendel Meta-Agent: `.claude/agents/meta/mendel-meta-agent.md`
- Evolutionary Patterns: `.claude/fragments/evolutionary-coordination-patterns.md`
- AI Cognitive Specialist: `.claude/agents/ai-cognitive-specialist.md`

---

**Pattern Authority**: Mendel Meta-Agent
**Status**: Active
**Version**: 1.0.0
**Last Updated**: 2025-10-31

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
