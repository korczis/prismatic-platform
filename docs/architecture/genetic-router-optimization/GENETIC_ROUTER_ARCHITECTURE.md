# Genetic Algorithm Architecture for LLM Router Parameter Optimization

**Issue**: #212 - RouterV2 Genetic Optimization Enhancement
**Version**: 1.0.0
**Author**: ARCHER SUPREME Coordination
**Date**: 2025-12-16
**Target**: 15-25% cost savings through adaptive parameter tuning

---

## Executive Summary

This document specifies a production-grade genetic algorithm (GA) architecture for optimizing `Prismatic.LLM.RouterV2` parameters in real-time. The system leverages the existing mycelial network infrastructure for cross-instance coordination, the Prismatic genetics framework for core operations, and introduces a sophisticated A/B testing framework for safe variant validation.

**Key Innovations**:
1. **Network-Wide Fitness Function** - Aggregate performance across all instances
2. **Adaptive Mutation Framework** - Context-aware parameter variation
3. **Cross-Instance Crossover** - Optimal parameter combination from best performers
4. **Statistical A/B Testing** - Rigorous variant validation before promotion

---

## Table of Contents

1. [Architecture Overview](#1-architecture-overview)
2. [Parameter Space Mapping](#2-parameter-space-mapping)
3. [Fitness Function Design](#3-fitness-function-design)
4. [Mutation Strategies](#4-mutation-strategies)
5. [Crossover Operations](#5-crossover-operations)
6. [A/B Testing Framework](#6-ab-testing-framework)
7. [Cross-Instance Coordination Protocol](#7-cross-instance-coordination-protocol)
8. [Implementation Modules](#8-implementation-modules)
9. [Telemetry and Observability](#9-telemetry-and-observability)
10. [Safety and Rollback](#10-safety-and-rollback)

---

## 1. Architecture Overview

### 1.1 System Topology

```
                          +------------------------------------------+
                          |        Mycelial Network Coordinator       |
                          |    (Cross-Instance Genetic Coordinator)   |
                          +------------------+-------------------------+
                                             |
                +----------------------------+----------------------------+
                |                            |                            |
    +-----------v-----------+   +-----------v-----------+   +-----------v-----------+
    |   RouterV2 Instance A  |   |   RouterV2 Instance B  |   |   RouterV2 Instance C  |
    |------------------------|   |------------------------|   |------------------------|
    | GeneticOptimizer       |   | GeneticOptimizer       |   | GeneticOptimizer       |
    |   - Local Fitness Eval |   |   - Local Fitness Eval |   |   - Local Fitness Eval |
    |   - Local Mutations    |   |   - Local Mutations    |   |   - Local Mutations    |
    |   - Performance Window |   |   - Performance Window |   |   - Performance Window |
    +------------------------+   +------------------------+   +------------------------+
                |                            |                            |
                +----------------------------+----------------------------+
                                             |
                          +------------------v-----------------+
                          |       A/B Testing Framework        |
                          |-----------------------------------|
                          | - Variant Assignment               |
                          | - Statistical Significance         |
                          | - Traffic Splitting                |
                          | - Winner Promotion                 |
                          +------------------------------------+
```

### 1.2 Component Responsibilities

| Component | Responsibility |
|-----------|---------------|
| **GeneticOptimizer** | Per-instance evolution engine, local fitness evaluation |
| **MycelialGeneticCoordinator** | Cross-instance coordination, global fitness aggregation |
| **RouterGenome** | Parameter encoding as chromosome, mutation/crossover targets |
| **FitnessAggregator** | Network-wide fitness calculation from distributed metrics |
| **ABTestingFramework** | Statistical validation of genetic variants |
| **SafetyController** | Rollback triggers, parameter boundary enforcement |

### 1.3 Integration with Existing Infrastructure

The genetic optimization system integrates with:

1. **RouterV2 v2.2** - Existing genetic config structure and evolution scheduling
2. **MycelialCoordinator** - LLM signal propagation (`propagate_llm_*` functions)
3. **Prismatic.Genetics** - Core genetic operators (mutation, crossover, selection)
4. **Telemetry** - `[:prismatic, :llm, :router_v2, :*]` event streams
5. **PrismaticBlackboard** - Configuration state synchronization

---

## 2. Parameter Space Mapping

### 2.1 Optimizable Parameters

The RouterV2 has 11 optimizable parameters organized into 4 functional domains:

```elixir
defmodule Prismatic.LLM.RouterV2.Genome do
  @moduledoc """
  Genetic encoding of RouterV2 configuration parameters.

  Each parameter is encoded as a gene with:
  - Name: Parameter identifier
  - Value: Current value
  - Bounds: [min, max] valid range
  - Mutation rate: Per-gene mutation probability
  - Type: :float | :integer | :boolean
  """

  @type t :: %__MODULE__{
    genes: %{atom() => gene()},
    generation: non_neg_integer(),
    fitness: float(),
    lineage_id: String.t(),
    created_at: DateTime.t()
  }

  @type gene :: %{
    value: number() | boolean(),
    bounds: {number(), number()},
    mutation_rate: float(),
    type: :float | :integer | :boolean,
    domain: :hysteresis | :backoff | :circuit_breaker | :evolution
  }

  defstruct [
    :genes,
    :generation,
    :fitness,
    :lineage_id,
    :created_at
  ]
end
```

### 2.2 Parameter Definitions

| Domain | Parameter | Type | Current Default | Range | Description |
|--------|-----------|------|-----------------|-------|-------------|
| **Hysteresis** | `threshold` | float | 0.10 | [0.03, 0.25] | Score improvement threshold for handoff |
| **Hysteresis** | `cooldown_min` | int | 300 | [100, 1000] | Minimum cooldown between handoffs (ms) |
| **Hysteresis** | `cooldown_max` | int | 800 | [500, 2000] | Maximum cooldown between handoffs (ms) |
| **Hysteresis** | `sticky_lease_cycles` | int | 1 | [1, 5] | Minimum cycles before re-evaluation |
| **Backoff** | `max_backoff` | int | 5000 | [2000, 15000] | Maximum exponential backoff (ms) |
| **Backoff** | `backoff_multiplier` | float | 2.0 | [1.2, 4.0] | Exponential backoff multiplier |
| **CircuitBreaker** | `circuit_breaker_threshold` | int | 5 | [2, 15] | Failures before circuit opens |
| **CircuitBreaker** | `circuit_breaker_reset_timeout` | int | 30000 | [10000, 120000] | Circuit reset timeout (ms) |
| **Evolution** | `mutation_rate` | float | 0.15 | [0.05, 0.40] | Global mutation probability |
| **Evolution** | `crossover_rate` | float | 0.30 | [0.10, 0.60] | Crossover probability |
| **Evolution** | `evolution_interval_ms` | int | 300000 | [60000, 900000] | Evolution cycle interval |

### 2.3 Parameter Constraints

```elixir
@parameter_constraints %{
  # Invariant: cooldown_min < cooldown_max
  cooldown: fn genome ->
    genome.genes.cooldown_min.value < genome.genes.cooldown_max.value
  end,

  # Invariant: max_backoff > cooldown_max (sensible progression)
  backoff_progression: fn genome ->
    genome.genes.max_backoff.value > genome.genes.cooldown_max.value
  end,

  # Invariant: threshold not too extreme (stability)
  threshold_stability: fn genome ->
    genome.genes.threshold.value >= 0.03 and genome.genes.threshold.value <= 0.25
  end,

  # Invariant: circuit breaker sensible range
  circuit_breaker_sensible: fn genome ->
    genome.genes.circuit_breaker_threshold.value >= 2 and
    genome.genes.circuit_breaker_reset_timeout.value >= 10000
  end
}
```

### 2.4 Domain-Specific Encoding

Each parameter domain has specialized mutation strategies:

```elixir
defmodule Prismatic.LLM.RouterV2.Genome.Encoder do
  @domain_mutation_strategies %{
    hysteresis: %{
      # Hysteresis parameters benefit from gradual changes
      mutation_step_size: :small,  # 5-10% of range
      crossover_preference: :uniform  # Mix parent values
    },
    backoff: %{
      # Backoff parameters can handle larger jumps
      mutation_step_size: :medium,  # 10-20% of range
      crossover_preference: :single_point  # Preserve correlation
    },
    circuit_breaker: %{
      # Circuit breaker needs stability
      mutation_step_size: :conservative,  # 3-5% of range
      crossover_preference: :none  # Don't mix CB params
    },
    evolution: %{
      # Meta-evolution parameters
      mutation_step_size: :adaptive,  # Based on fitness gradient
      crossover_preference: :uniform
    }
  }
end
```

---

## 3. Fitness Function Design

### 3.1 Multi-Objective Fitness Function

The fitness function optimizes for **cost efficiency** while maintaining **quality of service**.

```elixir
defmodule Prismatic.LLM.RouterV2.Fitness do
  @moduledoc """
  Multi-objective fitness evaluation for RouterV2 genetic optimization.

  Fitness = w1*CostEfficiency + w2*SuccessRate + w3*LatencyEfficiency + w4*Stability

  Target: 15-25% cost savings with <5% degradation in other metrics.
  """

  @default_weights %{
    cost_efficiency: 0.40,      # Primary optimization target
    success_rate: 0.30,         # Quality of service
    latency_efficiency: 0.20,   # Performance
    stability: 0.10             # System stability (low oscillation)
  }

  @cost_normalization_factor 0.10  # $0.10 = worst case cost
  @latency_normalization_factor 5000  # 5000ms = worst case latency
  @stability_window_size 100  # Handoff events for stability calc

  @doc """
  Calculate fitness from performance window.

  ## Parameters
  - `performance_window` - List of performance records from RouterV2 state
  - `handoff_history` - Recent handoff events for stability calculation
  - `weights` - Optional custom weights

  ## Returns
  - Fitness score in range [0.0, 1.0]
  """
  @spec calculate(list(), list(), map()) :: float()
  def calculate(performance_window, handoff_history, weights \\ @default_weights) do
    if Enum.empty?(performance_window) do
      0.0
    else
      cost_eff = calculate_cost_efficiency(performance_window)
      success_rate = calculate_success_rate(performance_window)
      latency_eff = calculate_latency_efficiency(performance_window)
      stability = calculate_stability(handoff_history)

      fitness =
        weights.cost_efficiency * cost_eff +
        weights.success_rate * success_rate +
        weights.latency_efficiency * latency_eff +
        weights.stability * stability

      # Clamp to [0.0, 1.0]
      max(0.0, min(1.0, fitness))
    end
  end

  # Cost efficiency: 1.0 = free, 0.0 = $0.10/request
  defp calculate_cost_efficiency(window) do
    avg_cost =
      window
      |> Enum.map(&get_in(&1, [:performance, :actual_cost]) || 0.0)
      |> average()

    1.0 - (avg_cost / @cost_normalization_factor)
  end

  # Success rate: direct ratio of successful requests
  defp calculate_success_rate(window) do
    successful = Enum.count(window, &(&1.performance.success == true))
    successful / length(window)
  end

  # Latency efficiency: 1.0 = instant, 0.0 = 5000ms
  defp calculate_latency_efficiency(window) do
    avg_latency =
      window
      |> Enum.map(&get_in(&1, [:performance, :latency_ms]) || 0)
      |> average()

    1.0 - (avg_latency / @latency_normalization_factor)
  end

  # Stability: Low handoff frequency = high stability
  defp calculate_stability(handoff_history) do
    # Count handoffs in stability window
    recent_handoffs = Enum.take(handoff_history, @stability_window_size)

    # Penalize rapid oscillation (multiple handoffs to same provider)
    oscillation_penalty = calculate_oscillation_penalty(recent_handoffs)

    # Base stability from handoff frequency
    handoff_rate = length(recent_handoffs) / @stability_window_size
    base_stability = 1.0 - handoff_rate

    # Apply oscillation penalty
    max(0.0, base_stability - oscillation_penalty)
  end

  defp calculate_oscillation_penalty(handoffs) do
    # Detect A->B->A->B patterns (ping-pong)
    patterns =
      handoffs
      |> Enum.chunk_every(4, 1, :discard)
      |> Enum.count(fn [h1, h2, h3, h4] ->
        h1.to_provider == h3.to_provider and
        h2.to_provider == h4.to_provider and
        h1.to_provider != h2.to_provider
      end)

    patterns * 0.05  # 5% penalty per oscillation pattern
  end

  defp average([]), do: 0.0
  defp average(list), do: Enum.sum(list) / length(list)
end
```

### 3.2 Network-Wide Fitness Aggregation

```elixir
defmodule Prismatic.LLM.RouterV2.FitnessAggregator do
  @moduledoc """
  Aggregates fitness metrics across all RouterV2 instances in the cluster.

  Uses mycelial network for distributed metric collection.
  """

  use GenServer
  require Logger

  alias Prismatic.SessionContext.MycelialCoordinator
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  @aggregation_interval_ms 60_000  # 1 minute
  @instance_ttl_ms 300_000  # 5 minutes before stale

  defstruct [
    :instance_metrics,  # %{instance_id => %{fitness, timestamp, sample_size}}
    :aggregated_fitness,
    :last_aggregation
  ]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Report local fitness from a RouterV2 instance.
  """
  @spec report_fitness(String.t(), float(), non_neg_integer()) :: :ok
  def report_fitness(instance_id, fitness, sample_size) do
    GenServer.cast(__MODULE__, {:report_fitness, instance_id, fitness, sample_size})
  end

  @doc """
  Get network-wide aggregated fitness.
  """
  @spec get_aggregated_fitness() :: {:ok, float()} | {:error, term()}
  def get_aggregated_fitness do
    GenServer.call(__MODULE__, :get_aggregated_fitness)
  end

  @impl GenServer
  def init(_opts) do
    schedule_aggregation()

    state = %__MODULE__{
      instance_metrics: %{},
      aggregated_fitness: 0.0,
      last_aggregation: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:report_fitness, instance_id, fitness, sample_size}, state) do
    new_metrics = Map.put(state.instance_metrics, instance_id, %{
      fitness: fitness,
      sample_size: sample_size,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    # Broadcast to mycelial network
    MycelialCoordinator.propagate_llm_learning(%{
      pattern_type: :instance_fitness_report,
      learning: %{
        instance_id: instance_id,
        fitness: fitness,
        sample_size: sample_size
      },
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    {:noreply, %{state | instance_metrics: new_metrics}}
  end

  @impl GenServer
  def handle_call(:get_aggregated_fitness, _from, state) do
    {:reply, {:ok, state.aggregated_fitness}, state}
  end

  @impl GenServer
  def handle_info(:aggregate, state) do
    # Filter stale instances
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    cutoff = DateTime.add(now, -div(@instance_ttl_ms, 1000), :second)

    active_metrics =
      state.instance_metrics
      |> Enum.filter(fn {_id, m} -> DateTime.compare(m.timestamp, cutoff) == :gt end)
      |> Enum.into(%{})

    # Weighted average by sample size
    aggregated = if Enum.empty?(active_metrics) do
      0.0
    else
      total_samples =
        active_metrics
        |> Map.values()
        |> Enum.map(& &1.sample_size)
        |> Enum.sum()

      if total_samples > 0 do
        active_metrics
        |> Map.values()
        |> Enum.map(fn m -> m.fitness * m.sample_size end)
        |> Enum.sum()
        |> Kernel./(total_samples)
      else
        0.0
      end
    end

    Logger.info(
      "[FitnessAggregator] Network fitness: #{Float.round(aggregated, 4)}, instances: #{map_size(active_metrics)}"
    )

    # Store in blackboard for cross-instance access
    MCPClient.store("router:genetic:aggregated_fitness", %{
      fitness: aggregated,
      instance_count: map_size(active_metrics),
      timestamp: now
    })

    schedule_aggregation()

    {:noreply, %{state |
      instance_metrics: active_metrics,
      aggregated_fitness: aggregated,
      last_aggregation: now
    }}
  end

  defp schedule_aggregation do
    Process.send_after(self(), :aggregate, @aggregation_interval_ms)
  end
end
```

### 3.3 Cost Savings Tracking

```elixir
defmodule Prismatic.LLM.RouterV2.CostTracker do
  @moduledoc """
  Tracks cost savings from genetic optimization.

  Compares actual costs against baseline (pre-optimization) costs.
  """

  @baseline_cost_per_request 0.015  # Pre-optimization baseline

  @doc """
  Calculate cost savings percentage.
  """
  @spec calculate_savings(list()) :: %{savings_pct: float(), absolute_savings: float()}
  def calculate_savings(performance_window) when length(performance_window) > 0 do
    actual_avg =
      performance_window
      |> Enum.map(&get_in(&1, [:performance, :actual_cost]) || 0.0)
      |> Enum.sum()
      |> Kernel./(length(performance_window))

    savings_pct = ((@baseline_cost_per_request - actual_avg) / @baseline_cost_per_request) * 100
    absolute_savings = (@baseline_cost_per_request - actual_avg) * length(performance_window)

    %{
      savings_pct: Float.round(savings_pct, 2),
      absolute_savings: Float.round(absolute_savings, 6),
      actual_avg_cost: Float.round(actual_avg, 6),
      baseline_cost: @baseline_cost_per_request,
      sample_size: length(performance_window)
    }
  end

  def calculate_savings(_), do: %{savings_pct: 0.0, absolute_savings: 0.0}
end
```

---

## 4. Mutation Strategies

### 4.1 Adaptive Mutation Framework

```elixir
defmodule Prismatic.LLM.RouterV2.Mutation do
  @moduledoc """
  Adaptive mutation strategies for RouterV2 parameters.

  Implements multiple mutation types:
  1. Gaussian mutation - Small random perturbations
  2. Boundary mutation - Explore parameter boundaries
  3. Uniform mutation - Random value within bounds
  4. Adaptive mutation - Rate adjusts based on fitness progress
  """

  alias Prismatic.LLM.RouterV2.Genome

  @type mutation_strategy :: :gaussian | :boundary | :uniform | :adaptive

  @doc """
  Apply mutation to genome with specified strategy.
  """
  @spec mutate(Genome.t(), mutation_strategy(), keyword()) :: Genome.t()
  def mutate(%Genome{} = genome, strategy \\ :adaptive, opts \\ []) do
    case strategy do
      :gaussian -> gaussian_mutation(genome, opts)
      :boundary -> boundary_mutation(genome, opts)
      :uniform -> uniform_mutation(genome, opts)
      :adaptive -> adaptive_mutation(genome, opts)
    end
  end

  @doc """
  Gaussian mutation: Small perturbations around current value.

  Best for fine-tuning when near optimal region.
  """
  def gaussian_mutation(%Genome{genes: genes} = genome, opts) do
    sigma = Keyword.get(opts, :sigma, 0.1)  # Standard deviation as fraction of range

    mutated_genes =
      genes
      |> Enum.map(fn {name, gene} ->
        if :rand.uniform() < gene.mutation_rate do
          {name, apply_gaussian(gene, sigma)}
        else
          {name, gene}
        end
      end)
      |> Enum.into(%{})

    %{genome | genes: mutated_genes}
  end

  @doc """
  Boundary mutation: Push values toward boundaries.

  Useful for exploring extreme but valid configurations.
  """
  def boundary_mutation(%Genome{genes: genes} = genome, _opts) do
    mutated_genes =
      genes
      |> Enum.map(fn {name, gene} ->
        if :rand.uniform() < gene.mutation_rate * 0.5 do  # Lower rate for boundary
          {name, apply_boundary(gene)}
        else
          {name, gene}
        end
      end)
      |> Enum.into(%{})

    %{genome | genes: mutated_genes}
  end

  @doc """
  Uniform mutation: Random value within bounds.

  Maximum exploration, useful early in evolution.
  """
  def uniform_mutation(%Genome{genes: genes} = genome, _opts) do
    mutated_genes =
      genes
      |> Enum.map(fn {name, gene} ->
        if :rand.uniform() < gene.mutation_rate do
          {name, apply_uniform(gene)}
        else
          {name, gene}
        end
      end)
      |> Enum.into(%{})

    %{genome | genes: mutated_genes}
  end

  @doc """
  Adaptive mutation: Strategy and rate adapt based on fitness history.

  - High fitness progress -> Lower mutation rate (exploitation)
  - Low fitness progress -> Higher mutation rate (exploration)
  - Stagnation -> Switch to boundary mutation
  """
  def adaptive_mutation(%Genome{} = genome, opts) do
    fitness_history = Keyword.get(opts, :fitness_history, [])

    {strategy, rate_modifier} = determine_adaptive_strategy(fitness_history)

    # Apply rate modifier to all genes
    adjusted_genome = adjust_mutation_rates(genome, rate_modifier)

    # Apply selected strategy
    case strategy do
      :gaussian -> gaussian_mutation(adjusted_genome, opts)
      :boundary -> boundary_mutation(adjusted_genome, opts)
      :uniform -> uniform_mutation(adjusted_genome, opts)
    end
  end

  # Private helpers

  defp apply_gaussian(%{value: value, bounds: {min, max}, type: type} = gene, sigma) do
    range = max - min
    perturbation = :rand.normal() * sigma * range

    new_value =
      (value + perturbation)
      |> max(min)
      |> min(max)
      |> cast_to_type(type)

    %{gene | value: new_value}
  end

  defp apply_boundary(%{bounds: {min, max}, type: type} = gene) do
    new_value = if :rand.uniform() < 0.5, do: min, else: max
    %{gene | value: cast_to_type(new_value, type)}
  end

  defp apply_uniform(%{bounds: {min, max}, type: type} = gene) do
    new_value = min + :rand.uniform() * (max - min)
    %{gene | value: cast_to_type(new_value, type)}
  end

  defp cast_to_type(value, :integer), do: round(value)
  defp cast_to_type(value, :float), do: value * 1.0
  defp cast_to_type(value, _), do: value

  defp determine_adaptive_strategy(fitness_history) when length(fitness_history) < 5 do
    # Early evolution: explore
    {:uniform, 1.5}
  end

  defp determine_adaptive_strategy(fitness_history) do
    recent = Enum.take(fitness_history, 10)

    # Calculate fitness progress (improvement rate)
    progress =
      recent
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [newer, older] -> newer - older end)
      |> Enum.sum()
      |> Kernel./(length(recent) - 1)

    # Calculate variance (stagnation detection)
    avg = Enum.sum(recent) / length(recent)
    variance =
      recent
      |> Enum.map(fn f -> (f - avg) * (f - avg) end)
      |> Enum.sum()
      |> Kernel./(length(recent))

    cond do
      variance < 0.001 ->
        # Stagnation: try boundary exploration
        {:boundary, 2.0}

      progress > 0.01 ->
        # Good progress: fine-tune
        {:gaussian, 0.5}

      progress < -0.01 ->
        # Regression: increase exploration
        {:uniform, 1.5}

      true ->
        # Moderate: balanced approach
        {:gaussian, 1.0}
    end
  end

  defp adjust_mutation_rates(%Genome{genes: genes} = genome, modifier) do
    adjusted_genes =
      genes
      |> Enum.map(fn {name, gene} ->
        new_rate = min(0.5, max(0.01, gene.mutation_rate * modifier))
        {name, %{gene | mutation_rate: new_rate}}
      end)
      |> Enum.into(%{})

    %{genome | genes: adjusted_genes}
  end
end
```

### 4.2 Domain-Aware Mutation

```elixir
defmodule Prismatic.LLM.RouterV2.Mutation.DomainAware do
  @moduledoc """
  Domain-specific mutation strategies that respect parameter relationships.
  """

  @doc """
  Mutate hysteresis parameters while preserving cooldown invariant.
  """
  def mutate_hysteresis(genome) do
    genes = genome.genes

    # Mutate threshold independently
    threshold = mutate_value(genes.threshold)

    # Mutate cooldowns while preserving min < max
    {cooldown_min, cooldown_max} =
      mutate_cooldown_pair(genes.cooldown_min, genes.cooldown_max)

    # Mutate sticky_lease_cycles
    sticky = mutate_value(genes.sticky_lease_cycles)

    %{genome | genes: %{genes |
      threshold: threshold,
      cooldown_min: cooldown_min,
      cooldown_max: cooldown_max,
      sticky_lease_cycles: sticky
    }}
  end

  @doc """
  Mutate backoff parameters with progression constraint.
  """
  def mutate_backoff(genome, cooldown_max_value) do
    genes = genome.genes

    # max_backoff must be > cooldown_max
    max_backoff = mutate_value_with_min(genes.max_backoff, cooldown_max_value + 500)

    # multiplier can vary freely
    multiplier = mutate_value(genes.backoff_multiplier)

    %{genome | genes: %{genes |
      max_backoff: max_backoff,
      backoff_multiplier: multiplier
    }}
  end

  defp mutate_value(gene) do
    if :rand.uniform() < gene.mutation_rate do
      Prismatic.LLM.RouterV2.Mutation.apply_gaussian(gene, 0.1)
    else
      gene
    end
  end

  defp mutate_cooldown_pair(min_gene, max_gene) do
    new_min = mutate_value(min_gene)
    new_max = mutate_value(max_gene)

    # Enforce min < max
    if new_min.value >= new_max.value do
      mid = (new_min.value + new_max.value) / 2
      {
        %{new_min | value: mid - 50},
        %{new_max | value: mid + 50}
      }
    else
      {new_min, new_max}
    end
  end

  defp mutate_value_with_min(gene, min_allowed) do
    mutated = mutate_value(gene)
    if mutated.value < min_allowed do
      %{mutated | value: min_allowed}
    else
      mutated
    end
  end
end
```

---

## 5. Crossover Operations

### 5.1 Cross-Instance Crossover

```elixir
defmodule Prismatic.LLM.RouterV2.Crossover do
  @moduledoc """
  Crossover operations for combining best-performing router configurations.

  Implements cross-instance genetic exchange via mycelial network.
  """

  alias Prismatic.LLM.RouterV2.Genome
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  @doc """
  Single-point crossover preserving domain boundaries.

  Crossover points occur between domains, not within.
  Domain order: hysteresis -> backoff -> circuit_breaker -> evolution
  """
  @spec domain_crossover(Genome.t(), Genome.t()) :: {Genome.t(), Genome.t()}
  def domain_crossover(%Genome{} = parent1, %Genome{} = parent2) do
    # Select random domain boundary
    domains = [:hysteresis, :backoff, :circuit_breaker, :evolution]
    crossover_point = :rand.uniform(3)  # 1, 2, or 3

    {domain_set1, domain_set2} = Enum.split(domains, crossover_point)

    # Create offspring by swapping domain groups
    offspring1_genes =
      merge_domains(parent1.genes, parent2.genes, domain_set1, domain_set2)

    offspring2_genes =
      merge_domains(parent2.genes, parent1.genes, domain_set1, domain_set2)

    offspring1 = %Genome{
      genes: offspring1_genes,
      generation: max(parent1.generation, parent2.generation) + 1,
      fitness: 0.0,  # Will be evaluated
      lineage_id: generate_lineage_id(parent1, parent2),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    offspring2 = %Genome{
      genes: offspring2_genes,
      generation: max(parent1.generation, parent2.generation) + 1,
      fitness: 0.0,
      lineage_id: generate_lineage_id(parent2, parent1),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Validate constraints, repair if needed
    {repair_genome(offspring1), repair_genome(offspring2)}
  end

  @doc """
  Uniform crossover with per-gene probability.

  Each gene independently selected from either parent.
  """
  @spec uniform_crossover(Genome.t(), Genome.t(), float()) :: {Genome.t(), Genome.t()}
  def uniform_crossover(%Genome{} = parent1, %Genome{} = parent2, probability \\ 0.5) do
    gene_names = Map.keys(parent1.genes)

    {genes1, genes2} =
      Enum.reduce(gene_names, {%{}, %{}}, fn name, {acc1, acc2} ->
        if :rand.uniform() < probability do
          # Swap
          {Map.put(acc1, name, parent2.genes[name]),
           Map.put(acc2, name, parent1.genes[name])}
        else
          # Keep
          {Map.put(acc1, name, parent1.genes[name]),
           Map.put(acc2, name, parent2.genes[name])}
        end
      end)

    offspring1 = %Genome{
      genes: genes1,
      generation: max(parent1.generation, parent2.generation) + 1,
      fitness: 0.0,
      lineage_id: generate_lineage_id(parent1, parent2),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    offspring2 = %Genome{
      genes: genes2,
      generation: max(parent1.generation, parent2.generation) + 1,
      fitness: 0.0,
      lineage_id: generate_lineage_id(parent2, parent1),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {repair_genome(offspring1), repair_genome(offspring2)}
  end

  @doc """
  Cross-instance crossover via mycelial network.

  Retrieves best genome from another instance and crosses with local best.
  """
  @spec cross_instance_crossover(Genome.t(), String.t()) :: {:ok, Genome.t()} | {:error, term()}
  def cross_instance_crossover(%Genome{} = local_best, remote_instance_id) do
    # Retrieve remote genome from blackboard
    case MCPClient.retrieve("router:genetic:genome:#{remote_instance_id}") do
      {:ok, remote_genome_data} ->
        remote_genome = decode_genome(remote_genome_data)

        # Perform domain crossover
        {offspring1, _offspring2} = domain_crossover(local_best, remote_genome)

        {:ok, offspring1}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Request genomes from top N instances for tournament selection.
  """
  @spec request_tournament_genomes(non_neg_integer()) :: {:ok, [Genome.t()]} | {:error, term()}
  def request_tournament_genomes(n) do
    case MCPClient.retrieve("router:genetic:top_instances") do
      {:ok, %{"instances" => instances}} ->
        top_n =
          instances
          |> Enum.sort_by(& &1["fitness"], :desc)
          |> Enum.take(n)

        genomes =
          top_n
          |> Enum.map(fn %{"instance_id" => id} ->
            case MCPClient.retrieve("router:genetic:genome:#{id}") do
              {:ok, data} -> decode_genome(data)
              _ -> nil
            end
          end)
          |> Enum.filter(& &1)

        {:ok, genomes}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private helpers

  defp merge_domains(primary, secondary, primary_domains, secondary_domains) do
    primary_genes =
      primary
      |> Enum.filter(fn {_name, gene} -> gene.domain in primary_domains end)
      |> Enum.into(%{})

    secondary_genes =
      secondary
      |> Enum.filter(fn {_name, gene} -> gene.domain in secondary_domains end)
      |> Enum.into(%{})

    Map.merge(primary_genes, secondary_genes)
  end

  defp repair_genome(%Genome{genes: genes} = genome) do
    # Repair cooldown invariant
    repaired_genes =
      if genes.cooldown_min.value >= genes.cooldown_max.value do
        mid = (genes.cooldown_min.value + genes.cooldown_max.value) / 2
        genes
        |> put_in([:cooldown_min, :value], mid - 50)
        |> put_in([:cooldown_max, :value], mid + 50)
      else
        genes
      end

    # Repair backoff invariant
    repaired_genes =
      if repaired_genes.max_backoff.value <= repaired_genes.cooldown_max.value do
        put_in(repaired_genes, [:max_backoff, :value],
               repaired_genes.cooldown_max.value + 500)
      else
        repaired_genes
      end

    %{genome | genes: repaired_genes}
  end

  defp generate_lineage_id(parent1, parent2) do
    "#{parent1.lineage_id || "root"}_x_#{parent2.lineage_id || "root"}_#{:rand.uniform(10000)}"
  end

  defp decode_genome(data) when is_map(data) do
    # Convert blackboard data back to Genome struct
    %Genome{
      genes: decode_genes(data["genes"]),
      generation: data["generation"] || 0,
      fitness: data["fitness"] || 0.0,
      lineage_id: data["lineage_id"],
      created_at: parse_datetime(data["created_at"])
    }
  end

  defp decode_genes(genes_data) when is_map(genes_data) do
    genes_data
    |> Enum.map(fn {name, gene_data} ->
      {String.to_existing_atom(name), %{
        value: gene_data["value"],
        bounds: {gene_data["bounds"]["min"], gene_data["bounds"]["max"]},
        mutation_rate: gene_data["mutation_rate"],
        type: String.to_existing_atom(gene_data["type"]),
        domain: String.to_existing_atom(gene_data["domain"])
      }}
    end)
    |> Enum.into(%{})
  end

  defp parse_datetime(nil), do: DateTime.utc_now() |> DateTime.truncate(:second)
  defp parse_datetime(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> DateTime.truncate(dt, :second)
      _ -> DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end
end
```

---

## 6. A/B Testing Framework

### 6.1 Variant Management

```elixir
defmodule Prismatic.LLM.RouterV2.ABTesting do
  @moduledoc """
  A/B testing framework for genetic variant validation.

  Implements:
  - Traffic splitting with configurable ratios
  - Statistical significance testing (chi-squared, t-test)
  - Automatic winner promotion
  - Safety rollback triggers

  ## Testing Lifecycle

  1. **Create Experiment** - Define control and variant configurations
  2. **Traffic Split** - Route requests to control/variant based on ratio
  3. **Collect Metrics** - Track cost, latency, success rate per variant
  4. **Significance Test** - Determine if variant is statistically better
  5. **Promote/Rollback** - Apply winner or revert to control
  """

  use GenServer
  require Logger

  alias Prismatic.LLM.RouterV2.{Genome, Fitness}
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  @min_sample_size 1000  # Minimum requests per variant
  @significance_level 0.05  # p-value threshold
  @improvement_threshold 0.05  # 5% improvement required
  @max_experiment_duration_ms 86_400_000  # 24 hours

  defstruct [
    :experiment_id,
    :control_genome,
    :variant_genome,
    :traffic_split,  # {control_pct, variant_pct}
    :control_metrics,
    :variant_metrics,
    :status,  # :running | :completed | :rolled_back
    :started_at,
    :winner
  ]

  @type t :: %__MODULE__{
    experiment_id: String.t(),
    control_genome: Genome.t(),
    variant_genome: Genome.t(),
    traffic_split: {float(), float()},
    control_metrics: experiment_metrics(),
    variant_metrics: experiment_metrics(),
    status: :running | :completed | :rolled_back,
    started_at: DateTime.t(),
    winner: :control | :variant | nil
  }

  @type experiment_metrics :: %{
    sample_size: non_neg_integer(),
    total_cost: float(),
    total_latency_ms: non_neg_integer(),
    success_count: non_neg_integer(),
    failure_count: non_neg_integer()
  }

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  ## Public API

  @doc """
  Create a new A/B experiment comparing control genome with variant.

  ## Parameters
  - `control` - Current production genome (control group)
  - `variant` - Evolved/mutated genome to test
  - `traffic_split` - Tuple {control_pct, variant_pct}, must sum to 1.0

  ## Returns
  - `{:ok, experiment_id}` - Experiment created and started
  - `{:error, reason}` - Experiment creation failed
  """
  @spec create_experiment(Genome.t(), Genome.t(), {float(), float()}) ::
        {:ok, String.t()} | {:error, term()}
  def create_experiment(control, variant, traffic_split \\ {0.9, 0.1}) do
    GenServer.call(__MODULE__, {:create_experiment, control, variant, traffic_split})
  end

  @doc """
  Assign request to experiment variant.

  Returns which genome configuration to use for this request.
  """
  @spec assign_variant(String.t()) :: {:control, Genome.t()} | {:variant, Genome.t()} | :no_experiment
  def assign_variant(request_id) do
    GenServer.call(__MODULE__, {:assign_variant, request_id})
  end

  @doc """
  Record request result for experiment.
  """
  @spec record_result(String.t(), :control | :variant, map()) :: :ok
  def record_result(request_id, variant_type, result) do
    GenServer.cast(__MODULE__, {:record_result, request_id, variant_type, result})
  end

  @doc """
  Check experiment status and potentially promote winner.
  """
  @spec check_experiment_status() ::
        {:running, map()} | {:completed, :control | :variant} | :no_experiment
  def check_experiment_status do
    GenServer.call(__MODULE__, :check_status)
  end

  @doc """
  Force stop experiment and rollback to control.
  """
  @spec emergency_rollback(String.t()) :: :ok | {:error, term()}
  def emergency_rollback(reason) do
    GenServer.call(__MODULE__, {:emergency_rollback, reason})
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    # Check for existing experiment in blackboard
    case MCPClient.retrieve("router:ab_testing:current_experiment") do
      {:ok, experiment_data} ->
        experiment = decode_experiment(experiment_data)
        {:ok, experiment}

      {:error, :not_found} ->
        {:ok, nil}

      {:error, reason} ->
        Logger.warning("[ABTesting] Failed to load experiment: #{inspect(reason)}")
        {:ok, nil}
    end
  end

  @impl GenServer
  def handle_call({:create_experiment, control, variant, traffic_split}, _from, state) do
    if state != nil and state.status == :running do
      {:reply, {:error, :experiment_already_running}, state}
    else
      experiment_id = generate_experiment_id()

      experiment = %__MODULE__{
        experiment_id: experiment_id,
        control_genome: control,
        variant_genome: variant,
        traffic_split: traffic_split,
        control_metrics: empty_metrics(),
        variant_metrics: empty_metrics(),
        status: :running,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        winner: nil
      }

      # Persist to blackboard
      MCPClient.store("router:ab_testing:current_experiment", encode_experiment(experiment))

      Logger.info(
        "[ABTesting] Started experiment #{experiment_id}: control vs variant (#{inspect(traffic_split)})"
      )

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :llm, :router_v2, :ab_experiment, :started],
        %{count: 1},
        %{experiment_id: experiment_id, traffic_split: traffic_split}
      )

      {:reply, {:ok, experiment_id}, experiment}
    end
  end

  @impl GenServer
  def handle_call({:assign_variant, request_id}, _from, nil) do
    {:reply, :no_experiment, nil}
  end

  @impl GenServer
  def handle_call({:assign_variant, request_id}, _from, %__MODULE__{status: :running} = state) do
    # Deterministic assignment based on request_id hash
    hash = :erlang.phash2(request_id, 1000)
    {control_pct, _variant_pct} = state.traffic_split

    variant_type = if hash < control_pct * 1000, do: :control, else: :variant

    genome = case variant_type do
      :control -> state.control_genome
      :variant -> state.variant_genome
    end

    {:reply, {variant_type, genome}, state}
  end

  @impl GenServer
  def handle_call({:assign_variant, _request_id}, _from, state) do
    # Experiment not running
    {:reply, :no_experiment, state}
  end

  @impl GenServer
  def handle_call(:check_status, _from, nil) do
    {:reply, :no_experiment, nil}
  end

  @impl GenServer
  def handle_call(:check_status, _from, %__MODULE__{status: :running} = state) do
    # Check if experiment should conclude
    case evaluate_experiment(state) do
      {:continue, status_info} ->
        {:reply, {:running, status_info}, state}

      {:winner, winner, updated_state} ->
        # Promote winner
        promote_winner(winner, updated_state)
        {:reply, {:completed, winner}, updated_state}

      {:rollback, reason, updated_state} ->
        # Rollback to control
        perform_rollback(reason, updated_state)
        {:reply, {:rolled_back, reason}, updated_state}
    end
  end

  @impl GenServer
  def handle_call(:check_status, _from, state) do
    {:reply, {:completed, state.winner}, state}
  end

  @impl GenServer
  def handle_call({:emergency_rollback, reason}, _from, state) do
    if state && state.status == :running do
      perform_rollback(reason, state)
      updated_state = %{state | status: :rolled_back, winner: :control}
      {:reply, :ok, updated_state}
    else
      {:reply, {:error, :no_running_experiment}, state}
    end
  end

  @impl GenServer
  def handle_cast({:record_result, _request_id, variant_type, result}, state) when state != nil do
    metrics_key = case variant_type do
      :control -> :control_metrics
      :variant -> :variant_metrics
    end

    current_metrics = Map.get(state, metrics_key)

    updated_metrics = %{
      sample_size: current_metrics.sample_size + 1,
      total_cost: current_metrics.total_cost + (result.actual_cost || 0.0),
      total_latency_ms: current_metrics.total_latency_ms + (result.latency_ms || 0),
      success_count: current_metrics.success_count + (if result.success, do: 1, else: 0),
      failure_count: current_metrics.failure_count + (if result.success, do: 0, else: 1)
    }

    updated_state = Map.put(state, metrics_key, updated_metrics)

    # Periodically persist to blackboard
    if rem(updated_metrics.sample_size, 100) == 0 do
      MCPClient.store("router:ab_testing:current_experiment", encode_experiment(updated_state))
    end

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_cast({:record_result, _request_id, _variant_type, _result}, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp evaluate_experiment(state) do
    control = state.control_metrics
    variant = state.variant_metrics

    # Check minimum sample size
    if control.sample_size < @min_sample_size or variant.sample_size < @min_sample_size do
      {:continue, %{
        control_sample: control.sample_size,
        variant_sample: variant.sample_size,
        min_required: @min_sample_size
      }}
    else
      # Check experiment duration
      elapsed_ms = DateTime.diff(DateTime.utc_now(), state.started_at, :millisecond)

      if elapsed_ms > @max_experiment_duration_ms do
        # Timeout - determine winner from current data
        winner = determine_winner(control, variant)
        {:winner, winner, %{state | status: :completed, winner: winner}}
      else
        # Statistical significance test
        case perform_significance_test(control, variant) do
          {:significant, :variant_better} ->
            {:winner, :variant, %{state | status: :completed, winner: :variant}}

          {:significant, :control_better} ->
            {:rollback, :control_better, %{state | status: :rolled_back, winner: :control}}

          {:not_significant, _} ->
            {:continue, %{
              control_sample: control.sample_size,
              variant_sample: variant.sample_size,
              p_value: calculate_p_value(control, variant),
              elapsed_hours: div(elapsed_ms, 3_600_000)
            }}
        end
      end
    end
  end

  defp perform_significance_test(control, variant) do
    # Calculate metrics
    control_cost = control.total_cost / control.sample_size
    variant_cost = variant.total_cost / variant.sample_size

    control_success_rate = control.success_count / control.sample_size
    variant_success_rate = variant.success_count / variant.sample_size

    # Cost improvement test (lower is better)
    cost_improvement = (control_cost - variant_cost) / control_cost

    # Success rate test (higher is better)
    success_improvement = (variant_success_rate - control_success_rate) / control_success_rate

    # Calculate p-value using chi-squared test for proportions
    p_value = calculate_p_value(control, variant)

    cond do
      p_value > @significance_level ->
        {:not_significant, p_value}

      cost_improvement >= @improvement_threshold and success_improvement >= -0.02 ->
        # Variant saves cost without significant quality degradation
        {:significant, :variant_better}

      cost_improvement < -@improvement_threshold or success_improvement < -0.05 ->
        # Variant is worse
        {:significant, :control_better}

      true ->
        {:not_significant, p_value}
    end
  end

  defp calculate_p_value(control, variant) do
    # Simplified chi-squared test for success rates
    n1 = control.sample_size
    n2 = variant.sample_size

    p1 = control.success_count / n1
    p2 = variant.success_count / n2

    # Pooled proportion
    p_pooled = (control.success_count + variant.success_count) / (n1 + n2)

    # Standard error
    se = :math.sqrt(p_pooled * (1 - p_pooled) * (1/n1 + 1/n2))

    if se == 0 do
      1.0  # No difference
    else
      # Z-score
      z = abs(p1 - p2) / se

      # Two-tailed p-value (approximation using normal CDF)
      2 * (1 - normal_cdf(z))
    end
  end

  defp normal_cdf(z) do
    # Approximation of standard normal CDF
    0.5 * (1 + :math.erf(z / :math.sqrt(2)))
  end

  defp determine_winner(control, variant) do
    control_fitness = calculate_variant_fitness(control)
    variant_fitness = calculate_variant_fitness(variant)

    if variant_fitness > control_fitness * 1.05 do
      :variant
    else
      :control
    end
  end

  defp calculate_variant_fitness(metrics) do
    avg_cost = metrics.total_cost / max(1, metrics.sample_size)
    success_rate = metrics.success_count / max(1, metrics.sample_size)
    avg_latency = metrics.total_latency_ms / max(1, metrics.sample_size)

    # Simplified fitness (cost efficiency focus)
    cost_efficiency = 1.0 - (avg_cost / 0.10)
    latency_efficiency = 1.0 - (avg_latency / 5000)

    cost_efficiency * 0.4 + success_rate * 0.35 + latency_efficiency * 0.25
  end

  defp promote_winner(:variant, state) do
    Logger.info("[ABTesting] Promoting variant as new control")

    # Store variant genome as new production config
    MCPClient.store("router:genetic:production_genome", encode_genome(state.variant_genome))

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :llm, :router_v2, :ab_experiment, :winner_promoted],
      %{count: 1},
      %{
        experiment_id: state.experiment_id,
        winner: :variant,
        cost_savings: calculate_cost_savings(state)
      }
    )

    :ok
  end

  defp promote_winner(:control, state) do
    Logger.info("[ABTesting] Control remains as production config")

    :telemetry.execute(
      [:prismatic, :llm, :router_v2, :ab_experiment, :control_retained],
      %{count: 1},
      %{experiment_id: state.experiment_id}
    )

    :ok
  end

  defp perform_rollback(reason, state) do
    Logger.warning("[ABTesting] Rolling back experiment: #{reason}")

    # Clear experiment
    MCPClient.delete("router:ab_testing:current_experiment")

    :telemetry.execute(
      [:prismatic, :llm, :router_v2, :ab_experiment, :rolled_back],
      %{count: 1},
      %{experiment_id: state.experiment_id, reason: reason}
    )

    :ok
  end

  defp calculate_cost_savings(state) do
    control_avg = state.control_metrics.total_cost / max(1, state.control_metrics.sample_size)
    variant_avg = state.variant_metrics.total_cost / max(1, state.variant_metrics.sample_size)

    ((control_avg - variant_avg) / control_avg) * 100
  end

  defp empty_metrics do
    %{
      sample_size: 0,
      total_cost: 0.0,
      total_latency_ms: 0,
      success_count: 0,
      failure_count: 0
    }
  end

  defp generate_experiment_id do
    "exp_#{System.system_time(:millisecond)}_#{:rand.uniform(10000)}"
  end

  defp encode_experiment(experiment) do
    %{
      "experiment_id" => experiment.experiment_id,
      "control_genome" => encode_genome(experiment.control_genome),
      "variant_genome" => encode_genome(experiment.variant_genome),
      "traffic_split" => Tuple.to_list(experiment.traffic_split),
      "control_metrics" => experiment.control_metrics,
      "variant_metrics" => experiment.variant_metrics,
      "status" => Atom.to_string(experiment.status),
      "started_at" => DateTime.to_iso8601(experiment.started_at),
      "winner" => if(experiment.winner, do: Atom.to_string(experiment.winner), else: nil)
    }
  end

  defp decode_experiment(data) do
    %__MODULE__{
      experiment_id: data["experiment_id"],
      control_genome: decode_genome(data["control_genome"]),
      variant_genome: decode_genome(data["variant_genome"]),
      traffic_split: List.to_tuple(data["traffic_split"]),
      control_metrics: atomize_keys(data["control_metrics"]),
      variant_metrics: atomize_keys(data["variant_metrics"]),
      status: String.to_existing_atom(data["status"]),
      started_at: parse_datetime(data["started_at"]),
      winner: if(data["winner"], do: String.to_existing_atom(data["winner"]), else: nil)
    }
  end

  defp encode_genome(genome) do
    %{
      "genes" => Enum.map(genome.genes, fn {k, v} ->
        {Atom.to_string(k), %{
          "value" => v.value,
          "bounds" => %{"min" => elem(v.bounds, 0), "max" => elem(v.bounds, 1)},
          "mutation_rate" => v.mutation_rate,
          "type" => Atom.to_string(v.type),
          "domain" => Atom.to_string(v.domain)
        }}
      end) |> Enum.into(%{}),
      "generation" => genome.generation,
      "fitness" => genome.fitness,
      "lineage_id" => genome.lineage_id,
      "created_at" => DateTime.to_iso8601(genome.created_at)
    }
  end

  defp decode_genome(data) do
    Prismatic.LLM.RouterV2.Crossover.decode_genome(data)
  end

  defp atomize_keys(map) when is_map(map) do
    map
    |> Enum.map(fn {k, v} -> {String.to_existing_atom(k), v} end)
    |> Enum.into(%{})
  end

  defp parse_datetime(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> DateTime.truncate(dt, :second)
      _ -> DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end
end
```

### 6.2 Traffic Splitting Strategies

```elixir
defmodule Prismatic.LLM.RouterV2.ABTesting.TrafficSplitter do
  @moduledoc """
  Traffic splitting strategies for A/B experiments.
  """

  @doc """
  Gradual rollout: Start with 10% variant, increase to 50% over time.
  """
  def gradual_rollout_split(experiment_start, current_time) do
    hours_elapsed = DateTime.diff(current_time, experiment_start, :hour)

    variant_pct = min(0.5, 0.1 + (hours_elapsed * 0.05))
    {1.0 - variant_pct, variant_pct}
  end

  @doc """
  Risk-based split: Higher risk variants get less traffic.
  """
  def risk_based_split(variant_risk_score) do
    # Risk score 0.0 (safe) to 1.0 (risky)
    variant_pct = max(0.05, 0.3 - (variant_risk_score * 0.25))
    {1.0 - variant_pct, variant_pct}
  end

  @doc """
  Multi-armed bandit: Allocate more traffic to better-performing variant.
  """
  def bandit_split(control_fitness, variant_fitness, exploration_rate \\ 0.1) do
    total_fitness = control_fitness + variant_fitness

    if total_fitness == 0 do
      {0.5, 0.5}
    else
      # Thompson sampling inspired allocation
      control_base = control_fitness / total_fitness
      variant_base = variant_fitness / total_fitness

      # Add exploration
      control_pct = control_base * (1 - exploration_rate) + 0.5 * exploration_rate
      variant_pct = variant_base * (1 - exploration_rate) + 0.5 * exploration_rate

      # Normalize
      total = control_pct + variant_pct
      {control_pct / total, variant_pct / total}
    end
  end
end
```

---

## 7. Cross-Instance Coordination Protocol

### 7.1 Mycelial Genetic Coordinator

```elixir
defmodule Prismatic.LLM.RouterV2.MycelialGeneticCoordinator do
  @moduledoc """
  Coordinates genetic operations across all RouterV2 instances via mycelial network.

  Responsibilities:
  - Genome sharing and synchronization
  - Tournament selection across instances
  - Global evolution cycle coordination
  - Best-genome propagation
  """

  use GenServer
  require Logger

  alias Prismatic.SessionContext.MycelialCoordinator
  alias Prismatic.LLM.RouterV2.{Genome, Crossover, ABTesting}
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  @instance_id_key "router:genetic:instance_id"
  @coordination_interval_ms 60_000  # 1 minute
  @tournament_size 4

  defstruct [
    :instance_id,
    :local_genome,
    :local_fitness,
    :generation,
    :last_coordination
  ]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  ## Public API

  @doc """
  Register this instance with the genetic coordination network.
  """
  @spec register_instance(Genome.t()) :: :ok
  def register_instance(genome) do
    GenServer.call(__MODULE__, {:register, genome})
  end

  @doc """
  Update local genome and broadcast to network.
  """
  @spec update_genome(Genome.t(), float()) :: :ok
  def update_genome(genome, fitness) do
    GenServer.cast(__MODULE__, {:update_genome, genome, fitness})
  end

  @doc """
  Request cross-instance crossover partner.
  """
  @spec request_crossover_partner() :: {:ok, Genome.t()} | {:error, term()}
  def request_crossover_partner do
    GenServer.call(__MODULE__, :request_partner)
  end

  @doc """
  Get best genome from network.
  """
  @spec get_network_best() :: {:ok, Genome.t()} | {:error, term()}
  def get_network_best do
    GenServer.call(__MODULE__, :get_network_best)
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    instance_id = generate_instance_id()

    state = %__MODULE__{
      instance_id: instance_id,
      local_genome: nil,
      local_fitness: 0.0,
      generation: 0,
      last_coordination: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Schedule periodic coordination
    schedule_coordination()

    Logger.info("[MycelialGeneticCoordinator] Instance #{instance_id} initialized")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:register, genome}, _from, state) do
    # Store genome in blackboard
    MCPClient.store("router:genetic:genome:#{state.instance_id}", encode_genome(genome))

    # Register in instance list
    update_instance_registry(state.instance_id, genome.fitness)

    {:reply, :ok, %{state | local_genome: genome}}
  end

  @impl GenServer
  def handle_call(:request_partner, _from, state) do
    # Tournament selection from network
    case tournament_selection(@tournament_size, state.instance_id) do
      {:ok, partner_genome} ->
        {:reply, {:ok, partner_genome}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_network_best, _from, state) do
    case MCPClient.retrieve("router:genetic:best_genome") do
      {:ok, genome_data} ->
        genome = decode_genome(genome_data)
        {:reply, {:ok, genome}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_cast({:update_genome, genome, fitness}, state) do
    # Store updated genome
    MCPClient.store("router:genetic:genome:#{state.instance_id}", encode_genome(genome))

    # Update instance registry
    update_instance_registry(state.instance_id, fitness)

    # Check if this is new network best
    maybe_update_network_best(genome, fitness)

    # Propagate to mycelial network
    MycelialCoordinator.propagate_llm_learning(%{
      pattern_type: :genome_update,
      learning: %{
        instance_id: state.instance_id,
        generation: genome.generation,
        fitness: fitness
      },
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    {:noreply, %{state |
      local_genome: genome,
      local_fitness: fitness,
      generation: genome.generation
    }}
  end

  @impl GenServer
  def handle_info(:coordinate, state) do
    # Periodic coordination tasks

    # 1. Clean up stale instances
    cleanup_stale_instances()

    # 2. Attempt cross-instance breeding
    if state.local_genome do
      maybe_cross_instance_breeding(state)
    end

    # 3. Schedule A/B test if conditions met
    maybe_start_ab_test(state)

    schedule_coordination()

    {:noreply, %{state | last_coordination: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  ## Private Functions

  defp tournament_selection(tournament_size, exclude_instance_id) do
    case MCPClient.retrieve("router:genetic:top_instances") do
      {:ok, %{"instances" => instances}} ->
        # Filter out self and select tournament participants
        candidates =
          instances
          |> Enum.filter(fn i -> i["instance_id"] != exclude_instance_id end)
          |> Enum.take_random(tournament_size)

        if Enum.empty?(candidates) do
          {:error, :no_candidates}
        else
          # Select best from tournament
          winner = Enum.max_by(candidates, & &1["fitness"])

          case MCPClient.retrieve("router:genetic:genome:#{winner["instance_id"]}") do
            {:ok, genome_data} -> {:ok, decode_genome(genome_data)}
            error -> error
          end
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp update_instance_registry(instance_id, fitness) do
    case MCPClient.retrieve("router:genetic:top_instances") do
      {:ok, %{"instances" => instances}} ->
        updated =
          instances
          |> Enum.filter(fn i -> i["instance_id"] != instance_id end)
          |> Kernel.++([%{
            "instance_id" => instance_id,
            "fitness" => fitness,
            "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
          }])
          |> Enum.sort_by(& &1["fitness"], :desc)
          |> Enum.take(20)  # Keep top 20

        MCPClient.store("router:genetic:top_instances", %{"instances" => updated})

      {:error, :not_found} ->
        MCPClient.store("router:genetic:top_instances", %{
          "instances" => [%{
            "instance_id" => instance_id,
            "fitness" => fitness,
            "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
          }]
        })

      _ ->
        :ok
    end
  end

  defp maybe_update_network_best(genome, fitness) do
    case MCPClient.retrieve("router:genetic:best_genome") do
      {:ok, %{"fitness" => best_fitness}} when fitness > best_fitness ->
        MCPClient.store("router:genetic:best_genome", Map.put(encode_genome(genome), "fitness", fitness))
        Logger.info("[MycelialGeneticCoordinator] New network best: fitness=#{fitness}")

      {:error, :not_found} ->
        MCPClient.store("router:genetic:best_genome", Map.put(encode_genome(genome), "fitness", fitness))

      _ ->
        :ok
    end
  end

  defp maybe_cross_instance_breeding(state) do
    # Only breed if fitness is improving
    if state.local_fitness > 0.6 do
      case request_crossover_partner() do
        {:ok, partner} ->
          {offspring, _} = Crossover.domain_crossover(state.local_genome, partner)

          Logger.debug(
            "[MycelialGeneticCoordinator] Cross-instance breeding: local (#{state.local_fitness}) x remote"
          )

          # The offspring will be evaluated in next evolution cycle
          {:ok, offspring}

        {:error, _} ->
          :skip
      end
    else
      :skip
    end
  end

  defp maybe_start_ab_test(state) do
    # Check if we should start A/B test for current variant
    case ABTesting.check_experiment_status() do
      :no_experiment when state.local_fitness > 0.7 ->
        # Good fitness, consider A/B testing variant
        case get_network_best() do
          {:ok, network_best} when network_best.fitness > state.local_fitness + 0.05 ->
            # Network has significantly better genome - test it
            ABTesting.create_experiment(state.local_genome, network_best, {0.9, 0.1})
            Logger.info("[MycelialGeneticCoordinator] Started A/B test with network best")

          _ ->
            :skip
        end

      _ ->
        :skip
    end
  end

  defp cleanup_stale_instances do
    case MCPClient.retrieve("router:genetic:top_instances") do
      {:ok, %{"instances" => instances}} ->
        cutoff = DateTime.add(DateTime.utc_now(), -300, :second)  # 5 min stale

        active =
          instances
          |> Enum.filter(fn i ->
            case DateTime.from_iso8601(i["timestamp"]) do
              {:ok, ts, _} -> DateTime.compare(ts, cutoff) == :gt
              _ -> false
            end
          end)

        if length(active) < length(instances) do
          MCPClient.store("router:genetic:top_instances", %{"instances" => active})
        end

      _ ->
        :ok
    end
  end

  defp schedule_coordination do
    Process.send_after(self(), :coordinate, @coordination_interval_ms)
  end

  defp generate_instance_id do
    "router_#{node()}_#{System.system_time(:millisecond)}"
  end

  defp encode_genome(genome), do: Prismatic.LLM.RouterV2.ABTesting.encode_genome(genome)
  defp decode_genome(data), do: Prismatic.LLM.RouterV2.Crossover.decode_genome(data)
end
```

---

## 8. Implementation Modules

### 8.1 Module Structure

```
apps/prismatic/lib/prismatic/llm/
  router_v2.ex                    # Main router (existing, enhanced)
  router_v2/
    genome.ex                     # Genetic encoding of parameters
    genome/
      encoder.ex                  # Domain-specific encoding
    fitness.ex                    # Fitness calculation
    fitness_aggregator.ex         # Network-wide fitness
    cost_tracker.ex               # Cost savings tracking
    mutation.ex                   # Mutation strategies
    mutation/
      domain_aware.ex             # Domain-specific mutations
    crossover.ex                  # Crossover operations
    ab_testing.ex                 # A/B testing framework
    ab_testing/
      traffic_splitter.ex         # Traffic splitting strategies
    mycelial_genetic_coordinator.ex  # Cross-instance coordination
    safety_controller.ex          # Safety and rollback
```

### 8.2 Integration Points in RouterV2

The existing `router_v2.ex` needs the following enhancements:

```elixir
# In handle_call({:route_with_hysteresis, ...}, ...)

# Add: Check for A/B experiment assignment
case ABTesting.assign_variant(request_id) do
  {variant_type, experiment_genome} ->
    # Use experiment genome config
    config = genome_to_config(experiment_genome)
    # ... routing logic with experiment config ...

    # Record result for experiment
    ABTesting.record_result(request_id, variant_type, %{
      success: success?,
      latency_ms: duration,
      actual_cost: cost
    })

  :no_experiment ->
    # Use normal config
    # ... existing routing logic ...
end

# In perform_genetic_evolution/1

# Add: Report fitness to aggregator
FitnessAggregator.report_fitness(
  instance_id,
  fitness,
  length(performance_window)
)

# Add: Request crossover from network
case MycelialGeneticCoordinator.request_crossover_partner() do
  {:ok, partner} ->
    {offspring, _} = Crossover.domain_crossover(current_genome, partner)
    # Evaluate offspring fitness
    # Maybe start A/B test

  {:error, _} ->
    # Local mutation only
end
```

---

## 9. Telemetry and Observability

### 9.1 Telemetry Events

```elixir
# Genetic Evolution Events
[:prismatic, :llm, :router_v2, :genetic, :evolution]
[:prismatic, :llm, :router_v2, :genetic, :mutation]
[:prismatic, :llm, :router_v2, :genetic, :crossover]
[:prismatic, :llm, :router_v2, :genetic, :fitness_calculated]

# A/B Testing Events
[:prismatic, :llm, :router_v2, :ab_experiment, :started]
[:prismatic, :llm, :router_v2, :ab_experiment, :variant_assigned]
[:prismatic, :llm, :router_v2, :ab_experiment, :result_recorded]
[:prismatic, :llm, :router_v2, :ab_experiment, :winner_promoted]
[:prismatic, :llm, :router_v2, :ab_experiment, :rolled_back]

# Cross-Instance Events
[:prismatic, :llm, :router_v2, :mycelial, :genome_shared]
[:prismatic, :llm, :router_v2, :mycelial, :partner_selected]
[:prismatic, :llm, :router_v2, :mycelial, :network_best_updated]

# Cost Tracking Events
[:prismatic, :llm, :router_v2, :cost, :savings_calculated]
[:prismatic, :llm, :router_v2, :cost, :baseline_updated]
```

### 9.2 Dashboard Metrics

```elixir
defmodule Prismatic.LLM.RouterV2.Metrics do
  @moduledoc """
  Prometheus/Telemetry metrics for router genetic optimization.
  """

  def setup do
    # Fitness metrics
    :telemetry.attach(
      "router-fitness",
      [:prismatic, :llm, :router_v2, :genetic, :fitness_calculated],
      &handle_fitness/4,
      nil
    )

    # Cost savings metrics
    :telemetry.attach(
      "router-cost-savings",
      [:prismatic, :llm, :router_v2, :cost, :savings_calculated],
      &handle_cost_savings/4,
      nil
    )

    # A/B test metrics
    :telemetry.attach(
      "router-ab-winner",
      [:prismatic, :llm, :router_v2, :ab_experiment, :winner_promoted],
      &handle_ab_winner/4,
      nil
    )
  end

  defp handle_fitness(_event, measurements, metadata, _config) do
    Prometheus.Gauge.set(
      :router_genetic_fitness,
      [metadata.instance_id],
      measurements.fitness
    )

    Prometheus.Counter.inc(
      :router_genetic_evolution_total,
      [metadata.instance_id],
      1
    )
  end

  defp handle_cost_savings(_event, measurements, metadata, _config) do
    Prometheus.Gauge.set(
      :router_cost_savings_percentage,
      [metadata.instance_id],
      measurements.savings_pct
    )
  end

  defp handle_ab_winner(_event, measurements, metadata, _config) do
    Prometheus.Counter.inc(
      :router_ab_experiments_completed,
      [metadata.winner],
      1
    )

    if measurements.cost_savings > 0 do
      Prometheus.Histogram.observe(
        :router_ab_cost_savings_distribution,
        [],
        measurements.cost_savings
      )
    end
  end
end
```

---

## 10. Safety and Rollback

### 10.1 Safety Controller

```elixir
defmodule Prismatic.LLM.RouterV2.SafetyController do
  @moduledoc """
  Safety mechanisms for genetic optimization.

  Implements:
  - Parameter boundary enforcement
  - Fitness degradation detection
  - Emergency rollback triggers
  - Rate limiting for evolution
  """

  use GenServer
  require Logger

  @fitness_degradation_threshold 0.15  # 15% fitness drop triggers alert
  @emergency_rollback_threshold 0.25  # 25% drop triggers rollback
  @min_evolution_interval_ms 60_000  # Max 1 evolution per minute
  @max_consecutive_mutations 5  # Pause after 5 mutations without improvement

  defstruct [
    :baseline_fitness,
    :last_evolution,
    :consecutive_mutations,
    :safety_mode  # :normal | :cautious | :locked
  ]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Check if evolution is allowed.
  """
  @spec can_evolve?() :: boolean()
  def can_evolve? do
    GenServer.call(__MODULE__, :can_evolve?)
  end

  @doc """
  Record evolution result.
  """
  @spec record_evolution(float(), float()) :: :ok | :rollback_required
  def record_evolution(old_fitness, new_fitness) do
    GenServer.call(__MODULE__, {:record_evolution, old_fitness, new_fitness})
  end

  @doc """
  Validate genome parameters are within bounds.
  """
  @spec validate_genome(Genome.t()) :: :ok | {:error, [atom()]}
  def validate_genome(genome) do
    violations =
      genome.genes
      |> Enum.filter(fn {_name, gene} ->
        gene.value < elem(gene.bounds, 0) or gene.value > elem(gene.bounds, 1)
      end)
      |> Enum.map(fn {name, _gene} -> name end)

    if Enum.empty?(violations) do
      :ok
    else
      {:error, violations}
    end
  end

  @doc """
  Force emergency rollback to baseline.
  """
  @spec emergency_rollback(String.t()) :: :ok
  def emergency_rollback(reason) do
    GenServer.call(__MODULE__, {:emergency_rollback, reason})
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    state = %__MODULE__{
      baseline_fitness: nil,
      last_evolution: nil,
      consecutive_mutations: 0,
      safety_mode: :normal
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:can_evolve?, _from, state) do
    now = DateTime.utc_now()

    can_evolve = cond do
      state.safety_mode == :locked ->
        false

      state.last_evolution &&
        DateTime.diff(now, state.last_evolution, :millisecond) < @min_evolution_interval_ms ->
        false

      state.consecutive_mutations >= @max_consecutive_mutations ->
        false

      true ->
        true
    end

    {:reply, can_evolve, state}
  end

  @impl GenServer
  def handle_call({:record_evolution, old_fitness, new_fitness}, _from, state) do
    # Update baseline if not set
    baseline = state.baseline_fitness || old_fitness

    # Calculate degradation from baseline
    degradation = (baseline - new_fitness) / baseline

    cond do
      degradation >= @emergency_rollback_threshold ->
        Logger.error(
          "[SafetyController] Emergency rollback triggered: #{Float.round(degradation * 100, 1)}% degradation"
        )

        :telemetry.execute(
          [:prismatic, :llm, :router_v2, :safety, :emergency_rollback],
          %{degradation: degradation},
          %{baseline: baseline, current: new_fitness}
        )

        {:reply, :rollback_required, %{state | safety_mode: :locked}}

      degradation >= @fitness_degradation_threshold ->
        Logger.warning(
          "[SafetyController] Fitness degradation alert: #{Float.round(degradation * 100, 1)}%"
        )

        {:reply, :ok, %{state |
          safety_mode: :cautious,
          consecutive_mutations: state.consecutive_mutations + 1
        }}

      new_fitness > old_fitness ->
        # Improvement - reset counters
        {:reply, :ok, %{state |
          baseline_fitness: max(baseline, new_fitness),
          consecutive_mutations: 0,
          last_evolution: DateTime.utc_now() |> DateTime.truncate(:second),
          safety_mode: :normal
        }}

      true ->
        {:reply, :ok, %{state |
          consecutive_mutations: state.consecutive_mutations + 1,
          last_evolution: DateTime.utc_now() |> DateTime.truncate(:second)
        }}
    end
  end

  @impl GenServer
  def handle_call({:emergency_rollback, reason}, _from, state) do
    Logger.error("[SafetyController] Emergency rollback: #{reason}")

    # Load baseline genome from blackboard
    case MCPClient.retrieve("router:genetic:baseline_genome") do
      {:ok, genome_data} ->
        # Apply baseline to all instances
        MCPClient.store("router:genetic:production_genome", genome_data)

        :telemetry.execute(
          [:prismatic, :llm, :router_v2, :safety, :baseline_restored],
          %{count: 1},
          %{reason: reason}
        )

      _ ->
        Logger.error("[SafetyController] No baseline genome available!")
    end

    {:reply, :ok, %{state | safety_mode: :locked}}
  end
end
```

### 10.2 Rollback Protocol

```
ROLLBACK PROTOCOL

Trigger Conditions:
1. Fitness degradation > 25% from baseline
2. Success rate drops below 90% (critical)
3. Average cost increases > 20% from baseline
4. Manual emergency trigger

Rollback Steps:
1. Immediately stop all A/B experiments
2. Load baseline genome from blackboard
3. Apply baseline config to all RouterV2 instances
4. Lock genetic evolution for 30 minutes
5. Alert operations team
6. Generate incident report

Post-Rollback:
1. Analyze failure cause from telemetry
2. Adjust mutation rates/strategies
3. Update baseline if current state is better
4. Gradually re-enable evolution
```

---

## Appendix A: Configuration Schema

```elixir
# config/runtime.exs

config :prismatic, Prismatic.LLM.RouterV2,
  # Genetic optimization settings
  enable_genetic_optimization: true,
  evolution_interval_ms: 300_000,
  mutation_rate: 0.15,
  crossover_rate: 0.30,

  # A/B testing settings
  ab_testing_enabled: true,
  ab_min_sample_size: 1000,
  ab_significance_level: 0.05,
  ab_default_traffic_split: {0.9, 0.1},

  # Safety settings
  fitness_degradation_alert_threshold: 0.15,
  fitness_degradation_rollback_threshold: 0.25,
  max_consecutive_mutations: 5,
  min_evolution_interval_ms: 60_000,

  # Cross-instance coordination
  mycelial_coordination_enabled: true,
  tournament_size: 4,
  instance_ttl_ms: 300_000
```

---

## Appendix B: Expected Results

### Cost Savings Projection

Based on the fitness function optimization targets:

| Metric | Baseline | Target | Expected Range |
|--------|----------|--------|----------------|
| Average Cost/Request | $0.015 | $0.012 | 15-25% savings |
| Provider Oscillation | ~20/hour | ~5/hour | 75% reduction |
| Circuit Breaker Trips | ~5/day | ~2/day | 60% reduction |
| Success Rate | 95% | 96% | +1% improvement |
| P50 Latency | 1200ms | 1100ms | 8% improvement |

### Evolution Timeline

```
Week 1: Baseline establishment, initial population generation
Week 2-3: Active evolution with A/B testing of top variants
Week 4: First promoted variant expected (10-15% savings)
Month 2: Convergence to near-optimal configuration
Month 3+: Maintenance mode with occasional adaptive mutations
```

---

## Appendix C: References

1. RouterV2 Current Implementation: `apps/prismatic/lib/prismatic/llm/router_v2.ex`
2. MycelialCoordinator: `apps/prismatic/lib/prismatic/session_context/mycelial_coordinator.ex`
3. Genetics Framework: `apps/prismatic/lib/prismatic/genetics/`
4. Telemetry Patterns: `apps/prismatic_web/lib/prismatic_web/components/telemetry/`

---

**Document Version**: 1.0.0
**Last Updated**: 2025-12-16
**Author**: ARCHER SUPREME Genetic Optimization Squad

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
