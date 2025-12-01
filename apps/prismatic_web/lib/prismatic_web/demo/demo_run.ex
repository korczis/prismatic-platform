defmodule PrismaticWeb.Demo.DemoRun do
  @moduledoc """
  Ecto schema for persisting demo run executions with comprehensive metrics.

  Stores complete execution history including:
  - Performance scores and metrics
  - Timeline and execution logs
  - Correlation analysis data
  - Heatmap visualizations
  - Prompt queue integration details

  Used for:
  - Historical trend analysis
  - Performance benchmarking
  - Scenario comparison
  - Investor demonstrations
  """

  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query, warn: false

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "demo_runs" do
    field(:run_id, :string)
    field(:scenario_key, :string)
    field(:scenario_name, :string)

    # Execution metadata
    field(:status, :string, default: "running")
    field(:mode, :string, default: "real")
    field(:duration_ms, :integer)
    field(:step_count, :integer)

    # Performance data (JSON) - scores stored as array in JSON, timeline as object
    field(:scores, :map, default: %{})
    field(:timeline, :map, default: %{})
    field(:correlation_data, :map, default: %{})
    field(:correlation_stats, :map, default: %{})
    field(:heatmap_data, :map, default: %{})
    field(:live_metrics, :map, default: %{})

    # Logs and execution history
    field(:execution_logs, {:array, :string}, default: [])

    # Prompt queue integration
    field(:prompt_uuids, {:array, :string}, default: [])
    field(:enqueued_count, :integer, default: 0)
    field(:completed_count, :integer, default: 0)
    field(:failed_count, :integer, default: 0)

    # Aggregate metrics
    field(:avg_task_success, :float)
    field(:avg_response_coherence, :float)
    field(:p95_latency, :integer)

    # Timestamps
    field(:started_at, :utc_datetime)
    field(:completed_at, :utc_datetime)

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating a new demo run.
  """
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(demo_run \\ %__MODULE__{}, attrs) do
    demo_run
    |> cast(attrs, [
      :run_id,
      :scenario_key,
      :scenario_name,
      :status,
      :mode,
      :started_at
    ])
    |> validate_required([:run_id, :scenario_key, :scenario_name])
    |> validate_inclusion(:status, ["running", "completed", "failed"])
    |> validate_inclusion(:mode, ["real", "mock"])
    |> unique_constraint(:run_id)
  end

  @doc """
  Changeset for updating demo run execution progress.
  """
  @spec update_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_changeset(demo_run, attrs) do
    demo_run
    |> cast(attrs, [
      :status,
      :duration_ms,
      :step_count,
      :scores,
      :timeline,
      :correlation_data,
      :correlation_stats,
      :heatmap_data,
      :live_metrics,
      :execution_logs,
      :prompt_uuids,
      :enqueued_count,
      :completed_count,
      :failed_count,
      :avg_task_success,
      :avg_response_coherence,
      :p95_latency,
      :completed_at
    ])
    |> validate_inclusion(:status, ["running", "completed", "failed"])
    |> validate_number(:avg_task_success, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:avg_response_coherence, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> calculate_aggregates()
  end

  @doc """
  Changeset for completing a demo run.
  """
  @spec complete_changeset(term(), term()) :: term()
  def complete_changeset(demo_run, attrs) do
    demo_run
    |> update_changeset(attrs)
    |> put_change(:status, "completed")
    |> put_change(:completed_at, DateTime.truncate(DateTime.utc_now(), :second))
    |> calculate_aggregates()
  end

  # Private: Calculate aggregate metrics from scores
  defp calculate_aggregates(changeset) do
    case get_change(changeset, :scores) do
      nil ->
        changeset

      scores when is_list(scores) and scores != [] ->
        task_success_avg =
          scores
          |> Enum.map(&Map.get(&1, "task_success", 0))
          |> average()

        coherence_avg =
          scores
          |> Enum.map(&Map.get(&1, "response_coherence", 0))
          |> average()

        p95_latency =
          scores
          |> Enum.map(&(get_in(&1, ["latency_analysis", "p95"]) || 0))
          |> percentile(95)

        changeset
        |> put_change(:avg_task_success, task_success_avg)
        |> put_change(:avg_response_coherence, coherence_avg)
        |> put_change(:p95_latency, p95_latency)

      _ ->
        changeset
    end
  end

  defp average([]), do: 0.0

  defp average(list) do
    sum = Enum.sum(list)
    count = length(list)
    Float.round(sum / count, 2)
  end

  defp percentile([], _), do: 0

  defp percentile(list, percentile) do
    sorted = Enum.sort(list)
    index = round(length(sorted) * (percentile / 100.0)) - 1
    index = max(0, min(index, length(sorted) - 1))
    Enum.at(sorted, index)
  end
end
