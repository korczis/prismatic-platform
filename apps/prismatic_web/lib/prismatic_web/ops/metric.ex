defmodule PrismaticWeb.Ops.Metric do
  @moduledoc """
  Ecto schema for Ops Metrics - represents performance and operational metrics.

  Metrics capture quantitative data about operations, executions, and playbooks,
  enabling comprehensive performance analysis and optimization.

  ## Fields

  - `metric_name` - Name of the metric (e.g., "execution_time", "success_rate")
  - `metric_type` - Type of metric (counter, gauge, histogram, summary, timer)
  - `value` - Numeric value of the metric
  - `unit` - Unit of measurement (optional)
  - `operation_id` - Optional reference to operation
  - `execution_id` - Optional reference to execution
  - `playbook_id` - Optional reference to playbook
  - `taxonomy` - Classification taxonomy
  - `classification_level` - Security classification
  - `tags` - Array of tags for categorization
  - `metadata` - Additional metric metadata
  - `recorded_at` - When the metric was recorded
  - `recorded_by` - User who recorded the metric
  - `agent_id` - Agent that generated the metric
  - `society_id` - Society that generated the metric

  ## Associations

  - `belongs_to :operation` - Optional operation reference
  - `belongs_to :execution` - Optional execution reference
  - `belongs_to :playbook` - Optional playbook reference
  - `belongs_to :recorder` - User who recorded the metric
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Ops.Execution
  alias PrismaticWeb.Ops.Operation
  alias PrismaticWeb.Ops.Playbook

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{}

  @metric_types ~w(counter gauge histogram summary timer)a
  @taxonomy_values ~w(white gray tactical strategic psychological cognitive black)a
  @classification_levels ~w(public internal confidential secret top_secret)a

  schema "ops_metrics" do
    field(:metric_name, :string)
    field(:metric_type, Ecto.Enum, values: @metric_types)
    field(:value, :float)
    field(:unit, :string)
    field(:taxonomy, Ecto.Enum, values: @taxonomy_values)
    field(:classification_level, Ecto.Enum, values: @classification_levels)
    field(:tags, {:array, :string}, default: [])
    field(:metadata, :map, default: %{})
    field(:recorded_at, :utc_datetime_usec)
    field(:agent_id, :string)
    field(:society_id, :string)

    belongs_to(:operation, Operation)
    belongs_to(:execution, Execution)
    belongs_to(:playbook, Playbook)
    belongs_to(:recorder, User, foreign_key: :recorded_by)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for metric creation.
  """
  @spec create_changeset(map()) :: Ecto.Changeset.t()
  def create_changeset(attrs) do
    %__MODULE__{}
    |> cast(attrs, [
      :metric_name,
      :metric_type,
      :value,
      :unit,
      :operation_id,
      :execution_id,
      :playbook_id,
      :taxonomy,
      :classification_level,
      :tags,
      :metadata,
      :recorded_at,
      :recorded_by,
      :agent_id,
      :society_id
    ])
    |> validate_required([:metric_name, :metric_type, :value, :taxonomy, :classification_level, :recorded_at])
    |> validate_length(:metric_name, min: 1, max: 255)
    |> validate_length(:unit, max: 50)
    |> validate_inclusion(:metric_type, @metric_types)
    |> validate_inclusion(:taxonomy, @taxonomy_values)
    |> validate_inclusion(:classification_level, @classification_levels)
    |> validate_metric_value()
    |> foreign_key_constraint(:operation_id)
    |> foreign_key_constraint(:execution_id)
    |> foreign_key_constraint(:playbook_id)
    |> foreign_key_constraint(:recorded_by)
    |> validate_at_least_one_reference()
  end

  @doc """
  Creates a changeset for metric updates.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(metric, attrs) do
    metric
    |> cast(attrs, [:value, :unit, :tags, :metadata])
    |> validate_length(:unit, max: 50)
    |> validate_metric_value()
  end

  @doc """
  Creates a changeset for counter increment.
  """
  @spec increment_changeset(t(), float()) :: Ecto.Changeset.t()
  def increment_changeset(%__MODULE__{metric_type: :counter, value: current_value} = metric, increment) do
    new_value = current_value + increment
    change(metric, value: new_value)
  end

  @spec increment_changeset(term(), term()) :: term()
  def increment_changeset(metric, _increment) do
    add_error(change(metric), :metric_type, "can only increment counter metrics")
  end

  @doc """
  Creates a changeset for gauge update.
  """
  @spec gauge_changeset(t(), float()) :: Ecto.Changeset.t()
  def gauge_changeset(%__MODULE__{metric_type: :gauge} = metric, new_value) do
    change(metric, value: new_value)
  end

  @spec gauge_changeset(term(), term()) :: term()
  def gauge_changeset(metric, _new_value) do
    add_error(change(metric), :metric_type, "can only set gauge metrics")
  end

  @doc """
  Returns all valid metric types.
  """
  @spec metric_types() :: [atom()]
  def metric_types, do: @metric_types

  @doc """
  Returns all valid taxonomy values.
  """
  @spec taxonomy_values() :: [atom()]
  def taxonomy_values, do: @taxonomy_values

  @doc """
  Returns all valid classification levels.
  """
  @spec classification_levels() :: [atom()]
  def classification_levels, do: @classification_levels

  @doc """
  Checks if a metric is a counter type.
  """
  @spec counter?(t()) :: boolean()
  def counter?(%__MODULE__{metric_type: :counter}), do: true
  def counter?(_), do: false

  @doc """
  Checks if a metric is a gauge type.
  """
  @spec gauge?(t()) :: boolean()
  def gauge?(%__MODULE__{metric_type: :gauge}), do: true
  def gauge?(_), do: false

  @doc """
  Checks if a metric is a timer type.
  """
  @spec timer?(t()) :: boolean()
  def timer?(%__MODULE__{metric_type: :timer}), do: true
  def timer?(_), do: false

  @doc """
  Formats the metric value with its unit.
  """
  @spec formatted_value(t()) :: String.t()
  def formatted_value(%__MODULE__{value: value, unit: nil}), do: to_string(value)
  def formatted_value(%__MODULE__{value: value, unit: unit}), do: "#{value} #{unit}"

  @doc """
  Gets the age of the metric in seconds.
  """
  @spec age_seconds(t()) :: integer()
  def age_seconds(%__MODULE__{recorded_at: recorded_at}) do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(recorded_at, :second)
  end

  @doc """
  Checks if the metric is recent (within the last hour).
  """
  @spec recent?(t()) :: boolean()
  def recent?(metric) do
    age_seconds(metric) < 3600
  end

  # Private validation functions

  defp validate_metric_value(changeset) do
    metric_type = get_field(changeset, :metric_type)
    value = get_change(changeset, :value)

    case {metric_type, value} do
      {_, nil} ->
        changeset

      {:counter, val} when val < 0 ->
        add_error(changeset, :value, "counter values must be non-negative")

      {:timer, val} when val < 0 ->
        add_error(changeset, :value, "timer values must be non-negative")

      _ ->
        changeset
    end
  end

  defp validate_at_least_one_reference(changeset) do
    operation_id = get_field(changeset, :operation_id)
    execution_id = get_field(changeset, :execution_id)
    playbook_id = get_field(changeset, :playbook_id)

    if is_nil(operation_id) && is_nil(execution_id) && is_nil(playbook_id) do
      add_error(changeset, :base, "must reference at least one operation, execution, or playbook")
    else
      changeset
    end
  end

  @doc """
  Helper function to create common metrics.
  """
  @spec create_execution_time_metric(String.t(), integer(), map()) :: map()
  def create_execution_time_metric(execution_id, duration_ms, opts \\ %{}) do
    %{
      metric_name: "execution_time",
      metric_type: :timer,
      value: duration_ms,
      unit: "ms",
      execution_id: execution_id,
      taxonomy: Map.get(opts, :taxonomy, :tactical),
      classification_level: Map.get(opts, :classification_level, :internal),
      recorded_at: DateTime.truncate(DateTime.utc_now(), :second),
      metadata: Map.get(opts, :metadata, %{})
    }
  end

  @doc """
  Helper function to create success rate metrics.
  """
  @spec create_success_rate_metric(String.t(), float(), map()) :: map()
  def create_success_rate_metric(playbook_id, success_rate, opts \\ %{}) do
    %{
      metric_name: "success_rate",
      metric_type: :gauge,
      value: success_rate,
      unit: "percent",
      playbook_id: playbook_id,
      taxonomy: Map.get(opts, :taxonomy, :tactical),
      classification_level: Map.get(opts, :classification_level, :internal),
      recorded_at: DateTime.truncate(DateTime.utc_now(), :second),
      metadata: Map.get(opts, :metadata, %{})
    }
  end

  @doc """
  Helper function to create operation counter metrics.
  """
  @spec create_operation_counter_metric(String.t(), String.t(), map()) :: map()
  def create_operation_counter_metric(operation_id, counter_name, opts \\ %{}) do
    %{
      metric_name: counter_name,
      metric_type: :counter,
      value: 1,
      operation_id: operation_id,
      taxonomy: Map.get(opts, :taxonomy, :tactical),
      classification_level: Map.get(opts, :classification_level, :internal),
      recorded_at: DateTime.truncate(DateTime.utc_now(), :second),
      metadata: Map.get(opts, :metadata, %{})
    }
  end
end
