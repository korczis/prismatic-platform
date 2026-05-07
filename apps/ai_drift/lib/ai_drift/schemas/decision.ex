defmodule AiDrift.Schemas.Decision do
  @moduledoc """
  Ecto schema for AI drift detection decisions with full forensic context.

  Persists every drift detection decision with complete 5-layer pipeline
  context for auditing, debugging, and performance analysis.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias AiDrift.Schemas.Policy

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime, updated_at: false]

  @type t :: %__MODULE__{
    id: binary(),
    policy_id: binary(),
    request_id: String.t(),
    detected: boolean(),
    probability: float(),
    threshold: float(),
    policy_version: String.t(),
    ensemble_scores: map(),
    calibration_data: map(),
    uncertainty_data: map(),
    monitoring_data: map(),
    artifact_data: map(),
    gates_passed: boolean() | nil,
    reference_sample_size: integer(),
    observed_sample_size: integer(),
    execution_time_ms: integer() | nil,
    environment: String.t(),
    model_name: String.t() | nil,
    model_version: String.t() | nil,
    drift_type: String.t() | nil,
    confidence_score: float() | nil,
    inserted_at: DateTime.t(),
    # Associations
    policy: Policy.t()
  }

  schema "ai_drift_decisions" do
    field :request_id, :string
    field :detected, :boolean
    field :probability, :float
    field :threshold, :float
    field :policy_version, :string
    field :ensemble_scores, :map, default: %{}
    field :calibration_data, :map, default: %{}
    field :uncertainty_data, :map, default: %{}
    field :monitoring_data, :map, default: %{}
    field :artifact_data, :map, default: %{}
    field :gates_passed, :boolean
    field :reference_sample_size, :integer
    field :observed_sample_size, :integer
    field :execution_time_ms, :integer
    field :environment, :string
    field :model_name, :string
    field :model_version, :string
    field :drift_type, Ecto.Enum, values: [:distribution_shift, :concept_drift, :data_quality]
    field :confidence_score, :float

    # Associations
    belongs_to :policy, Policy

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @required_fields [
    :policy_id,
    :request_id,
    :detected,
    :probability,
    :threshold,
    :policy_version,
    :reference_sample_size,
    :observed_sample_size,
    :environment
  ]
  @optional_fields [
    :ensemble_scores,
    :calibration_data,
    :uncertainty_data,
    :monitoring_data,
    :artifact_data,
    :gates_passed,
    :execution_time_ms,
    :model_name,
    :model_version,
    :drift_type,
    :confidence_score
  ]

  @doc """
  Creates a changeset for decision creation.

  Decisions are immutable once created - no updates allowed.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(decision, attrs) do
    decision
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:request_id, min: 1, max: 255)
    |> validate_format(:request_id, ~r/^[a-zA-Z0-9_-]+$/, message: "must contain only alphanumeric characters, hyphens, and underscores")
    |> validate_number(:probability, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_number(:threshold, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_number(:reference_sample_size, greater_than: 0)
    |> validate_number(:observed_sample_size, greater_than: 0)
    |> validate_number(:execution_time_ms, greater_than_or_equal_to: 0)
    |> validate_number(:confidence_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_inclusion(:environment, ["development", "staging", "production"])
    |> validate_detection_consistency()
    |> foreign_key_constraint(:policy_id)
    |> unique_constraint([:request_id], name: :ai_drift_decisions_request_id_idx)
  end

  @doc """
  Creates a decision from AiDrift.Decision struct.
  """
  @spec from_decision_struct(AiDrift.Decision.t(), map()) :: Ecto.Changeset.t()
  def from_decision_struct(%AiDrift.Decision{} = decision, attrs) do
    decision_attrs = %{
      detected: decision.detected,
      probability: decision.probability,
      threshold: decision.threshold,
      policy_version: decision.policy_version,
      ensemble_scores: extract_ensemble_data(decision.ensemble),
      calibration_data: extract_calibration_data(decision.calibration),
      uncertainty_data: extract_uncertainty_data(decision.uncertainty),
      monitoring_data: extract_monitoring_data(decision.monitoring),
      artifact_data: extract_artifact_data(decision.artifact),
      gates_passed: decision.gates_passed
    }

    merged_attrs = Map.merge(decision_attrs, attrs)
    %__MODULE__{}
    |> changeset(merged_attrs)
  end

  @doc """
  Converts database decision to AiDrift.Decision struct.
  """
  @spec to_decision_struct(t()) :: {:ok, AiDrift.Decision.t()} | {:error, String.t()}
  def to_decision_struct(%__MODULE__{} = decision) do
    attrs = %{
      probability: decision.probability,
      threshold: decision.threshold,
      policy_version: decision.policy_version,
      ensemble: restore_ensemble_data(decision.ensemble_scores),
      calibration: restore_calibration_data(decision.calibration_data),
      uncertainty: restore_uncertainty_data(decision.uncertainty_data),
      monitoring: restore_monitoring_data(decision.monitoring_data),
      artifact: restore_artifact_data(decision.artifact_data),
      gates_passed: decision.gates_passed
    }

    AiDrift.Decision.from_pipeline(attrs)
  end

  @doc """
  Gets decision summary for monitoring dashboard.
  """
  @spec summary(t()) :: map()
  def summary(%__MODULE__{} = decision) do
    %{
      id: decision.id,
      detected: decision.detected,
      probability: decision.probability,
      threshold: decision.threshold,
      environment: decision.environment,
      model_name: decision.model_name,
      drift_type: decision.drift_type,
      confidence_score: decision.confidence_score,
      execution_time_ms: decision.execution_time_ms,
      gates_passed: decision.gates_passed,
      timestamp: decision.inserted_at,
      margin: decision.probability - decision.threshold
    }
  end

  @doc """
  Calculates drift detection statistics for a collection of decisions.
  """
  @spec statistics([t()]) :: map()
  def statistics(decisions) when is_list(decisions) do
    total = length(decisions)
    detected = Enum.count(decisions, & &1.detected)
    false_positives = Enum.count(decisions, fn d -> d.detected && (d.confidence_score || 1.0) < 0.6 end)
    avg_probability = decisions |> Enum.map(& &1.probability) |> Enum.sum() |> Kernel./(max(total, 1))
    avg_execution_time = decisions |> Enum.map(&(&1.execution_time_ms || 0)) |> Enum.sum() |> Kernel./(max(total, 1))

    %{
      total_decisions: total,
      drift_detected: detected,
      drift_rate: if(total > 0, do: detected / total, else: 0.0),
      false_positive_rate: if(total > 0, do: false_positives / total, else: 0.0),
      average_probability: avg_probability,
      average_execution_time_ms: round(avg_execution_time),
      gates_passed_rate: calculate_gates_passed_rate(decisions)
    }
  end

  # Private helper functions

  defp validate_detection_consistency(changeset) do
    detected = get_field(changeset, :detected)
    probability = get_field(changeset, :probability)
    threshold = get_field(changeset, :threshold)

    if detected != nil && probability != nil && threshold != nil do
      expected_detected = probability >= threshold
      if detected == expected_detected do
        changeset
      else
        add_error(changeset, :detected, "must be consistent with probability >= threshold")
      end
    else
      changeset
    end
  end

  defp extract_ensemble_data(nil), do: %{}
  defp extract_ensemble_data(ensemble) do
    %{
      scores: ensemble.scores || [],
      aggregate_magnitude: ensemble.aggregate_magnitude
    }
  end

  defp extract_calibration_data(nil), do: %{}
  defp extract_calibration_data(calibration) do
    %{
      method: calibration.method,
      raw_confidence: calibration.raw_confidence
    }
  end

  defp extract_uncertainty_data(nil), do: %{}
  defp extract_uncertainty_data(uncertainty) do
    %{
      variance: uncertainty.variance,
      ci_lower: uncertainty.ci_lower,
      ci_upper: uncertainty.ci_upper,
      stability: uncertainty.stability,
      margin: uncertainty.margin
    }
  end

  defp extract_monitoring_data(nil), do: %{}
  defp extract_monitoring_data(monitoring) do
    %{
      calibration_psi: monitoring.calibration_psi,
      recalibration_needed: monitoring.recalibration_needed
    }
  end

  defp extract_artifact_data(nil), do: %{}
  defp extract_artifact_data(artifact) do
    %{
      commit_sha: artifact.commit_sha,
      config_hash: artifact.config_hash,
      policy_version: artifact.policy_version,
      timestamp: artifact.timestamp
    }
  end

  defp restore_ensemble_data(data) when is_map(data) and map_size(data) > 0 do
    %{
      scores: Map.get(data, "scores", []),
      aggregate_magnitude: Map.get(data, "aggregate_magnitude", 0.0)
    }
  end
  defp restore_ensemble_data(_), do: nil

  defp restore_calibration_data(data) when is_map(data) and map_size(data) > 0 do
    %{
      method: String.to_existing_atom(Map.get(data, "method", "platt")),
      raw_confidence: Map.get(data, "raw_confidence", 0.0)
    }
  end
  defp restore_calibration_data(_), do: nil

  defp restore_uncertainty_data(data) when is_map(data) and map_size(data) > 0 do
    %{
      variance: Map.get(data, "variance", 0.0),
      ci_lower: Map.get(data, "ci_lower", 0.0),
      ci_upper: Map.get(data, "ci_upper", 1.0),
      stability: Map.get(data, "stability", 1.0),
      margin: Map.get(data, "margin", 0.0)
    }
  end
  defp restore_uncertainty_data(_), do: nil

  defp restore_monitoring_data(data) when is_map(data) and map_size(data) > 0 do
    %{
      calibration_psi: Map.get(data, "calibration_psi", 0.0),
      recalibration_needed: Map.get(data, "recalibration_needed", false)
    }
  end
  defp restore_monitoring_data(_), do: nil

  defp restore_artifact_data(data) when is_map(data) and map_size(data) > 0 do
    %{
      commit_sha: Map.get(data, "commit_sha"),
      config_hash: Map.get(data, "config_hash"),
      policy_version: Map.get(data, "policy_version"),
      timestamp: Map.get(data, "timestamp")
    }
  end
  defp restore_artifact_data(_), do: nil

  defp calculate_gates_passed_rate(decisions) do
    passed = Enum.count(decisions, &(&1.gates_passed == true))
    total = Enum.count(decisions, &(&1.gates_passed != nil))
    if total > 0, do: passed / total, else: 0.0
  end
end
