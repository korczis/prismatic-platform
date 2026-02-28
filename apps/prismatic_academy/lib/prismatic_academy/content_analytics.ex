defmodule PrismaticAcademy.ContentAnalytics do
  @moduledoc """
  Analytics collection and aggregation for learning content.

  Tracks user interactions, engagement metrics, confusion signals,
  and success outcomes. Provides aggregated metrics for the
  ContentEnhancer pipeline.
  """

  # ContentMetrics is defined inside PrismaticAcademy.ContentEnhancer
  alias PrismaticAcademy.ContentEnhancer.ContentMetrics

  @doc """
  Retrieve aggregated content metrics for a given content ID.

  Returns engagement metrics, completion rates, confusion points,
  and success indicators that the ContentEnhancer uses to detect
  needed improvements.
  """
  @spec get_content_metrics(String.t()) :: {:ok, ContentMetrics.t()} | {:error, atom()}
  def get_content_metrics(content_id) when is_binary(content_id) do
    if :ets.whereis(metrics_table()) == :undefined do
      {:error, :not_initialized}
    else
      case :ets.lookup(metrics_table(), content_id) do
        [{^content_id, metrics}] ->
          {:ok, metrics}

        [] ->
          {:ok, default_metrics(content_id)}
      end
    end
  end

  @doc """
  Track a user interaction with content.

  ## Interaction types
  - `:view` — content was viewed
  - `:scroll` — user scrolled through content
  - `:click` — user clicked an interactive element
  - `:copy` — user copied code or text
  - `:bookmark` — user bookmarked content
  """
  @spec track_interaction(String.t(), String.t(), atom(), map()) :: :ok
  def track_interaction(user_id, content_id, interaction_type, metadata \\ %{})
      when is_binary(user_id) and is_binary(content_id) and is_atom(interaction_type) do
    metrics = get_or_init_metrics(content_id)

    updated =
      case interaction_type do
        :view -> %{metrics | view_count: metrics.view_count + 1}
        _ -> metrics
      end
      |> Map.put(:updated_at, DateTime.utc_now())

    :ets.insert(metrics_table(), {content_id, updated})

    :telemetry.execute(
      [:prismatic_academy, :content_analytics, :interaction],
      %{count: 1},
      %{user_id: user_id, content_id: content_id, type: interaction_type, metadata: metadata}
    )

    :ok
  end

  @doc """
  Record engagement metrics such as scroll depth and time spent.
  """
  @spec record_engagement(String.t(), String.t(), map()) :: :ok
  def record_engagement(user_id, content_id, engagement_data)
      when is_binary(user_id) and is_binary(content_id) do
    metrics = get_or_init_metrics(content_id)
    time_spent = Map.get(engagement_data, :time_spent_seconds, 0)

    updated_avg =
      if metrics.view_count > 0 do
        (metrics.avg_time_spent * (metrics.view_count - 1) + time_spent) / metrics.view_count
      else
        time_spent * 1.0
      end

    engagement_score =
      calculate_engagement_score(
        Map.get(engagement_data, :scroll_depth, 0),
        time_spent,
        Map.get(engagement_data, :interactions, 0)
      )

    updated = %{
      metrics
      | avg_time_spent: round(updated_avg),
        engagement_score: engagement_score,
        scroll_depth_avg: Map.get(engagement_data, :scroll_depth, 0) * 1.0,
        interaction_count: metrics.interaction_count + Map.get(engagement_data, :interactions, 0),
        updated_at: DateTime.utc_now()
    }

    :ets.insert(metrics_table(), {content_id, updated})
    :ok
  end

  @doc """
  Record a confusion signal — a point where a user struggled.
  """
  @spec record_confusion_signal(String.t(), String.t(), atom(), map()) :: :ok
  def record_confusion_signal(user_id, content_id, signal_type, context)
      when is_binary(user_id) and is_binary(content_id) do
    metrics = get_or_init_metrics(content_id)

    point = %{
      type: signal_type,
      section: Map.get(context, :section),
      timestamp: DateTime.utc_now(),
      user_id: user_id
    }

    updated = %{
      metrics
      | confusion_points: [point | metrics.confusion_points],
        updated_at: DateTime.utc_now()
    }

    :ets.insert(metrics_table(), {content_id, updated})
    :ok
  end

  @doc """
  Record a successful learning outcome.
  """
  @spec record_success_signal(String.t(), String.t(), map()) :: :ok
  def record_success_signal(user_id, content_id, outcome_data)
      when is_binary(user_id) and is_binary(content_id) do
    metrics = get_or_init_metrics(content_id)

    indicator = %{
      outcome: Map.get(outcome_data, :outcome, :completed),
      confidence: Map.get(outcome_data, :confidence, 1.0),
      timestamp: DateTime.utc_now(),
      user_id: user_id
    }

    completed = metrics.view_count > 0

    new_completion_rate =
      if completed do
        successes = length(metrics.success_indicators) + 1
        total = metrics.view_count
        min(successes / total, 1.0)
      else
        metrics.completion_rate
      end

    updated = %{
      metrics
      | success_indicators: [indicator | metrics.success_indicators],
        completion_rate: new_completion_rate,
        updated_at: DateTime.utc_now()
    }

    :ets.insert(metrics_table(), {content_id, updated})
    :ok
  end

  @doc """
  Initialize the ETS table for content metrics.
  Called during application startup.
  """
  @spec init() :: :ok
  def init do
    if :ets.whereis(metrics_table()) == :undefined do
      :ets.new(metrics_table(), [:named_table, :public, :set, read_concurrency: true])
    end

    :ok
  end

  # -- Private --

  defp metrics_table, do: :prismatic_academy_content_metrics

  defp get_or_init_metrics(content_id) do
    case :ets.lookup(metrics_table(), content_id) do
      [{^content_id, metrics}] -> metrics
      [] -> default_metrics(content_id)
    end
  end

  defp default_metrics(content_id) do
    %ContentMetrics{
      content_id: content_id,
      view_count: 0,
      unique_viewers: 0,
      completion_rate: 0.0,
      avg_time_spent: 0,
      median_time_spent: 0,
      bounce_rate: 0.0,
      engagement_score: 0.0,
      confusion_points: [],
      success_indicators: [],
      feedback_sentiment: 0.5,
      scroll_depth_avg: 0.0,
      interaction_count: 0,
      help_request_count: 0,
      content_health_score: 0.0,
      updated_at: DateTime.utc_now()
    }
  end

  defp calculate_engagement_score(scroll_depth, time_spent, interactions) do
    scroll_score = min(scroll_depth / 100.0, 1.0) * 0.3
    time_score = min(time_spent / 300.0, 1.0) * 0.4
    interaction_score = min(interactions / 5.0, 1.0) * 0.3

    Float.round(scroll_score + time_score + interaction_score, 3)
  end
end
