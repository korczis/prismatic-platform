+++
title = "Evolutionary Coordination Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "agent", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/evolutionary-coordination-patterns.md"
provider = "any"
variables = ["customization_notes", "domain_name", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 3634
use_cases = ["Code snippet integration", "Reusable component", "Elixir module generation"]
related_prompts = ["development-coordination-patterns", "cross-pollination-matrix", "cognitive-modeling-patterns", "chatgpt-integration-patterns", "intelligence-fusion-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

**Fragment Type**: Coordination Patterns
**Domain**: Multi-Agent Evolutionary Systems
**Authority**: Mendel Meta-Agent
**Version**: 1.0.0
**Last Updated**: 2025-10-31

## Overview

Evolutionary coordination patterns enable agent societies to continuously improve through genetic algorithms, natural selection, and adaptive learning. These patterns transform static agent coordination into dynamic, self-optimizing systems.

## Core Patterns

### 1. Genetic Agent Selection Pattern

```elixir
defmodule EvolutionaryPatterns.GeneticSelection do
  @moduledoc """
  Select optimal agents using genetic algorithm principles.
  """

  @doc """
  Tournament selection: competitive agent evaluation
  """
  def tournament_selection(agent_pool, tournament_size, fitness_fn) do
    tournament =
      agent_pool
      |> Enum.take_random(tournament_size)
      |> Enum.map(fn agent -> {agent, fitness_fn.(agent)} end)
      |> Enum.sort_by(fn {_agent, fitness} -> fitness end, :desc)

    {winner, _fitness} = List.first(tournament)
    winner
  end

  @doc """
  Roulette wheel selection: probability-based selection
  """
  def roulette_selection(agent_pool, fitness_fn) do
    total_fitness =
      agent_pool
      |> Enum.map(fitness_fn)
      |> Enum.sum()

    selection_point = :rand.uniform() * total_fitness

    agent_pool
    |> Enum.reduce_while(0, fn agent, cumulative_fitness ->
      new_cumulative = cumulative_fitness + fitness_fn.(agent)

      if new_cumulative >= selection_point do
        {:halt, agent}
      else
        {:cont, new_cumulative}
      end
    end)
  end

  @doc """
  Elitism: preserve best performers
  """
  def elitism_selection(agent_pool, elite_percentage, fitness_fn) do
    elite_count = round(length(agent_pool) * elite_percentage)

    agent_pool
    |> Enum.map(fn agent -> {agent, fitness_fn.(agent)} end)
    |> Enum.sort_by(fn {_agent, fitness} -> fitness end, :desc)
    |> Enum.take(elite_count)
    |> Enum.map(fn {agent, _fitness} -> agent end)
  end
end
```

### 2. Agent Crossover Pattern

```elixir
defmodule EvolutionaryPatterns.AgentCrossover do
  @moduledoc """
  Combine capabilities from multiple agents to create offspring.
  """

  @doc """
  Uniform crossover: randomly inherit traits
  """
  def uniform_crossover(parent1, parent2) do
    child = %{parent1 |
      cognitive_traits: blend_traits(parent1.cognitive_traits, parent2.cognitive_traits),
      capabilities: merge_capabilities(parent1.capabilities, parent2.capabilities),
      learning_rate: average([parent1.learning_rate, parent2.learning_rate]),
      coordination_patterns: combine_patterns(parent1.coordination_patterns, parent2.coordination_patterns)
    }

    child
  end

  @doc """
  Single-point crossover: split and recombine
  """
  def single_point_crossover(parent1, parent2) do
    crossover_point = :rand.uniform(capability_count(parent1))

    {p1_first, p1_second} = split_capabilities(parent1, crossover_point)
    {p2_first, p2_second} = split_capabilities(parent2, crossover_point)

    child1 = merge_split_capabilities(p1_first, p2_second)
    child2 = merge_split_capabilities(p2_first, p1_second)

    [child1, child2]
  end

  @doc """
  Multipoint crossover: multiple recombination points
  """
  def multipoint_crossover(parent1, parent2, num_points) do
    crossover_points =
      1..num_points
      |> Enum.map(fn _ -> :rand.uniform(capability_count(parent1)) end)
      |> Enum.sort()

    segments1 = split_at_points(parent1, crossover_points)
    segments2 = split_at_points(parent2, crossover_points)

    recombine_segments(segments1, segments2)
  end

  defp blend_traits(traits1, traits2) do
    Map.merge(traits1, traits2, fn _k, v1, v2 ->
      cond do
        is_number(v1) and is_number(v2) -> (v1 + v2) / 2
        is_list(v1) and is_list(v2) -> Enum.uniq(v1 ++ v2)
        :rand.uniform() > 0.5 -> v1
        true -> v2
      end
    end)
  end
end
```

### 3. Adaptive Mutation Pattern

```elixir
defmodule EvolutionaryPatterns.AdaptiveMutation do
  @moduledoc """
  Apply beneficial mutations to agent capabilities.
  """

  @doc """
  Gaussian mutation: small random changes
  """
  def gaussian_mutation(agent, mutation_rate, mutation_strength) do
    if :rand.uniform() < mutation_rate do
      mutated_traits =
        agent.cognitive_traits
        |> Enum.map(fn {trait, value} ->
          if is_number(value) do
            noise = :rand.normal(0, mutation_strength)
            {trait, clamp(value + noise, 0, 1)}
          else
            {trait, value}
          end
        end)
        |> Map.new()

      %{agent | cognitive_traits: mutated_traits}
    else
      agent
    end
  end

  @doc """
  Adaptive mutation: adjust rate based on fitness landscape
  """
  def adaptive_mutation(agent, generation, fitness_history) do
    mutation_rate = calculate_adaptive_rate(fitness_history)
    mutation_type = select_mutation_type(agent, generation)

    apply_mutation(agent, mutation_type, mutation_rate)
  end

  defp calculate_adaptive_rate(fitness_history) do
    # Increase mutation when stagnating, decrease when improving
    recent_improvement = calculate_improvement_trend(fitness_history)

    base_rate = 0.05

    cond do
      recent_improvement < 0.01 -> base_rate * 2  # Stagnating, explore more
      recent_improvement > 0.1 -> base_rate * 0.5 # Improving, exploit more
      true -> base_rate
    end
  end

  @doc """
  Directed mutation: mutation towards better performance
  """
  def directed_mutation(agent, performance_gradient) do
    improved_traits =
      agent.cognitive_traits
      |> Enum.map(fn {trait, value} ->
        gradient = Map.get(performance_gradient, trait, 0)
        mutation_direction = if gradient > 0, do: 1, else: -1
        step_size = abs(gradient) * 0.1

        {trait, clamp(value + mutation_direction * step_size, 0, 1)}
      end)
      |> Map.new()

    %{agent | cognitive_traits: improved_traits}
  end
end
```

### 4. Fitness Evaluation Pattern

```elixir
defmodule EvolutionaryPatterns.FitnessEvaluation do
  @moduledoc """
  Evaluate agent fitness across multiple dimensions.
  """

  @doc """
  Multi-objective fitness evaluation
  """
  def evaluate_multi_objective_fitness(agent) do
    objectives = %{
      task_success: evaluate_task_performance(agent),
      coordination: evaluate_coordination_quality(agent),
      efficiency: evaluate_resource_efficiency(agent),
      innovation: evaluate_novelty_score(agent),
      adaptation: evaluate_learning_speed(agent)
    }

    # Weighted sum or Pareto dominance
    composite_fitness = calculate_composite_fitness(objectives, weights())

    %{
      objectives: objectives,
      composite: composite_fitness,
      pareto_rank: calculate_pareto_rank(agent, objectives)
    }
  end

  @doc """
  Dynamic fitness function adaptation
  """
  def adaptive_fitness_evaluation(agent, environment_state) do
    # Adjust fitness criteria based on current environment
    fitness_weights = adapt_weights_to_environment(environment_state)

    base_fitness = evaluate_multi_objective_fitness(agent)

    %{base_fitness | composite: reweight_fitness(base_fitness.objectives, fitness_weights)}
  end

  @doc """
  Relative fitness evaluation
  """
  def relative_fitness_evaluation(agent, population) do
    agent_fitness = evaluate_multi_objective_fitness(agent)

    population_statistics = calculate_population_statistics(population)

    %{
      absolute: agent_fitness,
      relative_rank: calculate_relative_rank(agent_fitness, population_statistics),
      percentile: calculate_percentile(agent_fitness, population_statistics),
      z_score: calculate_z_score(agent_fitness, population_statistics)
    }
  end

  defp weights do
    %{
      task_success: 0.3,
      coordination: 0.25,
      efficiency: 0.2,
      innovation: 0.15,
      adaptation: 0.1
    }
  end
end
```

### 5. Population Diversity Pattern

```elixir
defmodule EvolutionaryPatterns.DiversityMaintenance do
  @moduledoc """
  Maintain population diversity to prevent premature convergence.
  """

  @doc """
  Diversity-preserving selection
  """
  def diversity_preserving_selection(agent_pool, target_diversity) do
    current_diversity = measure_population_diversity(agent_pool)

    if current_diversity < target_diversity do
      # Emphasize diverse agents
      agent_pool
      |> assign_diversity_bonus()
      |> select_with_diversity_pressure()
    else
      # Normal selection
      standard_selection(agent_pool)
    end
  end

  @doc """
  Niching: maintain multiple subpopulations
  """
  def niching_strategy(agent_pool, num_niches) do
    # K-means clustering of agent capabilities
    niches = cluster_agents(agent_pool, num_niches)

    # Select from each niche proportionally
    Enum.flat_map(niches, fn niche ->
      niche_size = max(1, div(length(agent_pool), num_niches))
      select_from_niche(niche, niche_size)
    end)
  end

  @doc """
  Diversity metrics
  """
  def measure_population_diversity(agent_pool) do
    # Genetic diversity
    genotypic_diversity = calculate_genotypic_diversity(agent_pool)

    # Behavioral diversity
    phenotypic_diversity = calculate_phenotypic_diversity(agent_pool)

    # Capability diversity
    capability_diversity = calculate_capability_diversity(agent_pool)

    %{
      genotypic: genotypic_diversity,
      phenotypic: phenotypic_diversity,
      capability: capability_diversity,
      overall: (genotypic_diversity + phenotypic_diversity + capability_diversity) / 3
    }
  end

  defp calculate_genotypic_diversity(agent_pool) do
    # Pairwise genetic distance
    distances =
      for agent1 <- agent_pool, agent2 <- agent_pool, agent1.id != agent2.id do
        genetic_distance(agent1, agent2)
      end

    Enum.sum(distances) / length(distances)
  end
end
```

### 6. Evolutionary Pressure Pattern

```elixir
defmodule EvolutionaryPatterns.EvolutionaryPressure do
  @moduledoc """
  Apply selective pressures to guide evolution.
  """

  @doc """
  Environmental pressure: adapt to changing conditions
  """
  def environmental_pressure(agent_pool, environment) do
    pressure_function = create_pressure_function(environment)

    agent_pool
    |> Enum.map(fn agent ->
      pressure_score = pressure_function.(agent)
      %{agent | fitness_modifier: pressure_score}
    end)
  end

  @doc """
  Competitive pressure: inter-agent competition
  """
  def competitive_pressure(agent_pool) do
    # Each agent competes with others
    competition_results =
      for agent <- agent_pool do
        competitors = Enum.reject(agent_pool, &(&1.id == agent.id))
        win_rate = calculate_win_rate(agent, competitors)

        {agent, win_rate}
      end

    competition_results
    |> Enum.map(fn {agent, win_rate} ->
      %{agent | competitive_fitness: win_rate}
    end)
  end

  @doc """
  Cooperative pressure: reward collaboration
  """
  def cooperative_pressure(agent_pool) do
    # Measure agents' contribution to collective success
    agent_pool
    |> Enum.map(fn agent ->
      cooperation_score = measure_cooperation_quality(agent, agent_pool)
      %{agent | cooperation_fitness: cooperation_score}
    end)
  end

  @doc """
  Novelty pressure: encourage innovation
  """
  def novelty_pressure(agent_pool, behavior_archive) do
    agent_pool
    |> Enum.map(fn agent ->
      novelty_score = calculate_novelty(agent, behavior_archive)
      %{agent | novelty_fitness: novelty_score}
    end)
  end
end
```

## Integration Patterns

### Mendel Meta-Agent Integration

```elixir
defmodule Integration.MendelMetaAgent do
  @doc """
  Complete evolutionary cycle integration
  """
  def evolutionary_cycle(society) do
    society
    |> EvolutionaryPatterns.FitnessEvaluation.evaluate_population()
    |> EvolutionaryPatterns.GeneticSelection.select_parents()
    |> EvolutionaryPatterns.AgentCrossover.create_offspring()
    |> EvolutionaryPatterns.AdaptiveMutation.mutate_population()
    |> EvolutionaryPatterns.DiversityMaintenance.ensure_diversity()
    |> EvolutionaryPatterns.EvolutionaryPressure.apply_pressures()
    |> finalize_new_generation()
  end

  @doc """
  Real-time evolutionary optimization
  """
  def continuous_evolution(society) do
    GenServer.start_link(__MODULE__, society, name: :"evolution_#{society.id}")
  end

  def handle_info(:evolve, state) do
    new_generation = evolutionary_cycle(state.society)

    if improvement_detected?(state.society, new_generation) do
      deploy_improved_society(new_generation)
    end

    schedule_next_evolution()
    {:noreply, %{state | society: new_generation}}
  end
end
```

## Best Practices

### 1. Balanced Evolution
- Maintain diversity while pursuing optimization
- Use elitism to preserve best solutions
- Apply adaptive mutation rates
- Monitor for premature convergence

### 2. Multi-Objective Optimization
- Consider multiple fitness dimensions
- Use Pareto optimization for trade-offs
- Weight objectives based on priorities
- Adapt weights to changing requirements

### 3. Ethical Evolution
- Constrain mutation to safe ranges
- Monitor for harmful emergent behaviors
- Maintain human oversight on critical decisions
- Implement safety bounds on capabilities

### 4. Performance Optimization
- Parallelize fitness evaluations
- Cache fitness scores when possible
- Use incremental evaluation strategies
- Optimize genetic operators for speed

## Success Metrics

- **Convergence Rate**: Generations to reach target fitness
- **Diversity Index**: Population diversity maintained
- **Improvement Velocity**: Fitness improvement per generation
- **Breakthrough Rate**: Novel capabilities discovered
- **Stability**: Solution quality variance over time

## References

- Mendel Meta-Agent: `.claude/agents/meta/mendel-meta-agent.md`
- Cognitive Modeling: `.claude/fragments/cognitive-modeling-patterns.md`
- Agent Coordination: `.claude/agents/ai-coordination-expert.md`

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
