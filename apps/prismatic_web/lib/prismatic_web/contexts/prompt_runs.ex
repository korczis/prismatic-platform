defmodule PrismaticWeb.Contexts.PromptRuns do
  @moduledoc """
  Business logic context for Prompt Run management in the Prompt Hub system.

  This context handles execution tracking and lifecycle management, status updates,
  usage metrics collection, and run history analytics. It provides comprehensive
  tracking for all prompt executions across the system.

  ## Features

  - Execution tracking and lifecycle management
  - Status updates (queued → running → ok/error/timeout)
  - Usage metrics collection (tokens, cost, latency)
  - Run history and analytics
  - Stream reference management for real-time updates
  - Performance monitoring and optimization insights

  ## Usage

      # Start a prompt execution
      {:ok, run} = PromptRuns.start_execution(prompt, variables, "agent", "agent-123")

      # Update run status
      {:ok, run} = PromptRuns.complete_run(run, output, usage_metrics)

      # Get run analytics
      analytics = PromptRuns.get_run_analytics("prompt-id", %{days: 30})

  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Prompts.Renderer
  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.Prompt
  alias PrismaticWeb.Schemas.PromptRun

  @type run_filters :: %{
          optional(:prompt_id) => String.t(),
          optional(:executor_type) => String.t(),
          optional(:executor_ref) => String.t(),
          optional(:status) => atom(),
          optional(:date_from) => DateTime.t(),
          optional(:date_to) => DateTime.t()
        }

  @type analytics_opts :: %{
          optional(:days) => integer(),
          optional(:group_by) => :day | :hour | :executor_type | :status,
          optional(:include_costs) => boolean()
        }

  @doc """
  Starts a new prompt execution and creates a run record.

  Creates a run record in pending status and optionally renders the prompt
  with provided variables for execution tracking.

  ## Examples

      iex> PromptRuns.start_execution(prompt, %{"NAME" => "John"}, "agent", "agent-123")
      {:ok, %PromptRun{status: :pending, rendered_content: "Hello John"}}

      iex> PromptRuns.start_execution(prompt, %{}, "user", "user-456")
      {:error, %{"NAME" => "is required"}}

  """
  @spec start_execution(Prompt.t(), map(), String.t(), String.t() | nil, map()) ::
          {:ok, PromptRun.t()} | {:error, Ecto.Changeset.t() | map()}
  @spec start_execution(term(), term(), term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_execution(%Prompt{} = prompt, variables, executor_type, executor_ref \\ nil, metadata \\ %{}) do
    # First validate and render the prompt
    case Renderer.render(prompt.body, variables) do
      {:ok, rendered_content} ->
        run_attrs = %{
          prompt_id: prompt.id,
          executor_type: executor_type,
          executor_ref: executor_ref,
          vars: variables,
          rendered_content: rendered_content,
          metadata: metadata,
          status: :pending
        }

        %PromptRun{}
        |> PromptRun.changeset(run_attrs)
        |> Repo.insert()

      {:error, validation_errors} ->
        {:error, validation_errors}
    end
  end

  @doc """
  Marks a run as started and updates the status to running.

  ## Examples

      iex> PromptRuns.mark_running(run)
      {:ok, %PromptRun{status: :running, started_at: ~U[2024-01-01 12:00:00Z]}}

  """
  @spec mark_running(PromptRun.t(), map()) :: {:ok, PromptRun.t()} | {:error, Ecto.Changeset.t()}
  def mark_running(%PromptRun{} = run, metadata \\ %{}) do
    run
    |> PromptRun.start_changeset(%{metadata: Map.merge(run.metadata || %{}, metadata)})
    |> Repo.update()
  end

  @doc """
  Completes a run successfully with output and usage metrics.

  ## Examples

      iex> PromptRuns.complete_run(run, "Generated response", %{
      ...>   "tokens_total" => 150,
      ...>   "cost_usd" => 0.003,
      ...>   "latency_ms" => 1200
      ...> })
      {:ok, %PromptRun{status: :completed, output: "Generated response"}}

  """
  @spec complete_run(PromptRun.t(), String.t(), map(), map()) ::
          {:ok, PromptRun.t()} | {:error, Ecto.Changeset.t()}
  @spec complete_run(term(), term(), term()) :: term()
  def complete_run(%PromptRun{} = run, output, usage \\ %{}, metadata \\ %{}) do
    completion_attrs = %{
      output: output,
      usage: usage,
      metadata: Map.merge(run.metadata || %{}, metadata)
    }

    run
    |> PromptRun.complete_changeset(completion_attrs)
    |> Repo.update()
  end

  @doc """
  Marks a run as failed with error message and optional usage data.

  ## Examples

      iex> PromptRuns.fail_run(run, "API timeout", %{"latency_ms" => 30000})
      {:ok, %PromptRun{status: :failed, error_message: "API timeout"}}

  """
  @spec fail_run(PromptRun.t(), String.t(), map(), map()) ::
          {:ok, PromptRun.t()} | {:error, Ecto.Changeset.t()}
  @spec fail_run(term(), term(), term()) :: term()
  def fail_run(%PromptRun{} = run, error_message, usage \\ %{}, metadata \\ %{}) do
    failure_attrs = %{
      usage: usage,
      metadata: Map.merge(run.metadata || %{}, metadata)
    }

    run
    |> PromptRun.fail_changeset(error_message, failure_attrs)
    |> Repo.update()
  end

  @doc """
  Cancels a run that is in progress.

  ## Examples

      iex> PromptRuns.cancel_run(run)
      {:ok, %PromptRun{status: :cancelled}}

  """
  @spec cancel_run(PromptRun.t(), map()) :: {:ok, PromptRun.t()} | {:error, Ecto.Changeset.t()}
  def cancel_run(%PromptRun{} = run, metadata \\ %{}) do
    run
    |> PromptRun.cancel_changeset(%{metadata: Map.merge(run.metadata || %{}, metadata)})
    |> Repo.update()
  end

  @doc """
  Gets a run by ID with optional preloading.

  ## Examples

      iex> PromptRuns.get_run("run-id")
      %PromptRun{}

      iex> PromptRuns.get_run("run-id", [:prompt])
      %PromptRun{prompt: %Prompt{}}

      iex> PromptRuns.get_run("nonexistent")
      nil

  """
  @spec get_run(String.t(), [atom()]) :: PromptRun.t() | nil
  def get_run(id, preload \\ []) do
    PromptRun
    |> preload(^preload)
    |> Repo.get(id)
  end

  @doc """
  Lists runs with filtering, sorting, and pagination.

  ## Examples

      iex> PromptRuns.list_runs()
      [%PromptRun{}, ...]

      iex> PromptRuns.list_runs(%{status: :completed}, %{page: 2, page_size: 10})
      [%PromptRun{}, ...]

      iex> PromptRuns.list_runs(%{prompt_id: "prompt-123"}, %{sort_by: :inserted_at})
      [%PromptRun{}, ...]

  """
  @spec list_runs(run_filters(), map()) :: [PromptRun.t()]
  def list_runs(filters \\ %{}, opts \\ %{}) do
    PromptRun
    |> apply_run_filters(filters)
    |> apply_run_sorting(opts)
    |> apply_run_pagination(opts)
    |> Repo.all()
  end

  @doc """
  Gets runs for a specific prompt with pagination.

  ## Examples

      iex> PromptRuns.get_prompt_runs("prompt-id")
      [%PromptRun{}, ...]

      iex> PromptRuns.get_prompt_runs("prompt-id", %{status: :completed})
      [%PromptRun{}, ...]

  """
  @spec get_prompt_runs(String.t(), run_filters(), map()) :: [PromptRun.t()]
  def get_prompt_runs(prompt_id, filters \\ %{}, opts \\ %{}) do
    filters_with_prompt = Map.put(filters, :prompt_id, prompt_id)
    list_runs(filters_with_prompt, opts)
  end

  @doc """
  Counts runs matching the given filters.

  ## Examples

      iex> PromptRuns.count_runs()
      1250

      iex> PromptRuns.count_runs(%{status: :completed})
      1100

  """
  @spec count_runs(run_filters()) :: integer()
  def count_runs(filters \\ %{}) do
    PromptRun
    |> apply_run_filters(filters)
    |> select([r], count(r.id))
    |> Repo.one()
  end

  @doc """
  Gets comprehensive analytics for runs.

  Returns detailed analytics including success rates, performance metrics,
  cost analysis, and usage patterns.

  ## Examples

      iex> PromptRuns.get_run_analytics(%{days: 30})
      %{
        total_runs: 1250,
        success_rate: 0.92,
        avg_latency_ms: 1450,
        total_cost_usd: 15.67,
        runs_by_status: %{completed: 1150, failed: 75, cancelled: 25},
        daily_breakdown: [...]
      }

  """
  @spec get_run_analytics(run_filters(), analytics_opts()) :: map()
  def get_run_analytics(filters \\ %{}, opts \\ %{}) do
    days = Map.get(opts, :days, 30)
    since = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-days, :day)

    base_filters = Map.put(filters, :date_from, since)
    base_query = apply_run_filters(PromptRun, base_filters)

    # Basic counts
    total_runs = Repo.aggregate(base_query, :count, :id)
    completed_runs = Repo.aggregate(from(r in base_query, where: r.status == :completed), :count, :id)
    failed_runs = Repo.aggregate(from(r in base_query, where: r.status == :failed), :count, :id)
    cancelled_runs = Repo.aggregate(from(r in base_query, where: r.status == :cancelled), :count, :id)

    success_rate = if total_runs > 0, do: completed_runs / total_runs, else: 0.0

    # Performance metrics
    avg_latency = calculate_average_latency(base_query)
    total_cost = calculate_total_cost(base_query)

    # Group by analysis
    grouped_data =
      case Map.get(opts, :group_by) do
        :day -> get_daily_breakdown(base_query)
        :hour -> get_hourly_breakdown(base_query)
        :executor_type -> get_executor_breakdown(base_query)
        :status -> get_status_breakdown(base_query)
        _ -> %{}
      end

    %{
      total_runs: total_runs,
      success_rate: success_rate,
      avg_latency_ms: avg_latency,
      total_cost_usd: total_cost,
      runs_by_status: %{
        completed: completed_runs,
        failed: failed_runs,
        cancelled: cancelled_runs,
        pending: total_runs - completed_runs - failed_runs - cancelled_runs
      },
      period_days: days,
      grouped_data: grouped_data
    }
  end

  @doc """
  Gets analytics for a specific prompt.

  ## Examples

      iex> PromptRuns.get_prompt_analytics("prompt-id", %{days: 7})
      %{
        total_runs: 45,
        success_rate: 0.96,
        avg_latency_ms: 1200,
        most_common_executor: "agent"
      }

  """
  @spec get_prompt_analytics(String.t(), analytics_opts()) :: map()
  def get_prompt_analytics(prompt_id, opts \\ %{}) do
    filters = %{prompt_id: prompt_id}
    get_run_analytics(filters, opts)
  end

  @doc """
  Gets recent runs with optional filtering.

  Returns the most recent runs, useful for dashboards and monitoring.

  ## Examples

      iex> PromptRuns.get_recent_runs(10)
      [%PromptRun{}, ...]

      iex> PromptRuns.get_recent_runs(5, %{status: :failed})
      [%PromptRun{}, ...]

  """
  @spec get_recent_runs(integer(), run_filters()) :: [PromptRun.t()]
  def get_recent_runs(limit \\ 20, filters \\ %{}) do
    PromptRun
    |> apply_run_filters(filters)
    |> order_by([r], desc: r.inserted_at)
    |> limit(^limit)
    |> preload(:prompt)
    |> Repo.all()
  end

  @doc """
  Gets active (running) runs.

  Returns runs that are currently in progress.

  ## Examples

      iex> PromptRuns.get_active_runs()
      [%PromptRun{status: :running}, ...]

  """
  @spec get_active_runs() :: [PromptRun.t()]
  def get_active_runs do
    PromptRun
    |> where([r], r.status == :running)
    |> order_by([r], asc: r.started_at)
    |> limit(1000)
    |> preload(:prompt)
    |> Repo.all()
  end

  @doc """
  Cleans up old runs based on retention policy.

  Removes runs older than the specified number of days, keeping only
  essential data for long-term analytics.

  ## Examples

      iex> PromptRuns.cleanup_old_runs(90)
      {:ok, 150}  # 150 runs deleted

  """
  @spec cleanup_old_runs(integer()) :: {:ok, integer()}
  def cleanup_old_runs(days_to_keep) do
    cutoff_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-days_to_keep, :day)

    {count, _} =
      PromptRun
      |> where([r], r.inserted_at < ^cutoff_date)
      |> Repo.delete_all()

    {:ok, count}
  end

  @doc """
  Updates run metadata without changing status.

  Useful for adding additional context or tracking information.

  ## Examples

      iex> PromptRuns.update_metadata(run, %{"trace_id" => "abc123"})
      {:ok, %PromptRun{}}

  """
  @spec update_metadata(PromptRun.t(), map()) :: {:ok, PromptRun.t()} | {:error, Ecto.Changeset.t()}
  def update_metadata(%PromptRun{} = run, new_metadata) do
    merged_metadata = Map.merge(run.metadata || %{}, new_metadata)

    run
    |> PromptRun.update_changeset(%{metadata: merged_metadata})
    |> Repo.update()
  end

  # Private helper functions

  defp apply_run_filters(query, filters) do
    Enum.reduce(filters, query, fn {key, value}, acc ->
      apply_run_filter(acc, key, value)
    end)
  end

  defp apply_run_filter(query, :prompt_id, prompt_id) when is_binary(prompt_id) do
    from(r in query, where: r.prompt_id == ^prompt_id)
  end

  defp apply_run_filter(query, :executor_type, executor_type) when is_binary(executor_type) do
    from(r in query, where: r.executor_type == ^executor_type)
  end

  defp apply_run_filter(query, :executor_ref, executor_ref) when is_binary(executor_ref) do
    from(r in query, where: r.executor_ref == ^executor_ref)
  end

  defp apply_run_filter(query, :status, status) when is_atom(status) do
    from(r in query, where: r.status == ^status)
  end

  defp apply_run_filter(query, :date_from, date_from) when not is_nil(date_from) do
    from(r in query, where: r.inserted_at >= ^date_from)
  end

  defp apply_run_filter(query, :date_to, date_to) when not is_nil(date_to) do
    from(r in query, where: r.inserted_at <= ^date_to)
  end

  defp apply_run_filter(query, _key, _value), do: query

  defp apply_run_sorting(query, opts) do
    sort_by = Map.get(opts, :sort_by, :inserted_at)
    sort_order = Map.get(opts, :sort_order, :desc)

    case sort_order do
      :asc -> from(r in query, order_by: [asc: field(r, ^sort_by)])
      :desc -> from(r in query, order_by: [desc: field(r, ^sort_by)])
    end
  end

  defp apply_run_pagination(query, opts) do
    page = Map.get(opts, :page, 1)
    page_size = Map.get(opts, :page_size, 20)
    offset = (page - 1) * page_size

    from(r in query, limit: ^page_size, offset: ^offset)
  end

  defp calculate_average_latency(query) do
    # Calculate average from duration_ms field
    case Repo.aggregate(from(r in query, where: not is_nil(r.duration_ms)), :avg, :duration_ms) do
      nil -> 0
      avg -> round(avg)
    end
  end

  defp calculate_total_cost(query) do
    # Sum cost from usage field
    runs_with_cost =
      Repo.all(
        from(r in query,
          where: fragment("?->>'cost_usd' IS NOT NULL", r.usage),
          select: fragment("(?->>'cost_usd')::float", r.usage),
          limit: 10_000
        )
      )

    runs_with_cost
    |> Enum.sum()
    |> Float.round(4)
  end

  defp get_daily_breakdown(query) do
    Repo.all(
      from(r in query,
        group_by: fragment("date_trunc('day', ?)", r.inserted_at),
        select: %{
          date: fragment("date_trunc('day', ?)", r.inserted_at),
          count: count(r.id),
          completed: r.id |> count() |> filter(r.status == :completed),
          failed: r.id |> count() |> filter(r.status == :failed)
        },
        order_by: fragment("date_trunc('day', ?)", r.inserted_at),
        limit: 1000
      )
    )
  end

  defp get_hourly_breakdown(query) do
    Repo.all(
      from(r in query,
        group_by: fragment("date_trunc('hour', ?)", r.inserted_at),
        select: %{hour: fragment("date_trunc('hour', ?)", r.inserted_at), count: count(r.id)},
        order_by: fragment("date_trunc('hour', ?)", r.inserted_at),
        limit: 1000
      )
    )
  end

  defp get_executor_breakdown(query) do
    Repo.all(
      from(r in query,
        group_by: r.executor_type,
        select: %{
          executor_type: r.executor_type,
          count: count(r.id),
          success_rate:
            fragment("ROUND(COUNT(CASE WHEN ? = 'completed' THEN 1 END)::float / COUNT(*)::float, 3)", r.status)
        },
        limit: 1000
      )
    )
  end

  defp get_status_breakdown(query) do
    Repo.all(from(r in query, group_by: r.status, select: %{status: r.status, count: count(r.id)}, limit: 1000))
  end
end
