defmodule Prismatic.Transcendence.Metrics do
  @moduledoc """
  TRANSCENDENCE METRICS SYSTEM - Beyond 100/100 Quality Measurement

  This module implements revolutionary metrics for measuring platform transcendence
  in dimensions beyond conventional quality scoring. While the platform maintains
  100/100 quality as a baseline, transcendence metrics capture innovation,
  emergence, meta-intelligence, and cross-domain synthesis.

  ## Transcendence Score Architecture

  ```
  Traditional:    Quality Score [0, 100] (MAXED at 100)
  Transcendence:  Innovation Score [100, infinity) (UNBOUNDED)

  TRANSCENDENCE SCORE = 100 (baseline) + Sum of:
    - Innovation Velocity Index:     [0-25] (breakthrough frequency)
    - Emergence Complexity Index:    [0-25] (autonomous behavior depth)
    - Meta-Intelligence Index:       [0-25] (self-improvement capability)
    - Cross-Domain Synthesis Index:  [0-25] (integration efficiency)
  ```

  ## Components

  1. **Innovation Detection** - Track breakthrough vs incremental improvements
  2. **Emergence Monitoring** - Measure autonomous behavior complexity
  3. **Meta-Evolution Tracking** - Parameter optimization effectiveness
  4. **Synthesis Analysis** - Cross-system integration success rates

  ## Integration Points

  - SEADF Quality Guardian (baseline preservation)
  - UltimateEvolutionEngine (meta-evolution metrics)
  - CrossDomainInnovator (synthesis metrics)
  - Mycelial Network (emergence metrics)

  ## Usage

      # Get current transcendence score
      {:ok, score} = Prismatic.Transcendence.Metrics.get_transcendence_score()

      # Start real-time monitoring
      {:ok, _pid} = Prismatic.Transcendence.Metrics.start_link()

      # Get component breakdown
      {:ok, breakdown} = Prismatic.Transcendence.Metrics.get_component_breakdown()

      # Record an innovation event
      :ok = Prismatic.Transcendence.Metrics.record_innovation_event(event)

  """

  use GenServer
  require Logger

  alias Prismatic.SEADF.QualityGuardian
  alias Prismatic.SEADF.CrossDomainInnovator
  alias Prismatic.Evolution.UltimateEvolutionEngine

  @vsn "1.0.0"

  # Component weight configuration
  @innovation_velocity_weight 25
  @emergence_complexity_weight 25
  @meta_intelligence_weight 25
  @cross_domain_synthesis_weight 25

  # Measurement intervals
  @metrics_collection_interval_ms 60_000
  @history_retention_limit 1000
  # Emergence detection window (5 minutes) - used for filtering recent patterns
  @emergence_detection_window_ms 300_000
  # Suppress unused warning - kept for future use in emergence pattern analysis
  _ = @emergence_detection_window_ms

  # Breakthrough classification thresholds
  @breakthrough_threshold 0.15
  @incremental_threshold 0.05

  # State structure
  defstruct [
    :transcendence_score,
    :component_scores,
    :innovation_events,
    :emergence_patterns,
    :meta_evolution_history,
    :synthesis_metrics,
    :baseline_quality,
    :started_at,
    :last_update,
    :score_history,
    :hooks
  ]

  @type innovation_event :: %{
          id: String.t(),
          type: :breakthrough | :incremental | :maintenance,
          domain: atom(),
          magnitude: float(),
          description: String.t(),
          timestamp: DateTime.t(),
          patterns_involved: list(),
          autonomous: boolean()
        }

  @type emergence_pattern :: %{
          id: String.t(),
          complexity_level: 1..5,
          self_organizing: boolean(),
          cross_domain: boolean(),
          first_detected: DateTime.t(),
          occurrence_count: non_neg_integer(),
          propagation_depth: non_neg_integer()
        }

  @type transcendence_score :: %{
          total: float(),
          baseline: float(),
          innovation_velocity: float(),
          emergence_complexity: float(),
          meta_intelligence: float(),
          cross_domain_synthesis: float(),
          calculated_at: DateTime.t()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the Transcendence Metrics collector.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get the current transcendence score with all components.

  Returns a comprehensive score that includes the 100/100 baseline plus
  transcendence dimensions (innovation, emergence, meta-intelligence, synthesis).
  """
  @spec get_transcendence_score() :: {:ok, transcendence_score()} | {:error, term()}
  def get_transcendence_score do
    GenServer.call(__MODULE__, :get_transcendence_score, 10_000)
  end

  @doc """
  Get detailed component breakdown for each transcendence dimension.
  """
  @spec get_component_breakdown() :: {:ok, map()} | {:error, term()}
  def get_component_breakdown do
    GenServer.call(__MODULE__, :get_component_breakdown, 10_000)
  end

  @doc """
  Record an innovation event for metrics tracking.

  Innovation events are classified as:
  - `:breakthrough` - Novel pattern discovery (>15% improvement)
  - `:incremental` - Iterative improvement (5-15% improvement)
  - `:maintenance` - Quality preservation (<5% improvement)
  """
  @spec record_innovation_event(map()) :: :ok | {:error, term()}
  def record_innovation_event(event) do
    GenServer.cast(__MODULE__, {:record_innovation, event})
  end

  @doc """
  Record an emergence pattern detection.

  Emergence patterns represent self-organizing behaviors that arise
  from system interactions without explicit programming.
  """
  @spec record_emergence_pattern(map()) :: :ok | {:error, term()}
  def record_emergence_pattern(pattern) do
    GenServer.cast(__MODULE__, {:record_emergence, pattern})
  end

  @doc """
  Get innovation velocity metrics.

  Returns the rate of breakthrough discoveries vs incremental improvements.
  """
  @spec get_innovation_velocity() :: {:ok, map()} | {:error, term()}
  def get_innovation_velocity do
    GenServer.call(__MODULE__, :get_innovation_velocity, 10_000)
  end

  @doc """
  Get emergence complexity analysis.

  Returns metrics on the depth and sophistication of autonomous behaviors.
  """
  @spec get_emergence_complexity() :: {:ok, map()} | {:error, term()}
  def get_emergence_complexity do
    GenServer.call(__MODULE__, :get_emergence_complexity, 10_000)
  end

  @doc """
  Get meta-intelligence metrics.

  Returns effectiveness metrics for self-improvement capabilities.
  """
  @spec get_meta_intelligence() :: {:ok, map()} | {:error, term()}
  def get_meta_intelligence do
    GenServer.call(__MODULE__, :get_meta_intelligence, 10_000)
  end

  @doc """
  Get cross-domain synthesis metrics.

  Returns success rates for cross-system pattern transfer.
  """
  @spec get_synthesis_metrics() :: {:ok, map()} | {:error, term()}
  def get_synthesis_metrics do
    GenServer.call(__MODULE__, :get_synthesis_metrics, 10_000)
  end

  @doc """
  Get transcendence score history for trending analysis.
  """
  @spec get_score_history(keyword()) :: {:ok, list()} | {:error, term()}
  def get_score_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_score_history, opts}, 10_000)
  end

  @doc """
  Register a hook for transcendence events.

  Available events:
  - `:breakthrough_detected` - New breakthrough innovation
  - `:emergence_detected` - New emergence pattern
  - `:transcendence_milestone` - Score milestone reached
  - `:synthesis_success` - Cross-domain synthesis completed
  """
  @spec register_hook(atom(), function()) :: :ok
  def register_hook(event_type, callback) when is_atom(event_type) and is_function(callback) do
    GenServer.cast(__MODULE__, {:register_hook, event_type, callback})
  end

  @doc """
  Force recalculation of all transcendence metrics.
  """
  @spec recalculate() :: {:ok, transcendence_score()} | {:error, term()}
  def recalculate do
    GenServer.call(__MODULE__, :recalculate, 30_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    Logger.info("[Transcendence.Metrics] Initializing transcendence measurement system")

    # Get baseline quality score
    baseline = fetch_baseline_quality()

    state = %__MODULE__{
      transcendence_score: nil,
      component_scores: %{
        innovation_velocity: 0.0,
        emergence_complexity: 0.0,
        meta_intelligence: 0.0,
        cross_domain_synthesis: 0.0
      },
      innovation_events: [],
      emergence_patterns: [],
      meta_evolution_history: [],
      synthesis_metrics: %{
        attempts: 0,
        successes: 0,
        patterns_transferred: 0,
        domains_connected: MapSet.new()
      },
      baseline_quality: baseline,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_update: nil,
      score_history: [],
      hooks: %{}
    }

    # Schedule periodic metrics collection
    if Keyword.get(opts, :auto_collect, true) do
      schedule_metrics_collection()
    end

    # Perform initial calculation
    updated_state = calculate_all_metrics(state)

    Logger.info(
      "[Transcendence.Metrics] Initialized with baseline #{baseline}/100, " <>
        "transcendence score: #{Float.round(updated_state.transcendence_score.total, 2)}"
    )

    {:ok, updated_state}
  end

  @impl true
  def handle_call(:get_transcendence_score, _from, state) do
    {:reply, {:ok, state.transcendence_score}, state}
  end

  @impl true
  def handle_call(:get_component_breakdown, _from, state) do
    breakdown = %{
      scores: state.component_scores,
      weights: %{
        innovation_velocity: @innovation_velocity_weight,
        emergence_complexity: @emergence_complexity_weight,
        meta_intelligence: @meta_intelligence_weight,
        cross_domain_synthesis: @cross_domain_synthesis_weight
      },
      details: %{
        innovation: %{
          events_count: Enum.count(state.innovation_events),
          breakthrough_count: count_breakthroughs(state.innovation_events),
          incremental_count: count_incrementals(state.innovation_events)
        },
        emergence: %{
          patterns_detected: Enum.count(state.emergence_patterns),
          max_complexity_level: get_max_complexity(state.emergence_patterns),
          self_organizing_count: count_self_organizing(state.emergence_patterns)
        },
        meta_intelligence: %{
          evolution_cycles: Enum.count(state.meta_evolution_history),
          improvement_trend: calculate_improvement_trend(state.meta_evolution_history)
        },
        synthesis: %{
          attempts: state.synthesis_metrics.attempts,
          successes: state.synthesis_metrics.successes,
          success_rate: calculate_synthesis_success_rate(state.synthesis_metrics),
          domains_connected: MapSet.size(state.synthesis_metrics.domains_connected)
        }
      },
      calculated_at: state.last_update
    }

    {:reply, {:ok, breakdown}, state}
  end

  @impl true
  def handle_call(:get_innovation_velocity, _from, state) do
    velocity = calculate_innovation_velocity_detailed(state.innovation_events)
    {:reply, {:ok, velocity}, state}
  end

  @impl true
  def handle_call(:get_emergence_complexity, _from, state) do
    complexity = calculate_emergence_complexity_detailed(state.emergence_patterns)
    {:reply, {:ok, complexity}, state}
  end

  @impl true
  def handle_call(:get_meta_intelligence, _from, state) do
    meta = calculate_meta_intelligence_detailed(state.meta_evolution_history)
    {:reply, {:ok, meta}, state}
  end

  @impl true
  def handle_call(:get_synthesis_metrics, _from, state) do
    synthesis = calculate_synthesis_detailed(state.synthesis_metrics)
    {:reply, {:ok, synthesis}, state}
  end

  @impl true
  def handle_call({:get_score_history, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    since = Keyword.get(opts, :since)

    history =
      state.score_history
      |> filter_history_by_time(since)
      |> Enum.take(limit)

    {:reply, {:ok, history}, state}
  end

  @impl true
  def handle_call(:recalculate, _from, state) do
    # Fetch fresh baseline
    baseline = fetch_baseline_quality()
    state = %{state | baseline_quality: baseline}

    # Recalculate all metrics
    updated_state = calculate_all_metrics(state)

    {:reply, {:ok, updated_state.transcendence_score}, updated_state}
  end

  @impl true
  def handle_cast({:record_innovation, event}, state) do
    # Classify and enrich event
    classified_event = classify_innovation_event(event)

    # Add to history
    updated_events =
      [classified_event | state.innovation_events]
      |> Enum.take(@history_retention_limit)

    # Fire hooks if breakthrough
    if classified_event.type == :breakthrough do
      fire_hooks(:breakthrough_detected, classified_event, state)
    end

    # Recalculate innovation velocity component
    new_velocity = calculate_innovation_velocity_score(updated_events)

    updated_components = Map.put(state.component_scores, :innovation_velocity, new_velocity)

    updated_state =
      %{
        state
        | innovation_events: updated_events,
          component_scores: updated_components
      }
      |> recalculate_total_score()

    {:noreply, updated_state}
  end

  @impl true
  def handle_cast({:record_emergence, pattern}, state) do
    # Enrich pattern
    enriched_pattern = enrich_emergence_pattern(pattern)

    # Add to detected patterns
    updated_patterns =
      [enriched_pattern | state.emergence_patterns]
      |> Enum.take(@history_retention_limit)

    # Fire hooks
    fire_hooks(:emergence_detected, enriched_pattern, state)

    # Recalculate emergence complexity component
    new_complexity = calculate_emergence_complexity_score(updated_patterns)

    updated_components = Map.put(state.component_scores, :emergence_complexity, new_complexity)

    updated_state =
      %{
        state
        | emergence_patterns: updated_patterns,
          component_scores: updated_components
      }
      |> recalculate_total_score()

    {:noreply, updated_state}
  end

  @impl true
  def handle_cast({:register_hook, event_type, callback}, state) do
    hooks = state.hooks
    event_hooks = Map.get(hooks, event_type, [])
    updated_hooks = Map.put(hooks, event_type, [callback | event_hooks])
    {:noreply, %{state | hooks: updated_hooks}}
  end

  @impl true
  def handle_info(:collect_metrics, state) do
    schedule_metrics_collection()

    # Collect metrics from integrated systems
    updated_state =
      collect_system_metrics(state)
      |> calculate_all_metrics()
      |> add_to_history()
      |> check_milestones()

    {:noreply, updated_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[Transcendence.Metrics] Unhandled message: #{inspect(msg)}")
    {:noreply, state}
  end

  # ============================================================================
  # Private - Metrics Collection
  # ============================================================================

  defp schedule_metrics_collection do
    Process.send_after(self(), :collect_metrics, @metrics_collection_interval_ms)
  end

  defp fetch_baseline_quality do
    case QualityGuardian.get_current_quality_score() do
      score when is_number(score) -> score
      {:ok, score} -> score
      _ -> 100.0
    end
  rescue
    _ -> 100.0
  end

  defp collect_system_metrics(state) do
    # Collect from UltimateEvolutionEngine
    evolution_metrics = collect_evolution_metrics()

    # Collect from CrossDomainInnovator
    innovator_metrics = collect_innovator_metrics()

    # Update meta-evolution history
    updated_meta_history =
      if evolution_metrics do
        [evolution_metrics | state.meta_evolution_history]
        |> Enum.take(@history_retention_limit)
      else
        state.meta_evolution_history
      end

    # Update synthesis metrics
    updated_synthesis =
      if innovator_metrics do
        merge_synthesis_metrics(state.synthesis_metrics, innovator_metrics)
      else
        state.synthesis_metrics
      end

    %{
      state
      | meta_evolution_history: updated_meta_history,
        synthesis_metrics: updated_synthesis
    }
  end

  defp collect_evolution_metrics do
    case UltimateEvolutionEngine.status() do
      %{statistics: stats} ->
        %{
          total_evolutions: stats.total_evolutions,
          successful_evolutions: stats.successful_evolutions,
          average_improvement: stats.average_improvement,
          best_quality: stats.best_quality_score,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      _ ->
        nil
    end
  rescue
    _ -> nil
  end

  defp collect_innovator_metrics do
    case CrossDomainInnovator.get_innovator_status() do
      %{status: :active} = status ->
        %{
          patterns_discovered: status.pattern_library_size,
          domains_connected: status.domain_connections,
          active_innovations: status.active_innovations,
          performance: status.performance,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      _ ->
        nil
    end
  rescue
    _ -> nil
  end

  defp merge_synthesis_metrics(current, new_metrics) do
    %{
      current
      | attempts: current.attempts + 1,
        patterns_transferred:
          current.patterns_transferred + Map.get(new_metrics, :patterns_discovered, 0),
        domains_connected:
          MapSet.union(
            current.domains_connected,
            MapSet.new(Map.keys(Map.get(new_metrics, :domains_connected, %{})))
          )
    }
  end

  # ============================================================================
  # Private - Score Calculations
  # ============================================================================

  defp calculate_all_metrics(state) do
    # Calculate each component score
    innovation_velocity = calculate_innovation_velocity_score(state.innovation_events)
    emergence_complexity = calculate_emergence_complexity_score(state.emergence_patterns)
    meta_intelligence = calculate_meta_intelligence_score(state.meta_evolution_history)
    cross_domain_synthesis = calculate_synthesis_score(state.synthesis_metrics)

    component_scores = %{
      innovation_velocity: innovation_velocity,
      emergence_complexity: emergence_complexity,
      meta_intelligence: meta_intelligence,
      cross_domain_synthesis: cross_domain_synthesis
    }

    # Calculate total transcendence score
    transcendence_total =
      state.baseline_quality +
        innovation_velocity * (@innovation_velocity_weight / 100) +
        emergence_complexity * (@emergence_complexity_weight / 100) +
        meta_intelligence * (@meta_intelligence_weight / 100) +
        cross_domain_synthesis * (@cross_domain_synthesis_weight / 100)

    transcendence_score = %{
      total: transcendence_total,
      baseline: state.baseline_quality,
      innovation_velocity: innovation_velocity,
      emergence_complexity: emergence_complexity,
      meta_intelligence: meta_intelligence,
      cross_domain_synthesis: cross_domain_synthesis,
      calculated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    %{
      state
      | component_scores: component_scores,
        transcendence_score: transcendence_score,
        last_update: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp recalculate_total_score(state) do
    transcendence_total =
      state.baseline_quality +
        state.component_scores.innovation_velocity * (@innovation_velocity_weight / 100) +
        state.component_scores.emergence_complexity * (@emergence_complexity_weight / 100) +
        state.component_scores.meta_intelligence * (@meta_intelligence_weight / 100) +
        state.component_scores.cross_domain_synthesis * (@cross_domain_synthesis_weight / 100)

    transcendence_score = %{
      total: transcendence_total,
      baseline: state.baseline_quality,
      innovation_velocity: state.component_scores.innovation_velocity,
      emergence_complexity: state.component_scores.emergence_complexity,
      meta_intelligence: state.component_scores.meta_intelligence,
      cross_domain_synthesis: state.component_scores.cross_domain_synthesis,
      calculated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    %{state | transcendence_score: transcendence_score}
  end

  # Innovation Velocity Score [0-100]
  defp calculate_innovation_velocity_score(events) when events == [], do: 0.0

  defp calculate_innovation_velocity_score(events) do
    # Get recent events (last 24 hours)
    cutoff = DateTime.utc_now() |> DateTime.add(-86400, :second)

    recent_events =
      events
      |> Enum.filter(fn e -> DateTime.compare(e.timestamp, cutoff) == :gt end)

    if Enum.empty?(recent_events) do
      # Decay score if no recent events
      10.0
    else
      breakthrough_count = Enum.count(recent_events, fn e -> e.type == :breakthrough end)
      incremental_count = Enum.count(recent_events, fn e -> e.type == :incremental end)
      total_count = Enum.count(recent_events)

      # Score formula: breakthroughs are worth 3x incrementals
      raw_score = (breakthrough_count * 3 + incremental_count) / max(1, total_count) * 100

      # Frequency bonus
      frequency_bonus = min(20, total_count * 2)

      # Autonomous bonus
      autonomous_count = Enum.count(recent_events, fn e -> e.autonomous end)
      autonomous_bonus = autonomous_count / max(1, total_count) * 15

      min(100.0, raw_score + frequency_bonus + autonomous_bonus)
    end
  end

  # Emergence Complexity Score [0-100]
  defp calculate_emergence_complexity_score(patterns) when patterns == [], do: 0.0

  defp calculate_emergence_complexity_score(patterns) do
    pattern_count = Enum.count(patterns)

    # Average complexity level (1-5 scale)
    avg_complexity =
      patterns
      |> Enum.map(& &1.complexity_level)
      |> Enum.sum()
      |> Kernel./(pattern_count)

    # Self-organizing bonus
    self_organizing_ratio =
      Enum.count(patterns, & &1.self_organizing) / max(1, pattern_count)

    # Cross-domain emergence bonus
    cross_domain_ratio =
      Enum.count(patterns, & &1.cross_domain) / max(1, pattern_count)

    # Propagation depth bonus
    avg_propagation =
      patterns
      |> Enum.map(& &1.propagation_depth)
      |> Enum.sum()
      |> Kernel./(pattern_count)

    # Combined score
    complexity_score = avg_complexity / 5 * 40
    self_org_score = self_organizing_ratio * 25
    cross_domain_score = cross_domain_ratio * 20
    propagation_score = min(15, avg_propagation * 3)

    min(100.0, complexity_score + self_org_score + cross_domain_score + propagation_score)
  end

  # Meta-Intelligence Score [0-100]
  defp calculate_meta_intelligence_score(history) when history == [], do: 0.0

  defp calculate_meta_intelligence_score(history) do
    history_count = Enum.count(history)

    if history_count < 2 do
      20.0
    else
      # Calculate improvement trend
      recent = Enum.take(history, 10)
      recent_count = Enum.count(recent)
      improvements = Enum.map(recent, &Map.get(&1, :average_improvement, 0.0))
      improvements_count = Enum.count(improvements)

      # Trend analysis
      trend = calculate_trend(improvements)

      # Success rate
      success_rate =
        recent
        |> Enum.map(fn h ->
          if h.total_evolutions > 0 do
            h.successful_evolutions / h.total_evolutions
          else
            0.0
          end
        end)
        |> Enum.sum()
        |> Kernel./(recent_count)

      # Learning curve (improvement over time)
      learning_bonus =
        if trend > 0 do
          min(20, trend * 100)
        else
          0
        end

      # Consistency bonus
      consistency =
        if improvements_count > 1 do
          variance = calculate_variance(improvements)
          max(0, 15 - variance * 10)
        else
          0
        end

      base_score = success_rate * 50
      min(100.0, base_score + learning_bonus + consistency + 15)
    end
  end

  # Cross-Domain Synthesis Score [0-100]
  defp calculate_synthesis_score(metrics) do
    success_rate = calculate_synthesis_success_rate(metrics)
    domains_connected = MapSet.size(metrics.domains_connected)
    patterns_transferred = metrics.patterns_transferred

    # Success rate component
    success_score = success_rate * 40

    # Domain connectivity component
    domain_score = min(30, domains_connected * 5)

    # Pattern transfer component
    transfer_score = min(30, patterns_transferred / 10)

    min(100.0, success_score + domain_score + transfer_score)
  end

  # ============================================================================
  # Private - Detailed Calculations
  # ============================================================================

  defp calculate_innovation_velocity_detailed(events) do
    cutoff_24h = DateTime.utc_now() |> DateTime.add(-86400, :second)
    cutoff_7d = DateTime.utc_now() |> DateTime.add(-604_800, :second)

    recent_24h = Enum.filter(events, fn e -> DateTime.compare(e.timestamp, cutoff_24h) == :gt end)
    recent_7d = Enum.filter(events, fn e -> DateTime.compare(e.timestamp, cutoff_7d) == :gt end)

    %{
      last_24h: %{
        total: Enum.count(recent_24h),
        breakthroughs: count_breakthroughs(recent_24h),
        incrementals: count_incrementals(recent_24h),
        autonomous: Enum.count(recent_24h, & &1.autonomous)
      },
      last_7d: %{
        total: Enum.count(recent_7d),
        breakthroughs: count_breakthroughs(recent_7d),
        incrementals: count_incrementals(recent_7d),
        avg_magnitude: calculate_avg_magnitude(recent_7d)
      },
      velocity_score: calculate_innovation_velocity_score(events),
      trend: calculate_innovation_trend(events),
      domains_affected: count_domains_affected(events)
    }
  end

  defp calculate_emergence_complexity_detailed(patterns) do
    pattern_count = Enum.count(patterns)

    %{
      total_patterns: pattern_count,
      by_complexity_level: group_by_complexity(patterns),
      self_organizing_ratio:
        Enum.count(patterns, & &1.self_organizing) / max(1, pattern_count),
      cross_domain_ratio: Enum.count(patterns, & &1.cross_domain) / max(1, pattern_count),
      max_propagation_depth: get_max_propagation(patterns),
      avg_propagation_depth: get_avg_propagation(patterns),
      complexity_score: calculate_emergence_complexity_score(patterns),
      emergence_trend: calculate_emergence_trend(patterns)
    }
  end

  defp calculate_meta_intelligence_detailed(history) do
    %{
      evolution_cycles: Enum.count(history),
      improvement_trend: calculate_improvement_trend(history),
      success_rate: calculate_evolution_success_rate(history),
      learning_curve: calculate_learning_curve(history),
      meta_score: calculate_meta_intelligence_score(history),
      recommendations: generate_meta_recommendations(history)
    }
  end

  defp calculate_synthesis_detailed(metrics) do
    %{
      attempts: metrics.attempts,
      successes: metrics.successes,
      success_rate: calculate_synthesis_success_rate(metrics),
      patterns_transferred: metrics.patterns_transferred,
      domains_connected: MapSet.to_list(metrics.domains_connected),
      domain_count: MapSet.size(metrics.domains_connected),
      synthesis_score: calculate_synthesis_score(metrics),
      efficiency: calculate_synthesis_efficiency(metrics)
    }
  end

  # ============================================================================
  # Private - Event Classification
  # ============================================================================

  defp classify_innovation_event(event) do
    magnitude = Map.get(event, :magnitude, 0.0)

    type =
      cond do
        magnitude >= @breakthrough_threshold -> :breakthrough
        magnitude >= @incremental_threshold -> :incremental
        true -> :maintenance
      end

    %{
      id: generate_event_id(),
      type: type,
      domain: Map.get(event, :domain, :unknown),
      magnitude: magnitude,
      description: Map.get(event, :description, ""),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      patterns_involved: Map.get(event, :patterns_involved, []),
      autonomous: Map.get(event, :autonomous, false)
    }
  end

  defp enrich_emergence_pattern(pattern) do
    %{
      id: generate_pattern_id(),
      complexity_level: Map.get(pattern, :complexity_level, 1),
      self_organizing: Map.get(pattern, :self_organizing, false),
      cross_domain: Map.get(pattern, :cross_domain, false),
      first_detected: DateTime.utc_now() |> DateTime.truncate(:second),
      occurrence_count: Map.get(pattern, :occurrence_count, 1),
      propagation_depth: Map.get(pattern, :propagation_depth, 0)
    }
  end

  # ============================================================================
  # Private - Helper Functions
  # ============================================================================

  defp count_breakthroughs(events) do
    Enum.count(events, fn e -> e.type == :breakthrough end)
  end

  defp count_incrementals(events) do
    Enum.count(events, fn e -> e.type == :incremental end)
  end

  defp get_max_complexity(patterns) when patterns == [], do: 0

  defp get_max_complexity(patterns) do
    patterns |> Enum.map(& &1.complexity_level) |> Enum.max()
  end

  defp count_self_organizing(patterns) do
    Enum.count(patterns, & &1.self_organizing)
  end

  defp calculate_synthesis_success_rate(%{attempts: 0}), do: 0.0

  defp calculate_synthesis_success_rate(%{attempts: attempts, successes: successes}) do
    successes / attempts
  end

  defp calculate_improvement_trend([]), do: :insufficient_data
  defp calculate_improvement_trend([_]), do: :insufficient_data

  defp calculate_improvement_trend(history) do
    recent = Enum.take(history, 5)
    older = Enum.drop(history, 5) |> Enum.take(5)

    if Enum.empty?(older) do
      :insufficient_data
    else
      recent_avg = avg_improvement(recent)
      older_avg = avg_improvement(older)

      cond do
        recent_avg > older_avg * 1.1 -> :improving
        recent_avg < older_avg * 0.9 -> :declining
        true -> :stable
      end
    end
  end

  defp avg_improvement(history) when history == [], do: 0.0

  defp avg_improvement(history) do
    history
    |> Enum.map(&Map.get(&1, :average_improvement, 0.0))
    |> Enum.sum()
    |> Kernel./(Enum.count(history))
  end

  defp calculate_avg_magnitude(events) when events == [], do: 0.0

  defp calculate_avg_magnitude(events) do
    events
    |> Enum.map(& &1.magnitude)
    |> Enum.sum()
    |> Kernel./(Enum.count(events))
  end

  defp count_domains_affected(events) do
    events
    |> Enum.map(& &1.domain)
    |> Enum.uniq()
    |> Enum.count()
  end

  defp calculate_innovation_trend([]), do: :insufficient_data
  defp calculate_innovation_trend([_]), do: :insufficient_data

  defp calculate_innovation_trend(events) do
    cutoff = DateTime.utc_now() |> DateTime.add(-86400, :second)
    recent = Enum.filter(events, fn e -> DateTime.compare(e.timestamp, cutoff) == :gt end)

    cond do
      count_breakthroughs(recent) > 0 -> :breakthrough_active
      count_incrementals(recent) > 2 -> :incremental_active
      true -> :maintenance
    end
  end

  defp group_by_complexity(patterns) do
    patterns
    |> Enum.group_by(& &1.complexity_level)
    |> Enum.map(fn {level, p} -> {level, Enum.count(p)} end)
    |> Map.new()
  end

  defp get_max_propagation(patterns) when patterns == [], do: 0

  defp get_max_propagation(patterns) do
    patterns |> Enum.map(& &1.propagation_depth) |> Enum.max()
  end

  defp get_avg_propagation(patterns) when patterns == [], do: 0.0

  defp get_avg_propagation(patterns) do
    patterns
    |> Enum.map(& &1.propagation_depth)
    |> Enum.sum()
    |> Kernel./(Enum.count(patterns))
  end

  defp calculate_emergence_trend([]), do: :insufficient_data
  defp calculate_emergence_trend([_]), do: :insufficient_data

  defp calculate_emergence_trend(patterns) do
    recent = Enum.take(patterns, 5)
    older = Enum.drop(patterns, 5) |> Enum.take(5)

    if Enum.empty?(older) do
      :insufficient_data
    else
      recent_count = Enum.count(recent)
      older_count = Enum.count(older)
      recent_complexity = Enum.sum(Enum.map(recent, & &1.complexity_level)) / recent_count
      older_complexity = Enum.sum(Enum.map(older, & &1.complexity_level)) / older_count

      cond do
        recent_complexity > older_complexity -> :increasing_complexity
        recent_complexity < older_complexity -> :decreasing_complexity
        true -> :stable
      end
    end
  end

  defp calculate_evolution_success_rate(history) when history == [], do: 0.0

  defp calculate_evolution_success_rate(history) do
    history
    |> Enum.map(fn h ->
      if h.total_evolutions > 0 do
        h.successful_evolutions / h.total_evolutions
      else
        0.0
      end
    end)
    |> Enum.sum()
    |> Kernel./(Enum.count(history))
  end

  defp calculate_learning_curve([]), do: :insufficient_data
  defp calculate_learning_curve([_]), do: :insufficient_data
  defp calculate_learning_curve([_, _]), do: :insufficient_data

  defp calculate_learning_curve(history) do
    improvements =
      history
      |> Enum.take(10)
      |> Enum.map(&Map.get(&1, :average_improvement, 0.0))

    trend = calculate_trend(improvements)

    cond do
      trend > 0.05 -> :accelerating
      trend > 0 -> :improving
      trend > -0.05 -> :plateau
      true -> :declining
    end
  end

  defp generate_meta_recommendations([]) do
    ["Need more evolution cycles for recommendations"]
  end

  defp generate_meta_recommendations([_]) do
    ["Need more evolution cycles for recommendations"]
  end

  defp generate_meta_recommendations([_, _]) do
    ["Need more evolution cycles for recommendations"]
  end

  defp generate_meta_recommendations(history) do
    success_rate = calculate_evolution_success_rate(history)
    learning = calculate_learning_curve(history)

    recommendations = []

    recommendations =
      if success_rate < 0.5 do
        ["Consider adjusting mutation parameters" | recommendations]
      else
        recommendations
      end

    recommendations =
      case learning do
        :declining -> ["Evolution may be stuck - try diversity injection" | recommendations]
        :plateau -> ["Consider new fitness functions" | recommendations]
        _ -> recommendations
      end

    if Enum.empty?(recommendations) do
      ["Meta-evolution performing well"]
    else
      recommendations
    end
  end

  defp calculate_synthesis_efficiency(%{patterns_transferred: 0}), do: 0.0

  defp calculate_synthesis_efficiency(metrics) do
    if metrics.attempts > 0 do
      metrics.patterns_transferred / metrics.attempts
    else
      0.0
    end
  end

  defp calculate_trend([]), do: 0.0
  defp calculate_trend([_]), do: 0.0

  defp calculate_trend(values) do
    n = Enum.count(values)
    indexed = Enum.with_index(values)

    sum_x = n * (n - 1) / 2
    sum_y = Enum.sum(values)
    sum_xy = Enum.sum(Enum.map(indexed, fn {y, x} -> x * y end))
    sum_x2 = n * (n - 1) * (2 * n - 1) / 6

    denominator = n * sum_x2 - sum_x * sum_x

    if denominator == 0 do
      0.0
    else
      (n * sum_xy - sum_x * sum_y) / denominator
    end
  end

  defp calculate_variance([]), do: 0.0
  defp calculate_variance([_]), do: 0.0

  defp calculate_variance(values) do
    values_count = Enum.count(values)
    mean = Enum.sum(values) / values_count

    values
    |> Enum.map(fn v -> (v - mean) * (v - mean) end)
    |> Enum.sum()
    |> Kernel./(values_count)
  end

  defp filter_history_by_time(history, nil), do: history

  defp filter_history_by_time(history, since) do
    Enum.filter(history, fn entry ->
      DateTime.compare(entry.calculated_at, since) == :gt
    end)
  end

  defp add_to_history(state) do
    entry = %{
      score: state.transcendence_score.total,
      components: state.component_scores,
      baseline: state.baseline_quality,
      calculated_at: state.last_update
    }

    updated_history = [entry | state.score_history] |> Enum.take(@history_retention_limit)

    %{state | score_history: updated_history}
  end

  defp check_milestones(state) do
    score = state.transcendence_score.total

    # Check for milestone achievements
    milestones = [110, 115, 120, 125, 130, 140, 150]

    Enum.each(milestones, fn milestone ->
      if score >= milestone do
        # Check if this is a new milestone
        prev_max =
          state.score_history
          |> Enum.map(& &1.score)
          |> Enum.max(fn -> 100.0 end)

        if prev_max < milestone do
          fire_hooks(:transcendence_milestone, %{milestone: milestone, score: score}, state)
          Logger.info("[Transcendence.Metrics] Milestone reached: #{milestone}")
        end
      end
    end)

    state
  end

  defp fire_hooks(event_type, data, state) do
    hooks = Map.get(state.hooks, event_type, [])

    Enum.each(hooks, fn callback ->
      try do
        callback.(data)
      rescue
        e ->
          Logger.error("[Transcendence.Metrics] Hook execution failed: #{inspect(e)}")
      end
    end)
  end

  defp generate_event_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "inno-#{timestamp}-#{random}"
  end

  defp generate_pattern_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "emrg-#{timestamp}-#{random}"
  end
end
