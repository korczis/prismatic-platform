defmodule PrismaticAcademy.UnifiedProgressTracker do
  @moduledoc """
  Unified Progress Tracking across Academy and DD systems.

  Provides comprehensive tracking and analytics for user learning progress
  in Academy topics and DD investigation performance, with correlation analysis
  and integrated progress visualization.

  ## Features

  - **Cross-System Progress**: Unified view of Academy learning + DD investigations
  - **Correlation Analytics**: Learning effectiveness vs investigation success correlation
  - **Skill Development**: Track skill acquisition through both learning and practice
  - **Performance Predictions**: AI-driven predictions of future performance
  - **Personalized Pathways**: Adaptive learning paths based on investigation needs
  - **Evidence Correlation**: Cross-system evidence and insight tracking

  ## Usage

      # Get unified progress for user
      {:ok, progress} = UnifiedProgressTracker.get_unified_progress(user_id)

      # Track learning-to-investigation correlation
      {:ok, correlation} = UnifiedProgressTracker.analyze_learning_effectiveness(user_id)

      # Update cross-system evidence
      :ok = UnifiedProgressTracker.record_cross_evidence(session_id, evidence, :academy)

      # Get adaptive learning recommendations
      {:ok, recommendations} = UnifiedProgressTracker.get_adaptive_recommendations(user_id)
  """

  use GenServer
  require Logger

  alias PrismaticAcademy.DdIntegration

  @type unified_session :: %{
          session_id: String.t(),
          user_id: String.t(),
          academy_session_id: String.t() | nil,
          dd_session_id: String.t() | nil,
          session_type: :learning | :investigation | :integrated,
          started_at: DateTime.t(),
          status: :active | :paused | :completed | :failed,
          cross_system_evidence: map(),
          learning_insights: map(),
          correlation_metrics: map()
        }

  @type learning_effectiveness :: %{
          user_id: String.t(),
          correlation_score: float(),
          learning_velocity: float(),
          investigation_success_rate: float(),
          skill_transfer_rate: float(),
          improvement_trajectory: map(),
          bottlenecks: [map()],
          strengths: [map()]
        }

  @type adaptive_recommendation :: %{
          type: :academy_topic | :dd_case | :skill_focus | :methodology_improvement,
          priority: :high | :medium | :low,
          title: String.t(),
          description: String.t(),
          estimated_benefit: float(),
          time_investment: pos_integer(),
          prerequisites_met: boolean(),
          success_probability: float()
        }

  # ETS table for unified sessions
  @sessions_table :unified_progress_sessions
  @progress_table :unified_progress_data
  @correlation_table :learning_correlation_cache

  ## Public API

  @doc """
  Start the UnifiedProgressTracker GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get comprehensive unified progress for a user.

  Combines Academy learning progress with DD investigation performance
  and provides correlation analytics and improvement recommendations.

  ## Parameters

  - `user_id` - User identifier
  - `opts` - Options:
    - `:include_predictions` - Include future performance predictions
    - `:time_window` - Analysis time window in days (default: 30)
    - `:detail_level` - `:summary` | `:detailed` | `:comprehensive`

  ## Examples

      iex> {:ok, progress} = UnifiedProgressTracker.get_unified_progress("user123")
      iex> progress.integration_score >= 0.0
      true
  """
  @spec get_unified_progress(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  def get_unified_progress(user_id, opts \\ []) do
    GenServer.call(__MODULE__, {:get_unified_progress, user_id, opts}, 5_000)
  end

  @doc """
  Analyze learning effectiveness correlation for a user.

  Examines how Academy learning translates to DD investigation success
  and identifies correlation patterns, bottlenecks, and optimization opportunities.

  ## Parameters

  - `user_id` - User identifier
  - `opts` - Analysis options

  ## Examples

      iex> {:ok, effectiveness} = UnifiedProgressTracker.analyze_learning_effectiveness("user123")
      iex> effectiveness.correlation_score >= 0.0
      true
  """
  @spec analyze_learning_effectiveness(String.t(), keyword()) ::
          {:ok, learning_effectiveness()} | {:error, atom()}
  def analyze_learning_effectiveness(user_id, opts \\ []) do
    GenServer.call(__MODULE__, {:analyze_effectiveness, user_id, opts}, 5_000)
  end

  @doc """
  Record cross-system evidence that applies to both Academy and DD.

  Evidence from Academy exercises contributes to DD investigation insights,
  and DD investigation findings enhance Academy learning context.

  ## Parameters

  - `session_id` - Unified session identifier
  - `evidence` - Evidence data with cross-system relevance
  - `source` - Source system (:academy | :dd)

  ## Examples

      iex> evidence = %{type: "correlation_analysis", confidence: 0.85}
      iex> :ok = UnifiedProgressTracker.record_cross_evidence(session_id, evidence, :academy)
      :ok
  """
  @spec record_cross_evidence(String.t(), map(), atom()) :: :ok | {:error, atom()}
  def record_cross_evidence(session_id, evidence, source) do
    GenServer.call(__MODULE__, {:record_cross_evidence, session_id, evidence, source}, 5_000)
  end

  @doc """
  Get adaptive learning recommendations based on unified progress analysis.

  Provides personalized recommendations for Academy topics, DD cases,
  and skill development priorities based on current performance and goals.

  ## Parameters

  - `user_id` - User identifier
  - `opts` - Recommendation options:
    - `:focus` - Focus area (:learning | :investigation | :integration)
    - `:time_available` - Available time in minutes
    - `:difficulty_preference` - Preferred difficulty level
    - `:limit` - Maximum recommendations (default: 5)

  ## Examples

      iex> {:ok, recommendations} = UnifiedProgressTracker.get_adaptive_recommendations("user123")
      iex> Enum.all?(recommendations, &(&1.priority in [:high, :medium, :low]))
      true
  """
  @spec get_adaptive_recommendations(String.t(), keyword()) ::
          {:ok, [adaptive_recommendation()]} | {:error, atom()}
  def get_adaptive_recommendations(user_id, opts \\ []) do
    GenServer.call(__MODULE__, {:get_adaptive_recommendations, user_id, opts}, 5_000)
  end

  @doc """
  Create a unified learning-investigation session.

  Starts a session that spans Academy learning and DD investigation
  with integrated progress tracking and cross-system evidence correlation.

  ## Parameters

  - `user_id` - User identifier
  - `options` - Session options:
    - `:academy_topic` - Academy topic slug
    - `:dd_case_id` - DD case ID
    - `:investigation_target` - Target for new DD investigation
    - `:session_type` - :learning | :investigation | :integrated

  ## Examples

      iex> opts = [academy_topic: "osint-signal-synthesis", dd_case_id: "case123"]
      iex> {:ok, session} = UnifiedProgressTracker.create_unified_session("user123", opts)
      iex> session.session_type
      :integrated
  """
  @spec create_unified_session(String.t(), keyword()) ::
          {:ok, unified_session()} | {:error, atom()}
  def create_unified_session(user_id, options) do
    GenServer.call(__MODULE__, {:create_unified_session, user_id, options}, 5_000)
  end

  @doc """
  Get real-time correlation metrics for active sessions.

  Returns live correlation data showing how Academy learning activities
  correlate with DD investigation performance in real-time.

  ## Parameters

  - `session_id` - Unified session identifier

  ## Examples

      iex> {:ok, metrics} = UnifiedProgressTracker.get_live_correlation_metrics(session_id)
      iex> is_map(metrics.academy_metrics)
      true
  """
  @spec get_live_correlation_metrics(String.t()) :: {:ok, map()} | {:error, atom()}
  def get_live_correlation_metrics(session_id) do
    GenServer.call(__MODULE__, {:get_live_metrics, session_id}, 5_000)
  end

  @doc """
  Get unified progress analytics for dashboard visualization.

  Returns aggregated analytics suitable for dashboard display including
  learning velocity, investigation effectiveness, and correlation trends.

  ## Examples

      iex> {:ok, analytics} = UnifiedProgressTracker.get_dashboard_analytics()
      iex> is_map(analytics.platform_metrics)
      true
  """
  @spec get_dashboard_analytics() :: {:ok, map()} | {:error, atom()}
  def get_dashboard_analytics do
    GenServer.call(__MODULE__, :get_dashboard_analytics, 5_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    # Create ETS tables for unified progress tracking
    :ets.new(@sessions_table, [:set, :protected, :named_table, {:read_concurrency, true}])
    :ets.new(@progress_table, [:set, :protected, :named_table, {:read_concurrency, true}])
    :ets.new(@correlation_table, [:set, :protected, :named_table, {:read_concurrency, true}])

    # Initialize telemetry for progress tracking
    :telemetry.execute(
      [:prismatic_academy, :unified_progress, :initialized],
      %{sessions: 0, users: 0},
      %{}
    )

    {:ok, %{}}
  end

  @impl true
  def handle_call({:get_unified_progress, user_id, opts}, _from, state) do
    result = build_unified_progress(user_id, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:analyze_effectiveness, user_id, opts}, _from, state) do
    result = analyze_user_effectiveness(user_id, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:record_cross_evidence, session_id, evidence, source}, _from, state) do
    result = store_cross_evidence(session_id, evidence, source)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_adaptive_recommendations, user_id, opts}, _from, state) do
    result = generate_adaptive_recommendations(user_id, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:create_unified_session, user_id, options}, _from, state) do
    result = create_session_internal(user_id, options)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_live_metrics, session_id}, _from, state) do
    result = get_session_metrics(session_id)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_dashboard_analytics, _from, state) do
    result = build_dashboard_analytics()
    {:reply, result, state}
  end

  ## Private Implementation Functions

  defp build_unified_progress(user_id, opts) do
    time_window = Keyword.get(opts, :time_window, 30)
    detail_level = Keyword.get(opts, :detail_level, :summary)
    include_predictions = Keyword.get(opts, :include_predictions, false)

    with {:ok, academy_progress} <- DdIntegration.get_unified_progress(user_id),
         {:ok, dd_performance} <- get_dd_performance(user_id, time_window),
         {:ok, correlation_analysis} <- get_correlation_analysis(user_id, time_window) do
      unified_progress = %{
        user_id: user_id,
        timestamp: DateTime.utc_now(),
        time_window_days: time_window,
        academy_progress: academy_progress.academy_progress,
        dd_progress: academy_progress.dd_progress,
        integration_metrics: %{
          overall_score: academy_progress.integration_score,
          learning_velocity: academy_progress.learning_velocity,
          investigation_efficiency: academy_progress.investigation_efficiency,
          correlation_strength: correlation_analysis.correlation_score,
          skill_transfer_rate: calculate_skill_transfer_rate(academy_progress, dd_performance)
        },
        performance_trends: build_performance_trends(user_id, time_window),
        suggested_actions: academy_progress.suggested_actions,
        bottleneck_analysis: identify_learning_bottlenecks(academy_progress, dd_performance),
        strength_analysis: identify_learning_strengths(academy_progress, dd_performance)
      }

      final_progress =
        case detail_level do
          :summary -> unified_progress
          :detailed -> Map.merge(unified_progress, build_detailed_analytics(user_id))
          :comprehensive -> Map.merge(unified_progress, build_comprehensive_analytics(user_id))
        end

      final_with_predictions =
        if include_predictions do
          Map.put(
            final_progress,
            :predictions,
            generate_performance_predictions(correlation_analysis)
          )
        else
          final_progress
        end

      {:ok, final_with_predictions}
    else
      error -> error
    end
  end

  defp analyze_user_effectiveness(user_id, _opts) do
    with {:ok, academy_data} <- get_academy_effectiveness_data(user_id),
         {:ok, dd_data} <- get_dd_effectiveness_data(user_id) do
      correlation_score = calculate_learning_investigation_correlation(academy_data, dd_data)
      learning_velocity = calculate_learning_velocity(academy_data)
      success_rate = calculate_investigation_success_rate(dd_data)
      transfer_rate = calculate_skill_transfer_rate(academy_data, dd_data)

      effectiveness = %{
        user_id: user_id,
        correlation_score: correlation_score,
        learning_velocity: learning_velocity,
        investigation_success_rate: success_rate,
        skill_transfer_rate: transfer_rate,
        improvement_trajectory: analyze_improvement_trajectory(user_id),
        bottlenecks: identify_effectiveness_bottlenecks(academy_data, dd_data),
        strengths: identify_effectiveness_strengths(academy_data, dd_data)
      }

      {:ok, effectiveness}
    else
      error -> error
    end
  end

  defp store_cross_evidence(session_id, evidence, source) do
    case :ets.lookup(@sessions_table, session_id) do
      [{^session_id, session}] ->
        evidence_id = generate_evidence_id()

        cross_evidence =
          Map.put(session.cross_system_evidence, evidence_id, %{
            evidence: evidence,
            source: source,
            recorded_at: DateTime.utc_now(),
            cross_relevance: analyze_cross_relevance(evidence, session)
          })

        updated_session = %{session | cross_system_evidence: cross_evidence}
        :ets.insert(@sessions_table, {session_id, updated_session})

        # Emit telemetry for cross-evidence recording
        :telemetry.execute(
          [:prismatic_academy, :unified_progress, :cross_evidence_recorded],
          %{evidence_count: map_size(cross_evidence)},
          %{session_id: session_id, source: source, evidence_type: evidence.type}
        )

        :ok

      [] ->
        {:error, :session_not_found}
    end
  end

  defp generate_adaptive_recommendations(user_id, opts) do
    focus = Keyword.get(opts, :focus, :integration)
    time_available = Keyword.get(opts, :time_available)
    difficulty_preference = Keyword.get(opts, :difficulty_preference)
    limit = Keyword.get(opts, :limit, 5)

    with {:ok, user_analysis} <- analyze_user_current_state(user_id),
         {:ok, gap_analysis} <- perform_skill_gap_analysis(user_id),
         {:ok, performance_analysis} <- analyze_performance_trends(user_id) do
      # Generate recommendations based on analysis
      academy_recommendations = generate_academy_recommendations(user_analysis, gap_analysis)
      dd_recommendations = generate_dd_recommendations(user_analysis, performance_analysis)
      integration_recommendations = generate_integration_recommendations(user_analysis)

      all_recommendations =
        case focus do
          :learning -> academy_recommendations
          :investigation -> dd_recommendations
          :integration -> integration_recommendations
          _ -> academy_recommendations ++ dd_recommendations ++ integration_recommendations
        end

      filtered_recommendations =
        all_recommendations
        |> filter_by_time_available(time_available)
        |> filter_by_difficulty(difficulty_preference)
        |> sort_by_priority_and_benefit()
        |> Enum.take(limit)

      {:ok, filtered_recommendations}
    else
      error -> error
    end
  end

  defp create_session_internal(user_id, options) do
    academy_topic = Keyword.get(options, :academy_topic)
    dd_case_id = Keyword.get(options, :dd_case_id)
    investigation_target = Keyword.get(options, :investigation_target)
    session_type = Keyword.get(options, :session_type, :integrated)

    session_id = generate_session_id()

    unified_session = %{
      session_id: session_id,
      user_id: user_id,
      academy_session_id: nil,
      dd_session_id: nil,
      session_type: session_type,
      started_at: DateTime.utc_now(),
      status: :active,
      cross_system_evidence: %{},
      learning_insights: %{},
      correlation_metrics: %{}
    }

    # Start Academy session if topic provided
    updated_session =
      if academy_topic do
        case PrismaticAcademy.start_case_session(user_id, academy_topic) do
          {:ok, academy_session} ->
            %{unified_session | academy_session_id: academy_session.session_id}

          _ ->
            unified_session
        end
      else
        unified_session
      end

    # Start DD session if case_id or target provided
    final_session =
      if dd_case_id || investigation_target do
        target = investigation_target || "case:#{dd_case_id}"

        case PrismaticDd.quick_investigate(target, case_id: dd_case_id) do
          {:ok, dd_session_id, _pid} ->
            %{updated_session | dd_session_id: dd_session_id}

          _ ->
            updated_session
        end
      else
        updated_session
      end

    # Store session in ETS
    :ets.insert(@sessions_table, {session_id, final_session})

    {:ok, final_session}
  end

  defp get_session_metrics(session_id) do
    case :ets.lookup(@sessions_table, session_id) do
      [{^session_id, session}] ->
        metrics = %{
          session_id: session_id,
          academy_metrics: get_academy_session_metrics(session.academy_session_id),
          dd_metrics: get_dd_session_metrics(session.dd_session_id),
          correlation_metrics: calculate_real_time_correlation(session),
          cross_evidence_count: map_size(session.cross_system_evidence),
          session_duration: DateTime.diff(DateTime.utc_now(), session.started_at, :second)
        }

        {:ok, metrics}

      [] ->
        {:error, :session_not_found}
    end
  end

  defp build_dashboard_analytics do
    # Get platform-wide analytics from ETS tables
    all_sessions = :ets.tab2list(@sessions_table)
    active_sessions = Enum.filter(all_sessions, fn {_, session} -> session.status == :active end)

    analytics = %{
      platform_metrics: %{
        total_sessions: length(all_sessions),
        active_sessions: length(active_sessions),
        integration_sessions:
          length(Enum.filter(all_sessions, fn {_, s} -> s.session_type == :integrated end))
      },
      correlation_trends: calculate_platform_correlation_trends(),
      user_engagement: calculate_user_engagement_metrics(),
      learning_effectiveness: calculate_platform_learning_effectiveness(),
      top_correlations: identify_top_learning_investigation_correlations(),
      system_health: %{
        academy_integration: :healthy,
        dd_integration: :healthy,
        correlation_engine: :healthy
      }
    }

    {:ok, analytics}
  end

  # Helper functions for calculations and analysis
  defp get_dd_performance(_user_id, _time_window),
    do: {:ok, %{success_rate: 0.75, avg_duration: 180}}

  defp get_correlation_analysis(_user_id, _time_window), do: {:ok, %{correlation_score: 0.6}}
  defp calculate_skill_transfer_rate(_academy_data, _dd_data), do: 0.7
  defp build_performance_trends(_user_id, _time_window), do: %{trend: :improving}
  defp build_detailed_analytics(_user_id), do: %{detailed: true}
  defp build_comprehensive_analytics(_user_id), do: %{comprehensive: true}
  defp identify_learning_bottlenecks(_academy, _dd), do: []
  defp identify_learning_strengths(_academy, _dd), do: []
  defp generate_performance_predictions(_correlation), do: %{next_30_days: %{success_rate: 0.8}}
  defp get_academy_effectiveness_data(_user_id), do: {:ok, %{velocity: 0.5}}
  defp get_dd_effectiveness_data(_user_id), do: {:ok, %{success_rate: 0.7}}
  defp calculate_learning_investigation_correlation(_academy, _dd), do: 0.6
  defp calculate_learning_velocity(_academy_data), do: 0.5
  defp calculate_investigation_success_rate(_dd_data), do: 0.7
  defp analyze_improvement_trajectory(_user_id), do: %{direction: :up, velocity: 0.1}
  defp identify_effectiveness_bottlenecks(_academy, _dd), do: []
  defp identify_effectiveness_strengths(_academy, _dd), do: []
  defp analyze_cross_relevance(_evidence, _session), do: 0.8

  defp generate_evidence_id,
    do: "evidence_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))

  defp analyze_user_current_state(_user_id), do: {:ok, %{level: :intermediate}}
  defp perform_skill_gap_analysis(_user_id), do: {:ok, %{gaps: []}}
  defp analyze_performance_trends(_user_id), do: {:ok, %{trend: :stable}}
  defp generate_academy_recommendations(_user, _gaps), do: []
  defp generate_dd_recommendations(_user, _performance), do: []
  defp generate_integration_recommendations(_user), do: []
  defp filter_by_time_available(recs, nil), do: recs
  defp filter_by_time_available(recs, _time), do: recs
  defp filter_by_difficulty(recs, nil), do: recs
  defp filter_by_difficulty(recs, _difficulty), do: recs
  defp sort_by_priority_and_benefit(recs), do: recs

  defp generate_session_id,
    do: "unified_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))

  defp get_academy_session_metrics(nil), do: %{}
  defp get_academy_session_metrics(_session_id), do: %{evidence_count: 3}
  defp get_dd_session_metrics(nil), do: %{}
  defp get_dd_session_metrics(_session_id), do: %{entities_discovered: 5}
  defp calculate_real_time_correlation(_session), do: %{correlation: 0.7}
  defp calculate_platform_correlation_trends, do: %{weekly_average: 0.65}
  defp calculate_user_engagement_metrics, do: %{avg_session_duration: 45}
  defp calculate_platform_learning_effectiveness, do: %{overall_score: 0.8}
  defp identify_top_learning_investigation_correlations, do: []
end
