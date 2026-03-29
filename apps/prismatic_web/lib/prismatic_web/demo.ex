defmodule PrismaticWeb.Demo do
  @moduledoc """
  Context module for managing demo run executions and historical analysis.

  Provides functions for:
  - Creating and persisting demo runs
  - Updating execution progress
  - Querying historical data
  - Generating trend reports
  - Comparing scenarios
  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Demo.DemoRun
  alias PrismaticWeb.Repo

  require Logger

  @doc """
  Creates a new demo run record.

  ## Examples

      iex> create_demo_run(%{
      ...>   run_id: "demo-123",
      ...>   scenario_key: "quick_analysis",
      ...>   scenario_name: "Quick Analysis",
      ...>   mode: "real"
      ...> })
      {:ok, %DemoRun{}}
  """
  @spec create_demo_run(term()) :: {:ok, term()} | {:error, term()}
  def create_demo_run(attrs) do
    attrs_with_defaults =
      attrs
      |> Map.put_new(:started_at, DateTime.truncate(DateTime.utc_now(), :second))
      |> Map.put_new(:status, "running")

    %DemoRun{}
    |> DemoRun.create_changeset(attrs_with_defaults)
    |> Repo.insert()
    |> tap(fn
      {:ok, demo_run} ->
        Logger.info("Created demo run",
          run_id: demo_run.run_id,
          scenario: demo_run.scenario_key
        )

      {:error, changeset} ->
        Logger.error("Failed to create demo run",
          errors: inspect(changeset.errors)
        )
    end)
  end

  @doc """
  Updates a demo run with execution progress.

  ## Examples

      iex> update_demo_run(demo_run, %{
      ...>   enqueued_count: 5,
      ...>   completed_count: 3
      ...> })
      {:ok, %DemoRun{}}
  """
  @spec update_demo_run(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_demo_run(%DemoRun{} = demo_run, attrs) do
    demo_run
    |> DemoRun.update_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Completes a demo run with final metrics.

  ## Examples

      iex> complete_demo_run(demo_run, %{
      ...>   scores: [...],
      ...>   timeline: %{...},
      ...>   duration_ms: 15000
      ...> })
      {:ok, %DemoRun{}}
  """
  @spec complete_demo_run(term(), term()) :: term()
  def complete_demo_run(%DemoRun{} = demo_run, attrs) do
    demo_run
    |> DemoRun.complete_changeset(attrs)
    |> Repo.update()
    |> tap(fn
      {:ok, completed_run} ->
        Logger.info("Completed demo run",
          run_id: completed_run.run_id,
          duration_ms: completed_run.duration_ms,
          avg_task_success: completed_run.avg_task_success
        )

      {:error, changeset} ->
        Logger.error("Failed to complete demo run",
          errors: inspect(changeset.errors)
        )
    end)
  end

  @doc """
  Gets a demo run by run_id.

  ## Examples

      iex> get_demo_run_by_run_id("demo-123")
      {:ok, %DemoRun{}}

      iex> get_demo_run_by_run_id("nonexistent")
      {:error, :not_found}
  """
  @spec get_demo_run_by_run_id(term()) :: {:ok, term()} | {:error, term()}
  def get_demo_run_by_run_id(run_id) do
    case Repo.get_by(DemoRun, run_id: run_id) do
      nil -> {:error, :not_found}
      demo_run -> {:ok, demo_run}
    end
  end

  @doc """
  Lists all completed demo runs for a scenario, ordered by completion time.

  ## Examples

      iex> list_completed_runs("quick_analysis", limit: 10)
      [%DemoRun{}, ...]
  """
  @spec list_completed_runs(term(), term()) :: list()
  def list_completed_runs(scenario_key, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    DemoRun
    |> where([d], d.scenario_key == ^scenario_key)
    |> where([d], d.status == "completed")
    |> order_by([d], desc: d.completed_at)
    |> limit(^limit)
    |> Repo.all()
  end

  @doc """
  Gets historical trend data for a scenario.

  Returns aggregated metrics grouped by time period.

  ## Examples

      iex> get_scenario_trends("quick_analysis", days: 30)
      %{
        avg_task_success: 85.5,
        avg_response_coherence: 88.2,
        avg_p95_latency: 450,
        run_count: 120,
        trend_direction: :improving
      }
  """
  @spec get_scenario_trends(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_scenario_trends(scenario_key, opts \\ []) do
    days_back = Keyword.get(opts, :days, 30)
    cutoff_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-days_back * 24 * 60 * 60, :second)

    query =
      from(d in DemoRun,
        where: d.scenario_key == ^scenario_key,
        where: d.status == "completed",
        where: d.completed_at >= ^cutoff_date,
        select: %{
          avg_task_success: avg(d.avg_task_success),
          avg_response_coherence: avg(d.avg_response_coherence),
          avg_p95_latency: avg(d.p95_latency),
          run_count: count(d.id),
          first_run: min(d.completed_at),
          last_run: max(d.completed_at)
        }
      )

    case Repo.one(query) do
      nil ->
        %{
          avg_task_success: 0.0,
          avg_response_coherence: 0.0,
          avg_p95_latency: 0,
          run_count: 0,
          trend_direction: :unknown
        }

      result ->
        # Calculate trend direction based on recent vs older runs
        trend_direction = calculate_trend_direction(scenario_key, cutoff_date)

        result
        |> Map.put(:avg_task_success, Float.round(result.avg_task_success || 0.0, 2))
        |> Map.put(:avg_response_coherence, Float.round(result.avg_response_coherence || 0.0, 2))
        |> Map.put(:avg_p95_latency, round(result.avg_p95_latency || 0))
        |> Map.put(:trend_direction, trend_direction)
    end
  end

  @doc """
  Compares multiple scenarios by their average metrics.

  ## Examples

      iex> compare_scenarios(["quick_analysis", "detailed_analysis"])
      [
        %{scenario: "quick_analysis", avg_task_success: 85.5, ...},
        %{scenario: "detailed_analysis", avg_task_success: 90.2, ...}
      ]
  """
  @spec compare_scenarios(term()) :: term()
  def compare_scenarios(scenario_keys) when is_list(scenario_keys) do
    scenario_keys
    |> Enum.map(fn key ->
      trends = get_scenario_trends(key, days: 30)

      %{
        scenario: key,
        avg_task_success: trends.avg_task_success,
        avg_response_coherence: trends.avg_response_coherence,
        avg_p95_latency: trends.avg_p95_latency,
        run_count: trends.run_count,
        trend_direction: trends.trend_direction
      }
    end)
    |> Enum.sort_by(& &1.avg_task_success, :desc)
  end

  @doc """
  Gets daily aggregated metrics for chart visualization.

  ## Examples

      iex> get_daily_metrics("quick_analysis", days: 7)
      [
        %{date: ~D[2025-10-22], avg_task_success: 85.0, run_count: 5},
        %{date: ~D[2025-10-23], avg_task_success: 87.5, run_count: 8},
        ...
      ]
  """
  @spec get_daily_metrics(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_daily_metrics(scenario_key, opts \\ []) do
    days_back = Keyword.get(opts, :days, 7)
    cutoff_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-days_back * 24 * 60 * 60, :second)

    query =
      from(d in DemoRun,
        where: d.scenario_key == ^scenario_key,
        where: d.status == "completed",
        where: d.completed_at >= ^cutoff_date,
        group_by: fragment("DATE(?)", d.completed_at),
        select: %{
          date: fragment("DATE(?)", d.completed_at),
          avg_task_success: avg(d.avg_task_success),
          avg_response_coherence: avg(d.avg_response_coherence),
          avg_p95_latency: avg(d.p95_latency),
          run_count: count(d.id)
        },
        order_by: [asc: fragment("DATE(?)", d.completed_at)]
      )

    query
    |> limit(1000)
    |> Repo.all()
    |> Enum.map(fn record ->
      %{
        date: record.date,
        avg_task_success: Float.round(record.avg_task_success || 0.0, 2),
        avg_response_coherence: Float.round(record.avg_response_coherence || 0.0, 2),
        avg_p95_latency: round(record.avg_p95_latency || 0),
        run_count: record.run_count
      }
    end)
  end

  @doc """
  Gets the best performing run for a scenario based on avg_task_success.
  """
  @spec get_best_run(term()) :: {:ok, term()} | {:error, term()}
  def get_best_run(scenario_key) do
    DemoRun
    |> where([d], d.scenario_key == ^scenario_key)
    |> where([d], d.status == "completed")
    |> order_by([d], desc: d.avg_task_success, desc: d.avg_response_coherence)
    |> limit(1)
    |> Repo.one()
    |> case do
      nil -> {:error, :not_found}
      run -> {:ok, run}
    end
  end

  @doc """
  Deletes old demo runs to manage database size.

  Keeps the most recent runs and deletes older ones.

  ## Examples

      iex> cleanup_old_runs(keep_days: 90)
      {125, nil}  # Deleted 125 old runs
  """
  @spec cleanup_old_runs(term()) :: term()
  def cleanup_old_runs(opts \\ []) do
    keep_days = Keyword.get(opts, :keep_days, 90)
    cutoff_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-keep_days * 24 * 60 * 60, :second)

    query =
      from(d in DemoRun,
        where: d.completed_at < ^cutoff_date
      )

    {count, _} = Repo.delete_all(query)

    Logger.info("Cleaned up old demo runs",
      deleted_count: count,
      cutoff_date: cutoff_date
    )

    {:ok, count}
  end

  # Private function to calculate trend direction
  defp calculate_trend_direction(scenario_key, cutoff_date) do
    # Split time period in half
    midpoint =
      cutoff_date
      |> DateTime.diff(DateTime.truncate(DateTime.utc_now(), :second), :second)
      |> div(2)
      |> then(&DateTime.add(cutoff_date, abs(&1), :second))

    recent_avg =
      DemoRun
      |> where([d], d.scenario_key == ^scenario_key)
      |> where([d], d.status == "completed")
      |> where([d], d.completed_at >= ^midpoint)
      |> select([d], avg(d.avg_task_success))
      |> Repo.one() || 0.0

    older_avg =
      DemoRun
      |> where([d], d.scenario_key == ^scenario_key)
      |> where([d], d.status == "completed")
      |> where([d], d.completed_at >= ^cutoff_date and d.completed_at < ^midpoint)
      |> select([d], avg(d.avg_task_success))
      |> Repo.one() || 0.0

    cond do
      recent_avg > older_avg + 2.0 -> :improving
      recent_avg < older_avg - 2.0 -> :declining
      true -> :stable
    end
  end
end
