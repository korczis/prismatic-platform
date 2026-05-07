# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Distributed genetic protocol — random crossover/mutation IS the algorithm.
defmodule Prismatic.LLM.RouterV2.DistributedGeneticProtocol do
  @moduledoc """
  Protocol Specification for Distributed Genetic Algorithm Coordination

  Defines the message formats, state transitions, and coordination protocols
  for multi-instance RouterV2 genetic optimization using mycelial network principles.

  ## Protocol Overview

  The Distributed Genetic Protocol (DGP) enables collective intelligence optimization
  across multiple RouterV2 instances through four primary mechanisms:

  1. **Genetic Material Exchange** - Chromosome sharing and crossover coordination
  2. **Fitness Aggregation** - Collective performance evaluation
  3. **Consensus Coordination** - Parameter adoption agreement
  4. **Stigmergy Communication** - Indirect coordination through pheromone trails

  ## Protocol Layers

  ```
  ┌─────────────────────────────────────────────────────────────────────────┐
  │                     APPLICATION LAYER                                    │
  │  RouterV2 instances, configuration management, routing decisions         │
  ├─────────────────────────────────────────────────────────────────────────┤
  │                     GENETIC LAYER                                        │
  │  Chromosome encoding, crossover, mutation, fitness evaluation            │
  ├─────────────────────────────────────────────────────────────────────────┤
  │                     COORDINATION LAYER                                   │
  │  Peer discovery, consensus, conflict resolution, rollback                │
  ├─────────────────────────────────────────────────────────────────────────┤
  │                     TRANSPORT LAYER                                      │
  │  Phoenix.PubSub, Blackboard persistence, mycelial signals               │
  └─────────────────────────────────────────────────────────────────────────┘
  ```

  ## Message Types

  ### Genetic Exchange Messages

  | Type | Direction | Purpose |
  |------|-----------|---------|
  | `elite_chromosome` | Broadcast | Share high-fitness configuration |
  | `crossover_request` | Point-to-point | Request mating with specific instance |
  | `crossover_response` | Point-to-point | Return crossover result |
  | `immigration_offer` | Broadcast | Offer genetic material for import |

  ### Fitness Messages

  | Type | Direction | Purpose |
  |------|-----------|---------|
  | `fitness_report` | Broadcast | Share current fitness metrics |
  | `performance_window` | Broadcast | Share rolling performance data |
  | `learning_propagation` | Broadcast | Share learned routing patterns |

  ### Coordination Messages

  | Type | Direction | Purpose |
  |------|-----------|---------|
  | `peer_joined` | Broadcast | Announce new instance |
  | `peer_departed` | Broadcast | Announce instance leaving |
  | `sync_request` | Broadcast | Request network synchronization |
  | `heartbeat` | Broadcast | Periodic liveness signal |

  ### Consensus Messages

  | Type | Direction | Purpose |
  |------|-----------|---------|
  | `proposal_created` | Broadcast | Propose parameter change |
  | `vote_cast` | Broadcast | Vote on proposal |
  | `proposal_result` | Broadcast | Announce proposal outcome |
  | `rollback_signal` | Broadcast | Trigger configuration rollback |

  Authority: ARCHER SUPREME | Classification: PROTOCOL SPECIFICATION
  Version: 1.0.0
  Issue: #212
  """

  # ============================================================================
  # Type Definitions
  # ============================================================================

  @typedoc """
  Unique identifier for a RouterV2 instance in the network.
  Format: "genetic_{node}_{unique_integer}"
  """
  @type instance_id :: String.t()

  @typedoc """
  Generation counter for genetic algorithm tracking.
  """
  @type generation :: non_neg_integer()

  @typedoc """
  Fitness score in range [0.0, 1.0].
  Calculated as weighted combination of success_rate, latency, and cost.
  """
  @type fitness :: float()

  @typedoc """
  Chromosome encoding RouterV2 configuration parameters.
  """
  @type chromosome :: %{
          config: config(),
          fitness: fitness(),
          generation: generation(),
          instance_id: instance_id(),
          created_at: DateTime.t(),
          performance_history: [fitness()]
        }

  @typedoc """
  RouterV2 configuration parameters subject to genetic optimization.
  """
  @type config :: %{
          threshold: float(),
          cooldown_min: non_neg_integer(),
          cooldown_max: non_neg_integer(),
          sticky_lease_cycles: non_neg_integer(),
          max_backoff: non_neg_integer(),
          backoff_multiplier: float(),
          circuit_breaker_threshold: non_neg_integer(),
          circuit_breaker_reset_timeout: non_neg_integer(),
          mutation_rate: float(),
          crossover_rate: float()
        }

  @typedoc """
  Pheromone trail for stigmergy-based coordination.
  """
  @type pheromone_trail :: %{
          parameter: atom(),
          value: term(),
          strength: float(),
          contributors: [instance_id()],
          last_reinforced: DateTime.t()
        }

  @typedoc """
  Consensus proposal for parameter change.
  """
  @type proposal :: %{
          id: String.t(),
          proposer: instance_id(),
          parameter: atom(),
          old_value: term(),
          new_value: term(),
          evidence: evidence(),
          votes: %{instance_id() => :accept | :reject},
          status: proposal_status(),
          created_at: DateTime.t(),
          expires_at: DateTime.t()
        }

  @typedoc """
  Evidence supporting a proposal.
  """
  @type evidence :: %{
          fitness_improvement: float(),
          sample_size: non_neg_integer(),
          confidence: float(),
          performance_delta: map()
        }

  @typedoc """
  Proposal status in lifecycle.
  """
  @type proposal_status :: :pending | :accepted | :rejected | :expired

  @typedoc """
  Network peer information.
  """
  @type peer_info :: %{
          instance_id: instance_id(),
          node_id: String.t(),
          fitness: fitness(),
          generation: generation(),
          last_seen: DateTime.t()
        }

  # ============================================================================
  # Protocol Messages
  # ============================================================================

  @doc """
  Encode an elite chromosome for network broadcast.

  ## Parameters

    * `chromosome` - Chromosome to encode

  ## Returns

  Encoded message ready for PubSub transmission.
  """
  @spec encode_elite_chromosome(chromosome()) :: map()
  def encode_elite_chromosome(chromosome) do
    %{
      type: :elite_chromosome,
      version: "1.0.0",
      payload: %{
        config: chromosome.config,
        fitness: chromosome.fitness,
        generation: chromosome.generation,
        instance_id: chromosome.instance_id,
        created_at: DateTime.to_iso8601(chromosome.created_at),
        performance_history: chromosome.performance_history
      },
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @doc """
  Decode an elite chromosome from network message.
  """
  @spec decode_elite_chromosome(map()) :: {:ok, chromosome()} | {:error, term()}
  def decode_elite_chromosome(%{type: :elite_chromosome, payload: payload}) do
    {:ok,
     %{
       config: payload.config,
       fitness: payload.fitness,
       generation: payload.generation,
       instance_id: payload.instance_id,
       created_at: DateTime.from_iso8601(payload.created_at) |> elem(1),
       performance_history: payload.performance_history
     }}
  end

  def decode_elite_chromosome(_), do: {:error, :invalid_message}

  @doc """
  Encode a fitness report for network broadcast.
  """
  @spec encode_fitness_report(instance_id(), fitness(), generation(), map()) :: map()
  def encode_fitness_report(instance_id, fitness, generation, performance) do
    %{
      type: :fitness_report,
      version: "1.0.0",
      payload: %{
        instance_id: instance_id,
        fitness: fitness,
        generation: generation,
        performance: %{
          success_rate: Map.get(performance, :success_rate, 0.0),
          avg_latency_ms: Map.get(performance, :avg_latency_ms, 0),
          avg_cost: Map.get(performance, :avg_cost, 0.0),
          sample_size: Map.get(performance, :sample_size, 0)
        }
      },
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @doc """
  Encode a consensus proposal for network broadcast.
  """
  @spec encode_proposal(proposal()) :: map()
  def encode_proposal(proposal) do
    %{
      type: :proposal_created,
      version: "1.0.0",
      payload: %{
        id: proposal.id,
        proposer: proposal.proposer,
        parameter: proposal.parameter,
        old_value: proposal.old_value,
        new_value: proposal.new_value,
        evidence: proposal.evidence,
        votes: proposal.votes,
        status: proposal.status,
        created_at: DateTime.to_iso8601(proposal.created_at),
        expires_at: DateTime.to_iso8601(proposal.expires_at)
      },
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @doc """
  Encode a vote for network broadcast.
  """
  @spec encode_vote(String.t(), instance_id(), :accept | :reject) :: map()
  def encode_vote(proposal_id, voter, vote) do
    %{
      type: :vote_cast,
      version: "1.0.0",
      payload: %{
        proposal_id: proposal_id,
        voter: voter,
        vote: vote
      },
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @doc """
  Encode a peer announcement for network broadcast.
  """
  @spec encode_peer_joined(instance_id(), String.t()) :: map()
  def encode_peer_joined(instance_id, node_id) do
    %{
      type: :peer_joined,
      version: "1.0.0",
      payload: %{
        instance_id: instance_id,
        node_id: node_id,
        capabilities: [:genetic_optimization, :crossover, :consensus]
      },
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @doc """
  Encode a sync request for network broadcast.
  """
  @spec encode_sync_request(instance_id(), generation(), fitness()) :: map()
  def encode_sync_request(instance_id, generation, fitness) do
    %{
      type: :sync_request,
      version: "1.0.0",
      payload: %{
        instance_id: instance_id,
        generation: generation,
        fitness: fitness,
        requesting_data: [:gene_pool, :pheromone_trails, :active_proposals]
      },
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @doc """
  Encode a rollback signal for network broadcast.
  """
  @spec encode_rollback_signal(instance_id(), atom(), term(), String.t()) :: map()
  def encode_rollback_signal(instance_id, parameter, target_value, reason) do
    %{
      type: :rollback_signal,
      version: "1.0.0",
      payload: %{
        instance_id: instance_id,
        parameter: parameter,
        target_value: target_value,
        reason: reason,
        urgency: :high
      },
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  # ============================================================================
  # State Transitions
  # ============================================================================

  @doc """
  Define valid state transitions for consensus proposals.

  ```
  ┌─────────┐    quorum_accept    ┌──────────┐
  │ PENDING ├────────────────────▶│ ACCEPTED │
  │         │                     └──────────┘
  │         │    quorum_reject    ┌──────────┐
  │         ├────────────────────▶│ REJECTED │
  │         │                     └──────────┘
  │         │    timeout          ┌──────────┐
  │         ├────────────────────▶│ EXPIRED  │
  └─────────┘                     └──────────┘
  ```
  """
  @spec valid_proposal_transition?(proposal_status(), proposal_status()) :: boolean()
  def valid_proposal_transition?(:pending, :accepted), do: true
  def valid_proposal_transition?(:pending, :rejected), do: true
  def valid_proposal_transition?(:pending, :expired), do: true
  def valid_proposal_transition?(_, _), do: false

  @doc """
  Define valid state transitions for network health.

  ```
  ┌──────────────┐    join_network    ┌───────────┐
  │ INITIALIZING ├───────────────────▶│ CONNECTED │
  └──────────────┘                    └─────┬─────┘
                                            │
                    ┌───────────────────────┴───────────────────────┐
                    │                                               │
                    ▼                                               ▼
              ┌─────────┐    recovery                         ┌──────────┐
              │ DEGRADED│◀──────────────────────────────────▶│ PARTITIONED│
              └─────────┘    partition_detected               └──────────┘
                    │                                               │
                    │    reconnect                                  │
                    ├──────────────────────────────────────────────┤
                    ▼                                               ▼
              ┌───────────┐                                  ┌──────────────┐
              │ CONNECTED │                                  │ DISCONNECTED │
              └───────────┘                                  └──────────────┘
  ```
  """
  @spec valid_health_transition?(atom(), atom()) :: boolean()
  def valid_health_transition?(:initializing, :connected), do: true
  def valid_health_transition?(:connected, :degraded), do: true
  def valid_health_transition?(:connected, :partitioned), do: true
  def valid_health_transition?(:connected, :disconnected), do: true
  def valid_health_transition?(:degraded, :connected), do: true
  def valid_health_transition?(:degraded, :partitioned), do: true
  def valid_health_transition?(:partitioned, :connected), do: true
  def valid_health_transition?(:partitioned, :degraded), do: true
  def valid_health_transition?(:partitioned, :disconnected), do: true
  def valid_health_transition?(:disconnected, :connected), do: true
  def valid_health_transition?(_, _), do: false

  # ============================================================================
  # Crossover Operations
  # ============================================================================

  @doc """
  Perform single-point crossover between two configurations.

  Randomly selects a crossover point and swaps parameters.
  """
  @spec single_point_crossover(config(), config()) :: {config(), config()}
  def single_point_crossover(config_a, config_b) do
    keys = Map.keys(config_a)
    crossover_point = :rand.uniform(length(keys))

    {keys_a, keys_b} = Enum.split(keys, crossover_point)

    child_a = merge_configs(config_a, config_b, keys_a, keys_b)
    child_b = merge_configs(config_b, config_a, keys_a, keys_b)

    {child_a, child_b}
  end

  @doc """
  Perform uniform crossover between two configurations.

  Each parameter is independently selected from either parent.
  """
  @spec uniform_crossover(config(), config()) :: config()
  def uniform_crossover(config_a, config_b) do
    Enum.reduce(Map.keys(config_a), %{}, fn key, acc ->
      value =
        if :rand.uniform() < 0.5 do
          Map.get(config_a, key)
        else
          Map.get(config_b, key, Map.get(config_a, key))
        end

      Map.put(acc, key, value)
    end)
  end

  @doc """
  Perform arithmetic crossover between two configurations.

  Creates child by taking weighted average of parent values.
  """
  @spec arithmetic_crossover(config(), config(), float()) :: config()
  def arithmetic_crossover(config_a, config_b, alpha \\ 0.5) do
    Enum.reduce(Map.keys(config_a), %{}, fn key, acc ->
      value_a = Map.get(config_a, key)
      value_b = Map.get(config_b, key, value_a)

      blended_value =
        cond do
          is_float(value_a) and is_float(value_b) ->
            alpha * value_a + (1 - alpha) * value_b

          is_integer(value_a) and is_integer(value_b) ->
            round(alpha * value_a + (1 - alpha) * value_b)

          true ->
            if :rand.uniform() < alpha, do: value_a, else: value_b
        end

      Map.put(acc, key, blended_value)
    end)
  end

  # ============================================================================
  # Mutation Operations
  # ============================================================================

  @doc """
  Apply Gaussian mutation to a configuration.

  Each parameter is mutated with probability `mutation_rate`.
  """
  @spec gaussian_mutation(config(), float()) :: config()
  def gaussian_mutation(config, mutation_rate) do
    Enum.reduce(config, %{}, fn {key, value}, acc ->
      mutated_value =
        if :rand.uniform() < mutation_rate do
          apply_gaussian_mutation(key, value)
        else
          value
        end

      Map.put(acc, key, mutated_value)
    end)
  end

  @doc """
  Apply creep mutation to a configuration.

  Small incremental changes to parameter values.
  """
  @spec creep_mutation(config(), float()) :: config()
  def creep_mutation(config, mutation_rate) do
    Enum.reduce(config, %{}, fn {key, value}, acc ->
      mutated_value =
        if :rand.uniform() < mutation_rate do
          apply_creep_mutation(key, value)
        else
          value
        end

      Map.put(acc, key, mutated_value)
    end)
  end

  # ============================================================================
  # Selection Operations
  # ============================================================================

  @doc """
  Tournament selection from gene pool.

  Selects best chromosome from random subset.
  """
  @spec tournament_selection([chromosome()], non_neg_integer()) :: chromosome() | nil
  def tournament_selection([], _tournament_size), do: nil

  def tournament_selection(gene_pool, tournament_size) do
    tournament_size = min(tournament_size, length(gene_pool))

    gene_pool
    |> Enum.shuffle()
    |> Enum.take(tournament_size)
    |> Enum.max_by(& &1.fitness)
  end

  @doc """
  Roulette wheel selection from gene pool.

  Selection probability proportional to fitness.
  """
  @spec roulette_selection([chromosome()]) :: chromosome() | nil
  def roulette_selection([]), do: nil

  def roulette_selection(gene_pool) do
    total_fitness = Enum.sum(Enum.map(gene_pool, & &1.fitness))

    if total_fitness <= 0 do
      Enum.random(gene_pool)
    else
      selection_point = :rand.uniform() * total_fitness

      gene_pool
      |> Enum.reduce_while({0.0, nil}, fn chrom, {cumulative, _} ->
        new_cumulative = cumulative + chrom.fitness

        if new_cumulative >= selection_point do
          {:halt, {new_cumulative, chrom}}
        else
          {:cont, {new_cumulative, chrom}}
        end
      end)
      |> elem(1)
    end
  end

  @doc """
  Rank-based selection from gene pool.

  Selection probability based on rank rather than fitness value.
  """
  @spec rank_selection([chromosome()]) :: chromosome() | nil
  def rank_selection([]), do: nil

  def rank_selection(gene_pool) do
    ranked = Enum.sort_by(gene_pool, & &1.fitness)
    n = length(ranked)

    # Linear ranking: P(i) = (2-s)/n + 2i(s-1)/(n(n-1)) where s=1.5
    s = 1.5
    selection_point = :rand.uniform()

    ranked
    |> Enum.with_index(1)
    |> Enum.reduce_while(0.0, fn {chrom, rank}, cumulative ->
      probability = (2 - s) / n + 2 * rank * (s - 1) / (n * (n - 1))
      new_cumulative = cumulative + probability

      if new_cumulative >= selection_point do
        {:halt, chrom}
      else
        {:cont, new_cumulative}
      end
    end)
  end

  # ============================================================================
  # Fitness Calculation
  # ============================================================================

  @doc """
  Calculate fitness score from performance metrics.

  Fitness = success_rate * 0.5 + (1 - normalized_latency) * 0.3 + (1 - normalized_cost) * 0.2
  """
  @spec calculate_fitness(float(), float(), float()) :: float()
  def calculate_fitness(success_rate, avg_latency_ms, avg_cost) do
    # Normalize latency (5000ms worst case)
    normalized_latency = min(avg_latency_ms / 5000.0, 1.0)

    # Normalize cost ($0.10 worst case)
    normalized_cost = min(avg_cost / 0.10, 1.0)

    # Weighted fitness
    fitness =
      success_rate * 0.5 + (1.0 - normalized_latency) * 0.3 + (1.0 - normalized_cost) * 0.2

    max(0.0, min(1.0, fitness))
  end

  @doc """
  Calculate network-wide fitness from multiple instance reports.
  """
  @spec calculate_network_fitness([%{fitness: fitness()}]) :: float()
  def calculate_network_fitness([]), do: 0.0

  def calculate_network_fitness(reports) do
    fitnesses = Enum.map(reports, & &1.fitness)
    Enum.sum(fitnesses) / Enum.count(fitnesses)
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp merge_configs(primary, secondary, primary_keys, secondary_keys) do
    primary_part =
      primary_keys
      |> Enum.map(fn key -> {key, Map.get(primary, key)} end)
      |> Map.new()

    secondary_part =
      secondary_keys
      |> Enum.map(fn key -> {key, Map.get(secondary, key)} end)
      |> Map.new()

    Map.merge(primary_part, secondary_part)
  end

  defp apply_gaussian_mutation(key, value) when is_float(value) do
    mutation_amount = :rand.normal() * value * 0.1
    new_value = value + mutation_amount
    apply_parameter_bounds(key, new_value)
  end

  defp apply_gaussian_mutation(key, value) when is_integer(value) do
    mutation_amount = round(:rand.normal() * value * 0.1)
    new_value = value + mutation_amount
    round(apply_parameter_bounds(key, new_value))
  end

  defp apply_gaussian_mutation(_key, value), do: value

  defp apply_creep_mutation(key, value) when is_float(value) do
    creep = :rand.uniform() * 0.02 * if :rand.uniform() < 0.5, do: 1, else: -1
    new_value = value * (1 + creep)
    apply_parameter_bounds(key, new_value)
  end

  defp apply_creep_mutation(key, value) when is_integer(value) do
    creep = Enum.random([-2, -1, 0, 1, 2])
    new_value = value + creep
    round(apply_parameter_bounds(key, new_value))
  end

  defp apply_creep_mutation(_key, value), do: value

  defp apply_parameter_bounds(:threshold, value), do: max(0.05, min(0.20, value))
  defp apply_parameter_bounds(:cooldown_min, value), do: max(100, min(500, value))
  defp apply_parameter_bounds(:cooldown_max, value), do: max(500, min(1500, value))
  defp apply_parameter_bounds(:sticky_lease_cycles, value), do: max(1, min(5, value))
  defp apply_parameter_bounds(:max_backoff, value), do: max(3000, min(10_000, value))
  defp apply_parameter_bounds(:backoff_multiplier, value), do: max(1.5, min(3.0, value))
  defp apply_parameter_bounds(:circuit_breaker_threshold, value), do: max(3, min(10, value))

  defp apply_parameter_bounds(:circuit_breaker_reset_timeout, value),
    do: max(10_000, min(60_000, value))

  defp apply_parameter_bounds(:mutation_rate, value), do: max(0.05, min(0.30, value))
  defp apply_parameter_bounds(:crossover_rate, value), do: max(0.10, min(0.50, value))
  defp apply_parameter_bounds(_key, value), do: value
end
