defmodule Prismatic.LLM.RouterV2.Mutation do
  @moduledoc """
  Adaptive mutation strategies for RouterV2 parameter optimization.

  ## Mutation Strategies

  1. **Gaussian Mutation** - Small random perturbations around current value
     - Best for fine-tuning when near optimal region
     - Uses configurable sigma (standard deviation as fraction of range)

  2. **Boundary Mutation** - Push values toward parameter boundaries
     - Useful for exploring extreme but valid configurations
     - Lower mutation rate to prevent excessive exploration

  3. **Uniform Mutation** - Random value within bounds
     - Maximum exploration capability
     - Useful early in evolution or when stuck in local optima

  4. **Adaptive Mutation** - Strategy and rate adapt based on fitness history
     - High fitness progress -> Lower rate (exploitation)
     - Low fitness progress -> Higher rate (exploration)
     - Stagnation -> Switch to boundary mutation

  ## Usage

      # Basic mutation with default strategy
      mutated = Mutation.mutate(genome)

      # Specific strategy
      mutated = Mutation.mutate(genome, :gaussian, sigma: 0.1)

      # Adaptive mutation with fitness history
      mutated = Mutation.mutate(genome, :adaptive, fitness_history: [0.7, 0.72, 0.74])

      # Domain-aware mutation
      mutated = Mutation.mutate_domain(genome, :hysteresis)
  """

  alias Prismatic.LLM.RouterV2.Genome

  @type mutation_strategy :: :gaussian | :boundary | :uniform | :adaptive

  @doc """
  Apply mutation to genome with specified strategy.

  ## Parameters
  - `genome` - Genome to mutate
  - `strategy` - Mutation strategy (default: `:adaptive`)
  - `opts` - Strategy-specific options

  ## Options
  - `:sigma` - Standard deviation for Gaussian mutation (default: 0.1)
  - `:fitness_history` - List of recent fitness values for adaptive mutation
  - `:rate_modifier` - Multiplier for mutation rates (default: 1.0)

  ## Returns
  - Mutated genome (new struct, original unchanged)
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

  Each gene's value is perturbed by a random amount drawn from a normal
  distribution with mean 0 and standard deviation `sigma * range`.

  Best for fine-tuning when near optimal region.

  ## Options
  - `:sigma` - Standard deviation as fraction of parameter range (default: 0.1)
  """
  @spec gaussian_mutation(Genome.t(), keyword()) :: Genome.t()
  def gaussian_mutation(%Genome{genes: genes} = genome, opts) do
    sigma = Keyword.get(opts, :sigma, 0.1)
    rate_modifier = Keyword.get(opts, :rate_modifier, 1.0)

    mutated_genes =
      genes
      |> Enum.map(fn {name, gene} ->
        effective_rate = min(1.0, gene.mutation_rate * rate_modifier)

        if :rand.uniform() < effective_rate do
          {name, apply_gaussian(gene, sigma)}
        else
          {name, gene}
        end
      end)
      |> Enum.into(%{})

    genome
    |> Map.put(:genes, mutated_genes)
    |> Genome.repair_constraints()
  end

  @doc """
  Boundary mutation: Push values toward boundaries.

  Randomly selects either minimum or maximum bound as the new value.
  Useful for exploring extreme but valid configurations.

  Uses half the normal mutation rate to prevent excessive exploration.
  """
  @spec boundary_mutation(Genome.t(), keyword()) :: Genome.t()
  def boundary_mutation(%Genome{genes: genes} = genome, opts) do
    rate_modifier = Keyword.get(opts, :rate_modifier, 0.5)

    mutated_genes =
      genes
      |> Enum.map(fn {name, gene} ->
        effective_rate = min(1.0, gene.mutation_rate * rate_modifier)

        if :rand.uniform() < effective_rate do
          {name, apply_boundary(gene)}
        else
          {name, gene}
        end
      end)
      |> Enum.into(%{})

    genome
    |> Map.put(:genes, mutated_genes)
    |> Genome.repair_constraints()
  end

  @doc """
  Uniform mutation: Random value within bounds.

  Generates a completely random value within the parameter's valid range.
  Maximum exploration, useful early in evolution.
  """
  @spec uniform_mutation(Genome.t(), keyword()) :: Genome.t()
  def uniform_mutation(%Genome{genes: genes} = genome, opts) do
    rate_modifier = Keyword.get(opts, :rate_modifier, 1.0)

    mutated_genes =
      genes
      |> Enum.map(fn {name, gene} ->
        effective_rate = min(1.0, gene.mutation_rate * rate_modifier)

        if :rand.uniform() < effective_rate do
          {name, apply_uniform(gene)}
        else
          {name, gene}
        end
      end)
      |> Enum.into(%{})

    genome
    |> Map.put(:genes, mutated_genes)
    |> Genome.repair_constraints()
  end

  @doc """
  Adaptive mutation: Strategy and rate adapt based on fitness history.

  Analyzes fitness progress to select optimal mutation strategy:
  - Good progress (fitness increasing) -> Gaussian with reduced rate
  - Poor progress (fitness decreasing) -> Uniform with increased rate
  - Stagnation (low variance) -> Boundary with high rate

  ## Options
  - `:fitness_history` - List of recent fitness values (newest first)
  """
  @spec adaptive_mutation(Genome.t(), keyword()) :: Genome.t()
  def adaptive_mutation(%Genome{} = genome, opts) do
    fitness_history = Keyword.get(opts, :fitness_history, [])

    {strategy, rate_modifier} = determine_adaptive_strategy(fitness_history)

    # Adjust mutation rates based on determined modifier
    adjusted_genome = adjust_mutation_rates(genome, rate_modifier)

    # Apply selected strategy
    case strategy do
      :gaussian -> gaussian_mutation(adjusted_genome, opts)
      :boundary -> boundary_mutation(adjusted_genome, Keyword.put(opts, :rate_modifier, 1.0))
      :uniform -> uniform_mutation(adjusted_genome, opts)
    end
  end

  @doc """
  Mutate genes within a specific domain only.

  Useful for targeted mutations that preserve other domains.

  ## Domains
  - `:hysteresis` - Threshold, cooldown, sticky lease
  - `:backoff` - Max backoff, multiplier
  - `:circuit_breaker` - Threshold, reset timeout
  - `:evolution` - Meta-parameters
  """
  @spec mutate_domain(Genome.t(), atom(), keyword()) :: Genome.t()
  def mutate_domain(%Genome{genes: genes} = genome, domain, opts \\ []) do
    strategy = Keyword.get(opts, :strategy, :gaussian)
    sigma = Keyword.get(opts, :sigma, 0.1)

    mutated_genes =
      genes
      |> Enum.map(fn {name, gene} ->
        if gene.domain == domain and :rand.uniform() < gene.mutation_rate do
          case strategy do
            :gaussian -> {name, apply_gaussian(gene, sigma)}
            :boundary -> {name, apply_boundary(gene)}
            :uniform -> {name, apply_uniform(gene)}
          end
        else
          {name, gene}
        end
      end)
      |> Enum.into(%{})

    genome
    |> Map.put(:genes, mutated_genes)
    |> Genome.repair_constraints()
  end

  @doc """
  Apply a specific mutation to a single gene.

  Returns the mutated gene (not the whole genome).
  """
  @spec mutate_gene(Genome.gene(), mutation_strategy(), keyword()) :: Genome.gene()
  def mutate_gene(gene, strategy \\ :gaussian, opts \\ []) do
    case strategy do
      :gaussian -> apply_gaussian(gene, Keyword.get(opts, :sigma, 0.1))
      :boundary -> apply_boundary(gene)
      :uniform -> apply_uniform(gene)
    end
  end

  # Private mutation implementations

  @spec apply_gaussian(Genome.gene(), float()) :: Genome.gene()
  defp apply_gaussian(%{value: value, bounds: {min_val, max_val}, type: type} = gene, sigma) do
    range = max_val - min_val

    # Generate perturbation from normal distribution
    perturbation = :rand.normal() * sigma * range

    new_value =
      (value + perturbation)
      |> max(min_val)
      |> min(max_val)
      |> cast_to_type(type)

    %{gene | value: new_value}
  end

  @spec apply_boundary(Genome.gene()) :: Genome.gene()
  defp apply_boundary(%{bounds: {min_val, max_val}, type: type} = gene) do
    # Randomly select min or max boundary
    new_value = if :rand.uniform() < 0.5, do: min_val, else: max_val
    %{gene | value: cast_to_type(new_value, type)}
  end

  @spec apply_uniform(Genome.gene()) :: Genome.gene()
  defp apply_uniform(%{bounds: {min_val, max_val}, type: type} = gene) do
    # Random value uniformly distributed within bounds
    new_value = min_val + :rand.uniform() * (max_val - min_val)
    %{gene | value: cast_to_type(new_value, type)}
  end

  @spec cast_to_type(number(), atom()) :: number()
  defp cast_to_type(value, :integer), do: round(value)
  defp cast_to_type(value, :float), do: value * 1.0
  defp cast_to_type(value, _), do: value

  @spec determine_adaptive_strategy([float()]) :: {atom(), float()}
  defp determine_adaptive_strategy(fitness_history) do
    if Enum.count(fitness_history) < 5 do
      # Early evolution: maximum exploration
      {:uniform, 1.5}
    else
      do_determine_adaptive_strategy(fitness_history)
    end
  end

  defp do_determine_adaptive_strategy(fitness_history) do
    recent = Enum.take(fitness_history, 10)
    recent_count = Enum.count(recent)

    # Calculate fitness progress (improvement rate)
    progress =
      recent
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [newer, older] -> newer - older end)
      |> Enum.sum()
      |> Kernel./(recent_count - 1)

    # Calculate variance (stagnation detection)
    avg = Enum.sum(recent) / recent_count

    variance =
      recent
      |> Enum.map(fn f -> (f - avg) * (f - avg) end)
      |> Enum.sum()
      |> Kernel./(recent_count)

    cond do
      # Stagnation detected (very low variance)
      variance < 0.001 ->
        {:boundary, 2.0}

      # Good progress (fitness increasing)
      progress > 0.01 ->
        {:gaussian, 0.5}

      # Regression (fitness decreasing)
      progress < -0.01 ->
        {:uniform, 1.5}

      # Moderate progress
      true ->
        {:gaussian, 1.0}
    end
  end

  @spec adjust_mutation_rates(Genome.t(), float()) :: Genome.t()
  defp adjust_mutation_rates(%Genome{genes: genes} = genome, modifier) do
    adjusted_genes =
      genes
      |> Enum.map(fn {name, gene} ->
        # Clamp adjusted rate between 0.01 and 0.5
        new_rate = gene.mutation_rate * modifier
        clamped_rate = max(0.01, min(0.5, new_rate))
        {name, %{gene | mutation_rate: clamped_rate}}
      end)
      |> Enum.into(%{})

    %{genome | genes: adjusted_genes}
  end
end
