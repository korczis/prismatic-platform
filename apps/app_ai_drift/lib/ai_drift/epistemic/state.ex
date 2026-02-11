defmodule AppAiDrift.Epistemic.State do
  @moduledoc """
  Ecto schema for epistemic state transitions.

  Represents a complete snapshot of the epistemic state at a point in time,
  including confidence levels, uncertainty measures, and state vectors.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @timestamps_opts [type: :utc_datetime_usec]

  @state_types ~w(nominal degraded bifurcating recovering critical stable)

  schema "ai_drift_epistemic_states" do
    field(:system_id, :string)
    field(:tenant_id, :string)
    field(:state_id, :string)
    field(:previous_state_id, :string)
    field(:state_type, :string)

    # Core epistemic values
    field(:confidence, :float)
    field(:uncertainty, :float)
    field(:entropy, :float)
    field(:coherence, :float)

    # State vector
    field(:state_vector, {:array, :float})
    field(:state_dimensions, :integer)

    # Evidence tracking
    field(:evidence_count, :integer)
    field(:contradiction_count, :integer, default: 0)
    field(:signal_strength, :float)

    # Canonical time buckets
    field(:bucket_start, :utc_datetime_usec)
    field(:bucket_size_sec, :integer)
    field(:engine_version, :string)
    field(:ruleset_hash, :string)

    # Legacy timing fields
    field(:observed_at, :utc_datetime_usec)
    field(:last_event_at, :utc_datetime_usec)
    field(:transition_duration_ms, :integer)

    # Metadata
    field(:metadata, :map, default: %{})
    field(:feature_snapshot, :map)

    timestamps()
  end

  @required_fields ~w(system_id tenant_id state_id state_type confidence
                      uncertainty entropy coherence state_vector state_dimensions
                      evidence_count signal_strength observed_at)a

  @optional_fields ~w(previous_state_id contradiction_count transition_duration_ms
                      metadata feature_snapshot)a

  @doc """
  Creates a changeset for an epistemic state.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(state, attrs) do
    state
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:state_type, @state_types)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:uncertainty, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:entropy, greater_than_or_equal_to: 0.0)
    |> validate_number(:coherence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:signal_strength,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> validate_number(:evidence_count, greater_than: 0)
    |> validate_number(:contradiction_count, greater_than_or_equal_to: 0)
    |> validate_state_vector()
  end

  defp validate_state_vector(changeset) do
    changeset
    |> validate_change(:state_vector, fn :state_vector, vector ->
      dimensions = get_field(changeset, :state_dimensions)

      cond do
        not is_list(vector) ->
          [state_vector: "must be a list of floats"]

        dimensions && length(vector) != dimensions ->
          [state_vector: "must have exactly #{dimensions} dimensions"]

        not Enum.all?(vector, &is_float/1) ->
          [state_vector: "must contain only float values"]

        true ->
          []
      end
    end)
  end

  @doc """
  Calculates the epistemic distance between two states.
  Uses Euclidean distance on the state vectors.
  """
  @spec distance(t(), t()) :: float()
  def distance(%__MODULE__{state_vector: v1}, %__MODULE__{state_vector: v2}) do
    v1
    |> Enum.zip(v2)
    |> Enum.map(fn {a, b} -> (a - b) * (a - b) end)
    |> Enum.sum()
    |> :math.sqrt()
  end

  @doc """
  Determines if a state represents a critical condition requiring intervention.
  """
  @spec critical?(t()) :: boolean()
  def critical?(%__MODULE__{} = state) do
    state.state_type in ~w(critical bifurcating) or
      state.confidence < 0.3 or
      state.uncertainty > 0.8 or
      state.coherence < 0.2 or
      state.contradiction_count > state.evidence_count * 0.5
  end

  @doc """
  Calculates a stability score for the epistemic state.
  """
  @spec stability_score(t()) :: float()
  def stability_score(%__MODULE__{} = state) do
    weights = %{
      confidence: 0.3,
      # Negative weight (higher uncertainty = lower stability)
      uncertainty: -0.25,
      coherence: 0.25,
      signal_strength: 0.2
    }

    base_score =
      weights.confidence * state.confidence +
        weights.uncertainty * (1.0 - state.uncertainty) +
        weights.coherence * state.coherence +
        weights.signal_strength * state.signal_strength

    # Penalty for contradictions
    contradiction_penalty =
      if state.evidence_count > 0 do
        1.0 - state.contradiction_count / state.evidence_count
      else
        1.0
      end

    base_score * contradiction_penalty
  end
end
