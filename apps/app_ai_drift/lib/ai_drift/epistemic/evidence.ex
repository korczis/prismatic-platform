defmodule AppAiDrift.Epistemic.Evidence do
  @moduledoc """
  Ecto schema for epistemic evidence tracking.

  Stores deterministic evidence that drives epistemic state transitions,
  including metrics, thresholds, patterns, and rule violations.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @timestamps_opts [type: :utc_datetime_usec]

  @evidence_types ~w(metric threshold pattern anomaly rule constraint boundary)

  schema "ai_drift_epistemic_evidence" do
    field(:state_id, :string)
    field(:system_id, :string)
    field(:tenant_id, :string)

    # Evidence details
    field(:evidence_type, :string)
    field(:evidence_source, :string)
    field(:evidence_key, :string)
    field(:evidence_value, :map)

    # Deterministic reasoning
    field(:rule_triggered, :string)
    field(:threshold_value, :float)
    field(:actual_value, :float)
    field(:deviation, :float)

    # Evidence strength
    field(:weight, :float, default: 1.0)
    field(:confidence, :float)
    field(:contradicts, {:array, :string}, default: [])

    # Timing
    field(:observed_at, :utc_datetime_usec)
    field(:valid_until, :utc_datetime_usec)

    timestamps()
  end

  @required_fields ~w(state_id system_id tenant_id evidence_type evidence_source
                      evidence_key evidence_value confidence observed_at)a

  @optional_fields ~w(rule_triggered threshold_value actual_value deviation
                      weight contradicts valid_until)a

  @doc """
  Creates a changeset for epistemic evidence.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(evidence, attrs) do
    evidence
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:evidence_type, @evidence_types)
    |> validate_number(:weight, greater_than: 0.0)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_threshold_evidence()
    |> calculate_deviation()
  end

  defp validate_threshold_evidence(changeset) do
    evidence_type = get_field(changeset, :evidence_type)
    threshold_value = get_field(changeset, :threshold_value)
    actual_value = get_field(changeset, :actual_value)

    if evidence_type == "threshold" and (is_nil(threshold_value) or is_nil(actual_value)) do
      changeset
      |> add_error(:threshold_value, "must be present for threshold evidence")
      |> add_error(:actual_value, "must be present for threshold evidence")
    else
      changeset
    end
  end

  defp calculate_deviation(changeset) do
    threshold_value = get_field(changeset, :threshold_value)
    actual_value = get_field(changeset, :actual_value)

    if threshold_value && actual_value && threshold_value != 0 do
      deviation = abs((actual_value - threshold_value) / threshold_value)
      put_change(changeset, :deviation, deviation)
    else
      changeset
    end
  end

  @doc """
  Determines if evidence is still valid based on its expiration time.

  DETERMINISM: Requires explicit `current_time` for deterministic replay.
  Without `current_time`, assumes evidence is valid (fail-open for replay).
  """
  @spec valid?(t(), DateTime.t() | nil) :: boolean()
  def valid?(%__MODULE__{valid_until: nil}, _current_time), do: true
  def valid?(%__MODULE__{valid_until: _valid_until}, nil), do: true

  def valid?(%__MODULE__{valid_until: valid_until}, current_time) do
    DateTime.compare(valid_until, current_time) == :gt
  end

  @doc """
  Calculates the effective weight of evidence considering confidence and validity.

  DETERMINISM: Pass explicit `current_time` for deterministic replay.
  """
  @spec effective_weight(t(), DateTime.t() | nil) :: float()
  def effective_weight(%__MODULE__{} = evidence, current_time \\ nil) do
    if valid?(evidence, current_time) do
      evidence.weight * evidence.confidence
    else
      0.0
    end
  end

  @doc """
  Determines if this evidence contradicts another piece of evidence.
  """
  @spec contradicts?(t(), t()) :: boolean()
  def contradicts?(%__MODULE__{} = e1, %__MODULE__{} = e2) do
    # Same key but different conclusions
    e1.evidence_key == e2.evidence_key and
      e1.evidence_type == e2.evidence_type and
      contradicting_values?(e1, e2)
  end

  defp contradicting_values?(e1, e2) do
    case e1.evidence_type do
      "threshold" ->
        # One says above threshold, other says below
        e1.actual_value > e1.threshold_value != e2.actual_value > e2.threshold_value

      "pattern" ->
        # Different patterns detected
        e1.evidence_value["pattern"] != e2.evidence_value["pattern"]

      "rule" ->
        # Different rules triggered
        e1.rule_triggered != e2.rule_triggered

      _ ->
        # For other types, check if evidence values differ significantly
        e1.evidence_value != e2.evidence_value
    end
  end

  @doc """
  Aggregates multiple pieces of evidence into a summary.

  DETERMINISM: Pass explicit `current_time` for deterministic replay.
  """
  @spec aggregate([t()], DateTime.t() | nil) :: map()
  def aggregate(evidence_list, current_time \\ nil) when is_list(evidence_list) do
    valid_evidence = Enum.filter(evidence_list, &valid?(&1, current_time))

    total_weight =
      valid_evidence
      |> Enum.map(&effective_weight(&1, current_time))
      |> Enum.sum()

    weighted_confidence =
      if total_weight > 0 do
        valid_evidence
        |> Enum.map(fn e -> e.confidence * effective_weight(e, current_time) end)
        |> Enum.sum()
        |> Kernel./(total_weight)
      else
        0.0
      end

    %{
      count: length(valid_evidence),
      total_weight: total_weight,
      average_confidence: weighted_confidence,
      evidence_types: valid_evidence |> Enum.map(& &1.evidence_type) |> Enum.uniq(),
      contradiction_count: count_contradictions(valid_evidence)
    }
  end

  defp count_contradictions(evidence_list) do
    evidence_list
    |> Enum.flat_map(& &1.contradicts)
    |> Enum.uniq()
    |> length()
  end
end
