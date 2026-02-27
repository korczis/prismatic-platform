defmodule Prismatic.Traits.Engine do
  @moduledoc """
  Trait composition and computation engine.

  Handles trait operations including:
  - Trait set creation and initialization
  - Value adjustments with clamping
  - Composite trait calculation
  - Merge policies (max, min, weighted average)
  - Validation and constraints enforcement
  - Telemetry integration

  ## Usage

      # Create trait set from defaults
      trait_set = Engine.new()

      # Adjust trait value
      {:ok, trait_set} = Engine.adjust(trait_set, :empathy, +0.1, source: :observation)

      # Calculate composite traits
      composites = Engine.compose(trait_set)
      # => %{rapport: 0.72, problem_solving: 0.68, ...}

      # Merge two trait sets (e.g., from different observations)
      {:ok, merged} = Engine.merge(trait_set1, trait_set2, :weighted, weights: [0.6, 0.4])
  """

  require Logger

  alias Prismatic.Traits.Definitions

  @type trait_set :: %{atom() => %{value: float(), confidence: float(), metadata: map()}}
  @type merge_policy :: :max | :min | :weighted
  @type adjustment_source :: :user | :system | :observation | :inference | :learning

  # ============================================================================
  # Trait Set Operations
  # ============================================================================

  @doc """
  Creates a new trait set initialized with default values from registry.

  Returns a map of trait slugs to trait data including value, confidence, and metadata.
  """
  @spec new() :: trait_set()
  def new do
    Definitions.all_traits()
    |> Enum.into(%{}, fn {slug, opts} ->
      default = Keyword.get(opts, :default, 0.5)
      {slug, %{value: default, confidence: 1.0, metadata: %{source: :default}}}
    end)
  end

  @doc """
  Creates a trait set from specific values.

  ## Parameters

  - `values` - Map of trait slugs to values (0.0-1.0)
  - `opts` - Options
    - `:confidence` - Default confidence for all traits (default: 1.0)
    - `:source` - Source of trait values (default: :initialization)

  ## Examples

      Engine.from_values(%{empathy: 0.8, analytical_thinking: 0.7})
      Engine.from_values(%{empathy: 0.8}, confidence: 0.6, source: :inference)
  """
  @spec from_values(map(), keyword()) :: trait_set()
  def from_values(values, opts \\ []) do
    default_confidence = Keyword.get(opts, :confidence, 1.0)
    source = Keyword.get(opts, :source, :initialization)

    base_set = new()

    Enum.reduce(values, base_set, fn {slug, value}, acc ->
      if Map.has_key?(acc, slug) do
        constraints = get_trait_constraints(slug)
        clamped_value = clamp(value, constraints)

        Map.put(acc, slug, %{
          value: clamped_value,
          confidence: default_confidence,
          metadata: %{source: source}
        })
      else
        Logger.warning("Unknown trait: #{slug}, skipping")
        acc
      end
    end)
  end

  @doc """
  Gets the value of a specific trait from a trait set.

  Returns `{:ok, value}` if trait exists, `:not_found` otherwise.
  """
  @spec get(trait_set(), atom()) :: {:ok, float()} | :not_found
  def get(trait_set, slug) do
    case Map.fetch(trait_set, slug) do
      {:ok, %{value: value}} -> {:ok, value}
      :error -> :not_found
    end
  end

  @doc """
  Gets full trait data (value, confidence, metadata) from a trait set.
  """
  @spec get_full(trait_set(), atom()) :: {:ok, map()} | :not_found
  def get_full(trait_set, slug) do
    Map.fetch(trait_set, slug)
  end

  # ============================================================================
  # Value Adjustment
  # ============================================================================

  @doc """
  Adjusts a trait value by a delta, applying clamping and validation.

  ## Parameters

  - `trait_set` - Current trait set
  - `slug` - Trait slug to adjust
  - `delta` - Amount to adjust (positive or negative)
  - `opts` - Options
    - `:source` - Source of adjustment (required for telemetry)
    - `:confidence` - New confidence value (optional)
    - `:metadata` - Additional metadata (optional)

  ## Examples

      {:ok, updated} = Engine.adjust(trait_set, :empathy, +0.1, source: :observation)
      {:ok, updated} = Engine.adjust(trait_set, :stress, -0.2, source: :intervention, confidence: 0.8)
  """
  @spec adjust(trait_set(), atom(), float(), keyword()) :: {:ok, trait_set()} | {:error, term()}
  def adjust(trait_set, slug, delta, opts \\ []) do
    source = Keyword.get(opts, :source, :unknown)

    case Map.fetch(trait_set, slug) do
      {:ok, trait_data} ->
        constraints = get_trait_constraints(slug)
        old_value = trait_data.value
        new_value = clamp(old_value + delta, constraints)

        new_confidence = Keyword.get(opts, :confidence, trait_data.confidence)
        new_metadata = Map.merge(trait_data.metadata, Keyword.get(opts, :metadata, %{}))

        updated_trait = %{
          value: new_value,
          confidence: new_confidence,
          metadata: Map.put(new_metadata, :last_adjustment_source, source)
        }

        updated_set = Map.put(trait_set, slug, updated_trait)

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :traits, :update],
          %{delta: delta, old_value: old_value, new_value: new_value},
          %{name: slug, source: source, confidence: new_confidence}
        )

        {:ok, updated_set}

      :error ->
        {:error, {:unknown_trait, slug}}
    end
  end

  @doc """
  Sets a trait to a specific value (absolute, not delta).

  Similar to adjust/4 but sets absolute value instead of adjusting by delta.
  """
  @spec set(trait_set(), atom(), float(), keyword()) :: {:ok, trait_set()} | {:error, term()}
  def set(trait_set, slug, value, opts \\ []) do
    case get(trait_set, slug) do
      {:ok, current_value} ->
        delta = value - current_value
        adjust(trait_set, slug, delta, opts)

      :not_found ->
        {:error, {:unknown_trait, slug}}
    end
  end

  # ============================================================================
  # Composite Trait Calculation
  # ============================================================================

  @doc """
  Calculates all composite traits based on current trait set values.

  Returns a map of composite trait slugs to calculated values (0.0-1.0).

  ## Examples

      composites = Engine.compose(trait_set)
      # => %{
      #   rapport: 0.72,
      #   problem_solving: 0.68,
      #   execution_excellence: 0.75,
      #   ...
      # }
  """
  @spec compose(trait_set()) :: %{atom() => float()}
  def compose(trait_set) do
    Definitions.all_composites()
    |> Enum.into(%{}, fn {slug, opts} ->
      value = calculate_composite(trait_set, opts)
      {slug, value}
    end)
  end

  @doc """
  Calculates a single composite trait value.

  ## Parameters

  - `trait_set` - Current trait set
  - `composite_slug` - Slug of composite trait to calculate

  Returns `{:ok, value}` or `{:error, reason}`.
  """
  @spec compose_one(trait_set(), atom()) :: {:ok, float()} | {:error, term()}
  def compose_one(trait_set, composite_slug) do
    case Definitions.get_composite(composite_slug) do
      {^composite_slug, opts} ->
        value = calculate_composite(trait_set, opts)
        {:ok, value}

      nil ->
        {:error, {:unknown_composite, composite_slug}}
    end
  end

  # Private helper for calculating composite value
  defp calculate_composite(trait_set, opts) do
    weights = Keyword.get(opts, :weights, %{})

    # Calculate weighted sum
    weighted_sum =
      Enum.reduce(weights, 0.0, fn {trait_slug, weight}, acc ->
        trait_value =
          case get(trait_set, trait_slug) do
            {:ok, value} -> value
            :not_found -> 0.0
          end

        acc + weight * trait_value
      end)

    # Ensure result is in [0.0, 1.0] range
    clamp(weighted_sum, %{min: 0.0, max: 1.0})
  end

  # ============================================================================
  # Merging & Conflict Resolution
  # ============================================================================

  @doc """
  Merges two trait sets using a specified policy.

  ## Policies

  - `:max` - Take maximum value for each trait
  - `:min` - Take minimum value for each trait
  - `:weighted` - Weighted average (requires `:weights` option)

  ## Options

  - `:weights` - For weighted policy, list of weights [w1, w2] (must sum to 1.0)
  - `:confidence_strategy` - How to combine confidences (:max, :min, :weighted, :product)

  ## Examples

      # Take maximum values
      {:ok, merged} = Engine.merge(set1, set2, :max)

      # Weighted average (60% set1, 40% set2)
      {:ok, merged} = Engine.merge(set1, set2, :weighted, weights: [0.6, 0.4])
  """
  @spec merge(trait_set(), trait_set(), merge_policy(), keyword()) ::
          {:ok, trait_set()} | {:error, term()}
  def merge(set1, set2, policy, opts \\ [])

  @spec merge(term(), term(), term(), term()) :: term()
  def merge(set1, set2, :max, opts) do
    confidence_strategy = Keyword.get(opts, :confidence_strategy, :max)

    merged =
      Map.merge(set1, set2, fn _slug, data1, data2 ->
        %{
          value: max(data1.value, data2.value),
          confidence: merge_confidence(data1.confidence, data2.confidence, confidence_strategy),
          metadata: Map.merge(data1.metadata, data2.metadata)
        }
      end)

    {:ok, merged}
  end

  @spec merge(term(), term(), term(), term()) :: term()
  def merge(set1, set2, :min, opts) do
    confidence_strategy = Keyword.get(opts, :confidence_strategy, :min)

    merged =
      Map.merge(set1, set2, fn _slug, data1, data2 ->
        %{
          value: min(data1.value, data2.value),
          confidence: merge_confidence(data1.confidence, data2.confidence, confidence_strategy),
          metadata: Map.merge(data1.metadata, data2.metadata)
        }
      end)

    {:ok, merged}
  end

  @spec merge(term(), term(), term(), term()) :: term()
  def merge(set1, set2, :weighted, opts) do
    weights = Keyword.get(opts, :weights)
    confidence_strategy = Keyword.get(opts, :confidence_strategy, :weighted)

    case weights do
      [w1, w2] when is_number(w1) and is_number(w2) ->
        # Validate weights sum to 1.0 (within tolerance)
        if abs(w1 + w2 - 1.0) > 0.001 do
          {:error, {:invalid_weights, "Weights must sum to 1.0"}}
        else
          merged =
            Map.merge(set1, set2, fn _slug, data1, data2 ->
              %{
                value: w1 * data1.value + w2 * data2.value,
                confidence:
                  merge_confidence_weighted(
                    data1.confidence,
                    data2.confidence,
                    [w1, w2],
                    confidence_strategy
                  ),
                metadata: Map.merge(data1.metadata, data2.metadata)
              }
            end)

          {:ok, merged}
        end

      _ ->
        {:error, {:invalid_weights, "Weighted merge requires :weights option [w1, w2]"}}
    end
  end

  defp merge_confidence(c1, c2, :max), do: max(c1, c2)
  defp merge_confidence(c1, c2, :min), do: min(c1, c2)
  defp merge_confidence(c1, c2, :weighted), do: (c1 + c2) / 2.0
  defp merge_confidence(c1, c2, :product), do: c1 * c2

  defp merge_confidence_weighted(c1, c2, [w1, w2], :weighted), do: w1 * c1 + w2 * c2

  defp merge_confidence_weighted(c1, c2, _weights, strategy),
    do: merge_confidence(c1, c2, strategy)

  # ============================================================================
  # Validation & Constraints
  # ============================================================================

  @doc """
  Validates a trait set, checking all values are within constraints.

  Returns `:ok` if valid, `{:error, violations}` if invalid.
  """
  @spec validate(trait_set()) :: :ok | {:error, [term()]}
  def validate(trait_set) do
    violations =
      Enum.reduce(trait_set, [], fn {slug, data}, acc ->
        constraints = get_trait_constraints(slug)
        value = data.value

        cond do
          value < constraints.min ->
            [{:out_of_bounds, slug, value, :below_min} | acc]

          value > constraints.max ->
            [{:out_of_bounds, slug, value, :above_max} | acc]

          true ->
            acc
        end
      end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  @doc """
  Clamps a value to the specified constraints.

  Always returns a value within [min, max] range.
  """
  @spec clamp(float(), map()) :: float()
  def clamp(value, %{min: min, max: max})
      when is_number(value) and is_number(min) and is_number(max) do
    value
    |> max(min)
    |> min(max)
  end

  @spec clamp(term(), term()) :: term()
  def clamp(value, _constraints) when is_number(value), do: value

  # ============================================================================
  # Helpers
  # ============================================================================

  @doc """
  Gets trait constraints from registry definition.
  """
  @spec get_trait_constraints(atom()) :: map()
  def get_trait_constraints(slug) do
    case Definitions.get_trait(slug) do
      {^slug, opts} ->
        Keyword.get(opts, :constraints, %{min: 0.0, max: 1.0, step: 0.05})

      nil ->
        # Default constraints if trait not found
        %{min: 0.0, max: 1.0, step: 0.05}
    end
  end

  @doc """
  Lists all available trait slugs.
  """
  @spec list_traits() :: [atom()]
  def list_traits do
    Definitions.all_traits()
    |> Enum.map(fn {slug, _opts} -> slug end)
  end

  @doc """
  Lists all available composite trait slugs.
  """
  @spec list_composites() :: [atom()]
  def list_composites do
    Definitions.all_composites()
    |> Enum.map(fn {slug, _opts} -> slug end)
  end

  @doc """
  Counts total number of traits and composites.
  """
  @spec count() :: %{
          traits: non_neg_integer(),
          composites: non_neg_integer(),
          total: non_neg_integer()
        }
  @spec count() :: term()
  def count do
    trait_count = length(list_traits())
    composite_count = length(list_composites())

    %{
      traits: trait_count,
      composites: composite_count,
      total: trait_count + composite_count
    }
  end
end
