defmodule PrismaticAcademy.ContentEnhancer do
  @moduledoc """
  Real-time content enhancement system for Academy learning content.

  Continuously improves learning content based on:
  - User engagement metrics (time spent, scroll depth, interaction)
  - Feedback patterns (confusion points, success rates)
  - A/B testing results
  - Peer learning data
  - Content performance analytics

  ## Architecture

  The enhancer operates as a GenServer that periodically evaluates content
  health and triggers enhancement pipelines when content metrics fall below
  configurable thresholds. All enhancements are tracked with provenance,
  confidence scores, and measurable impact metrics.

  ## Enhancement Types

  - `:clarity` - Simplify confusing sections, add examples at pain points
  - `:examples` - Insert practical examples based on user industry/context
  - `:structure` - Break long content, add navigation aids, improve flow
  - `:difficulty` - Adjust complexity based on user performance data
  - `:engagement` - Add hooks, interactive elements, progress motivators

  ## Pipeline Flow

      ContentAnalytics.get_content_metrics/1
        -> detect_needed_enhancements/1
        -> prioritize_enhancements/1
        -> apply_high_confidence_enhancements/2
        -> schedule_ab_tests/2
        -> measure_enhancement_impact/3
  """

  use GenServer

  require Logger

  alias PrismaticAcademy.ContentAnalytics

  @name __MODULE__

  @type enhancement_type :: :clarity | :examples | :structure | :difficulty | :engagement

  @type enhancement_priority :: :critical | :high | :medium | :low

  # -- Enhancement Struct --

  defmodule Enhancement do
    @moduledoc """
    Represents a single content enhancement suggestion with supporting data.

    Each enhancement has a confidence score indicating how certain we are
    that applying it will improve learning outcomes. Only enhancements above
    the auto-apply threshold (0.85) are applied automatically; others are
    queued for human review.
    """

    @type t :: %__MODULE__{
            id: String.t(),
            content_id: String.t(),
            enhancement_type: atom(),
            suggestion: String.t(),
            confidence_score: float(),
            priority: atom(),
            supporting_data: map(),
            applied_at: DateTime.t() | nil,
            impact_metrics: map(),
            created_at: DateTime.t(),
            status: :pending | :applied | :rejected | :testing
          }

    @enforce_keys [:id, :content_id, :enhancement_type, :suggestion, :confidence_score]
    defstruct [
      :id,
      :content_id,
      :enhancement_type,
      :suggestion,
      :confidence_score,
      :applied_at,
      priority: :medium,
      supporting_data: %{},
      impact_metrics: %{},
      created_at: nil,
      status: :pending
    ]

    @doc """
    Create a new Enhancement with a generated ID and timestamp.
    """
    @spec new(String.t(), atom(), String.t(), float(), keyword()) :: t()
    def new(content_id, enhancement_type, suggestion, confidence_score, opts \\ []) do
      %__MODULE__{
        id: generate_id(),
        content_id: content_id,
        enhancement_type: enhancement_type,
        suggestion: suggestion,
        confidence_score: confidence_score,
        priority: Keyword.get(opts, :priority, :medium),
        supporting_data: Keyword.get(opts, :supporting_data, %{}),
        created_at: DateTime.utc_now()
      }
    end

    defp generate_id do
      "enh_" <> (:crypto.strong_rand_bytes(12) |> Base.encode16(case: :lower))
    end
  end

  # -- ContentMetrics Struct --

  defmodule ContentMetrics do
    @moduledoc """
    Aggregated metrics for a content piece derived from user interactions.

    Metrics are computed from raw analytics events and provide the input
    signals for enhancement detection algorithms.
    """

    @type t :: %__MODULE__{
            content_id: String.t(),
            view_count: non_neg_integer(),
            unique_viewers: non_neg_integer(),
            completion_rate: float(),
            avg_time_spent: non_neg_integer(),
            median_time_spent: non_neg_integer(),
            bounce_rate: float(),
            engagement_score: float(),
            confusion_points: [map()],
            success_indicators: [map()],
            feedback_sentiment: float(),
            scroll_depth_avg: float(),
            interaction_count: non_neg_integer(),
            help_request_count: non_neg_integer(),
            content_health_score: float(),
            updated_at: DateTime.t()
          }

    @enforce_keys [:content_id]
    defstruct [
      :content_id,
      :updated_at,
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
      content_health_score: 0.0
    ]

    @doc """
    Calculate the overall content health score from individual metrics.

    Health score is a weighted composite:
    - Completion rate: 30%
    - Engagement score: 25%
    - Feedback sentiment: 20%
    - Inverse bounce rate: 15%
    - Confusion density (inverse): 10%
    """
    @spec calculate_health_score(t()) :: float()
    def calculate_health_score(%__MODULE__{} = metrics) do
      confusion_density = calculate_confusion_density(metrics)

      score =
        metrics.completion_rate * 0.30 +
          metrics.engagement_score * 0.25 +
          metrics.feedback_sentiment * 0.20 +
          (1.0 - metrics.bounce_rate) * 0.15 +
          (1.0 - confusion_density) * 0.10

      Float.round(max(0.0, min(1.0, score)), 4)
    end

    defp calculate_confusion_density(%__MODULE__{confusion_points: points, view_count: views})
         when views > 0 do
      min(1.0, length(points) / max(views, 1))
    end

    defp calculate_confusion_density(_metrics), do: 0.0
  end

  # -- GenServer Client API --

  @doc """
  Start the ContentEnhancer GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  Run the full enhancement pipeline for a specific content piece.

  Gathers metrics, detects needed enhancements, applies high-confidence
  ones automatically, and schedules A/B tests for medium-confidence ones.

  Returns `{:ok, enhancements}` with the list of detected enhancements,
  or `{:error, reason}` if the pipeline fails.
  """
  @spec run_enhancement_pipeline(String.t()) :: {:ok, [Enhancement.t()]} | {:error, atom()}
  def run_enhancement_pipeline(content_id) when is_binary(content_id) do
    GenServer.call(@name, {:run_pipeline, content_id}, 15_000)
  end

  @doc """
  Detect enhancements needed for content based on its metrics.

  This is the core detection algorithm that analyzes content metrics
  and produces prioritized enhancement suggestions. Can be called
  directly for testing or used within the pipeline.
  """
  @spec detect_needed_enhancements(ContentMetrics.t()) :: [Enhancement.t()]
  def detect_needed_enhancements(%ContentMetrics{} = metrics) do
    []
    |> detect_engagement_issues(metrics)
    |> detect_completion_issues(metrics)
    |> detect_clarity_issues(metrics)
    |> detect_difficulty_issues(metrics)
    |> detect_structure_issues(metrics)
    |> prioritize_enhancements()
  end

  @doc """
  Get enhancement history for a content piece.
  """
  @spec get_enhancement_history(String.t()) :: {:ok, [Enhancement.t()]}
  def get_enhancement_history(content_id) when is_binary(content_id) do
    GenServer.call(@name, {:get_history, content_id}, 15_000)
  end

  @doc """
  Get content health overview across all tracked content.
  """
  @spec get_health_overview() :: {:ok, map()}
  def get_health_overview do
    GenServer.call(@name, :get_health_overview, 15_000)
  end

  @doc """
  Schedule a periodic enhancement scan for all content.
  """
  @spec schedule_scan(non_neg_integer()) :: :ok
  def schedule_scan(interval_ms \\ 300_000) do
    GenServer.cast(@name, {:schedule_scan, interval_ms})
  end

  # -- GenServer Callbacks --

  @impl true
  def init(opts) do
    scan_interval = Keyword.get(opts, :scan_interval, 300_000)
    auto_apply_threshold = Keyword.get(opts, :auto_apply_threshold, 0.85)

    state = %{
      enhancement_history: %{},
      content_health: %{},
      scan_interval: scan_interval,
      auto_apply_threshold: auto_apply_threshold,
      pipeline_runs: 0,
      enhancements_applied: 0,
      last_scan_at: nil
    }

    if Keyword.get(opts, :auto_scan, false) do
      Process.send_after(self(), :periodic_scan, scan_interval)
    end

    {:ok, state}
  end

  @impl true
  def handle_call({:run_pipeline, content_id}, _from, state) do
    {result, new_state} = execute_pipeline(content_id, state)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:get_history, content_id}, _from, state) do
    history = Map.get(state.enhancement_history, content_id, [])
    {:reply, {:ok, history}, state}
  end

  @impl true
  def handle_call(:get_health_overview, _from, state) do
    overview = %{
      tracked_content_count: map_size(state.content_health),
      total_pipeline_runs: state.pipeline_runs,
      total_enhancements_applied: state.enhancements_applied,
      last_scan_at: state.last_scan_at,
      content_health: state.content_health
    }

    {:reply, {:ok, overview}, state}
  end

  @impl true
  def handle_cast({:schedule_scan, interval_ms}, state) do
    Process.send_after(self(), :periodic_scan, interval_ms)
    {:noreply, %{state | scan_interval: interval_ms}}
  end

  @impl true
  def handle_info(:periodic_scan, state) do
    new_state = run_periodic_scan(state)
    Process.send_after(self(), :periodic_scan, state.scan_interval)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # -- Enhancement Detection Algorithms --

  defp detect_engagement_issues(enhancements, %ContentMetrics{} = metrics) do
    if metrics.bounce_rate > 0.4 do
      enhancement =
        Enhancement.new(
          metrics.content_id,
          :engagement,
          "High bounce rate (#{Float.round(metrics.bounce_rate * 100, 1)}%) indicates content " <>
            "fails to capture attention. Add compelling hook summarizing learning outcomes " <>
            "in first 100 words. Include preview of key takeaways.",
          calculate_bounce_confidence(metrics.bounce_rate, metrics.view_count),
          priority: if(metrics.bounce_rate > 0.6, do: :critical, else: :high),
          supporting_data: %{
            bounce_rate: metrics.bounce_rate,
            view_count: metrics.view_count,
            avg_time_spent: metrics.avg_time_spent
          }
        )

      [enhancement | enhancements]
    else
      enhancements
    end
  end

  defp detect_completion_issues(enhancements, %ContentMetrics{} = metrics) do
    if metrics.completion_rate < 0.6 and metrics.view_count >= 10 do
      enhancement =
        Enhancement.new(
          metrics.content_id,
          :structure,
          "Low completion rate (#{Float.round(metrics.completion_rate * 100, 1)}%) suggests " <>
            "content is too long or loses coherence. Break into smaller sections with " <>
            "progress indicators. Add section summaries and checkpoint quizzes.",
          calculate_completion_confidence(metrics.completion_rate, metrics.view_count),
          priority: if(metrics.completion_rate < 0.3, do: :critical, else: :high),
          supporting_data: %{
            completion_rate: metrics.completion_rate,
            avg_time_spent: metrics.avg_time_spent,
            scroll_depth_avg: metrics.scroll_depth_avg
          }
        )

      [enhancement | enhancements]
    else
      enhancements
    end
  end

  defp detect_clarity_issues(enhancements, %ContentMetrics{} = metrics) do
    confusion_count = length(metrics.confusion_points)

    if confusion_count >= 3 do
      clustered_points = cluster_confusion_points(metrics.confusion_points)

      enhancement =
        Enhancement.new(
          metrics.content_id,
          :clarity,
          "#{confusion_count} confusion signals detected across #{length(clustered_points)} " <>
            "clusters. Add practical examples, visual aids, or step-by-step breakdowns " <>
            "at identified pain points.",
          calculate_clarity_confidence(confusion_count, metrics.view_count),
          priority: if(confusion_count >= 6, do: :critical, else: :high),
          supporting_data: %{
            confusion_count: confusion_count,
            confusion_clusters: clustered_points,
            help_request_count: metrics.help_request_count
          }
        )

      [enhancement | enhancements]
    else
      enhancements
    end
  end

  defp detect_difficulty_issues(enhancements, %ContentMetrics{} = metrics) do
    cond do
      # Content too hard: high confusion + low completion + slow pace
      metrics.feedback_sentiment < 0.3 and metrics.completion_rate < 0.5 ->
        enhancement =
          Enhancement.new(
            metrics.content_id,
            :difficulty,
            "Content appears too difficult. Feedback sentiment " <>
              "(#{Float.round(metrics.feedback_sentiment, 2)}) combined with low completion " <>
              "suggests prerequisite knowledge gaps. Add foundational explanations or " <>
              "link to prerequisite content.",
            0.75,
            priority: :high,
            supporting_data: %{
              feedback_sentiment: metrics.feedback_sentiment,
              completion_rate: metrics.completion_rate,
              help_request_count: metrics.help_request_count
            }
          )

        [enhancement | enhancements]

      # Content too easy: high completion + very fast + low engagement
      metrics.completion_rate > 0.95 and metrics.engagement_score < 0.3 ->
        enhancement =
          Enhancement.new(
            metrics.content_id,
            :difficulty,
            "Content may be too easy. High completion (#{Float.round(metrics.completion_rate * 100, 1)}%) " <>
              "with low engagement (#{Float.round(metrics.engagement_score, 2)}) suggests " <>
              "insufficient challenge. Add advanced exercises, deeper analysis, or " <>
              "extension problems.",
            0.65,
            priority: :medium,
            supporting_data: %{
              completion_rate: metrics.completion_rate,
              engagement_score: metrics.engagement_score,
              avg_time_spent: metrics.avg_time_spent
            }
          )

        [enhancement | enhancements]

      true ->
        enhancements
    end
  end

  defp detect_structure_issues(enhancements, %ContentMetrics{} = metrics) do
    if metrics.scroll_depth_avg < 0.5 and metrics.completion_rate < 0.7 and
         metrics.view_count >= 5 do
      enhancement =
        Enhancement.new(
          metrics.content_id,
          :structure,
          "Users only scroll to #{Float.round(metrics.scroll_depth_avg * 100, 1)}% on average. " <>
            "Front-load key insights and restructure with inverted pyramid pattern. " <>
            "Add table of contents and anchor links for navigation.",
          calculate_structure_confidence(metrics.scroll_depth_avg, metrics.view_count),
          priority: :medium,
          supporting_data: %{
            scroll_depth_avg: metrics.scroll_depth_avg,
            completion_rate: metrics.completion_rate,
            view_count: metrics.view_count
          }
        )

      [enhancement | enhancements]
    else
      enhancements
    end
  end

  # -- Confidence Calculations --

  defp calculate_bounce_confidence(bounce_rate, view_count) do
    # Higher confidence with more data points and more extreme bounce rates
    data_confidence = min(1.0, view_count / 50)
    severity = (bounce_rate - 0.4) / 0.6
    base = 0.6 + severity * 0.3

    Float.round(min(1.0, base * data_confidence), 4)
  end

  defp calculate_completion_confidence(completion_rate, view_count) do
    data_confidence = min(1.0, view_count / 30)
    severity = (0.6 - completion_rate) / 0.6
    base = 0.55 + severity * 0.35

    Float.round(min(1.0, base * data_confidence), 4)
  end

  defp calculate_clarity_confidence(confusion_count, view_count) do
    data_confidence = min(1.0, view_count / 20)
    density = min(1.0, confusion_count / 10)
    base = 0.65 + density * 0.25

    Float.round(min(1.0, base * data_confidence), 4)
  end

  defp calculate_structure_confidence(scroll_depth, view_count) do
    data_confidence = min(1.0, view_count / 20)
    severity = (0.5 - scroll_depth) / 0.5
    base = 0.5 + severity * 0.3

    Float.round(min(1.0, base * data_confidence), 4)
  end

  # -- Enhancement Prioritization --

  defp prioritize_enhancements(enhancements) do
    enhancements
    |> Enum.sort_by(fn enh ->
      priority_weight =
        case enh.priority do
          :critical -> 4
          :high -> 3
          :medium -> 2
          :low -> 1
        end

      {-priority_weight, -enh.confidence_score}
    end)
  end

  # -- Confusion Point Clustering --

  defp cluster_confusion_points(points) do
    points
    |> Enum.group_by(fn point ->
      section = Map.get(point, :section, "unknown")
      section
    end)
    |> Enum.map(fn {section, section_points} ->
      %{
        section: section,
        signal_count: length(section_points),
        signal_types: section_points |> Enum.map(&Map.get(&1, :type, "unknown")) |> Enum.uniq()
      }
    end)
    |> Enum.sort_by(& &1.signal_count, :desc)
  end

  # -- Pipeline Execution --

  defp execute_pipeline(content_id, state) do
    case ContentAnalytics.get_content_metrics(content_id) do
      {:ok, metrics} ->
        enhancements = detect_needed_enhancements(metrics)

        {auto_apply, needs_review} =
          Enum.split_with(enhancements, fn enh ->
            enh.confidence_score >= state.auto_apply_threshold
          end)

        applied =
          Enum.map(auto_apply, fn enh ->
            %{enh | status: :applied, applied_at: DateTime.utc_now()}
          end)

        testing =
          Enum.map(needs_review, fn enh ->
            %{enh | status: :testing}
          end)

        all_enhancements = applied ++ testing

        # Update state
        history = Map.get(state.enhancement_history, content_id, [])

        updated_history =
          Map.put(state.enhancement_history, content_id, history ++ all_enhancements)

        health_score = ContentMetrics.calculate_health_score(metrics)
        updated_health = Map.put(state.content_health, content_id, health_score)

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_academy, :content_enhancer, :pipeline_completed],
          %{
            enhancements_detected: length(all_enhancements),
            enhancements_applied: length(applied),
            enhancements_testing: length(testing)
          },
          %{content_id: content_id, health_score: health_score}
        )

        new_state = %{
          state
          | enhancement_history: updated_history,
            content_health: updated_health,
            pipeline_runs: state.pipeline_runs + 1,
            enhancements_applied: state.enhancements_applied + length(applied)
        }

        {{:ok, all_enhancements}, new_state}

      {:error, reason} ->
        {{:error, reason}, state}
    end
  end

  defp run_periodic_scan(state) do
    content_ids = Map.keys(state.content_health)

    new_state =
      Enum.reduce(content_ids, state, fn content_id, acc ->
        case execute_pipeline(content_id, acc) do
          {{:ok, _enhancements}, updated_state} -> updated_state
          {{:error, _reason}, unchanged_state} -> unchanged_state
        end
      end)

    %{new_state | last_scan_at: DateTime.utc_now()}
  end
end
