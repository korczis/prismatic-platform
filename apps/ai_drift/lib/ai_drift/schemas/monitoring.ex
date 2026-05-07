defmodule AiDrift.Schemas.Monitoring do
  @moduledoc """
  Ecto schema for AI drift system monitoring and health metrics.

  Tracks system health, performance metrics, and alerting data for
  the AI drift monitoring subsystem with time-series capabilities.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias AiDrift.Schemas.Policy

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime, updated_at: false]

  @type t :: %__MODULE__{
    id: binary(),
    policy_id: binary() | nil,
    metric_type: atom(),
    metric_name: String.t(),
    metric_value: float(),
    threshold: float() | nil,
    status: atom(),
    details: map(),
    environment: String.t(),
    component: String.t() | nil,
    alert_sent: boolean(),
    resolution_notes: String.t() | nil,
    resolved_at: DateTime.t() | nil,
    inserted_at: DateTime.t(),
    # Associations
    policy: Policy.t()
  }

  schema "ai_drift_monitoring" do
    field :metric_type, Ecto.Enum, values: [:calibration_drift, :system_health, :performance, :error_rate]
    field :metric_name, :string
    field :metric_value, :float
    field :threshold, :float
    field :status, Ecto.Enum, values: [:normal, :warning, :critical], default: :normal
    field :details, :map, default: %{}
    field :environment, :string
    field :component, Ecto.Enum, values: [:ensemble, :calibration, :uncertainty, :monitoring], null: true
    field :alert_sent, :boolean, default: false
    field :resolution_notes, :string
    field :resolved_at, :utc_datetime

    # Associations
    belongs_to :policy, Policy

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @required_fields [:metric_type, :metric_name, :metric_value, :status, :environment]
  @optional_fields [:policy_id, :threshold, :details, :component, :alert_sent, :resolution_notes, :resolved_at]

  @doc """
  Creates a changeset for monitoring entry creation.

  Monitoring entries are immutable once created - updates only for resolution.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(monitoring, attrs) do
    monitoring
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:metric_name, min: 1, max: 100)
    |> validate_number(:metric_value, greater_than_or_equal_to: 0)
    |> validate_number(:threshold, greater_than_or_equal_to: 0)
    |> validate_inclusion(:environment, ["development", "staging", "production"])
    |> validate_status_threshold_consistency()
    |> validate_resolution_fields()
    |> foreign_key_constraint(:policy_id)
  end

  @doc """
  Creates a monitoring entry for calibration drift.
  """
  @spec calibration_drift_entry(binary() | nil, String.t(), float(), map()) :: Ecto.Changeset.t()
  def calibration_drift_entry(policy_id, environment, psi_value, opts \\ %{}) do
    threshold = Map.get(opts, :threshold, 0.1)
    status = determine_status(psi_value, threshold, :calibration_drift)

    attrs = %{
      policy_id: policy_id,
      metric_type: :calibration_drift,
      metric_name: "calibration_psi",
      metric_value: psi_value,
      threshold: threshold,
      status: status,
      environment: environment,
      component: :monitoring,
      details: Map.merge(%{
        psi_value: psi_value,
        recalibration_needed: psi_value >= threshold
      }, Map.get(opts, :details, %{}))
    }

    %__MODULE__{}
    |> changeset(attrs)
  end

  @doc """
  Creates a monitoring entry for system health metrics.
  """
  @spec system_health_entry(String.t(), String.t(), float(), map()) :: Ecto.Changeset.t()
  def system_health_entry(environment, metric_name, value, opts \\ %{}) do
    threshold = Map.get(opts, :threshold)
    status = determine_health_status(metric_name, value, threshold)

    attrs = %{
      metric_type: :system_health,
      metric_name: metric_name,
      metric_value: value,
      threshold: threshold,
      status: status,
      environment: environment,
      details: Map.get(opts, :details, %{})
    }

    %__MODULE__{}
    |> changeset(attrs)
  end

  @doc """
  Creates a monitoring entry for performance metrics.
  """
  @spec performance_entry(binary() | nil, String.t(), String.t(), float(), map()) :: Ecto.Changeset.t()
  def performance_entry(policy_id, environment, metric_name, value, opts \\ %{}) do
    threshold = Map.get(opts, :threshold)
    status = determine_performance_status(metric_name, value, threshold)

    attrs = %{
      policy_id: policy_id,
      metric_type: :performance,
      metric_name: metric_name,
      metric_value: value,
      threshold: threshold,
      status: status,
      environment: environment,
      component: Map.get(opts, :component),
      details: Map.get(opts, :details, %{})
    }

    %__MODULE__{}
    |> changeset(attrs)
  end

  @doc """
  Creates a monitoring entry for error rates.
  """
  @spec error_rate_entry(binary() | nil, String.t(), float(), map()) :: Ecto.Changeset.t()
  def error_rate_entry(policy_id, environment, error_rate, opts \\ %{}) do
    threshold = Map.get(opts, :threshold, 0.05)  # 5% default threshold
    status = determine_status(error_rate, threshold, :error_rate)

    attrs = %{
      policy_id: policy_id,
      metric_type: :error_rate,
      metric_name: "error_rate",
      metric_value: error_rate,
      threshold: threshold,
      status: status,
      environment: environment,
      details: Map.merge(%{
        error_count: Map.get(opts, :error_count, 0),
        total_requests: Map.get(opts, :total_requests, 0)
      }, Map.get(opts, :details, %{}))
    }

    %__MODULE__{}
    |> changeset(attrs)
  end

  @doc """
  Marks an alert as sent.
  """
  @spec mark_alert_sent(t()) :: Ecto.Changeset.t()
  def mark_alert_sent(%__MODULE__{} = monitoring) do
    monitoring
    |> changeset(%{alert_sent: true})
  end

  @doc """
  Resolves a monitoring alert.
  """
  @spec resolve(t(), String.t()) :: Ecto.Changeset.t()
  def resolve(%__MODULE__{} = monitoring, resolution_notes) do
    monitoring
    |> changeset(%{
      status: :normal,
      resolution_notes: resolution_notes,
      resolved_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  @doc """
  Checks if monitoring entry requires an alert.
  """
  @spec requires_alert?(t()) :: boolean()
  def requires_alert?(%__MODULE__{} = monitoring) do
    monitoring.status in [:warning, :critical] && !monitoring.alert_sent
  end

  @doc """
  Gets monitoring summary for dashboard.
  """
  @spec summary(t()) :: map()
  def summary(%__MODULE__{} = monitoring) do
    %{
      id: monitoring.id,
      metric_type: monitoring.metric_type,
      metric_name: monitoring.metric_name,
      metric_value: monitoring.metric_value,
      threshold: monitoring.threshold,
      status: monitoring.status,
      environment: monitoring.environment,
      component: monitoring.component,
      alert_sent: monitoring.alert_sent,
      resolved: !is_nil(monitoring.resolved_at),
      timestamp: monitoring.inserted_at,
      deviation: calculate_deviation(monitoring)
    }
  end

  @doc """
  Calculates monitoring statistics for a time period.
  """
  @spec calculate_statistics([t()]) :: map()
  def calculate_statistics(entries) when is_list(entries) do
    total = length(entries)
    normal = Enum.count(entries, &(&1.status == :normal))
    warnings = Enum.count(entries, &(&1.status == :warning))
    critical = Enum.count(entries, &(&1.status == :critical))
    alerts_sent = Enum.count(entries, &(&1.alert_sent))
    resolved = Enum.count(entries, &(!is_nil(&1.resolved_at)))

    %{
      total_entries: total,
      normal_count: normal,
      warning_count: warnings,
      critical_count: critical,
      health_score: if(total > 0, do: (normal / total * 100) |> Float.round(2), else: 100.0),
      alert_rate: if(total > 0, do: (alerts_sent / total * 100) |> Float.round(2), else: 0.0),
      resolution_rate: if(warnings + critical > 0, do: (resolved / (warnings + critical) * 100) |> Float.round(2), else: 100.0)
    }
  end

  # Private helper functions

  defp validate_status_threshold_consistency(changeset) do
    status = get_field(changeset, :status)
    threshold = get_field(changeset, :threshold)
    value = get_field(changeset, :metric_value)

    if status && threshold && value do
      validate_status_logic(changeset, status, value, threshold)
    else
      changeset
    end
  end

  defp validate_status_logic(changeset, :critical, value, threshold) when value > threshold * 2 do
    changeset
  end
  defp validate_status_logic(changeset, :warning, value, threshold) when value > threshold and value <= threshold * 2 do
    changeset
  end
  defp validate_status_logic(changeset, :normal, value, threshold) when value <= threshold do
    changeset
  end
  defp validate_status_logic(changeset, _status, _value, _threshold) do
    # Allow manual override - don't enforce strict threshold logic
    changeset
  end

  defp validate_resolution_fields(changeset) do
    resolved_at = get_change(changeset, :resolved_at)
    resolution_notes = get_change(changeset, :resolution_notes)

    case {resolved_at, resolution_notes} do
      {nil, nil} ->
        changeset
      {%DateTime{}, notes} when is_binary(notes) and byte_size(notes) > 0 ->
        changeset
      {%DateTime{}, _} ->
        add_error(changeset, :resolution_notes, "required when resolved_at is set")
      {nil, _notes} ->
        add_error(changeset, :resolved_at, "required when resolution_notes is provided")
    end
  end

  defp determine_status(_value, threshold, _type) when is_nil(threshold) do
    :normal
  end
  defp determine_status(value, threshold, _type) when value <= threshold do
    :normal
  end
  defp determine_status(value, threshold, _type) when value <= threshold * 2 do
    :warning
  end
  defp determine_status(_value, _threshold, _type) do
    :critical
  end

  defp determine_health_status("cpu_usage", value, threshold) do
    threshold = threshold || 80.0
    determine_status(value, threshold, :cpu)
  end
  defp determine_health_status("memory_usage", value, threshold) do
    threshold = threshold || 85.0
    determine_status(value, threshold, :memory)
  end
  defp determine_health_status("disk_usage", value, threshold) do
    threshold = threshold || 90.0
    determine_status(value, threshold, :disk)
  end
  defp determine_health_status(_metric_name, value, threshold) do
    determine_status(value, threshold || 75.0, :generic)
  end

  defp determine_performance_status("latency_ms", value, threshold) do
    threshold = threshold || 1000.0  # 1 second default
    determine_status(value, threshold, :latency)
  end
  defp determine_performance_status("throughput", value, threshold) do
    # For throughput, lower is worse
    threshold = threshold || 100.0
    if value >= threshold, do: :normal,
    else: if(value >= threshold * 0.5, do: :warning, else: :critical)
  end
  defp determine_performance_status(_metric_name, value, threshold) do
    determine_status(value, threshold || 100.0, :performance)
  end

  defp calculate_deviation(%__MODULE__{threshold: nil}), do: nil
  defp calculate_deviation(%__MODULE__{threshold: threshold, metric_value: value}) do
    ((value - threshold) / threshold * 100) |> Float.round(2)
  end
end
