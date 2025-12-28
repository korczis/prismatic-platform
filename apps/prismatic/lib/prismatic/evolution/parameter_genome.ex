defmodule Prismatic.Evolution.ParameterGenome do
  @moduledoc """
  Parameter Genome - Evolvable Evolution Parameters

  Encapsulates the parameters that control evolution as an evolvable genome,
  enabling meta-evolution where the evolution process itself can be optimized.

  ## Structure

  A ParameterGenome contains:
  - **Weight Parameters**: Control the balance between neural, genetic, and mycelial evolution
  - **Rate Parameters**: Mutation and crossover rates
  - **Sizing Parameters**: Population size and generation limits
  - **Metadata**: Tracking information for lineage and fitness

  ## Safety Bounds

  All parameters are constrained within safe bounds to prevent:
  - Resource exhaustion (population too large)
  - Premature convergence (mutation too low)
  - Chaotic behavior (mutation too high)
  - Invalid weight combinations

  ## Usage

      # Create a new genome with defaults
      {:ok, genome} = ParameterGenome.new()

      # Create with custom parameters
      {:ok, genome} = ParameterGenome.new(%{
        neural_weight: 0.4,
        genetic_weight: 0.4,
        mycelial_weight: 0.2
      })

      # Validate an existing genome
      {:ok, validated} = ParameterGenome.validate(genome)

      # Mutate a genome
      {:ok, mutated} = ParameterGenome.mutate(genome, 0.1)

      # Crossover two genomes
      {:ok, child} = ParameterGenome.crossover(parent1, parent2)

      # Calculate distance between genomes
      distance = ParameterGenome.distance(genome1, genome2)

  """

  alias __MODULE__

  # Safety Bounds
  @min_neural_weight 0.1
  @max_neural_weight 0.6
  @min_genetic_weight 0.2
  @max_genetic_weight 0.7
  @min_mycelial_weight 0.05
  @max_mycelial_weight 0.4
  @min_mutation_rate 0.01
  @max_mutation_rate 0.3
  @min_crossover_rate 0.4
  @max_crossover_rate 0.9
  @min_population_size 20
  @max_population_size 200
  @min_generation_limit 5
  @max_generation_limit 100

  @enforce_keys [:id]
  defstruct [
    # Unique identifier
    :id,
    # Weight parameters (sum to 1.0)
    neural_weight: 0.3,
    genetic_weight: 0.5,
    mycelial_weight: 0.2,
    # Rate parameters
    mutation_rate: 0.1,
    crossover_rate: 0.7,
    # Sizing parameters
    population_size: 50,
    generation_limit: 10,
    # Metadata
    generation: 0,
    meta_fitness: nil,
    lineage: [],
    created_at: nil,
    updated_at: nil
  ]

  @type t :: %ParameterGenome{
          id: String.t(),
          neural_weight: float(),
          genetic_weight: float(),
          mycelial_weight: float(),
          mutation_rate: float(),
          crossover_rate: float(),
          population_size: pos_integer(),
          generation_limit: pos_integer(),
          generation: non_neg_integer(),
          meta_fitness: float() | nil,
          lineage: [String.t()],
          created_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @type bounds :: %{
          min: number(),
          max: number()
        }

  # ============================================================================
  # Constructor Functions
  # ============================================================================

  @doc """
  Create a new ParameterGenome with optional overrides.

  ## Parameters

  - `params` - Optional map of parameter overrides

  ## Returns

  - `{:ok, genome}` - Valid genome created
  - `{:error, reason}` - Invalid parameters

  ## Examples

      iex> {:ok, genome} = ParameterGenome.new()
      iex> genome.neural_weight
      0.3

      iex> {:ok, genome} = ParameterGenome.new(%{neural_weight: 0.4})
      iex> genome.neural_weight
      0.4

  """
  @spec new(map()) :: {:ok, t()} | {:error, term()}
  def new(params \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    genome = %ParameterGenome{
      id: Map.get(params, :id, generate_id()),
      neural_weight: Map.get(params, :neural_weight, 0.3),
      genetic_weight: Map.get(params, :genetic_weight, 0.5),
      mycelial_weight: Map.get(params, :mycelial_weight, 0.2),
      mutation_rate: Map.get(params, :mutation_rate, 0.1),
      crossover_rate: Map.get(params, :crossover_rate, 0.7),
      population_size: Map.get(params, :population_size, 50),
      generation_limit: Map.get(params, :generation_limit, 10),
      generation: Map.get(params, :generation, 0),
      meta_fitness: Map.get(params, :meta_fitness),
      lineage: Map.get(params, :lineage, []),
      created_at: Map.get(params, :created_at, now),
      updated_at: Map.get(params, :updated_at, now)
    }

    validate(genome)
  end

  @doc """
  Create a random ParameterGenome within safe bounds.
  """
  @spec random() :: {:ok, t()}
  def random do
    params = %{
      neural_weight: random_in_range(@min_neural_weight, @max_neural_weight),
      genetic_weight: random_in_range(@min_genetic_weight, @max_genetic_weight),
      mycelial_weight: random_in_range(@min_mycelial_weight, @max_mycelial_weight),
      mutation_rate: random_in_range(@min_mutation_rate, @max_mutation_rate),
      crossover_rate: random_in_range(@min_crossover_rate, @max_crossover_rate),
      population_size: random_int_in_range(@min_population_size, @max_population_size),
      generation_limit: random_int_in_range(@min_generation_limit, @max_generation_limit)
    }

    new(params)
    |> case do
      {:ok, genome} -> {:ok, normalize_weights(genome)}
      error -> error
    end
  end

  @doc """
  Create a genome optimized for exploration (higher mutation, diversity).
  """
  @spec exploration_preset() :: {:ok, t()}
  def exploration_preset do
    new(%{
      neural_weight: 0.35,
      genetic_weight: 0.40,
      mycelial_weight: 0.25,
      mutation_rate: 0.2,
      crossover_rate: 0.6,
      population_size: 80,
      generation_limit: 30
    })
  end

  @doc """
  Create a genome optimized for exploitation (lower mutation, faster convergence).
  """
  @spec exploitation_preset() :: {:ok, t()}
  def exploitation_preset do
    new(%{
      neural_weight: 0.25,
      genetic_weight: 0.55,
      mycelial_weight: 0.20,
      mutation_rate: 0.05,
      crossover_rate: 0.8,
      population_size: 40,
      generation_limit: 15
    })
  end

  @doc """
  Create a balanced genome with moderate parameters.
  """
  @spec balanced_preset() :: {:ok, t()}
  def balanced_preset do
    new(%{
      neural_weight: 0.33,
      genetic_weight: 0.34,
      mycelial_weight: 0.33,
      mutation_rate: 0.1,
      crossover_rate: 0.7,
      population_size: 50,
      generation_limit: 20
    })
  end

  # ============================================================================
  # Validation Functions
  # ============================================================================

  @doc """
  Validate a ParameterGenome ensuring all parameters are within bounds.

  ## Returns

  - `{:ok, normalized_genome}` - Valid genome with normalized weights
  - `{:error, {:invalid_parameter, name, value, bounds}}` - Invalid parameter

  """
  @spec validate(t()) :: {:ok, t()} | {:error, term()}
  def validate(%ParameterGenome{} = genome) do
    with :ok <-
           validate_weight(
             :neural_weight,
             genome.neural_weight,
             @min_neural_weight,
             @max_neural_weight
           ),
         :ok <-
           validate_weight(
             :genetic_weight,
             genome.genetic_weight,
             @min_genetic_weight,
             @max_genetic_weight
           ),
         :ok <-
           validate_weight(
             :mycelial_weight,
             genome.mycelial_weight,
             @min_mycelial_weight,
             @max_mycelial_weight
           ),
         :ok <-
           validate_rate(
             :mutation_rate,
             genome.mutation_rate,
             @min_mutation_rate,
             @max_mutation_rate
           ),
         :ok <-
           validate_rate(
             :crossover_rate,
             genome.crossover_rate,
             @min_crossover_rate,
             @max_crossover_rate
           ),
         :ok <-
           validate_size(
             :population_size,
             genome.population_size,
             @min_population_size,
             @max_population_size
           ),
         :ok <-
           validate_size(
             :generation_limit,
             genome.generation_limit,
             @min_generation_limit,
             @max_generation_limit
           ) do
      {:ok, normalize_weights(genome)}
    end
  end

  defp validate_weight(name, value, min, max) do
    if is_number(value) and value >= min and value <= max do
      :ok
    else
      {:error, {:invalid_parameter, name, value, %{min: min, max: max}}}
    end
  end

  defp validate_rate(name, value, min, max) do
    if is_number(value) and value >= min and value <= max do
      :ok
    else
      {:error, {:invalid_parameter, name, value, %{min: min, max: max}}}
    end
  end

  defp validate_size(name, value, min, max) do
    if is_integer(value) and value >= min and value <= max do
      :ok
    else
      {:error, {:invalid_parameter, name, value, %{min: min, max: max}}}
    end
  end

  # ============================================================================
  # Genetic Operators
  # ============================================================================

  @doc """
  Mutate a genome with given mutation probability.

  Each parameter has a chance to be mutated by Gaussian noise.

  ## Parameters

  - `genome` - The genome to mutate
  - `rate` - Probability of mutating each parameter (0.0-1.0)

  ## Returns

  - `{:ok, mutated_genome}` - Successfully mutated genome
  - `{:error, reason}` - Mutation failed

  """
  @spec mutate(t(), float()) :: {:ok, t()} | {:error, term()}
  def mutate(%ParameterGenome{} = genome, rate \\ 0.1)
      when is_float(rate) and rate >= 0.0 and rate <= 1.0 do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    mutated = %ParameterGenome{
      genome
      | id: generate_id(),
        neural_weight:
          maybe_mutate_param(genome.neural_weight, rate, @min_neural_weight, @max_neural_weight),
        genetic_weight:
          maybe_mutate_param(
            genome.genetic_weight,
            rate,
            @min_genetic_weight,
            @max_genetic_weight
          ),
        mycelial_weight:
          maybe_mutate_param(
            genome.mycelial_weight,
            rate,
            @min_mycelial_weight,
            @max_mycelial_weight
          ),
        mutation_rate:
          maybe_mutate_param(genome.mutation_rate, rate, @min_mutation_rate, @max_mutation_rate),
        crossover_rate:
          maybe_mutate_param(
            genome.crossover_rate,
            rate,
            @min_crossover_rate,
            @max_crossover_rate
          ),
        population_size:
          round(
            maybe_mutate_param(
              genome.population_size * 1.0,
              rate,
              @min_population_size * 1.0,
              @max_population_size * 1.0
            )
          ),
        generation_limit:
          round(
            maybe_mutate_param(
              genome.generation_limit * 1.0,
              rate,
              @min_generation_limit * 1.0,
              @max_generation_limit * 1.0
            )
          ),
        generation: genome.generation + 1,
        meta_fitness: nil,
        lineage: [genome.id | genome.lineage] |> Enum.take(10),
        updated_at: now
    }

    validate(mutated)
  end

  defp maybe_mutate_param(value, rate, min_val, max_val) do
    if :rand.uniform() < rate do
      # Gaussian mutation with stddev proportional to range
      range = max_val - min_val
      mutation = (:rand.uniform() - 0.5) * 0.3 * range
      clamp(value + mutation, min_val, max_val)
    else
      value
    end
  end

  @doc """
  Perform crossover between two parent genomes.

  Uses BLX-alpha blending for continuous parameters.

  ## Parameters

  - `parent1` - First parent genome
  - `parent2` - Second parent genome
  - `alpha` - Blending factor (default: 0.5)

  ## Returns

  - `{:ok, child_genome}` - Successfully created child genome
  - `{:error, reason}` - Crossover failed

  """
  @spec crossover(t(), t(), float()) :: {:ok, t()} | {:error, term()}
  def crossover(%ParameterGenome{} = p1, %ParameterGenome{} = p2, alpha \\ 0.5) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    child = %ParameterGenome{
      id: generate_id(),
      neural_weight:
        blend_param(
          p1.neural_weight,
          p2.neural_weight,
          alpha,
          @min_neural_weight,
          @max_neural_weight
        ),
      genetic_weight:
        blend_param(
          p1.genetic_weight,
          p2.genetic_weight,
          alpha,
          @min_genetic_weight,
          @max_genetic_weight
        ),
      mycelial_weight:
        blend_param(
          p1.mycelial_weight,
          p2.mycelial_weight,
          alpha,
          @min_mycelial_weight,
          @max_mycelial_weight
        ),
      mutation_rate:
        blend_param(
          p1.mutation_rate,
          p2.mutation_rate,
          alpha,
          @min_mutation_rate,
          @max_mutation_rate
        ),
      crossover_rate:
        blend_param(
          p1.crossover_rate,
          p2.crossover_rate,
          alpha,
          @min_crossover_rate,
          @max_crossover_rate
        ),
      population_size:
        round(
          blend_param(
            p1.population_size * 1.0,
            p2.population_size * 1.0,
            alpha,
            @min_population_size * 1.0,
            @max_population_size * 1.0
          )
        ),
      generation_limit:
        round(
          blend_param(
            p1.generation_limit * 1.0,
            p2.generation_limit * 1.0,
            alpha,
            @min_generation_limit * 1.0,
            @max_generation_limit * 1.0
          )
        ),
      generation: max(p1.generation, p2.generation) + 1,
      meta_fitness: nil,
      lineage: [p1.id, p2.id],
      created_at: now,
      updated_at: now
    }

    validate(child)
  end

  defp blend_param(v1, v2, alpha, min_val, max_val) do
    # BLX-alpha blending
    min_v = min(v1, v2)
    max_v = max(v1, v2)
    range = max_v - min_v

    blended = min_v - alpha * range + :rand.uniform() * (1 + 2 * alpha) * range
    clamp(blended, min_val, max_val)
  end

  # ============================================================================
  # Distance and Similarity Functions
  # ============================================================================

  @doc """
  Calculate normalized distance between two genomes.

  Uses Euclidean distance in normalized parameter space.

  ## Returns

  Float between 0.0 (identical) and 1.0 (maximally different)
  """
  @spec distance(t(), t()) :: float()
  def distance(%ParameterGenome{} = g1, %ParameterGenome{} = g2) do
    # Normalize each parameter to 0-1 range before calculating distance
    diff_neural =
      (g1.neural_weight - g2.neural_weight) / (@max_neural_weight - @min_neural_weight)

    diff_genetic =
      (g1.genetic_weight - g2.genetic_weight) / (@max_genetic_weight - @min_genetic_weight)

    diff_mycelial =
      (g1.mycelial_weight - g2.mycelial_weight) / (@max_mycelial_weight - @min_mycelial_weight)

    diff_mutation =
      (g1.mutation_rate - g2.mutation_rate) / (@max_mutation_rate - @min_mutation_rate)

    diff_crossover =
      (g1.crossover_rate - g2.crossover_rate) / (@max_crossover_rate - @min_crossover_rate)

    diff_pop =
      (g1.population_size - g2.population_size) / (@max_population_size - @min_population_size)

    diff_gen =
      (g1.generation_limit - g2.generation_limit) /
        (@max_generation_limit - @min_generation_limit)

    # Euclidean distance normalized by sqrt(n_dimensions)
    raw_distance =
      :math.sqrt(
        diff_neural * diff_neural +
          diff_genetic * diff_genetic +
          diff_mycelial * diff_mycelial +
          diff_mutation * diff_mutation +
          diff_crossover * diff_crossover +
          diff_pop * diff_pop +
          diff_gen * diff_gen
      )

    # Normalize to 0-1 range (max distance in 7D unit hypercube is sqrt(7))
    min(1.0, raw_distance / :math.sqrt(7))
  end

  @doc """
  Calculate similarity between two genomes (1 - distance).
  """
  @spec similarity(t(), t()) :: float()
  def similarity(%ParameterGenome{} = g1, %ParameterGenome{} = g2) do
    1.0 - distance(g1, g2)
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  @doc """
  Normalize weights to sum to 1.0 while respecting bounds.
  """
  @spec normalize_weights(t()) :: t()
  def normalize_weights(%ParameterGenome{} = genome) do
    total = genome.neural_weight + genome.genetic_weight + genome.mycelial_weight

    if total > 0 do
      %ParameterGenome{
        genome
        | neural_weight: genome.neural_weight / total,
          genetic_weight: genome.genetic_weight / total,
          mycelial_weight: genome.mycelial_weight / total
      }
    else
      # Fallback to defaults if all zero
      %ParameterGenome{genome | neural_weight: 0.3, genetic_weight: 0.5, mycelial_weight: 0.2}
    end
  end

  @doc """
  Convert genome to a map of evolution options.

  Useful for passing to GeneticNeuralFusion or other evolution engines.
  """
  @spec to_evolution_opts(t()) :: keyword()
  def to_evolution_opts(%ParameterGenome{} = genome) do
    [
      neural_weight: genome.neural_weight,
      genetic_weight: genome.genetic_weight,
      mycelial_weight: genome.mycelial_weight,
      mutation_rate: genome.mutation_rate,
      crossover_rate: genome.crossover_rate,
      population_size: genome.population_size,
      generations: genome.generation_limit
    ]
  end

  @doc """
  Create a summary map for display/logging.
  """
  @spec summarize(t()) :: map()
  def summarize(%ParameterGenome{} = genome) do
    %{
      id: genome.id,
      weights: %{
        neural: Float.round(genome.neural_weight, 3),
        genetic: Float.round(genome.genetic_weight, 3),
        mycelial: Float.round(genome.mycelial_weight, 3)
      },
      rates: %{
        mutation: Float.round(genome.mutation_rate, 3),
        crossover: Float.round(genome.crossover_rate, 3)
      },
      sizing: %{
        population: genome.population_size,
        generations: genome.generation_limit
      },
      metadata: %{
        generation: genome.generation,
        meta_fitness: genome.meta_fitness && Float.round(genome.meta_fitness, 4),
        lineage_depth: length(genome.lineage)
      }
    }
  end

  @doc """
  Get the parameter bounds as a map.
  """
  @spec bounds() :: map()
  def bounds do
    %{
      neural_weight: %{min: @min_neural_weight, max: @max_neural_weight},
      genetic_weight: %{min: @min_genetic_weight, max: @max_genetic_weight},
      mycelial_weight: %{min: @min_mycelial_weight, max: @max_mycelial_weight},
      mutation_rate: %{min: @min_mutation_rate, max: @max_mutation_rate},
      crossover_rate: %{min: @min_crossover_rate, max: @max_crossover_rate},
      population_size: %{min: @min_population_size, max: @max_population_size},
      generation_limit: %{min: @min_generation_limit, max: @max_generation_limit}
    }
  end

  @doc """
  Check if a genome is within all parameter bounds.
  """
  @spec within_bounds?(t()) :: boolean()
  def within_bounds?(%ParameterGenome{} = genome) do
    case validate(genome) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp generate_id do
    "pg-#{System.unique_integer([:positive])}-#{:rand.uniform(100_000)}"
  end

  defp random_in_range(min, max) do
    min + :rand.uniform() * (max - min)
  end

  defp random_int_in_range(min, max) do
    min + round(:rand.uniform() * (max - min))
  end

  defp clamp(value, min_val, max_val) do
    max(min_val, min(max_val, value))
  end
end
