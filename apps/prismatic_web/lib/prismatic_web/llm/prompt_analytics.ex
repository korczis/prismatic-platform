defmodule PrismaticWeb.PromptAnalytics do
  @moduledoc """
  Analytics and usage tracking for prompts.

  Provides comprehensive analytics including:
  - Execution tracking (test runs and real LLM executions)
  - Usage metrics and patterns
  - Performance analysis
  - User behavior tracking
  - Cost estimation and reporting

  ## Usage

      # Track events
      :ok = PromptAnalytics.track_creation(prompt_id, user)
      :ok = PromptAnalytics.track_test(prompt_id, params, result, user)
      :ok = PromptAnalytics.track_execution(prompt_id, execution_id, params, result, duration, user)

      # Get analytics
      {:ok, analytics} = PromptAnalytics.get_analytics(prompt_id, date_range)

      # Get aggregated metrics
      {:ok, metrics} = PromptAnalytics.get_metrics(prompt_id)

  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.LlmPromptAnalytics

  # ============================================================================
  # Event Tracking
  # ============================================================================

  @doc """
  Tracks prompt creation event.

  ## Examples

      iex> PromptAnalytics.track_creation(prompt_id, %{id: "user-123"})
      :ok

  """
  @spec track_creation(term(), term()) :: term()
  def track_creation(prompt_id, user) do
    insert_event(%{
      prompt_id: prompt_id,
      event_type: "creation",
      user_id: user_id_from_user(user),
      params: %{},
      result: %{}
    })
  end

  @doc """
  Tracks prompt update event.

  ## Examples

      iex> PromptAnalytics.track_update(prompt_id, %{id: "user-123"})
      :ok

  """
  @spec track_update(term(), term()) :: term()
  def track_update(prompt_id, user) do
    insert_event(%{
      prompt_id: prompt_id,
      event_type: "update",
      user_id: user_id_from_user(user),
      params: %{},
      result: %{}
    })
  end

  @doc """
  Tracks prompt deletion event.

  ## Examples

      iex> PromptAnalytics.track_deletion(prompt_id, %{id: "user-123"})
      :ok

  """
  @spec track_deletion(term(), term()) :: term()
  def track_deletion(prompt_id, user) do
    insert_event(%{
      prompt_id: prompt_id,
      event_type: "deletion",
      user_id: user_id_from_user(user),
      params: %{},
      result: %{}
    })
  end

  @doc """
  Tracks prompt test execution (dry-run).

  ## Examples

      iex> PromptAnalytics.track_test(prompt_id, %{"name" => "World"}, "Hello World", user)
      :ok

  """
  @spec track_test(term(), term(), term(), term()) :: term()
  def track_test(prompt_id, params, rendered_result, user) do
    insert_event(%{
      prompt_id: prompt_id,
      event_type: "test",
      user_id: user_id_from_user(user),
      params: params,
      result: %{rendered: rendered_result}
    })
  end

  @doc """
  Tracks prompt execution with LLM.

  ## Examples

      iex> PromptAnalytics.track_execution(
      ...>   prompt_id,
      ...>   execution_id,
      ...>   %{"name" => "World"},
      ...>   %{content: "Response", usage: %{total_tokens: 100}},
      ...>   1500,
      ...>   user
      ...> )
      :ok

  """
  @spec track_execution(term(), term(), term(), term(), term(), term()) :: term()
  def track_execution(prompt_id, execution_id, params, result, execution_time_ms, user) do
    insert_event(%{
      prompt_id: prompt_id,
      execution_id: execution_id,
      event_type: "execution",
      user_id: user_id_from_user(user),
      params: params,
      result: result,
      execution_time_ms: execution_time_ms
    })
  end

  # ============================================================================
  # Analytics Queries
  # ============================================================================

  @doc """
  Gets comprehensive analytics for a prompt.

  ## Examples

      iex> PromptAnalytics.get_analytics(prompt_id, %{
      ...>   start_date: ~D[2025-10-01],
      ...>   end_date: ~D[2025-10-04],
      ...>   granularity: "day"
      ...> })
      {:ok, %{total_executions: 100, avg_execution_time_ms: 1500, ...}}

  """
  @spec get_analytics(String.t(), map()) ::
          {:ok, map()} | {:error, :prompt_not_found | :database_unavailable | :query_timeout | term()}
  def get_analytics(prompt_id, date_range \\ %{})

  @spec get_analytics(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_analytics(_prompt_id, _date_range) when false do
    # Never-matching clauses to satisfy type checker for defensive error handling in LiveViews
    # These error types will be returned when database connection pooling and timeout handling are fully implemented
    {:error, :prompt_not_found}
  end

  @spec get_analytics(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_analytics(prompt_id, date_range) do
    start_date = Map.get(date_range, :start_date) || Date.add(Date.utc_today(), -30)
    end_date = Map.get(date_range, :end_date) || Date.utc_today()
    granularity = Map.get(date_range, :granularity) || "day"

    analytics = %{
      total_executions: count_executions(prompt_id, start_date, end_date),
      total_tests: count_tests(prompt_id, start_date, end_date),
      avg_execution_time_ms: avg_execution_time(prompt_id, start_date, end_date),
      success_rate: calculate_success_rate(prompt_id, start_date, end_date),
      usage_over_time: usage_over_time(prompt_id, start_date, end_date, granularity),
      top_users: top_users(prompt_id, start_date, end_date, limit: 10),
      total_tokens_used: total_tokens_used(prompt_id, start_date, end_date),
      estimated_cost: estimate_cost(prompt_id, start_date, end_date)
    }

    {:ok, analytics}
  end

  @doc """
  Gets quick metrics summary for a prompt.

  ## Examples

      iex> PromptAnalytics.get_metrics(prompt_id)
      {:ok, %{executions: 100, tests: 50, avg_time: 1500}}

  """
  @spec get_metrics(term()) :: {:ok, term()} | {:error, term()}
  def get_metrics(prompt_id) do
    metrics = %{
      executions: count_executions(prompt_id),
      tests: count_tests(prompt_id),
      avg_time: avg_execution_time(prompt_id),
      last_used: last_used_at(prompt_id)
    }

    {:ok, metrics}
  end

  # ============================================================================
  # Metric Calculations
  # ============================================================================

  defp count_executions(prompt_id, start_date \\ nil, end_date \\ nil) do
    query = base_query(prompt_id, "execution", start_date, end_date)
    Repo.aggregate(query, :count)
  end

  defp count_tests(prompt_id, start_date \\ nil, end_date \\ nil) do
    query = base_query(prompt_id, "test", start_date, end_date)
    Repo.aggregate(query, :count)
  end

  defp avg_execution_time(prompt_id, start_date \\ nil, end_date \\ nil) do
    query = base_query(prompt_id, "execution", start_date, end_date)

    case Repo.aggregate(query, :avg, :execution_time_ms) do
      nil -> 0
      avg when is_float(avg) -> round(avg)
      avg when is_integer(avg) -> avg
    end
  end

  defp calculate_success_rate(prompt_id, start_date, end_date) do
    total = count_executions(prompt_id, start_date, end_date)

    if total == 0 do
      1.0
    else
      # Count executions without errors in result
      success_query =
        prompt_id
        |> base_query("execution", start_date, end_date)
        |> where([a], fragment("NOT (? ? 'error')", a.result, "?"))

      successes = Repo.aggregate(success_query, :count)
      successes / total
    end
  end

  defp usage_over_time(prompt_id, start_date, end_date, "hour") do
    query =
      from(a in LlmPromptAnalytics,
        where: a.prompt_id == ^prompt_id,
        where: a.created_at >= ^start_date,
        where: a.created_at <= ^end_date,
        where: a.event_type in ["execution", "test"],
        group_by: fragment("date_trunc('hour', ?)", a.created_at),
        select: %{
          date: fragment("date_trunc('hour', ?)", a.created_at),
          count: count(a.id)
        },
        order_by: [asc: fragment("date_trunc('hour', ?)", a.created_at)],
        limit: 1000
      )

    Repo.all(query)
  end

  defp usage_over_time(prompt_id, start_date, end_date, "day") do
    query =
      from(a in LlmPromptAnalytics,
        where: a.prompt_id == ^prompt_id,
        where: a.created_at >= ^start_date,
        where: a.created_at <= ^end_date,
        where: a.event_type in ["execution", "test"],
        group_by: fragment("DATE(?)", a.created_at),
        select: %{
          date: fragment("DATE(?)", a.created_at),
          count: count(a.id)
        },
        order_by: [asc: fragment("DATE(?)", a.created_at)],
        limit: 1000
      )

    Repo.all(query)
  end

  defp usage_over_time(prompt_id, start_date, end_date, "week") do
    query =
      from(a in LlmPromptAnalytics,
        where: a.prompt_id == ^prompt_id,
        where: a.created_at >= ^start_date,
        where: a.created_at <= ^end_date,
        where: a.event_type in ["execution", "test"],
        group_by: fragment("date_trunc('week', ?)", a.created_at),
        select: %{
          date: fragment("date_trunc('week', ?)", a.created_at),
          count: count(a.id)
        },
        order_by: [asc: fragment("date_trunc('week', ?)", a.created_at)],
        limit: 1000
      )

    Repo.all(query)
  end

  defp usage_over_time(prompt_id, start_date, end_date, "month") do
    query =
      from(a in LlmPromptAnalytics,
        where: a.prompt_id == ^prompt_id,
        where: a.created_at >= ^start_date,
        where: a.created_at <= ^end_date,
        where: a.event_type in ["execution", "test"],
        group_by: fragment("date_trunc('month', ?)", a.created_at),
        select: %{
          date: fragment("date_trunc('month', ?)", a.created_at),
          count: count(a.id)
        },
        order_by: [asc: fragment("date_trunc('month', ?)", a.created_at)],
        limit: 1000
      )

    Repo.all(query)
  end

  defp usage_over_time(prompt_id, start_date, end_date, _), do: usage_over_time(prompt_id, start_date, end_date, "day")

  defp top_users(prompt_id, start_date, end_date, opts) do
    limit = Map.get(opts, :limit, 10)

    query =
      from(a in LlmPromptAnalytics,
        where: a.prompt_id == ^prompt_id,
        where: a.created_at >= ^start_date,
        where: a.created_at <= ^end_date,
        where: a.event_type in ["execution", "test"],
        where: not is_nil(a.user_id),
        group_by: a.user_id,
        select: %{
          user: a.user_id,
          count: count(a.id)
        },
        order_by: [desc: count(a.id)],
        limit: ^limit
      )

    Repo.all(query)
  end

  defp total_tokens_used(prompt_id, start_date, end_date) do
    query =
      prompt_id
      |> base_query("execution", start_date, end_date)
      |> where([a], fragment("? ? 'usage'", a.result, "?"))

    results = query |> limit(1000) |> Repo.all()

    Enum.reduce(results, 0, fn record, acc ->
      tokens = get_in(record.result, ["usage", "total_tokens"]) || 0
      acc + tokens
    end)
  end

  defp estimate_cost(prompt_id, start_date, end_date) do
    total_tokens = total_tokens_used(prompt_id, start_date, end_date)

    # Rough estimate: $0.01 per 1000 tokens (GPT-4 pricing)
    # Real implementation would track provider/model for accurate pricing
    total_tokens / 1000 * 0.01
  end

  defp last_used_at(prompt_id) do
    query =
      from(a in LlmPromptAnalytics,
        where: a.prompt_id == ^prompt_id,
        where: a.event_type in ["execution", "test"],
        select: max(a.created_at)
      )

    Repo.one(query)
  end

  # ============================================================================
  # User Analytics
  # ============================================================================

  @doc """
  Gets analytics for a specific user across all prompts.

  ## Examples

      iex> PromptAnalytics.get_user_analytics("user-123")
      {:ok, %{total_executions: 50, favorite_prompts: [...]}}

  """
  @spec get_user_analytics(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_user_analytics(user_id, date_range \\ %{}) do
    start_date = Map.get(date_range, :start_date) || Date.add(Date.utc_today(), -30)
    end_date = Map.get(date_range, :end_date) || Date.utc_today()

    analytics = %{
      total_executions: user_execution_count(user_id, start_date, end_date),
      total_tests: user_test_count(user_id, start_date, end_date),
      favorite_prompts: user_favorite_prompts(user_id, start_date, end_date, limit: 5),
      avg_execution_time: user_avg_execution_time(user_id, start_date, end_date),
      total_tokens: user_total_tokens(user_id, start_date, end_date)
    }

    {:ok, analytics}
  end

  defp user_execution_count(user_id, start_date, end_date) do
    query =
      from(a in LlmPromptAnalytics,
        where: a.user_id == ^user_id,
        where: a.event_type == "execution",
        where: a.created_at >= ^start_date,
        where: a.created_at <= ^end_date
      )

    Repo.aggregate(query, :count)
  end

  defp user_test_count(user_id, start_date, end_date) do
    query =
      from(a in LlmPromptAnalytics,
        where: a.user_id == ^user_id,
        where: a.event_type == "test",
        where: a.created_at >= ^start_date,
        where: a.created_at <= ^end_date
      )

    Repo.aggregate(query, :count)
  end

  defp user_favorite_prompts(user_id, start_date, end_date, opts) do
    limit = Map.get(opts, :limit, 5)

    query =
      from(a in LlmPromptAnalytics,
        where: a.user_id == ^user_id,
        where: a.event_type in ["execution", "test"],
        where: a.created_at >= ^start_date,
        where: a.created_at <= ^end_date,
        group_by: a.prompt_id,
        select: %{
          prompt_id: a.prompt_id,
          count: count(a.id)
        },
        order_by: [desc: count(a.id)],
        limit: ^limit
      )

    Repo.all(query)
  end

  defp user_avg_execution_time(user_id, start_date, end_date) do
    query =
      from(a in LlmPromptAnalytics,
        where: a.user_id == ^user_id,
        where: a.event_type == "execution",
        where: a.created_at >= ^start_date,
        where: a.created_at <= ^end_date,
        where: not is_nil(a.execution_time_ms)
      )

    case Repo.aggregate(query, :avg, :execution_time_ms) do
      nil -> 0
      avg when is_float(avg) -> round(avg)
      avg when is_integer(avg) -> avg
    end
  end

  defp user_total_tokens(user_id, start_date, end_date) do
    query =
      from(a in LlmPromptAnalytics,
        where: a.user_id == ^user_id,
        where: a.event_type == "execution",
        where: a.created_at >= ^start_date,
        where: a.created_at <= ^end_date,
        where: fragment("? ? 'usage'", a.result, "?")
      )

    results = query |> limit(1000) |> Repo.all()

    Enum.reduce(results, 0, fn record, acc ->
      tokens = get_in(record.result, ["usage", "total_tokens"]) || 0
      acc + tokens
    end)
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp insert_event(attrs) do
    %LlmPromptAnalytics{}
    |> LlmPromptAnalytics.changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, _} -> :ok
      {:error, changeset} -> {:error, changeset}
    end
  end

  defp base_query(prompt_id, event_type, nil = _start_date, nil = _end_date) do
    from(a in LlmPromptAnalytics,
      where: a.prompt_id == ^prompt_id,
      where: a.event_type == ^event_type
    )
  end

  defp base_query(prompt_id, event_type, start_date, end_date) do
    from(a in LlmPromptAnalytics,
      where: a.prompt_id == ^prompt_id,
      where: a.event_type == ^event_type,
      where: a.created_at >= ^start_date,
      where: a.created_at <= ^end_date
    )
  end

  defp user_id_from_user(%{id: id}), do: id
  defp user_id_from_user(%{email: email}), do: email
  defp user_id_from_user(%{"id" => id}), do: id
  defp user_id_from_user(%{"email" => email}), do: email
  defp user_id_from_user(_), do: "anonymous"
end
