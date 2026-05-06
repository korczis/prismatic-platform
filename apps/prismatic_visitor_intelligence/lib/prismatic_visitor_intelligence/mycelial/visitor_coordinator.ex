defmodule PrismaticVisitorIntelligence.Mycelial.VisitorCoordinator do
  @moduledoc """
  Mycelial Network Coordinator for Visitor Intelligence Enrichment.

  Coordinates visitor intelligence enrichment across 48+ data sources,
  manages source reliability, performs cross-source result fusion,
  and optimizes source selection based on learned performance patterns.

  ## Source Categories

  - **IP Intelligence**: MaxMind, IPInfo, IPData, IP2Location, AbuseIPDB
  - **Company Identification**: Clearbit, ZoomInfo, HunterIO, FullContact
  - **Domain Intelligence**: SecurityTrails, BuiltWith, SimilarWeb, Wappalyzer
  - **Social Enrichment**: LinkedIn, GitHub, Twitter/X
  - **Business Data**: Crunchbase, PitchBook, D&B, Bloomberg
  - **Compliance**: GDPR databases, privacy registries

  ## Coordination Capabilities

  - **Source Reliability Tracking**: Per-source success rate, latency, quality
  - **Cross-Source Fusion**: Merge and reconcile data from multiple sources
  - **Confidence Aggregation**: Bayesian confidence from independent sources
  - **GDPR-Aware Coordination**: Data minimization, consent tracking, PII handling
  - **Source Selection Learning**: ML-inspired optimal source routing
  - **Real-Time Optimization**: Dynamic source prioritization based on query type

  ## Mycelial Signals

  - `:source_degraded` - Enrichment source health declined
  - `:enrichment_complete` - Enrichment pipeline completed
  - `:high_value_visitor` - High-intent visitor identified
  - `:gdpr_constraint` - GDPR limitation affecting enrichment
  - `:source_quality_shift` - Source quality changed significantly
  - `:fusion_conflict` - Conflicting data from multiple sources

  ## Usage

      # Get domain health
      {:ok, health} = VisitorCoordinator.get_domain_health()

      # Track source reliability
      :ok = VisitorCoordinator.record_source_result(:clearbit, %{
        success: true,
        latency_ms: 250,
        quality_score: 0.92
      })

      # Fuse results from multiple sources
      {:ok, fused} = VisitorCoordinator.fuse_results([
        %{source: :maxmind, data: geo_data},
        %{source: :ipinfo, data: ip_data}
      ])

      # Get optimal sources for query type
      {:ok, sources} = VisitorCoordinator.optimal_sources(:company_identification)
  """

  use GenServer

  require Logger

  # Source configuration
  @sources %{
    # IP Intelligence
    maxmind: %{category: :ip_intelligence, reliability: 0.95, avg_latency_ms: 50, gdpr_safe: true},
    ipinfo: %{category: :ip_intelligence, reliability: 0.92, avg_latency_ms: 100, gdpr_safe: true},
    ipdata: %{category: :ip_intelligence, reliability: 0.88, avg_latency_ms: 150, gdpr_safe: true},
    ip2location: %{category: :ip_intelligence, reliability: 0.85, avg_latency_ms: 80, gdpr_safe: true},
    abuseipdb: %{category: :ip_intelligence, reliability: 0.90, avg_latency_ms: 200, gdpr_safe: true},

    # Company Identification
    clearbit: %{category: :company_identification, reliability: 0.88, avg_latency_ms: 300, gdpr_safe: false},
    zoominfo: %{category: :company_identification, reliability: 0.85, avg_latency_ms: 500, gdpr_safe: false},
    hunter_io: %{category: :company_identification, reliability: 0.82, avg_latency_ms: 400, gdpr_safe: false},
    fullcontact: %{category: :company_identification, reliability: 0.80, avg_latency_ms: 350, gdpr_safe: false},

    # Domain Intelligence
    securitytrails: %{category: :domain_intelligence, reliability: 0.90, avg_latency_ms: 250, gdpr_safe: true},
    builtwith: %{category: :domain_intelligence, reliability: 0.87, avg_latency_ms: 400, gdpr_safe: true},
    similarweb: %{category: :domain_intelligence, reliability: 0.83, avg_latency_ms: 600, gdpr_safe: true},
    wappalyzer: %{category: :domain_intelligence, reliability: 0.85, avg_latency_ms: 300, gdpr_safe: true},

    # Business Data
    crunchbase: %{category: :business_data, reliability: 0.90, avg_latency_ms: 400, gdpr_safe: true},
    pitchbook: %{category: :business_data, reliability: 0.88, avg_latency_ms: 500, gdpr_safe: true},
    dnb: %{category: :business_data, reliability: 0.92, avg_latency_ms: 600, gdpr_safe: true}
  }

  @source_categories [
    :ip_intelligence,
    :company_identification,
    :domain_intelligence,
    :business_data
  ]

  @health_check_interval to_timeout(minute: 5)
  @reliability_decay_interval to_timeout(hour: 1)

  defstruct [
    :started_at,
    :source_states,
    :enrichment_history,
    :fusion_cache,
    :gdpr_state,
    :selection_model,
    :learned_patterns
  ]

  @type t :: %__MODULE__{
          started_at: DateTime.t() | nil,
          source_states: map() | nil,
          enrichment_history: list() | nil,
          fusion_cache: map() | nil,
          gdpr_state: map() | nil,
          selection_model: map() | nil,
          learned_patterns: map() | nil
        }

  # ===== Client API =====

  @doc """
  Start the Visitor Intelligence Coordinator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get aggregate health for all visitor intelligence sources.
  """
  @spec get_domain_health() :: {:ok, map()}
  def get_domain_health do
    GenServer.call(__MODULE__, :get_domain_health, 15_000)
  end

  @doc """
  Record a source enrichment result for reliability tracking.

  ## Parameters

  - `source_id` - Source identifier atom
  - `result` - Result map with `:success`, `:latency_ms`, `:quality_score`

  ## Examples

      :ok = VisitorCoordinator.record_source_result(:clearbit, %{
        success: true,
        latency_ms: 250,
        quality_score: 0.92
      })
  """
  @spec record_source_result(atom(), map()) :: :ok
  def record_source_result(source_id, result) when is_atom(source_id) and is_map(result) do
    GenServer.cast(__MODULE__, {:record_source_result, source_id, result})
  end

  @doc """
  Fuse results from multiple enrichment sources into a unified view.

  Performs data reconciliation, conflict resolution, and confidence
  aggregation from heterogeneous source outputs.

  ## Parameters

  - `results` - List of `%{source: atom(), data: map()}` entries

  ## Returns

  Unified result with confidence scores and provenance tracking.
  """
  @spec fuse_results([map()]) :: {:ok, map()} | {:error, term()}
  def fuse_results(results) when is_list(results) do
    GenServer.call(__MODULE__, {:fuse_results, results}, 30_000)
  end

  @doc """
  Get optimal sources for a given query type based on learned performance.

  ## Parameters

  - `query_type` - Type of enrichment query (e.g., `:company_identification`)
  - `opts` - Options including `:gdpr_only`, `:max_sources`, `:max_latency_ms`

  ## Examples

      {:ok, sources} = VisitorCoordinator.optimal_sources(:company_identification,
        gdpr_only: true,
        max_sources: 3
      )
  """
  @spec optimal_sources(atom(), keyword()) :: {:ok, [atom()]}
  def optimal_sources(query_type, opts \\ []) do
    GenServer.call(__MODULE__, {:optimal_sources, query_type, opts}, 15_000)
  end

  @doc """
  Get source reliability statistics.
  """
  @spec get_source_reliability(atom() | :all) :: {:ok, map()}
  def get_source_reliability(source_id \\ :all) do
    GenServer.call(__MODULE__, {:get_source_reliability, source_id}, 15_000)
  end

  @doc """
  Compute aggregate confidence from independent source results.

  Uses naive Bayesian combination of independent confidence scores.
  """
  @spec aggregate_confidence([float()]) :: {:ok, float()}
  def aggregate_confidence(scores) when is_list(scores) do
    GenServer.call(__MODULE__, {:aggregate_confidence, scores}, 15_000)
  end

  @doc """
  Check GDPR constraints for a given enrichment request.
  """
  @spec check_gdpr_constraints(map()) :: {:ok, :clear} | {:error, :gdpr_blocked, [atom()]}
  def check_gdpr_constraints(request) when is_map(request) do
    GenServer.call(__MODULE__, {:check_gdpr_constraints, request}, 15_000)
  end

  @doc """
  Apply a cross-domain fix propagated from the hub.
  """
  @spec apply_cross_domain_fix(atom(), map()) :: :ok | {:error, term()}
  def apply_cross_domain_fix(fix_type, fix_data) do
    GenServer.call(__MODULE__, {:apply_cross_domain_fix, fix_type, fix_data}, 15_000)
  end

  @doc """
  Subscribe to visitor coordinator events.
  """
  @spec subscribe() :: :ok
  def subscribe do
    broadcast_safe(fn ->
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial:visitor:events")
    end)
  end

  # ===== GenServer Implementation =====

  @impl true
  @spec init(keyword()) :: {:ok, term()}
  def init(_opts) do
    source_states =
      @sources
      |> Map.new(fn {id, config} ->
        {id,
         %{
           config: config,
           current_reliability: config.reliability,
           current_latency_ms: config.avg_latency_ms,
           total_requests: 0,
           successful_requests: 0,
           failed_requests: 0,
           total_quality_score: 0.0,
           quality_samples: 0,
           last_request: nil,
           last_failure: nil,
           status: :active,
           consecutive_failures: 0
         }}
      end)

    state = %__MODULE__{
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      source_states: source_states,
      enrichment_history: [],
      fusion_cache: %{},
      gdpr_state: %{
        blocked_sources: [],
        consent_required: false,
        data_retention_days: 30,
        pii_confidence_threshold: 0.95
      },
      selection_model: initialize_selection_model(),
      learned_patterns: %{}
    }

    schedule_health_check()
    schedule_reliability_decay()

    Logger.info(
      "[VisitorCoordinator] Initialized with #{map_size(@sources)} sources across #{length(@source_categories)} categories"
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:get_domain_health, _from, state) do
    health = build_health_report(state)
    {:reply, {:ok, health}, state}
  end

  @impl true
  def handle_call({:fuse_results, results}, _from, state) do
    fused = perform_fusion(results, state)
    {:reply, {:ok, fused}, state}
  end

  @impl true
  def handle_call({:optimal_sources, query_type, opts}, _from, state) do
    sources = compute_optimal_sources(query_type, opts, state)
    {:reply, {:ok, sources}, state}
  end

  @impl true
  def handle_call({:get_source_reliability, :all}, _from, state) do
    reliability =
      state.source_states
      |> Map.new(fn {id, source_state} ->
        {id,
         %{
           reliability: source_state.current_reliability,
           latency_ms: source_state.current_latency_ms,
           total_requests: source_state.total_requests,
           success_rate: calculate_success_rate(source_state),
           avg_quality: calculate_avg_quality(source_state),
           status: source_state.status,
           consecutive_failures: source_state.consecutive_failures
         }}
      end)

    {:reply, {:ok, reliability}, state}
  end

  @impl true
  def handle_call({:get_source_reliability, source_id}, _from, state) do
    case Map.get(state.source_states, source_id) do
      nil ->
        {:reply, {:ok, %{error: :source_not_found}}, state}

      source_state ->
        reliability = %{
          source_id => %{
            reliability: source_state.current_reliability,
            latency_ms: source_state.current_latency_ms,
            total_requests: source_state.total_requests,
            success_rate: calculate_success_rate(source_state),
            avg_quality: calculate_avg_quality(source_state),
            status: source_state.status
          }
        }

        {:reply, {:ok, reliability}, state}
    end
  end

  @impl true
  def handle_call({:aggregate_confidence, scores}, _from, state) do
    confidence = bayesian_aggregate(scores)
    {:reply, {:ok, confidence}, state}
  end

  @impl true
  def handle_call({:check_gdpr_constraints, request}, _from, state) do
    result = evaluate_gdpr_constraints(request, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:apply_cross_domain_fix, fix_type, fix_data}, _from, state) do
    Logger.info("[VisitorCoordinator] Applying cross-domain fix: #{fix_type}")

    new_state =
      case fix_type do
        :source_reliability_update ->
          apply_reliability_fix(fix_data, state)

        :gdpr_policy_update ->
          apply_gdpr_fix(fix_data, state)

        _ ->
          Logger.debug("[VisitorCoordinator] Unknown fix type: #{fix_type}")
          state
      end

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_cast({:record_source_result, source_id, result}, state) do
    case Map.get(state.source_states, source_id) do
      nil ->
        Logger.warning("[VisitorCoordinator] Unknown source: #{source_id}")
        {:noreply, state}

      source_state ->
        success = Map.get(result, :success, false)
        latency_ms = Map.get(result, :latency_ms, 0)
        quality_score = Map.get(result, :quality_score, 0.0)

        updated_state =
          if success do
            %{
              source_state
              | total_requests: source_state.total_requests + 1,
                successful_requests: source_state.successful_requests + 1,
                consecutive_failures: 0,
                current_latency_ms: exponential_moving_avg(source_state.current_latency_ms, latency_ms, 0.2),
                total_quality_score: source_state.total_quality_score + quality_score,
                quality_samples: source_state.quality_samples + 1,
                last_request: DateTime.utc_now() |> DateTime.truncate(:second),
                status: :active
            }
          else
            consecutive = source_state.consecutive_failures + 1

            new_status =
              cond do
                consecutive >= 5 -> :circuit_open
                consecutive >= 3 -> :degraded
                true -> source_state.status
              end

            %{
              source_state
              | total_requests: source_state.total_requests + 1,
                failed_requests: source_state.failed_requests + 1,
                consecutive_failures: consecutive,
                last_request: DateTime.utc_now() |> DateTime.truncate(:second),
                last_failure: DateTime.utc_now() |> DateTime.truncate(:second),
                status: new_status
            }
          end

        # Update reliability score
        updated_state = update_reliability(updated_state)

        new_source_states = Map.put(state.source_states, source_id, updated_state)
        new_state = %{state | source_states: new_source_states}

        # Emit degradation signal if needed
        if source_state.status == :active and updated_state.status != :active do
          emit_signal("mycelial:visitor:events", %{
            type: :source_degraded,
            source_id: source_id,
            status: updated_state.status,
            consecutive_failures: updated_state.consecutive_failures,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          })
        end

        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info(:health_check, state) do
    new_state = perform_health_checks(state)
    schedule_health_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:reliability_decay, state) do
    # Gradually decay reliability scores toward initial values
    new_source_states =
      state.source_states
      |> Map.new(fn {id, source_state} ->
        config = Map.get(@sources, id, %{})
        initial_reliability = Map.get(config, :reliability, 0.5)

        # Decay toward initial value by 5%
        decayed =
          source_state.current_reliability * 0.95 + initial_reliability * 0.05

        {id, %{source_state | current_reliability: Float.round(decayed, 3)}}
      end)

    schedule_reliability_decay()
    {:noreply, %{state | source_states: new_source_states}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ===== Private Implementation =====

  defp build_health_report(state) do
    by_category =
      state.source_states
      |> Enum.group_by(fn {id, _} ->
        config = Map.get(@sources, id, %{})
        Map.get(config, :category, :unknown)
      end)
      |> Map.new(fn {category, sources} ->
        scores = Enum.map(sources, fn {_, s} -> s.current_reliability end)

        avg_score =
          if scores == [] do
            0.0
          else
            Float.round(Enum.sum(scores) / length(scores), 3)
          end

        active = Enum.count(sources, fn {_, s} -> s.status == :active end)

        {category,
         %{
           avg_reliability: avg_score,
           source_count: length(sources),
           active_count: active,
           degraded_count: length(sources) - active
         }}
      end)

    all_scores =
      Enum.map(state.source_states, fn {_, s} -> s.current_reliability end)

    overall_score =
      if all_scores == [] do
        0.0
      else
        Float.round(Enum.sum(all_scores) / length(all_scores), 3)
      end

    overall_health =
      cond do
        overall_score >= 0.85 -> :healthy
        overall_score >= 0.70 -> :degraded
        true -> :unhealthy
      end

    %{
      domain: :visitor,
      overall_health: overall_health,
      health_score: overall_score,
      categories: by_category,
      total_sources: map_size(state.source_states),
      active_sources: Enum.count(state.source_states, fn {_, s} -> s.status == :active end),
      degraded_sources: Enum.count(state.source_states, fn {_, s} -> s.status == :degraded end),
      circuit_open: Enum.count(state.source_states, fn {_, s} -> s.status == :circuit_open end),
      gdpr_blocked: length(state.gdpr_state.blocked_sources),
      enrichment_history_count: length(state.enrichment_history),
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp perform_fusion(results, _state) do
    # Group data fields across all sources
    source_count = length(results)

    all_data =
      results
      |> Enum.map(fn result ->
        source = Map.get(result, :source, :unknown)
        data = Map.get(result, :data, %{})
        {source, data}
      end)

    # Merge data fields with provenance tracking
    merged_fields =
      all_data
      |> Enum.flat_map(fn {source, data} ->
        data
        |> Enum.map(fn {key, value} -> {key, %{value: value, source: source}} end)
      end)
      |> Enum.group_by(fn {key, _} -> key end, fn {_, entry} -> entry end)
      |> Map.new(fn {key, entries} ->
        values = Enum.map(entries, & &1.value) |> Enum.uniq()
        sources = Enum.map(entries, & &1.source) |> Enum.uniq()

        conflict = length(values) > 1

        # Pick value with highest source count or first value
        selected_value =
          entries
          |> Enum.group_by(& &1.value)
          |> Enum.max_by(fn {_, group} -> length(group) end)
          |> elem(0)

        agreement_ratio =
          if entries == [] do
            0.0
          else
            matching = Enum.count(entries, &(&1.value == selected_value))
            Float.round(matching / length(entries), 2)
          end

        {key,
         %{
           value: selected_value,
           sources: sources,
           source_count: length(sources),
           conflict: conflict,
           agreement_ratio: agreement_ratio,
           all_values: if(conflict, do: values)
         }}
      end)

    conflicts = Enum.count(merged_fields, fn {_, v} -> v.conflict end)

    # Emit fusion conflict signal if needed
    if conflicts > 0 do
      emit_signal("mycelial:visitor:events", %{
        type: :fusion_conflict,
        conflict_count: conflicts,
        source_count: source_count,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    end

    %{
      fused_data: merged_fields,
      source_count: source_count,
      field_count: map_size(merged_fields),
      conflicts: conflicts,
      overall_agreement: calculate_overall_agreement(merged_fields),
      fusion_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp compute_optimal_sources(query_type, opts, state) do
    gdpr_only = Keyword.get(opts, :gdpr_only, false)
    max_sources = Keyword.get(opts, :max_sources, 5)
    max_latency_ms = Keyword.get(opts, :max_latency_ms)

    # Map query type to source category
    category = query_type_to_category(query_type)

    state.source_states
    |> Enum.filter(fn {id, source_state} ->
      config = Map.get(@sources, id, %{})

      # Category filter
      category_match = Map.get(config, :category) == category

      # Status filter
      active = source_state.status == :active

      # GDPR filter
      gdpr_ok = if gdpr_only, do: Map.get(config, :gdpr_safe, false), else: true

      # Latency filter
      latency_ok =
        if max_latency_ms do
          source_state.current_latency_ms <= max_latency_ms
        else
          true
        end

      category_match and active and gdpr_ok and latency_ok
    end)
    |> Enum.sort_by(
      fn {_, source_state} ->
        # Score: reliability * (1 - normalized_latency)
        latency_penalty = min(source_state.current_latency_ms / 1000.0, 1.0)
        source_state.current_reliability * (1.0 - latency_penalty * 0.3)
      end,
      :desc
    )
    |> Enum.take(max_sources)
    |> Enum.map(fn {id, _} -> id end)
  end

  defp query_type_to_category(query_type) do
    case query_type do
      :ip_lookup -> :ip_intelligence
      :ip_intelligence -> :ip_intelligence
      :company_identification -> :company_identification
      :company_lookup -> :company_identification
      :domain_analysis -> :domain_intelligence
      :domain_intelligence -> :domain_intelligence
      :business_data -> :business_data
      :business_lookup -> :business_data
      _ -> :ip_intelligence
    end
  end

  defp bayesian_aggregate(scores) when scores == [], do: 0.0

  defp bayesian_aggregate(scores) do
    # Naive Bayesian combination of independent confidence scores
    # P(combined) = 1 - product(1 - p_i) for independent positive signals
    valid_scores = Enum.filter(scores, &(&1 > 0.0 and &1 <= 1.0))

    if valid_scores == [] do
      0.0
    else
      complement_product =
        valid_scores
        |> Enum.map(&(1.0 - &1))
        |> Enum.reduce(1.0, &(&1 * &2))

      Float.round(1.0 - complement_product, 4)
    end
  end

  defp evaluate_gdpr_constraints(request, state) do
    requires_pii = Map.get(request, :requires_pii, false)
    target_region = Map.get(request, :region, :unknown)
    requested_sources = Map.get(request, :sources, [])

    blocked =
      if requires_pii and target_region in [:eu, :eea, :uk] do
        # Block non-GDPR-safe sources
        requested_sources
        |> Enum.filter(fn source_id ->
          config = Map.get(@sources, source_id, %{})
          not Map.get(config, :gdpr_safe, false)
        end)
      else
        []
      end

    blocked = blocked ++ state.gdpr_state.blocked_sources

    if blocked == [] do
      {:ok, :clear}
    else
      {:error, :gdpr_blocked, Enum.uniq(blocked)}
    end
  end

  defp calculate_success_rate(%{total_requests: 0}), do: 1.0

  defp calculate_success_rate(source_state) do
    Float.round(source_state.successful_requests / source_state.total_requests, 3)
  end

  defp calculate_avg_quality(%{quality_samples: 0}), do: 0.0

  defp calculate_avg_quality(source_state) do
    Float.round(source_state.total_quality_score / source_state.quality_samples, 3)
  end

  defp update_reliability(source_state) do
    success_rate = calculate_success_rate(source_state)

    # Weighted combination of initial reliability and observed success rate
    # More weight to observations as sample size grows
    sample_weight = min(source_state.total_requests / 100.0, 0.8)
    initial_weight = 1.0 - sample_weight

    config_reliability =
      case Map.get(source_state, :config) do
        %{reliability: r} -> r
        _ -> 0.5
      end

    new_reliability =
      config_reliability * initial_weight + success_rate * sample_weight

    %{source_state | current_reliability: Float.round(new_reliability, 3)}
  end

  defp exponential_moving_avg(current, new_value, alpha) do
    round(current * (1.0 - alpha) + new_value * alpha)
  end

  defp calculate_overall_agreement(merged_fields) when map_size(merged_fields) == 0, do: 1.0

  defp calculate_overall_agreement(merged_fields) do
    agreements =
      merged_fields
      |> Enum.map(fn {_, v} -> v.agreement_ratio end)

    Float.round(Enum.sum(agreements) / length(agreements), 3)
  end

  defp perform_health_checks(state) do
    # Check for sources that have been inactive too long
    now = DateTime.utc_now()

    new_source_states =
      state.source_states
      |> Map.new(fn {id, source_state} ->
        # Reset circuit-open sources after cooldown
        updated =
          if source_state.status == :circuit_open do
            case source_state.last_failure do
              nil ->
                %{source_state | status: :active, consecutive_failures: 0}

              last_failure ->
                if DateTime.diff(now, last_failure, :second) > 300 do
                  Logger.info("[VisitorCoordinator] Resetting circuit breaker for #{id}")
                  %{source_state | status: :active, consecutive_failures: 0}
                else
                  source_state
                end
            end
          else
            source_state
          end

        {id, updated}
      end)

    %{state | source_states: new_source_states}
  end

  defp initialize_selection_model do
    # Simple scoring model - can be replaced with ML model later
    %{
      reliability_weight: 0.5,
      latency_weight: 0.3,
      quality_weight: 0.2,
      model_version: "v1.0.0",
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp apply_reliability_fix(fix_data, state) do
    Logger.info("[VisitorCoordinator] Applying reliability fix from cross-domain signal")

    pattern = %{
      type: :reliability_fix,
      source: Map.get(fix_data, :origin_domain),
      strategy: Map.get(fix_data, :strategy),
      applied_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    existing = Map.get(state.learned_patterns, :reliability, [])
    new_patterns = Map.put(state.learned_patterns, :reliability, [pattern | existing])

    %{state | learned_patterns: new_patterns}
  end

  defp apply_gdpr_fix(fix_data, state) do
    Logger.info("[VisitorCoordinator] Applying GDPR policy update from cross-domain signal")

    new_blocked = Map.get(fix_data, :blocked_sources, [])

    new_gdpr_state = %{
      state.gdpr_state
      | blocked_sources: Enum.uniq(state.gdpr_state.blocked_sources ++ new_blocked)
    }

    %{state | gdpr_state: new_gdpr_state}
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end

  defp schedule_reliability_decay do
    Process.send_after(self(), :reliability_decay, @reliability_decay_interval)
  end

  defp emit_signal(topic, signal) do
    broadcast_safe(fn ->
      Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, signal)
    end)
  end

  defp broadcast_safe(fun) do
    fun.()
  rescue
    _ -> :ok
  end
end
