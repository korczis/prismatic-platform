defmodule Prismatic.ResourceMetric do
  @moduledoc """
  Ecto schema for resource metrics time-series data.

  Used by ResourcePredictor for LSTM model training and inference.

  ## Schema

  - `id` - UUID primary key
  - `metric_name` - Metric identifier (agent_executions, memory_usage, etc.)
  - `metric_value` - Numeric value (float)
  - `metadata` - Additional context (node, agent_type, etc.)
  - `timestamp` - When metric was recorded
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: String.t(),
          metric_name: String.t(),
          metric_value: float(),
          metadata: map(),
          timestamp: DateTime.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "resource_metrics" do
    field :metric_name, :string
    field :metric_value, :float
    field :metadata, :map, default: %{}
    field :timestamp, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating/updating resource metrics.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(metric, attrs) do
    metric
    |> cast(attrs, [:metric_name, :metric_value, :metadata, :timestamp])
    |> validate_required([:metric_name, :metric_value, :timestamp])
    |> validate_number(:metric_value, greater_than_or_equal_to: 0.0)
  end
end
