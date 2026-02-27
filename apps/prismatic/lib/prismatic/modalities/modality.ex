defmodule Prismatic.Modalities.AgentModality do
  @moduledoc """
  Modality struct representing a dynamic state variable.

  Modalities are time-variant properties that influence agent behavior, such as:
  - Cognitive states (focus, clarity, analytical_depth)
  - Emotional states (stress, confidence, mood)
  - Operational states (energy, workload, efficiency)

  ## Fields

  - `id` - Unique modality identifier (atom)
  - `value` - Current value (number, boolean, string, or vector)
  - `decay_rate` - Rate of natural decay per tick (positive or negative)
  - `min_value` - Minimum allowed value (for scalar modalities)
  - `max_value` - Maximum allowed value (for scalar modalities)
  - `layer` - Modality layer (:cognitive, :emotional, :operational)
  - `correlations` - List of correlated modality IDs
  - `last_updated` - Timestamp of last update

  ## Examples

      # Scalar modality with decay
      %Modality{
        id: :focus,
        value: 0.87,
        decay_rate: -0.01,
        min_value: 0.0,
        max_value: 1.0,
        layer: :cognitive,
        correlations: [:clarity, :analytical_depth]
      }

      # Boolean modality
      %Modality{
        id: :active,
        value: true,
        decay_rate: 0.0,
        layer: :operational
      }

      # Vector modality (spatial position)
      %Modality{
        id: :position,
        value: [0.5, 0.3, 0.8],
        decay_rate: 0.0,
        layer: :operational
      }

      # Enum modality (mood states)
      %Modality{
        id: :mood,
        value: :focused,
        decay_rate: 0.0,
        layer: :emotional,
        allowed_values: [:neutral, :focused, :excited, :stressed]
      }
  """

  @type modality_id :: atom()
  @type modality_value :: number() | boolean() | String.t() | [number()]
  @type modality_layer :: :cognitive | :emotional | :operational | :social

  @type t :: %__MODULE__{
          id: modality_id(),
          value: modality_value(),
          decay_rate: float(),
          min_value: number(),
          max_value: number(),
          layer: modality_layer(),
          correlations: [modality_id()],
          allowed_values: [any()] | nil,
          last_updated: DateTime.t()
        }

  @enforce_keys [:id, :value]
  defstruct [
    :id,
    :value,
    decay_rate: 0.0,
    min_value: 0.0,
    max_value: 1.0,
    layer: :cognitive,
    correlations: [],
    allowed_values: nil,
    last_updated: nil
  ]

  @doc """
  Creates a new modality with default values.
  """
  @spec new(modality_id(), modality_value(), keyword()) :: t()
  def new(id, value, opts \\ []) do
    %__MODULE__{
      id: id,
      value: value,
      decay_rate: Keyword.get(opts, :decay_rate, 0.0),
      min_value: Keyword.get(opts, :min_value, 0.0),
      max_value: Keyword.get(opts, :max_value, 1.0),
      layer: Keyword.get(opts, :layer, :cognitive),
      correlations: Keyword.get(opts, :correlations, []),
      allowed_values: Keyword.get(opts, :allowed_values),
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Updates the value of a modality.
  """
  @spec update_value(t(), modality_value()) :: t()
  def update_value(%__MODULE__{} = modality, new_value) do
    validated_value = validate_value(modality, new_value)

    %{
      modality
      | value: validated_value,
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Applies decay to a modality value.
  """
  @spec apply_decay(t()) :: t()
  def apply_decay(%__MODULE__{decay_rate: +0.0} = modality), do: modality

  def apply_decay(%__MODULE__{value: value, decay_rate: decay_rate} = modality)
      when is_number(value) do
    new_value = value + decay_rate
    clamped_value = clamp(new_value, modality.min_value, modality.max_value)

    %{
      modality
      | value: clamped_value,
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  def apply_decay(modality), do: modality

  @doc """
  Checks if a modality value is within valid range.
  """
  @spec valid?(t()) :: boolean()
  def valid?(%__MODULE__{value: value, min_value: min, max_value: max})
      when is_number(value) do
    value >= min and value <= max
  end

  def valid?(%__MODULE__{value: value, allowed_values: allowed})
      when is_list(allowed) do
    value in allowed
  end

  def valid?(_modality), do: true

  @doc """
  Converts modality to a map for serialization.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = modality) do
    %{
      id: modality.id,
      value: modality.value,
      decay_rate: modality.decay_rate,
      min_value: modality.min_value,
      max_value: modality.max_value,
      layer: modality.layer,
      correlations: modality.correlations,
      allowed_values: modality.allowed_values,
      last_updated: modality.last_updated
    }
  end

  @doc """
  Creates modality from a map.
  """
  @spec from_map(map()) :: t()
  def from_map(map) when is_map(map) do
    %__MODULE__{
      id: Map.get(map, :id) || Map.get(map, "id"),
      value: Map.get(map, :value) || Map.get(map, "value"),
      decay_rate: Map.get(map, :decay_rate) || Map.get(map, "decay_rate") || 0.0,
      min_value: Map.get(map, :min_value) || Map.get(map, "min_value") || 0.0,
      max_value: Map.get(map, :max_value) || Map.get(map, "max_value") || 1.0,
      layer: Map.get(map, :layer) || Map.get(map, "layer") || :cognitive,
      correlations: Map.get(map, :correlations) || Map.get(map, "correlations") || [],
      allowed_values: Map.get(map, :allowed_values) || Map.get(map, "allowed_values"),
      last_updated:
        Map.get(map, :last_updated) || Map.get(map, "last_updated") ||
          DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # Private Functions

  defp validate_value(%__MODULE__{allowed_values: allowed}, value)
       when is_list(allowed) do
    if value in allowed do
      value
    else
      raise ArgumentError,
            "Value #{inspect(value)} not in allowed values #{inspect(allowed)}"
    end
  end

  defp validate_value(%__MODULE__{min_value: min, max_value: max}, value)
       when is_number(value) do
    clamp(value, min, max)
  end

  defp validate_value(_modality, value), do: value

  defp clamp(value, min, max) when is_number(value) do
    value
    |> max(min)
    |> min(max)
  end
end
