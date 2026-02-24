defmodule AiDrift.Schemas.Calibration do
  @moduledoc """
  Ecto schema for AI drift calibration parameters and validation metrics.

  Stores trained calibration models with their parameters, validation metrics,
  and lifecycle management for the calibration layer (Layer 2) of the pipeline.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias AiDrift.Schemas.Policy

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime]

  @type t :: %__MODULE__{
    id: binary(),
    policy_id: binary(),
    method: atom(),
    parameters: map(),
    training_data_size: integer(),
    validation_metrics: map(),
    is_active: boolean(),
    trained_at: DateTime.t(),
    expires_at: DateTime.t() | nil,
    training_duration_ms: integer() | nil,
    environment: String.t(),
    model_version: String.t() | nil,
    feature_importance: map(),
    calibration_curve_data: map(),
    inserted_at: DateTime.t(),
    updated_at: DateTime.t(),
    # Associations
    policy: Policy.t()
  }

  schema "ai_drift_calibrations" do
    field :method, Ecto.Enum, values: [:platt, :isotonic]
    field :parameters, :map, default: %{}
    field :training_data_size, :integer
    field :validation_metrics, :map, default: %{}
    field :is_active, :boolean, default: false
    field :trained_at, :utc_datetime
    field :expires_at, :utc_datetime
    field :training_duration_ms, :integer
    field :environment, :string
    field :model_version, :string
    field :feature_importance, :map, default: %{}
    field :calibration_curve_data, :map, default: %{}

    # Associations
    belongs_to :policy, Policy

    timestamps(type: :utc_datetime)
  end

  @required_fields [:policy_id, :method, :training_data_size, :trained_at, :environment]
  @optional_fields [:parameters, :validation_metrics, :is_active, :expires_at, :training_duration_ms, :model_version, :feature_importance, :calibration_curve_data]

  @doc """
  Creates a changeset for calibration creation and updates.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(calibration, attrs) do
    calibration
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:training_data_size, greater_than_or_equal_to: 0)
    |> validate_number(:training_duration_ms, greater_than_or_equal_to: 0)
    |> validate_inclusion(:environment, ["development", "staging", "production"])
    |> validate_trained_at_not_future()
    |> validate_expires_at_after_trained_at()
    |> validate_validation_metrics()
    |> validate_calibration_parameters()
    |> foreign_key_constraint(:policy_id)
    |> unique_constraint([:policy_id, :is_active], where: "is_active = true", message: "only one calibration can be active per policy")
  end

  @doc """
  Creates a calibration from trained parameters.
  """
  @spec from_calibrator_params(AiDrift.Calibrator.Params.t(), map()) :: Ecto.Changeset.t()
  def from_calibrator_params(params, attrs) do
    calibration_attrs = %{
      method: params.method,
      parameters: serialize_parameters(params),
      training_data_size: params.n_samples || 0,
      trained_at: DateTime.utc_now() |> DateTime.truncate(:second),
      validation_metrics: extract_validation_metrics(params)
    }

    merged_attrs = Map.merge(calibration_attrs, attrs)
    %__MODULE__{}
    |> changeset(merged_attrs)
  end

  @doc """
  Converts database calibration to AiDrift.Calibrator.Params struct.
  """
  @spec to_calibrator_params(t()) :: {:ok, AiDrift.Calibrator.Params.t()} | {:error, String.t()}
  def to_calibrator_params(%__MODULE__{} = calibration) do
    try do
      params = deserialize_parameters(calibration.method, calibration.parameters)
      {:ok, params}
    rescue
      e ->
        {:error, "Failed to deserialize calibration parameters: #{Exception.message(e)}"}
    end
  end

  @doc """
  Activates a calibration (deactivates others for the same policy).
  """
  @spec activate(t()) :: Ecto.Changeset.t()
  def activate(%__MODULE__{} = calibration) do
    calibration
    |> changeset(%{is_active: true})
  end

  @doc """
  Deactivates a calibration.
  """
  @spec deactivate(t()) :: Ecto.Changeset.t()
  def deactivate(%__MODULE__{} = calibration) do
    calibration
    |> changeset(%{is_active: false})
  end

  @doc """
  Sets expiration time for the calibration.
  """
  @spec set_expiration(t(), DateTime.t()) :: Ecto.Changeset.t()
  def set_expiration(%__MODULE__{} = calibration, expires_at) do
    calibration
    |> changeset(%{expires_at: expires_at})
  end

  @doc """
  Updates validation metrics after revalidation.
  """
  @spec update_validation_metrics(t(), map()) :: Ecto.Changeset.t()
  def update_validation_metrics(%__MODULE__{} = calibration, new_metrics) do
    updated_metrics = Map.merge(calibration.validation_metrics, %{
      "last_validated_at" => DateTime.utc_now() |> DateTime.truncate(:second),
      "validation_history" => [new_metrics | get_validation_history(calibration)],
      "current" => new_metrics
    })

    calibration
    |> changeset(%{validation_metrics: updated_metrics})
  end

  @doc """
  Checks if calibration is expired.
  """
  @spec expired?(t()) :: boolean()
  def expired?(%__MODULE__{} = calibration) do
    case calibration.expires_at do
      nil -> false
      expires_at -> DateTime.compare(DateTime.utc_now(), expires_at) == :gt
    end
  end

  @doc """
  Checks if calibration needs revalidation based on age.
  """
  @spec needs_revalidation?(t(), integer()) :: boolean()
  def needs_revalidation?(%__MODULE__{} = calibration, max_age_days \\ 30) do
    age_threshold = DateTime.add(DateTime.utc_now(), -max_age_days, :day)
    DateTime.compare(calibration.trained_at, age_threshold) == :lt
  end

  @doc """
  Gets calibration quality score based on validation metrics.
  """
  @spec quality_score(t()) :: float()
  def quality_score(%__MODULE__{} = calibration) do
    current_metrics = get_in(calibration.validation_metrics, ["current"]) || %{}

    # Calculate composite quality score
    ece = Map.get(current_metrics, "ece", 1.0)
    brier_score = Map.get(current_metrics, "brier_score", 1.0)
    accuracy = Map.get(current_metrics, "accuracy", 0.0)

    # Higher is better (0-100 scale)
    # ECE and Brier: lower is better, Accuracy: higher is better
    ece_score = max(0, 100 - (ece * 1000))
    brier_score_normalized = max(0, 100 - (brier_score * 400))
    accuracy_score = accuracy * 100

    (ece_score + brier_score_normalized + accuracy_score) / 3
  end

  @doc """
  Gets calibration summary for monitoring dashboard.
  """
  @spec summary(t()) :: map()
  def summary(%__MODULE__{} = calibration) do
    %{
      id: calibration.id,
      method: calibration.method,
      environment: calibration.environment,
      is_active: calibration.is_active,
      training_data_size: calibration.training_data_size,
      trained_at: calibration.trained_at,
      expires_at: calibration.expires_at,
      quality_score: quality_score(calibration),
      expired: expired?(calibration),
      needs_revalidation: needs_revalidation?(calibration),
      model_version: calibration.model_version
    }
  end

  # Private helper functions

  defp validate_trained_at_not_future(changeset) do
    trained_at = get_field(changeset, :trained_at)

    if trained_at && DateTime.compare(trained_at, DateTime.utc_now()) == :gt do
      add_error(changeset, :trained_at, "cannot be in the future")
    else
      changeset
    end
  end

  defp validate_expires_at_after_trained_at(changeset) do
    trained_at = get_field(changeset, :trained_at)
    expires_at = get_field(changeset, :expires_at)

    if trained_at && expires_at && DateTime.compare(expires_at, trained_at) != :gt do
      add_error(changeset, :expires_at, "must be after trained_at")
    else
      changeset
    end
  end

  defp validate_validation_metrics(changeset) do
    metrics = get_field(changeset, :validation_metrics)

    if metrics && is_map(metrics) do
      validate_metrics_structure(changeset, metrics)
    else
      changeset
    end
  end

  defp validate_metrics_structure(changeset, metrics) do
    current = Map.get(metrics, "current")

    if current && is_map(current) do
      required_keys = ["ece", "brier_score", "accuracy"]
      missing_keys = Enum.reject(required_keys, &Map.has_key?(current, &1))

      if length(missing_keys) > 0 do
        add_error(changeset, :validation_metrics, "current metrics missing keys: #{inspect(missing_keys)}")
      else
        changeset
      end
    else
      changeset
    end
  end

  defp validate_calibration_parameters(changeset) do
    method = get_field(changeset, :method)
    parameters = get_field(changeset, :parameters)

    if method && parameters && is_map(parameters) do
      validate_method_parameters(changeset, method, parameters)
    else
      changeset
    end
  end

  defp validate_method_parameters(changeset, :platt, params) do
    required_keys = ["a", "b"]
    validate_required_parameter_keys(changeset, required_keys, params)
  end

  defp validate_method_parameters(changeset, :isotonic, params) do
    required_keys = ["x_values", "y_values"]
    validate_required_parameter_keys(changeset, required_keys, params)
  end

  defp validate_required_parameter_keys(changeset, required_keys, params) do
    missing_keys = Enum.reject(required_keys, &Map.has_key?(params, &1))

    if length(missing_keys) > 0 do
      add_error(changeset, :parameters, "missing required parameter keys: #{inspect(missing_keys)}")
    else
      changeset
    end
  end

  defp serialize_parameters(%AiDrift.Calibrator.Params{method: :platt} = params) do
    %{
      "a" => params.a,
      "b" => params.b
    }
  end

  defp serialize_parameters(%AiDrift.Calibrator.Params{method: :isotonic} = params) do
    {x_values, y_values} = case params.isotonic_points do
      nil -> {[], []}
      [] -> {[], []}
      points -> Enum.unzip(points)
    end

    %{
      "x_values" => x_values,
      "y_values" => y_values
    }
  end

  defp deserialize_parameters(:platt, params) do
    %AiDrift.Calibrator.Params{
      method: :platt,
      a: Map.fetch!(params, "a"),
      b: Map.fetch!(params, "b")
    }
  end

  defp deserialize_parameters(:isotonic, params) do
    x_values = Map.fetch!(params, "x_values")
    y_values = Map.fetch!(params, "y_values")
    points = Enum.zip(x_values, y_values)

    %AiDrift.Calibrator.Params{
      method: :isotonic,
      isotonic_points: points
    }
  end

  defp extract_validation_metrics(%AiDrift.Calibrator.Params{} = _params) do
    # Would typically extract from validation results
    # For now, return empty metrics - will be updated after validation
    %{
      "created_at" => DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp get_validation_history(%__MODULE__{} = calibration) do
    get_in(calibration.validation_metrics, ["validation_history"]) || []
  end
end