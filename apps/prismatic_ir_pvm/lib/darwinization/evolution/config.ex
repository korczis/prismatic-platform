defmodule Darwinization.Evolution.Config do
  @moduledoc """
  Configuration struct for Evolution Pipeline.

  Provides configurable parameters for:
  - Selection strategies (elite, tournament, fitness proportionate)
  - Mutation parameters (types, rates, bounds)
  - Evaluation settings (modes, thresholds)
  - Promotion/demotion rules

  ## Configuration Options

  ### Selection Strategy

  - `:elite` - Select top N lineages by fitness (deterministic)
  - `:tournament` - Tournament selection with configurable size
  - `:fitness_proportionate` - Roulette wheel selection weighted by fitness

  ### Mutation Parameters

  - `mutation_types` - Which mutation types to apply
  - `mutation_rate` - Probability of applying each mutation
  - `max_mutations_per_variant` - Maximum mutations per variant

  ### Promotion/Demotion

  - `promotion_threshold` - Fitness score required for promotion (0.0-1.0)
  - `demotion_threshold` - Fitness score triggering demotion (0.0-1.0)
  - `min_samples_for_promotion` - Minimum samples before promotion eligible

  ## Examples

      # Default configuration
      config = Config.default()

      # Aggressive evolution
      config = %Config{
        selection_strategy: :tournament,
        tournament_size: 5,
        mutation_rate: 0.9,
        promotion_threshold: 0.8
      }

      # Conservative evolution
      config = %Config{
        selection_strategy: :elite,
        mutation_rate: 0.5,
        max_mutations_per_variant: 1,
        strict_lint: true
      }
  """

  @enforce_keys []
  defstruct [
    # Selection strategy
    selection_strategy: :elite,
    tournament_size: 3,

    # Mutation parameters
    mutation_types: [:parameter_tweak, :flow_tweak, :substitution],
    mutation_rate: 0.8,
    max_mutations_per_variant: 3,

    # Validation
    strict_lint: true,
    validate_variants: true,

    # Promotion/demotion rules
    promotion_threshold: 0.7,
    demotion_threshold: 0.3,
    min_samples_for_promotion: 50,
    elite_count: 3,

    # Evaluation
    evaluation_timeout_ms: 30_000,
    max_concurrent_evaluations: 5,

    # Logging
    log_to_blackboard: true,
    emit_telemetry: true
  ]

  @type selection_strategy :: :elite | :tournament | :fitness_proportionate
  @type mutation_type :: :parameter_tweak | :flow_tweak | :substitution

  @type t :: %__MODULE__{
    selection_strategy: selection_strategy(),
    tournament_size: pos_integer(),
    mutation_types: [mutation_type()],
    mutation_rate: float(),
    max_mutations_per_variant: pos_integer(),
    strict_lint: boolean(),
    validate_variants: boolean(),
    promotion_threshold: float(),
    demotion_threshold: float(),
    min_samples_for_promotion: pos_integer(),
    elite_count: pos_integer(),
    evaluation_timeout_ms: pos_integer(),
    max_concurrent_evaluations: pos_integer(),
    log_to_blackboard: boolean(),
    emit_telemetry: boolean()
  }

  @doc """
  Returns default configuration.

  ## Examples

      config = Config.default()
      config.selection_strategy
      # => :elite
  """
  @spec default() :: t()
  def default do
    %__MODULE__{}
  end

  @doc """
  Returns aggressive evolution configuration.

  Higher mutation rates, larger tournaments, faster promotion.

  ## Examples

      config = Config.aggressive()
      config.mutation_rate
      # => 0.95
  """
  @spec aggressive() :: t()
  def aggressive do
    %__MODULE__{
      selection_strategy: :tournament,
      tournament_size: 5,
      mutation_rate: 0.95,
      max_mutations_per_variant: 5,
      promotion_threshold: 0.65,
      demotion_threshold: 0.4,
      min_samples_for_promotion: 30,
      elite_count: 5
    }
  end

  @doc """
  Returns conservative evolution configuration.

  Lower mutation rates, strict validation, slower promotion.

  ## Examples

      config = Config.conservative()
      config.max_mutations_per_variant
      # => 1
  """
  @spec conservative() :: t()
  def conservative do
    %__MODULE__{
      selection_strategy: :elite,
      mutation_rate: 0.5,
      max_mutations_per_variant: 1,
      strict_lint: true,
      promotion_threshold: 0.8,
      demotion_threshold: 0.2,
      min_samples_for_promotion: 100,
      elite_count: 2
    }
  end

  @doc """
  Returns exploration-focused configuration.

  High diversity, many variants, wide mutation scope.

  ## Examples

      config = Config.exploration()
      config.mutation_types
      # => [:parameter_tweak, :flow_tweak, :substitution]
  """
  @spec exploration() :: t()
  def exploration do
    %__MODULE__{
      selection_strategy: :fitness_proportionate,
      mutation_types: [:parameter_tweak, :flow_tweak, :substitution],
      mutation_rate: 0.9,
      max_mutations_per_variant: 4,
      strict_lint: false,
      elite_count: 8
    }
  end

  @doc """
  Returns exploitation-focused configuration.

  Focus on best lineages, minimal mutations, strict validation.

  ## Examples

      config = Config.exploitation()
      config.selection_strategy
      # => :elite
  """
  @spec exploitation() :: t()
  def exploitation do
    %__MODULE__{
      selection_strategy: :elite,
      mutation_types: [:parameter_tweak],
      mutation_rate: 0.6,
      max_mutations_per_variant: 2,
      strict_lint: true,
      promotion_threshold: 0.75,
      elite_count: 2
    }
  end

  @doc """
  Validates configuration.

  ## Parameters

  - `config` - Configuration to validate

  ## Returns

  - `:ok` - Configuration is valid
  - `{:error, reason}` - Invalid configuration

  ## Examples

      :ok = Config.validate(%Config{})
      {:error, :invalid_mutation_rate} = Config.validate(%Config{mutation_rate: 1.5})
  """
  @spec validate(t()) :: :ok | {:error, term()}
  @doc """
  Executes validate.

    iex> Darwinization.Evolution.Config.validate(match_1)
    result

    iex> Darwinization.Evolution.Config.validate(match_2)
    result

    iex> Darwinization.Evolution.Config.validate(match_3)
    result
  """
  def validate(%__MODULE__{} = config) do
    with :ok <- validate_selection_strategy(config.selection_strategy),
         :ok <- validate_tournament_size(config.tournament_size),
         :ok <- validate_mutation_rate(config.mutation_rate),
         :ok <- validate_mutation_types(config.mutation_types),
         :ok <- validate_thresholds(config.promotion_threshold, config.demotion_threshold) do
      :ok
    end
  end

  @doc """
  Merges configuration with overrides.

  ## Parameters

  - `config` - Base configuration
  - `overrides` - Map or keyword list of overrides

  ## Returns

  - `merged_config` - Merged configuration

  ## Examples

      config = Config.merge(Config.default(), mutation_rate: 0.9)
      config.mutation_rate
      # => 0.9
  """
  @spec merge(t(), keyword() | map()) :: t()
  @doc """
  Executes merge.

    iex> Darwinization.Evolution.Config.merge(match_1, "id_1")
    result

    iex> Darwinization.Evolution.Config.merge(match_2, "id_2")
    result

    iex> Darwinization.Evolution.Config.merge(match_3, "id_3")
    result
  """
  def merge(%__MODULE__{} = config, overrides) when is_list(overrides) do
    struct(config, overrides)
  end

  def merge(%__MODULE__{} = config, overrides) when is_map(overrides) do
    struct(config, Map.to_list(overrides))
  end

  # Private validation functions

  defp validate_selection_strategy(strategy)
      when strategy in [:elite, :tournament, :fitness_proportionate], do: :ok
  defp validate_selection_strategy(_), do: {:error, :invalid_selection_strategy}

  defp validate_tournament_size(size) when is_integer(size) and size >= 2, do: :ok
  defp validate_tournament_size(_), do: {:error, :invalid_tournament_size}

  defp validate_mutation_rate(rate) when is_float(rate) and rate >= 0.0 and rate <= 1.0, do: :ok
  defp validate_mutation_rate(_), do: {:error, :invalid_mutation_rate}

  defp validate_mutation_types([]), do: {:error, :empty_mutation_types}
  defp validate_mutation_types(types) when is_list(types) do
    valid_types = [:parameter_tweak, :flow_tweak, :substitution]
    if Enum.all?(types, &(&1 in valid_types)) do
      :ok
    else
      {:error, :invalid_mutation_types}
    end
  end
  defp validate_mutation_types(_), do: {:error, :invalid_mutation_types}

  defp validate_thresholds(promotion, demotion)
      when is_float(promotion) and is_float(demotion)
      and promotion > demotion
      and promotion >= 0.0 and promotion <= 1.0
      and demotion >= 0.0 and demotion <= 1.0 do
    :ok
  end
  defp validate_thresholds(_, _), do: {:error, :invalid_thresholds}
end
