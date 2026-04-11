defmodule PrismaticIntelligence.Feedback.Loop do
  @moduledoc """
  GenServer implementing the feedback loop that drives system learning.

  The Feedback Loop subscribes to evaluation results, processes feedback
  items, updates agent profiles, adjusts strategy weights, and
  maintains a traceable history of all adaptations.

  ## Learning Mechanisms

  1. **Agent Weight Adjustment** - Updates agent accuracy and calibration
     in the AgentProfile.Registry based on evaluation results
  2. **Strategy Performance Tracking** - Tracks which strategies perform
     best in which contexts for future routing
  3. **Confidence Recalibration** - Adjusts confidence thresholds based on
     calibration error patterns
  4. **Historical Learning** - Maintains time-series of decision quality
     for trend detection

  ## Constraints

  - All updates are traceable (stored in ETS with timestamps)
  - No black-box learning - every adjustment has an explicit cause
  - Adjustments are bounded (no single feedback can shift weights by > 0.15)
  - History is retained for forensic analysis

  ## PubSub Topics

  - `"intelligence:feedback:applied"` - Feedback was applied to an agent
  - `"intelligence:feedback:trend"` - Trend detected in decision quality

  ## Examples

      alias PrismaticIntelligence.Feedback.Loop

      # Submit manual feedback
      Loop.submit_user_correction("dec-123", "agent-1", 0.1, %{reason: "correct"})

      # Get learning statistics
      stats = Loop.statistics()
      stats.total_feedback  # => 42
      stats.avg_adjustment  # => -0.02

  """

  use GenServer

  alias PrismaticIntelligence.AgentProfile.Registry, as: ProfileRegistry
  alias PrismaticIntelligence.Types.Feedback

  require Logger

  @ets_table :intelligence_feedback
  @pubsub PrismaticIntelligence.PubSub
  @max_adjustment 0.15
  @trend_window 20

  # Client API

  @doc """
  Starts the Feedback Loop.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Processes a feedback item from the evaluation pipeline.

  Applies the feedback to the responsible agent's profile and records
  the adjustment in the feedback history.

  ## Examples

      :ok = Loop.process_feedback(feedback)

  """
  @spec process_feedback(Feedback.t()) :: :ok
  def process_feedback(%Feedback{} = feedback) do
    GenServer.call(__MODULE__, {:process_feedback, feedback}, 15_000)
  end

  @doc """
  Submits a user correction for a decision.

  Creates feedback from user input and applies it through the standard
  feedback pipeline.

  ## Examples

      :ok = Loop.submit_user_correction("dec-123", "agent-1", 0.05, %{reason: "good call"})

  """
  @spec submit_user_correction(String.t(), String.t(), float(), map()) :: :ok
  def submit_user_correction(decision_id, agent_id, adjustment, context \\ %{}) do
    feedback = Feedback.from_user_correction(decision_id, agent_id, adjustment, context)
    process_feedback(feedback)
  end

  @doc """
  Returns feedback statistics and trends.

  ## Examples

      stats = Loop.statistics()
      stats.total_feedback
      stats.avg_adjustment
      stats.trend

  """
  @spec statistics() :: map()
  def statistics do
    GenServer.call(__MODULE__, :statistics, 15_000)
  end

  @doc """
  Returns the strategy performance summary.

  Shows which strategies are performing best based on feedback.

  ## Examples

      perf = Loop.strategy_performance()
      # => %{bayesian: %{accuracy: 0.85, count: 42}, ...}

  """
  @spec strategy_performance() :: map()
  def strategy_performance do
    GenServer.call(__MODULE__, :strategy_performance, 15_000)
  end

  @doc """
  Returns recent feedback history.
  """
  @spec recent_feedback(keyword()) :: [Feedback.t()]
  def recent_feedback(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    @ets_table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, feedback} -> feedback end)
    |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
    |> Enum.take(limit)
  end

  # Server Callbacks

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    table = :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Subscribe to evaluation results
    if Process.whereis(@pubsub) do
      Phoenix.PubSub.subscribe(@pubsub, "intelligence:evaluation:completed")
    end

    Logger.info("[Intelligence.Feedback.Loop] Started")

    :telemetry.execute(
      [:prismatic_intelligence, :feedback, :started],
      %{},
      %{module: __MODULE__}
    )

    {:ok,
     %{
       table: table,
       total_feedback: 0,
       total_adjustment: 0.0,
       recent_adjustments: [],
       strategy_stats: %{}
     }}
  end

  @impl true
  def handle_call({:process_feedback, feedback}, _from, state) do
    # Bound the adjustment to prevent catastrophic weight shifts
    bounded_adjustment = bound_adjustment(feedback.adjustment)
    bounded_feedback = %{feedback | adjustment: bounded_adjustment}

    # Apply to agent profile
    ProfileRegistry.apply_feedback(bounded_feedback)

    # Mark as applied
    applied = Feedback.mark_applied(bounded_feedback)

    # Store in feedback history
    :ets.insert(@ets_table, {applied.id, applied})

    # Update strategy stats
    new_strategy_stats = update_strategy_stats(state.strategy_stats, feedback)

    # Broadcast
    broadcast("intelligence:feedback:applied", %{
      feedback: applied,
      agent_id: feedback.agent_id,
      adjustment: bounded_adjustment
    })

    # Telemetry
    :telemetry.execute(
      [:prismatic_intelligence, :feedback, :applied],
      %{adjustment: bounded_adjustment},
      %{
        agent_id: feedback.agent_id,
        source: feedback.source,
        failure_class: feedback.failure_class
      }
    )

    # Check for trends
    recent = [bounded_adjustment | state.recent_adjustments] |> Enum.take(@trend_window)
    detect_and_report_trends(recent)

    new_state = %{
      state
      | total_feedback: state.total_feedback + 1,
        total_adjustment: state.total_adjustment + bounded_adjustment,
        recent_adjustments: recent,
        strategy_stats: new_strategy_stats
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:statistics, _from, state) do
    total = state.total_feedback

    avg_adjustment = if total > 0, do: state.total_adjustment / total, else: 0.0

    trend = compute_trend(state.recent_adjustments)

    stats = %{
      total_feedback: total,
      avg_adjustment: avg_adjustment,
      trend: trend,
      recent_window_size: length(state.recent_adjustments),
      strategy_stats: state.strategy_stats
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:strategy_performance, _from, state) do
    {:reply, state.strategy_stats, state}
  end

  @impl true
  def handle_info({:evaluation, %{feedback: feedback}}, state) when not is_nil(feedback) do
    # Auto-process feedback from evaluation pipeline
    {:reply, :ok, new_state} = handle_call({:process_feedback, feedback}, nil, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private

  @spec bound_adjustment(float()) :: float()
  defp bound_adjustment(adjustment) do
    max(-@max_adjustment, min(@max_adjustment, adjustment))
  end

  @spec update_strategy_stats(map(), Feedback.t()) :: map()
  defp update_strategy_stats(stats, feedback) do
    # Extract strategy from context or decision metadata
    strategy = Map.get(feedback.context, :strategy, :unknown)

    is_positive = feedback.adjustment >= 0.0

    Map.update(
      stats,
      strategy,
      %{
        count: 1,
        positive: if(is_positive, do: 1, else: 0),
        negative: if(is_positive, do: 0, else: 1),
        total_adjustment: feedback.adjustment
      },
      fn prev ->
        %{
          prev
          | count: prev.count + 1,
            positive: prev.positive + if(is_positive, do: 1, else: 0),
            negative: prev.negative + if(is_positive, do: 0, else: 1),
            total_adjustment: prev.total_adjustment + feedback.adjustment
        }
      end
    )
  end

  @spec compute_trend([float()]) :: atom()
  defp compute_trend([]), do: :insufficient_data
  defp compute_trend(adjustments) when length(adjustments) < 5, do: :insufficient_data

  defp compute_trend(adjustments) do
    avg = Enum.sum(adjustments) / length(adjustments)

    cond do
      avg > 0.03 -> :improving
      avg < -0.03 -> :degrading
      true -> :stable
    end
  end

  @spec detect_and_report_trends([float()]) :: :ok
  defp detect_and_report_trends(recent) when length(recent) >= @trend_window do
    trend = compute_trend(recent)

    if trend == :degrading do
      Logger.warning("[Intelligence.Feedback] Degrading trend detected in recent decisions")

      broadcast("intelligence:feedback:trend", %{
        trend: :degrading,
        window: length(recent),
        avg_adjustment: Enum.sum(recent) / length(recent)
      })
    end

    :ok
  end

  defp detect_and_report_trends(_recent), do: :ok

  @spec broadcast(String.t(), map()) :: :ok
  defp broadcast(topic, payload) do
    if Process.whereis(@pubsub) do
      Phoenix.PubSub.broadcast(@pubsub, topic, {:feedback, payload})
    end

    :ok
  end
end
