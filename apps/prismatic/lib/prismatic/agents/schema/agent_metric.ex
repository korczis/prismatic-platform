defmodule Prismatic.Agents.Schema.AgentMetric do
  @moduledoc """
  Schema for agent metrics time-series data using TimescaleDB.

  Stores high-frequency performance metrics with automatic compression and retention.
  Optimized for time-series queries and aggregations.
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  # No auto-generated primary key - using composite key (time, agent_id, metric_type)
  @primary_key false

  @type t :: %__MODULE__{
          time: DateTime.t(),
          agent_id: binary(),
          metric_type: String.t(),
          value: float(),
          count: integer(),
          min_value: float() | nil,
          max_value: float() | nil,
          sum_value: float() | nil,
          task_type: String.t() | nil,
          status: String.t() | nil,
          tags: map(),
          metadata: map()
        }

  schema "agent_metrics" do
    field :time, :utc_datetime_usec
    field :agent_id, :binary_id
    field :metric_type, :string

    # Metric values
    field :value, :float
    field :count, :integer, default: 1
    field :min_value, :float
    field :max_value, :float
    field :sum_value, :float

    # Dimensional data for grouping
    field :task_type, :string
    field :status, :string
    field :tags, :map, default: %{}

    # Additional context
    field :metadata, :map, default: %{}
  end

  @metric_types ~w(
    execution_time
    cpu_usage
    memory_usage
    error_count
    success_count
    throughput
    latency
    queue_depth
    active_tasks
    response_time
  )

  @doc """
  Changeset for creating a metric record.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(metric, attrs) do
    metric
    |> cast(attrs, [
      :time,
      :agent_id,
      :metric_type,
      :value,
      :count,
      :min_value,
      :max_value,
      :sum_value,
      :task_type,
      :status,
      :tags,
      :metadata
    ])
    |> validate_required([:time, :agent_id, :metric_type, :value])
    |> validate_inclusion(:metric_type, @metric_types)
    |> validate_number(:value, greater_than_or_equal_to: 0.0)
    |> validate_number(:count, greater_than_or_equal_to: 1)
    |> set_defaults()
  end

  @doc """
  Create a metric record for current time.
  """
  @spec new_metric(binary(), String.t(), float(), map()) :: Ecto.Changeset.t()
  def new_metric(agent_id, metric_type, value, opts \\ %{}) do
    attrs =
      opts
      |> Map.put(:time, DateTime.utc_now() |> DateTime.truncate(:second))
      |> Map.put(:agent_id, agent_id)
      |> Map.put(:metric_type, metric_type)
      |> Map.put(:value, value)

    %__MODULE__{}
    |> changeset(attrs)
  end

  @doc """
  Create an aggregated metric record.
  """
  @spec aggregated_metric(binary(), String.t(), map()) :: Ecto.Changeset.t()
  def aggregated_metric(agent_id, metric_type, stats) do
    attrs = %{
      time: Map.get(stats, :time, DateTime.utc_now() |> DateTime.truncate(:second)),
      agent_id: agent_id,
      metric_type: metric_type,
      value: Map.fetch!(stats, :avg),
      count: Map.fetch!(stats, :count),
      min_value: Map.get(stats, :min),
      max_value: Map.get(stats, :max),
      sum_value: Map.get(stats, :sum),
      task_type: Map.get(stats, :task_type),
      status: Map.get(stats, :status),
      tags: Map.get(stats, :tags, %{}),
      metadata: Map.get(stats, :metadata, %{})
    }

    %__MODULE__{}
    |> changeset(attrs)
  end

  # Query helpers

  @doc """
  Query metrics for a specific agent in time range.
  """
  @spec for_agent(binary(), DateTime.t(), DateTime.t()) :: Ecto.Query.t()
  def for_agent(agent_id, start_time, end_time) do
    from m in __MODULE__,
      where: m.agent_id == ^agent_id,
      where: m.time >= ^start_time and m.time <= ^end_time,
      order_by: [asc: m.time]
  end

  @doc """
  Query specific metric type for an agent.
  """
  @spec for_metric_type(binary(), String.t(), DateTime.t(), DateTime.t()) :: Ecto.Query.t()
  def for_metric_type(agent_id, metric_type, start_time, end_time) do
    from m in __MODULE__,
      where: m.agent_id == ^agent_id,
      where: m.metric_type == ^metric_type,
      where: m.time >= ^start_time and m.time <= ^end_time,
      order_by: [asc: m.time]
  end

  @doc """
  Query to calculate average metric value over time window.
  """
  @spec avg_in_window(binary(), String.t(), DateTime.t(), DateTime.t()) :: Ecto.Query.t()
  def avg_in_window(agent_id, metric_type, start_time, end_time) do
    from m in __MODULE__,
      where: m.agent_id == ^agent_id,
      where: m.metric_type == ^metric_type,
      where: m.time >= ^start_time and m.time <= ^end_time,
      select: %{
        avg_value: avg(m.value),
        min_value: min(m.value),
        max_value: max(m.value),
        count: sum(m.count)
      }
  end

  @doc """
  Query to get time-bucketed aggregations (using TimescaleDB time_bucket).
  """
  @spec time_bucket_aggregation(binary(), String.t(), String.t(), DateTime.t(), DateTime.t()) ::
          Ecto.Query.t()
  @spec time_bucket_aggregation(term(), term(), term(), term(), term()) :: term()
  def time_bucket_aggregation(agent_id, metric_type, interval, start_time, end_time) do
    from m in __MODULE__,
      where: m.agent_id == ^agent_id,
      where: m.metric_type == ^metric_type,
      where: m.time >= ^start_time and m.time <= ^end_time,
      group_by: fragment("time_bucket(?, ?)", ^interval, m.time),
      select: %{
        bucket: fragment("time_bucket(?, ?)", ^interval, m.time),
        avg_value: avg(m.value),
        min_value: min(m.value),
        max_value: max(m.value),
        sum_value: sum(m.value),
        count: sum(m.count),
        p50: fragment("PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY ?)", m.value),
        p95: fragment("PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY ?)", m.value),
        p99: fragment("PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY ?)", m.value)
      },
      order_by: [asc: fragment("time_bucket(?, ?)", ^interval, m.time)]
  end

  @doc """
  Query recent metrics (last N records).
  """
  @spec recent(binary(), String.t(), integer()) :: Ecto.Query.t()
  def recent(agent_id, metric_type, limit \\ 100) do
    from m in __MODULE__,
      where: m.agent_id == ^agent_id,
      where: m.metric_type == ^metric_type,
      order_by: [desc: m.time],
      limit: ^limit
  end

  @doc """
  Query all metric types for an agent at a specific time.
  """
  @spec snapshot_at(binary(), DateTime.t()) :: Ecto.Query.t()
  def snapshot_at(agent_id, time) do
    from m in __MODULE__,
      where: m.agent_id == ^agent_id,
      where: m.time == ^time,
      select: %{metric_type: m.metric_type, value: m.value}
  end

  @doc """
  Query to compare metrics across multiple agents.
  """
  @spec compare_agents(list(binary()), String.t(), DateTime.t(), DateTime.t()) :: Ecto.Query.t()
  def compare_agents(agent_ids, metric_type, start_time, end_time) do
    from m in __MODULE__,
      where: m.agent_id in ^agent_ids,
      where: m.metric_type == ^metric_type,
      where: m.time >= ^start_time and m.time <= ^end_time,
      group_by: m.agent_id,
      select: %{
        agent_id: m.agent_id,
        avg_value: avg(m.value),
        min_value: min(m.value),
        max_value: max(m.value),
        count: sum(m.count)
      }
  end

  @doc """
  Query metrics by task type.
  """
  @spec by_task_type(binary(), String.t(), String.t(), DateTime.t(), DateTime.t()) ::
          Ecto.Query.t()
  @spec by_task_type(term(), term(), term(), term(), term()) :: term()
  def by_task_type(agent_id, metric_type, task_type, start_time, end_time) do
    from m in __MODULE__,
      where: m.agent_id == ^agent_id,
      where: m.metric_type == ^metric_type,
      where: m.task_type == ^task_type,
      where: m.time >= ^start_time and m.time <= ^end_time,
      order_by: [asc: m.time]
  end

  @doc """
  Query metrics by status.
  """
  @spec by_status(binary(), String.t(), String.t(), DateTime.t(), DateTime.t()) :: Ecto.Query.t()
  def by_status(agent_id, metric_type, status, start_time, end_time) do
    from m in __MODULE__,
      where: m.agent_id == ^agent_id,
      where: m.metric_type == ^metric_type,
      where: m.status == ^status,
      where: m.time >= ^start_time and m.time <= ^end_time,
      order_by: [asc: m.time]
  end

  # Private functions

  defp set_defaults(changeset) do
    changeset
    |> maybe_set_min_max()
    |> maybe_set_sum()
  end

  defp maybe_set_min_max(changeset) do
    value = get_field(changeset, :value)
    min_value = get_field(changeset, :min_value)
    max_value = get_field(changeset, :max_value)

    changeset =
      if is_nil(min_value) and not is_nil(value) do
        put_change(changeset, :min_value, value)
      else
        changeset
      end

    if is_nil(max_value) and not is_nil(value) do
      put_change(changeset, :max_value, value)
    else
      changeset
    end
  end

  defp maybe_set_sum(changeset) do
    value = get_field(changeset, :value)
    count = get_field(changeset, :count) || 1
    sum_value = get_field(changeset, :sum_value)

    if is_nil(sum_value) and not is_nil(value) do
      put_change(changeset, :sum_value, value * count)
    else
      changeset
    end
  end
end
