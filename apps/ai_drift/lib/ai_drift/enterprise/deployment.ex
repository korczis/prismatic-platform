defmodule AiDrift.Enterprise.Deployment do
  @moduledoc """
  Deployment tracking schema for enterprise AI drift policies.

  Tracks policy deployments across environments with rollout strategies,
  health monitoring, and automatic rollback capabilities.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias AiDrift.Enterprise.Policy

  @type t :: %__MODULE__{
          id: String.t(),
          policy_id: String.t(),
          environment: atom(),
          rollout_strategy: atom(),
          status: atom(),
          progress: integer(),
          canary_percentage: integer() | nil,
          health_metrics: map(),
          error_message: String.t() | nil,
          is_rollback: boolean(),
          rollback_target_version: String.t() | nil,
          rollback_reason: String.t() | nil,
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t(),
          policy: Policy.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "ai_drift_deployments" do
    field(:environment, Ecto.Enum, values: [:development, :staging, :production])
    field(:rollout_strategy, Ecto.Enum, values: [:immediate, :canary, :blue_green])
    field(:status, Ecto.Enum, values: [:pending, :in_progress, :completed, :failed, :rolled_back])
    field(:progress, :integer, default: 0)
    field(:canary_percentage, :integer)
    field(:health_metrics, :map, default: %{})
    field(:error_message, :string)
    field(:is_rollback, :boolean, default: false)
    field(:rollback_target_version, :string)
    field(:rollback_reason, :string)
    field(:started_at, :utc_datetime)
    field(:completed_at, :utc_datetime)

    belongs_to(:policy, Policy)

    timestamps(type: :utc_datetime)
  end

  @required_fields [:policy_id, :environment, :rollout_strategy, :started_at]
  @optional_fields [
    :status,
    :progress,
    :canary_percentage,
    :health_metrics,
    :error_message,
    :is_rollback,
    :rollback_target_version,
    :rollback_reason,
    :completed_at
  ]

  @doc """
  Create changeset for deployment creation and updates.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(deployment, attrs) do
    deployment
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_rollout_strategy()
    |> validate_canary_percentage()
    |> validate_progress()
    |> validate_status_transitions()
    |> validate_rollback_fields()
    |> put_started_at()
    |> foreign_key_constraint(:policy_id)
  end

  # Validation functions

  defp validate_rollout_strategy(changeset) do
    strategy = get_change(changeset, :rollout_strategy)
    canary_percentage = get_change(changeset, :canary_percentage)

    case {strategy, canary_percentage} do
      {:canary, nil} ->
        add_error(changeset, :canary_percentage, "required for canary deployments")

      {:canary, percentage} when percentage < 1 or percentage > 50 ->
        add_error(changeset, :canary_percentage, "must be between 1 and 50")

      _ ->
        changeset
    end
  end

  defp validate_canary_percentage(changeset) do
    changeset
    |> validate_number(:canary_percentage, greater_than: 0, less_than_or_equal_to: 50)
  end

  defp validate_progress(changeset) do
    changeset
    |> validate_number(:progress, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
  end

  defp validate_status_transitions(changeset) do
    old_status = get_field(changeset, :status)
    new_status = get_change(changeset, :status)

    if old_status && new_status do
      validate_status_transition(changeset, old_status, new_status)
    else
      changeset
    end
  end

  defp validate_status_transition(changeset, old_status, new_status) do
    valid_transitions = %{
      :pending => [:in_progress, :failed],
      :in_progress => [:completed, :failed, :rolled_back],
      :completed => [:rolled_back],
      # Allow retry
      :failed => [:in_progress],
      # Terminal state
      :rolled_back => []
    }

    allowed = Map.get(valid_transitions, old_status, [])

    if new_status in allowed do
      changeset
    else
      add_error(changeset, :status, "invalid transition from #{old_status} to #{new_status}")
    end
  end

  defp validate_rollback_fields(changeset) do
    is_rollback = get_change(changeset, :is_rollback)

    if is_rollback do
      changeset
      |> validate_required([:rollback_target_version, :rollback_reason])
      |> validate_length(:rollback_reason,
        min: 10,
        message: "rollback reason must be descriptive"
      )
    else
      changeset
    end
  end

  defp put_started_at(changeset) do
    if get_field(changeset, :started_at) do
      changeset
    else
      put_change(changeset, :started_at, DateTime.utc_now())
    end
  end

  @doc """
  Update deployment with health metrics.
  """
  @spec update_health_metrics(t(), map()) :: Ecto.Changeset.t()
  def update_health_metrics(deployment, metrics) do
    current_metrics = deployment.health_metrics || %{}

    updated_metrics =
      Map.merge(current_metrics, %{
        "last_updated" => DateTime.utc_now(),
        "metrics" => metrics
      })

    changeset(deployment, %{health_metrics: updated_metrics})
  end

  @doc """
  Mark deployment as completed.
  """
  @spec complete_deployment(t()) :: Ecto.Changeset.t()
  def complete_deployment(deployment) do
    changeset(deployment, %{
      status: :completed,
      progress: 100,
      completed_at: DateTime.utc_now()
    })
  end

  @doc """
  Mark deployment as failed with error message.
  """
  @spec fail_deployment(t(), String.t()) :: Ecto.Changeset.t()
  def fail_deployment(deployment, error_message) do
    changeset(deployment, %{
      status: :failed,
      error_message: error_message,
      completed_at: DateTime.utc_now()
    })
  end

  @doc """
  Calculate deployment duration in seconds.
  """
  @spec duration(t()) :: integer() | nil
  def duration(deployment) do
    case {deployment.started_at, deployment.completed_at} do
      {start_time, end_time} when not is_nil(end_time) ->
        DateTime.diff(end_time, start_time, :second)

      _ ->
        nil
    end
  end

  @doc """
  Check if deployment is currently active.
  """
  @spec active?(t()) :: boolean()
  def active?(deployment) do
    deployment.status in [:pending, :in_progress]
  end

  @doc """
  Check if deployment was successful.
  """
  @spec successful?(t()) :: boolean()
  def successful?(deployment) do
    deployment.status == :completed
  end

  @doc """
  Get deployment summary for monitoring dashboard.
  """
  @spec summary(t()) :: map()
  def summary(deployment) do
    %{
      id: deployment.id,
      environment: deployment.environment,
      strategy: deployment.rollout_strategy,
      status: deployment.status,
      progress: deployment.progress,
      duration: duration(deployment),
      is_rollback: deployment.is_rollback,
      health_score: calculate_health_score(deployment.health_metrics),
      started_at: deployment.started_at,
      completed_at: deployment.completed_at
    }
  end

  @doc """
  Check if deployment should trigger automatic rollback.
  """
  @spec should_rollback?(t()) :: boolean()
  def should_rollback?(deployment) do
    return_if_failed_threshold(deployment) ||
      health_degradation_threshold(deployment) ||
      error_rate_threshold(deployment)
  end

  # Private helper functions

  defp calculate_health_score(nil), do: 100

  defp calculate_health_score(metrics) do
    case Map.get(metrics, "metrics") do
      nil ->
        100

      health_data ->
        # Calculate composite health score
        error_rate = Map.get(health_data, "error_rate", 0.0)
        latency_p95 = Map.get(health_data, "latency_p95", 0)
        throughput = Map.get(health_data, "throughput", 100)

        # Simple scoring algorithm
        # Penalize errors heavily
        error_score = max(0, 100 - error_rate * 1000)
        # Penalize high latency
        latency_score = max(0, 100 - latency_p95 / 10)
        # Cap at 100
        throughput_score = min(100, throughput)

        round((error_score + latency_score + throughput_score) / 3)
    end
  end

  defp return_if_failed_threshold(deployment) do
    deployment.status == :failed
  end

  defp health_degradation_threshold(deployment) do
    health_score = calculate_health_score(deployment.health_metrics)
    # Below 70% health triggers rollback
    health_score < 70
  end

  defp error_rate_threshold(deployment) do
    case get_in(deployment.health_metrics, ["metrics", "error_rate"]) do
      nil -> false
      # 15% error rate triggers rollback
      error_rate -> error_rate > 0.15
    end
  end
end
