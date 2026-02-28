defmodule PrismaticDd.Capital.EffectiveFrame do
  @moduledoc """
  Runtime view model merging an algorithmic Capital Frame with
  the latest signed human overrides.

  The Effective Frame is NEVER persisted — it is always derived
  at read time from the base frame + override log. This ensures
  the audit trail is always complete and the base frame remains
  immutable.

  Resolution rules:
  - For each overridable field, check if an override exists
  - If override exists, use the override value
  - If no override, use the base frame value
  - Track which fields are overridden for UI display
  """

  alias PrismaticDd.Capital.Frame
  alias PrismaticDd.Capital.Override

  @type t :: %__MODULE__{
          case_id: String.t(),
          inputs_hash: String.t(),
          generated_at: DateTime.t(),
          structural_fragility_score: non_neg_integer(),
          reputational_instability_score: non_neg_integer(),
          capital_exposure_summary: String.t(),
          conflict_vector_map: [map()],
          scenarios: [map()],
          red_flags: [map()],
          recommendation: Frame.recommendation(),
          insufficiency: boolean(),
          insufficiency_reasons: [String.t()],
          overrides: [Override.t()],
          overridden_fields: [Override.override_field()]
        }

  defstruct [
    :case_id,
    :inputs_hash,
    :generated_at,
    :structural_fragility_score,
    :reputational_instability_score,
    :capital_exposure_summary,
    :conflict_vector_map,
    :scenarios,
    :red_flags,
    :recommendation,
    :insufficiency,
    :insufficiency_reasons,
    overrides: [],
    overridden_fields: []
  ]

  @doc """
  Resolves an effective frame from a base frame and a list of overrides.

  For each override, the latest override per field wins (overrides
  are expected to be sorted by creation time, oldest first).
  """
  @spec resolve(Frame.t(), [Override.t()]) :: t()
  def resolve(%Frame{} = frame, overrides \\ []) when is_list(overrides) do
    # Build a map of field -> latest override
    latest_overrides =
      overrides
      |> Enum.group_by(& &1.field)
      |> Map.new(fn {field, field_overrides} -> {field, List.last(field_overrides)} end)

    overridden_fields = Map.keys(latest_overrides)

    %__MODULE__{
      case_id: frame.case_id,
      inputs_hash: frame.inputs_hash,
      generated_at: frame.generated_at,
      structural_fragility_score: resolve_field(frame, latest_overrides, :structural_fragility_score),
      reputational_instability_score: resolve_field(frame, latest_overrides, :reputational_instability_score),
      capital_exposure_summary: frame.capital_exposure_summary,
      conflict_vector_map: frame.conflict_vector_map,
      scenarios: resolve_field(frame, latest_overrides, :scenarios),
      red_flags: resolve_field(frame, latest_overrides, :red_flags),
      recommendation: resolve_field(frame, latest_overrides, :recommendation),
      insufficiency: frame.insufficiency,
      insufficiency_reasons: frame.insufficiency_reasons,
      overrides: overrides,
      overridden_fields: overridden_fields
    }
  end

  @doc """
  Checks if a specific field has been overridden.
  """
  @spec overridden?(t(), Override.override_field()) :: boolean()
  def overridden?(%__MODULE__{} = effective, field) do
    field in effective.overridden_fields
  end

  @doc """
  Returns the override for a specific field, or nil.
  """
  @spec override_for(t(), Override.override_field()) :: Override.t() | nil
  def override_for(%__MODULE__{} = effective, field) do
    effective.overrides
    |> Enum.filter(&(&1.field == field))
    |> List.last()
  end

  defp resolve_field(frame, latest_overrides, field) do
    case Map.get(latest_overrides, field) do
      nil -> Map.get(frame, field)
      override -> override.override_value
    end
  end
end
