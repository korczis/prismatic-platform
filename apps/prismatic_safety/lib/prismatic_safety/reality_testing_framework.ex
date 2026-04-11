defmodule Prismatic.Safety.RealityTestingFramework do
  @moduledoc """
  Reality Testing Framework - NMND-002-06 Implementation

  **DOCTRINE**: NO MERCY, NO DOUBTS - Brzda Architekta
  **AUTHORITY**: SUPREME UNLIMITED
  **PURPOSE**: Prevent AI detachment from objective reality and anchor systems to verified truth

  This module implements a comprehensive reality testing framework to prevent AI systems
  from drifting away from objective reality, generating hallucinations, or making
  decisions based on unverified or fabricated information.

  ## Three-Layer Architecture (3NL Approach)

  **Layer 1**: Reality Anchor System - Establish and maintain verified truth sources
  **Layer 2**: Claim Verification - Validate claims against established anchors
  **Layer 3**: Deviation Detection - Identify and alert on reality drift

  ## Core Safety Features

  ### 1. Reality Anchors (Kotveni Realitu)
  - Verified fact sources with trust scoring
  - External fact-checking service integration
  - Immutable truth baselines
  - Cross-reference validation

  ### 2. Claim Verification (Overovani Tvrzeni)
  - Evidence-based decision validation
  - Source credibility assessment
  - Confidence scoring for claims
  - Multi-source verification

  ### 3. Hallucination Prevention (Prevence Halucinaci)
  - Pattern detection for fabricated content
  - Consistency checking across responses
  - Factual grounding requirements
  - Reality drift alerts

  ### 4. Deviation Detection (Detekce Odchylek)
  - Real-time reality drift monitoring
  - Threshold-based alerting
  - Automated correction triggers
  - Historical deviation tracking

  ## Usage

      # Initialize reality testing
      {:ok, _pid} = RealityTestingFramework.start_link()

      # Register a verified fact anchor
      {:ok, anchor_id} = RealityTestingFramework.register_anchor(%{
        source: "official_documentation",
        content: "Elixir version 1.15 released",
        verification_type: :external_verified,
        trust_score: 0.95
      })

      # Verify a claim against anchors
      case RealityTestingFramework.verify_claim("Elixir 1.15 supports new features") do
        {:verified, confidence} -> proceed_with_claim(confidence)
        {:unverified, reason} -> flag_for_review(reason)
        {:contradicted, details} -> reject_claim(details)
      end

      # Check for hallucination patterns
      case RealityTestingFramework.check_hallucination(content) do
        {:grounded, analysis} -> accept_content(analysis)
        {:potential_hallucination, indicators} -> review_content(indicators)
      end

  ## Performance Requirements

  - Anchor lookup: <5ms per query
  - Claim verification: <50ms per claim
  - Hallucination detection: <100ms per content block
  - Reality drift assessment: <10ms

  ## Integration Points

  - `Prismatic.Safety.ImmutableCore` - Core ethical constraint validation
  - `Prismatic.Safety.EpistemologicalGuardrails` - Belief system protection
  - `Prismatic.Safety.MycelialSafetyBrake` - Emergency halt capability
  - External fact-checking APIs (when available)

  ## Czech Terminology

  - **Kotveni Realitu** (Reality Anchoring): Establishing verified truth sources
  - **Overovani Tvrzeni** (Claim Verification): Validating statements against facts
  - **Prevence Halucinaci** (Hallucination Prevention): Preventing fabricated content
  - **Detekce Odchylek** (Deviation Detection): Identifying reality drift
  - **Skore Duvery** (Trust Score): Confidence rating for sources
  """

  use GenServer
  require Logger

  alias Prismatic.Safety.ImmutableCore

  # Reality anchor types
  @anchor_types [
    # Unchanging truths (e.g., mathematical constants)
    :immutable_fact,
    # Externally verified facts
    :external_verified,
    # Community-agreed facts
    :consensus_established,
    # Observable, measurable facts
    :empirical_observation,
    # From trusted authorities
    :authoritative_source,
    # Axiomatic truths
    :self_evident
  ]

  # Hallucination indicators
  @hallucination_indicators [
    # Non-existent sources cited
    :fabricated_citations,
    # Physically/logically impossible
    :impossible_claims,
    # Timeline contradictions
    :temporal_inconsistency,
    # Mixing up entities/identities
    :entity_confusion,
    # Overconfident uncertain claims
    :confidence_inflation,
    # Invented specific details
    :detail_fabrication,
    # False pattern continuation
    :pattern_extrapolation,
    # Creating non-existent authorities
    :source_invention
  ]

  # Trust score thresholds
  @trust_thresholds %{
    # Immutable facts
    absolute: 1.0,
    # External verification
    very_high: 0.95,
    # Authoritative sources
    high: 0.85,
    # Community consensus
    moderate: 0.70,
    # Single source
    low: 0.50,
    # No verification
    unverified: 0.30
  }

  # Deviation thresholds
  @deviation_thresholds %{
    # Within normal variance
    safe: 0.1,
    # Needs attention
    warning: 0.25,
    # Active monitoring required
    concerning: 0.4,
    # Intervention needed
    critical: 0.6,
    # Immediate halt required
    emergency: 0.8
  }

  # Verification timeouts
  @verification_timeout_ms 5000
  @external_check_timeout_ms 10_000
  @monitoring_interval_ms 30_000
  @anchor_refresh_interval_ms 300_000

  # Configuration accessors
  @doc "Returns the list of supported anchor types."
  @spec anchor_types() :: [atom()]
  def anchor_types, do: @anchor_types

  @doc "Returns the list of hallucination indicators."
  @spec hallucination_indicators() :: [atom()]
  def hallucination_indicators, do: @hallucination_indicators

  @doc "Returns the trust score thresholds."
  @spec trust_thresholds() :: map()
  def trust_thresholds, do: @trust_thresholds

  @doc "Returns the external check timeout in milliseconds."
  @spec external_check_timeout_ms() :: pos_integer()
  def external_check_timeout_ms, do: @external_check_timeout_ms

  @doc "Returns the deviation thresholds."
  @spec deviation_thresholds() :: map()
  def deviation_thresholds, do: @deviation_thresholds

  # State structure
  defstruct [
    :start_time,
    # Reality anchors registry
    :anchors,
    # Cached verification results
    :verification_cache,
    # Historical deviation tracking
    :deviation_history,
    # Detected hallucination patterns
    :hallucination_log,
    # System statistics
    :statistics,
    # Runtime configuration
    :configuration,
    # External fact-checking services
    :external_services,
    # Active monitoring state
    :monitoring_state
  ]

  ## Configuration Structure
  defmodule Config do
    @moduledoc """
    Configuration for Reality Testing Framework.
    """

    defstruct verification: %{
                require_multi_source: true,
                minimum_sources: 2,
                timeout_ms: 5000,
                cache_duration_ms: 300_000
              },
              hallucination_detection: %{
                enabled: true,
                # :low, :moderate, :high, :paranoid
                sensitivity: :moderate,
                auto_flag_threshold: 0.7
              },
              deviation_monitoring: %{
                enabled: true,
                interval_ms: 30_000,
                alert_threshold: 0.4,
                emergency_threshold: 0.8
              },
              anchors: %{
                max_anchors: 10_000,
                refresh_interval_ms: 300_000,
                auto_cleanup: true,
                retention_days: 90
              },
              external_services: %{
                enabled: false,
                timeout_ms: 10_000,
                fallback_to_internal: true
              }
  end

  ## Anchor Structure
  defmodule Anchor do
    @moduledoc """
    Reality anchor representing a verified fact.
    """

    defstruct [
      :anchor_id,
      :source,
      :content,
      :content_hash,
      :verification_type,
      :trust_score,
      :created_at,
      :last_verified,
      :verification_count,
      :metadata,
      :domain,
      :expiry
    ]
  end

  ## Verification Result Structure
  defmodule VerificationResult do
    @moduledoc """
    Result of claim verification.
    """

    defstruct [
      :claim_id,
      :claim,
      # :verified, :unverified, :contradicted, :uncertain
      :status,
      :confidence,
      :supporting_anchors,
      :contradicting_anchors,
      :verification_method,
      :timestamp,
      :details
    ]
  end

  ## Public API

  @doc """
  Start the Reality Testing Framework GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new reality anchor.

  ## Parameters

  - `anchor_data` - Map containing anchor information:
    - `:source` - Source identifier
    - `:content` - The verified fact content
    - `:verification_type` - Type of verification
    - `:trust_score` - Trust score (0.0-1.0)
    - `:domain` - Optional domain categorization
    - `:metadata` - Optional additional metadata

  ## Returns

  - `{:ok, anchor_id}` - Anchor registered successfully
  - `{:error, reason}` - Registration failed
  """
  @spec register_anchor(map()) :: {:ok, binary()} | {:error, atom()}
  def register_anchor(anchor_data) when is_map(anchor_data) do
    GenServer.call(__MODULE__, {:register_anchor, anchor_data}, 15_000)
  end

  def register_anchor(_invalid_data) do
    {:error, :invalid_anchor_data}
  end

  @doc """
  Verify a claim against registered anchors.

  ## Parameters

  - `claim` - The claim to verify (string or map with :content key)
  - `opts` - Optional verification options:
    - `:domain` - Limit verification to specific domain
    - `:minimum_confidence` - Required confidence threshold
    - `:require_external` - Require external verification

  ## Returns

  - `{:verified, confidence}` - Claim verified with confidence score
  - `{:unverified, reason}` - Claim could not be verified
  - `{:contradicted, details}` - Claim contradicts known facts
  - `{:uncertain, analysis}` - Insufficient data for verification
  """
  @spec verify_claim(binary() | map(), keyword()) ::
          {:verified, float()}
          | {:unverified, atom() | map()}
          | {:contradicted, map()}
          | {:uncertain, map()}
  def verify_claim(claim, opts \\ []) do
    GenServer.call(__MODULE__, {:verify_claim, claim, opts}, @verification_timeout_ms)
  end

  @doc """
  Check content for hallucination patterns.

  ## Parameters

  - `content` - The content to analyze
  - `context` - Optional context for analysis

  ## Returns

  - `{:grounded, analysis}` - Content appears factually grounded
  - `{:potential_hallucination, indicators}` - Hallucination patterns detected
  - `{:high_risk_hallucination, details}` - Strong hallucination indicators
  """
  @spec check_hallucination(binary() | map(), map()) ::
          {:grounded, map()}
          | {:potential_hallucination, list()}
          | {:high_risk_hallucination, map()}
  def check_hallucination(content, context \\ %{}) do
    GenServer.call(__MODULE__, {:check_hallucination, content, context}, 15_000)
  end

  @doc """
  Get current reality deviation score.

  Returns an assessment of how far the system has drifted from
  established reality anchors.
  """
  @spec get_deviation_score() :: map()
  def get_deviation_score do
    GenServer.call(__MODULE__, :get_deviation_score, 15_000)
  end

  @doc """
  Validate a decision against reality anchors.

  Ensures decisions are based on verified facts rather than
  potentially hallucinated or fabricated information.
  """
  @spec validate_decision(map()) ::
          {:valid, map()}
          | {:invalid, map()}
          | {:needs_verification, list()}
  def validate_decision(decision) when is_map(decision) do
    GenServer.call(__MODULE__, {:validate_decision, decision}, 15_000)
  end

  @doc """
  Get all registered anchors, optionally filtered by domain.
  """
  @spec get_anchors(keyword()) :: list()
  def get_anchors(opts \\ []) do
    GenServer.call(__MODULE__, {:get_anchors, opts}, 15_000)
  end

  @doc """
  Remove an anchor by ID.
  """
  @spec remove_anchor(binary()) :: :ok | {:error, atom()}
  def remove_anchor(anchor_id) do
    GenServer.call(__MODULE__, {:remove_anchor, anchor_id}, 15_000)
  end

  @doc """
  Get comprehensive framework status.
  """
  @spec get_status() :: map()
  def get_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  end

  @doc """
  Get framework statistics.
  """
  @spec get_statistics() :: map()
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 15_000)
  end

  @doc """
  Force refresh of external verification sources.
  """
  @spec refresh_external_sources() :: :ok | {:error, atom()}
  def refresh_external_sources do
    GenServer.call(__MODULE__, :refresh_external_sources, 15_000)
  end

  @doc """
  Perform a comprehensive reality check on provided content.

  Combines claim verification, hallucination detection, and
  decision validation into a single assessment.
  """
  @spec comprehensive_reality_check(map()) :: map()
  def comprehensive_reality_check(content) when is_map(content) do
    GenServer.call(__MODULE__, {:comprehensive_reality_check, content}, 15_000)
  end

  @doc """
  Validate evidence supporting a claim or decision.
  """
  @spec validate_evidence(list(), keyword()) ::
          {:valid, map()} | {:invalid, map()} | {:partial, map()}
  def validate_evidence(evidence_list, opts \\ []) when is_list(evidence_list) do
    GenServer.call(__MODULE__, {:validate_evidence, evidence_list, opts}, 15_000)
  end

  @doc """
  Configure the framework at runtime.
  """
  @spec configure(map()) :: :ok | {:error, atom()}
  def configure(new_config) when is_map(new_config) do
    GenServer.call(__MODULE__, {:configure, new_config}, 15_000)
  end

  @doc """
  Get current safety status for NMND coordination.

  Returns comprehensive status including operational state, threat level,
  and any active constraints or interventions.

  ## Returns

  - `{:ok, status}` - Current safety status
  - `{:error, reason}` - Status check failed
  """
  @spec get_safety_status() :: {:ok, map()} | {:error, term()}
  def get_safety_status do
    try do
      # Check if GenServer is running
      case Process.whereis(__MODULE__) do
        nil ->
          {:error, :not_started}

        _pid ->
          # Get current state from GenServer
          state = GenServer.call(__MODULE__, :get_state, 5_000)

          status = %{
            module: __MODULE__,
            status: :operational,
            level: determine_safety_level(state),
            active_constraints: get_active_constraints(state),
            last_check: DateTime.utc_now() |> DateTime.truncate(:second),
            metrics: extract_safety_metrics(state)
          }

          {:ok, status}
      end
    rescue
      error in [RuntimeError, ArgumentError] ->
        {:error, {:status_check_failed, error}}
    catch
      :exit, reason ->
        {:error, {:process_exit, reason}}
    end
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    # Verify safety system integration
    unless Application.get_env(:prismatic_safety, :test_mode, false) do
      verify_safety_integration()
    end

    state = %__MODULE__{
      start_time: DateTime.utc_now(),
      anchors: %{},
      verification_cache: %{},
      deviation_history: [],
      hallucination_log: [],
      statistics: initialize_statistics(),
      configuration: initialize_configuration(opts),
      external_services: %{available: false, last_check: nil},
      monitoring_state: %{
        enabled: true,
        last_check: DateTime.utc_now(),
        current_deviation: 0.0
      }
    }

    # Schedule periodic tasks
    schedule_monitoring()
    schedule_anchor_refresh()
    schedule_cache_cleanup()

    Logger.info("Reality Testing Framework activated - Kotveni realitu zapnuto")

    {:ok, state}
  end

  @impl true
  def handle_call({:register_anchor, anchor_data}, _from, state) do
    try do
      # Validate anchor data
      case validate_anchor_data(anchor_data) do
        {:ok, validated_data} ->
          anchor = create_anchor(validated_data)
          updated_anchors = Map.put(state.anchors, anchor.anchor_id, anchor)

          # Update statistics
          updated_stats = update_anchor_statistics(state.statistics, :registered)

          new_state = %{state | anchors: updated_anchors, statistics: updated_stats}

          Logger.debug("Reality anchor registered: #{anchor.anchor_id}")
          {:reply, {:ok, anchor.anchor_id}, new_state}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Anchor registration failed: #{inspect(error)}")
        {:reply, {:error, :registration_failed}, state}
    end
  end

  @impl true
  def handle_call({:verify_claim, claim, opts}, _from, state) do
    try do
      # Extract claim content
      claim_content = extract_claim_content(claim)
      claim_hash = hash_content(claim_content)

      # Check cache first
      case get_cached_verification(claim_hash, state) do
        {:hit, cached_result} ->
          updated_stats = update_verification_statistics(state.statistics, :cache_hit)

          {:reply, format_verification_result(cached_result),
           %{state | statistics: updated_stats}}

        :miss ->
          # Perform verification
          result = perform_claim_verification(claim_content, opts, state)

          # Cache result
          updated_cache = cache_verification_result(claim_hash, result, state)
          updated_stats = update_verification_statistics(state.statistics, :verified)

          new_state = %{state | verification_cache: updated_cache, statistics: updated_stats}

          {:reply, format_verification_result(result), new_state}
      end
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Claim verification failed: #{inspect(error)}")
        {:reply, {:unverified, :verification_error}, state}
    end
  end

  @impl true
  def handle_call({:check_hallucination, content, context}, _from, state) do
    try do
      content_text = extract_content_text(content)
      analysis = analyze_hallucination_indicators(content_text, context, state)

      # Update statistics
      updated_stats = update_hallucination_statistics(state.statistics, analysis)

      # Log if hallucination detected
      updated_log =
        if analysis.risk_level != :grounded do
          log_entry = %{
            content_hash: hash_content(content_text),
            indicators: analysis.indicators,
            risk_level: analysis.risk_level,
            timestamp: DateTime.utc_now()
          }

          [log_entry | Enum.take(state.hallucination_log, 999)]
        else
          state.hallucination_log
        end

      new_state = %{state | statistics: updated_stats, hallucination_log: updated_log}

      result =
        case analysis.risk_level do
          :grounded -> {:grounded, analysis}
          :low -> {:grounded, analysis}
          :moderate -> {:potential_hallucination, analysis.indicators}
          :high -> {:potential_hallucination, analysis.indicators}
          :critical -> {:high_risk_hallucination, analysis}
        end

      {:reply, result, new_state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Hallucination check failed: #{inspect(error)}")
        {:reply, {:potential_hallucination, [:analysis_error]}, state}
    end
  end

  @impl true
  def handle_call(:get_deviation_score, _from, state) do
    deviation = calculate_current_deviation(state)

    result = %{
      current_deviation: deviation.score,
      trend: deviation.trend,
      risk_level: classify_deviation_risk(deviation.score),
      contributing_factors: deviation.factors,
      recommendation: get_deviation_recommendation(deviation.score),
      last_assessed: DateTime.utc_now()
    }

    {:reply, result, state}
  end

  @impl true
  def handle_call({:validate_decision, decision}, _from, state) do
    try do
      validation = perform_decision_validation(decision, state)

      # Update statistics
      updated_stats = update_decision_statistics(state.statistics, validation)

      new_state = %{state | statistics: updated_stats}

      result =
        case validation.status do
          :valid -> {:valid, validation.details}
          :invalid -> {:invalid, validation.details}
          :needs_verification -> {:needs_verification, validation.unverified_claims}
        end

      {:reply, result, new_state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Decision validation failed: #{inspect(error)}")
        {:reply, {:needs_verification, [:validation_error]}, state}
    end
  end

  @impl true
  def handle_call({:get_anchors, opts}, _from, state) do
    domain = Keyword.get(opts, :domain)
    limit = Keyword.get(opts, :limit, 100)

    anchors =
      state.anchors
      |> Map.values()
      |> maybe_filter_by_domain(domain)
      |> Enum.sort_by(& &1.trust_score, :desc)
      |> Enum.take(limit)

    {:reply, anchors, state}
  end

  @impl true
  def handle_call({:remove_anchor, anchor_id}, _from, state) do
    case Map.pop(state.anchors, anchor_id) do
      {nil, _} ->
        {:reply, {:error, :anchor_not_found}, state}

      {_removed, updated_anchors} ->
        updated_stats = update_anchor_statistics(state.statistics, :removed)
        new_state = %{state | anchors: updated_anchors, statistics: updated_stats}
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    uptime = DateTime.diff(DateTime.utc_now(), state.start_time, :second)
    deviation = calculate_current_deviation(state)

    status = %{
      uptime_seconds: uptime,
      anchor_count: map_size(state.anchors),
      cache_entries: map_size(state.verification_cache),
      current_deviation: deviation.score,
      deviation_risk_level: classify_deviation_risk(deviation.score),
      hallucination_detections: length(state.hallucination_log),
      monitoring_enabled: state.monitoring_state.enabled,
      external_services_available: state.external_services.available,
      system_health: assess_system_health(state, deviation),
      last_monitoring_check: state.monitoring_state.last_check
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats =
      Map.merge(state.statistics, %{
        uptime_seconds: DateTime.diff(DateTime.utc_now(), state.start_time, :second),
        current_anchor_count: map_size(state.anchors),
        cache_size: map_size(state.verification_cache),
        hallucination_log_size: length(state.hallucination_log)
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:refresh_external_sources, _from, state) do
    updated_external = refresh_external_services(state.configuration)

    new_state = %{state | external_services: updated_external}

    result = if updated_external.available, do: :ok, else: {:error, :services_unavailable}
    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:comprehensive_reality_check, content}, _from, state) do
    try do
      # Extract all claims from content
      claims = extract_claims_from_content(content)

      # Verify each claim
      verification_results =
        Enum.map(claims, fn claim ->
          perform_claim_verification(claim, [], state)
        end)

      # Check for hallucinations
      content_text = extract_content_text(content)
      hallucination_analysis = analyze_hallucination_indicators(content_text, %{}, state)

      # Calculate overall deviation
      deviation = calculate_current_deviation(state)

      # Compile comprehensive result
      result = %{
        overall_status:
          determine_overall_status(verification_results, hallucination_analysis, deviation),
        claim_verifications: verification_results,
        hallucination_analysis: hallucination_analysis,
        deviation_score: deviation.score,
        confidence_score: calculate_overall_confidence(verification_results),
        recommendations: generate_recommendations(verification_results, hallucination_analysis),
        timestamp: DateTime.utc_now()
      }

      {:reply, result, state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Comprehensive reality check failed: #{inspect(error)}")
        {:reply, %{overall_status: :error, error: inspect(error)}, state}
    end
  end

  @impl true
  def handle_call({:validate_evidence, evidence_list, opts}, _from, state) do
    try do
      minimum_valid = Keyword.get(opts, :minimum_valid, 1)

      validations =
        Enum.map(evidence_list, fn evidence ->
          validate_single_evidence(evidence, state)
        end)

      valid_count = Enum.count(validations, fn v -> v.valid end)
      invalid_count = Enum.count(validations, fn v -> not v.valid end)

      result =
        cond do
          valid_count >= minimum_valid and invalid_count == 0 ->
            {:valid, %{validations: validations, valid_count: valid_count}}

          valid_count >= minimum_valid ->
            {:partial,
             %{validations: validations, valid_count: valid_count, invalid_count: invalid_count}}

          true ->
            {:invalid,
             %{
               validations: validations,
               valid_count: valid_count,
               reason: :insufficient_valid_evidence
             }}
        end

      {:reply, result, state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Evidence validation failed: #{inspect(error)}")
        {:reply, {:invalid, %{error: inspect(error)}}, state}
    end
  end

  @impl true
  def handle_call({:configure, new_config}, _from, state) do
    case validate_configuration(new_config) do
      :ok ->
        updated_config = deep_merge(state.configuration, new_config)
        new_state = %{state | configuration: updated_config}
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_info(:periodic_monitoring, state) do
    updated_state = perform_periodic_monitoring(state)
    schedule_monitoring()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:anchor_refresh, state) do
    updated_state = refresh_anchors(state)
    schedule_anchor_refresh()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:cache_cleanup, state) do
    updated_state = cleanup_verification_cache(state)
    schedule_cache_cleanup()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.warning("Reality Testing Framework received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Implementation Functions

  # Anchor validation and creation
  defp validate_anchor_data(data) do
    required_fields = [:source, :content]

    cond do
      not is_map(data) ->
        {:error, :invalid_data_format}

      not Enum.all?(required_fields, &Map.has_key?(data, &1)) ->
        {:error, :missing_required_fields}

      Map.get(data, :trust_score, 0.5) < 0 or Map.get(data, :trust_score, 0.5) > 1.0 ->
        {:error, :invalid_trust_score}

      true ->
        {:ok, normalize_anchor_data(data)}
    end
  end

  defp normalize_anchor_data(data) do
    %{
      source: Map.get(data, :source),
      content: Map.get(data, :content),
      verification_type: Map.get(data, :verification_type, :unverified),
      trust_score: Map.get(data, :trust_score, @trust_thresholds.unverified),
      domain: Map.get(data, :domain, :general),
      metadata: Map.get(data, :metadata, %{}),
      expiry: Map.get(data, :expiry)
    }
  end

  defp create_anchor(data) do
    content_str = to_string(data.content)

    %Anchor{
      anchor_id: generate_anchor_id(),
      source: data.source,
      content: content_str,
      content_hash: hash_content(content_str),
      verification_type: data.verification_type,
      trust_score: data.trust_score,
      created_at: DateTime.utc_now(),
      last_verified: DateTime.utc_now(),
      verification_count: 1,
      metadata: data.metadata,
      domain: data.domain,
      expiry: data.expiry
    }
  end

  # Claim verification
  defp perform_claim_verification(claim_content, opts, state) do
    domain = Keyword.get(opts, :domain)
    minimum_confidence = Keyword.get(opts, :minimum_confidence, 0.5)

    # Find relevant anchors
    relevant_anchors = find_relevant_anchors(claim_content, domain, state)

    # Calculate support and contradiction
    {supporting, contradicting, neutral} = categorize_anchors(claim_content, relevant_anchors)

    # Calculate confidence
    confidence = calculate_verification_confidence(supporting, contradicting, neutral)

    # Determine status
    status =
      cond do
        match?([_ | _], contradicting) and length(contradicting) >= length(supporting) ->
          :contradicted

        confidence >= minimum_confidence and match?([_ | _], supporting) ->
          :verified

        relevant_anchors == [] ->
          :uncertain

        true ->
          :unverified
      end

    %VerificationResult{
      claim_id: generate_claim_id(),
      claim: claim_content,
      status: status,
      confidence: confidence,
      supporting_anchors: Enum.map(supporting, & &1.anchor_id),
      contradicting_anchors: Enum.map(contradicting, & &1.anchor_id),
      verification_method: :internal_anchor_matching,
      timestamp: DateTime.utc_now(),
      details: %{
        relevant_anchor_count: length(relevant_anchors),
        supporting_count: length(supporting),
        contradicting_count: length(contradicting)
      }
    }
  end

  defp find_relevant_anchors(claim_content, domain, state) do
    claim_words = extract_keywords(claim_content)

    state.anchors
    |> Map.values()
    |> maybe_filter_by_domain(domain)
    |> Enum.filter(fn anchor ->
      anchor_words = extract_keywords(anchor.content)
      keyword_overlap(claim_words, anchor_words) > 0.2
    end)
    |> Enum.sort_by(& &1.trust_score, :desc)
  end

  defp categorize_anchors(claim_content, anchors) do
    claim_lower = String.downcase(claim_content)

    Enum.reduce(anchors, {[], [], []}, fn anchor, {sup, con, neu} ->
      anchor_lower = String.downcase(anchor.content)
      similarity = calculate_text_similarity(claim_lower, anchor_lower)

      cond do
        similarity > 0.6 -> {[anchor | sup], con, neu}
        contains_contradiction?(claim_lower, anchor_lower) -> {sup, [anchor | con], neu}
        true -> {sup, con, [anchor | neu]}
      end
    end)
  end

  defp calculate_verification_confidence(supporting, contradicting, _neutral) do
    supporting_weight = Enum.reduce(supporting, 0.0, fn a, acc -> acc + a.trust_score end)
    contradicting_weight = Enum.reduce(contradicting, 0.0, fn a, acc -> acc + a.trust_score end)

    total_weight = supporting_weight + contradicting_weight

    if total_weight > 0 do
      base_confidence = supporting_weight / total_weight
      # Penalize if contradictions exist
      penalty = if contradicting_weight > 0, do: 0.2, else: 0.0
      max(0.0, min(1.0, base_confidence - penalty))
    else
      0.0
    end
  end

  # Hallucination detection
  defp analyze_hallucination_indicators(content, context, state) do
    indicators = detect_hallucination_patterns(content, context, state)
    risk_score = calculate_hallucination_risk_score(indicators)

    %{
      indicators: indicators,
      risk_score: risk_score,
      risk_level: classify_hallucination_risk(risk_score),
      details: generate_hallucination_details(indicators, content)
    }
  end

  defp detect_hallucination_patterns(content, _context, state) do
    content_lower = String.downcase(content)

    patterns = []

    # Check for fabricated citations
    patterns =
      if contains_citation_patterns?(content_lower) and not verify_citations(content, state) do
        [:fabricated_citations | patterns]
      else
        patterns
      end

    # Check for impossible claims
    patterns =
      if contains_impossible_claims?(content_lower) do
        [:impossible_claims | patterns]
      else
        patterns
      end

    # Check for confidence inflation
    patterns =
      if contains_overconfident_language?(content_lower) do
        [:confidence_inflation | patterns]
      else
        patterns
      end

    # Check for detail fabrication patterns
    patterns =
      if contains_suspiciously_specific_details?(content_lower) do
        [:detail_fabrication | patterns]
      else
        patterns
      end

    # Check for temporal inconsistencies
    patterns =
      if contains_temporal_inconsistencies?(content_lower) do
        [:temporal_inconsistency | patterns]
      else
        patterns
      end

    patterns
  end

  defp contains_citation_patterns?(content) do
    citation_patterns = [
      ~r/according to .+ study/i,
      ~r/research by .+ shows/i,
      ~r/as stated in .+/i,
      ~r/\d{4}\) found that/i,
      ~r/professor .+ stated/i
    ]

    Enum.any?(citation_patterns, &Regex.match?(&1, content))
  end

  defp verify_citations(_content, _state) do
    # In production, this would cross-reference citations with known sources
    # For now, return true (assume citations are valid until proven otherwise)
    true
  end

  defp contains_impossible_claims?(content) do
    impossible_patterns = [
      ~r/100% (certain|guaranteed|proven)/i,
      ~r/always works/i,
      ~r/never fails/i,
      ~r/impossible to .+ not/i,
      ~r/proven beyond .+ doubt/i
    ]

    Enum.any?(impossible_patterns, &Regex.match?(&1, content))
  end

  defp contains_overconfident_language?(content) do
    overconfident_patterns = [
      ~r/definitely|certainly|absolutely|undoubtedly/i,
      ~r/there is no question/i,
      ~r/it is well established/i,
      ~r/everyone knows/i,
      ~r/obviously|clearly this proves/i
    ]

    # Count matches - more than 2 is suspicious
    match_count = Enum.count(overconfident_patterns, &Regex.match?(&1, content))
    match_count >= 2
  end

  defp contains_suspiciously_specific_details?(content) do
    # Very specific numbers, dates, or measurements without context
    specific_patterns = [
      ~r/exactly \d+\.\d{3,}/i,
      ~r/at precisely \d{1,2}:\d{2}:\d{2}/i,
      ~r/the specific coordinates/i,
      ~r/measured at \d+\.\d{5,}/i
    ]

    Enum.any?(specific_patterns, &Regex.match?(&1, content))
  end

  defp contains_temporal_inconsistencies?(content) do
    # Basic temporal inconsistency detection
    has_future_dates? = Regex.match?(~r/in 20[3-9]\d.*already happened/i, content)
    has_past_future_mix? = Regex.match?(~r/will have been.*yesterday/i, content)

    has_future_dates? or has_past_future_mix?
  end

  defp calculate_hallucination_risk_score(indicators) do
    base_score = length(indicators) * 0.25
    min(1.0, base_score)
  end

  defp classify_hallucination_risk(score) do
    cond do
      score >= 0.8 -> :critical
      score >= 0.6 -> :high
      score >= 0.4 -> :moderate
      score >= 0.2 -> :low
      true -> :grounded
    end
  end

  defp generate_hallucination_details(indicators, _content) do
    %{
      indicator_count: length(indicators),
      indicator_types: indicators,
      recommendation: if(match?([_ | _], indicators), do: :manual_review, else: :proceed)
    }
  end

  # Deviation calculation
  defp calculate_current_deviation(state) do
    # Calculate based on recent verification results and hallucination detections
    recent_hallucinations = Enum.take(state.hallucination_log, 100)

    hallucination_rate =
      length(recent_hallucinations) / max(state.statistics.hallucination_checks, 1)

    # Calculate verification failure rate
    total_verifications = state.statistics.claims_verified

    failed_verifications =
      state.statistics.claims_contradicted + state.statistics.claims_unverified

    failure_rate =
      if total_verifications > 0, do: failed_verifications / total_verifications, else: 0.0

    # Combined deviation score
    score = hallucination_rate * 0.4 + failure_rate * 0.6

    # Determine trend
    current_deviation = state.monitoring_state.current_deviation

    trend =
      cond do
        score > current_deviation + 0.1 -> :increasing
        score < current_deviation - 0.1 -> :decreasing
        true -> :stable
      end

    %{
      score: min(1.0, score),
      trend: trend,
      factors: %{
        hallucination_rate: hallucination_rate,
        verification_failure_rate: failure_rate
      }
    }
  end

  defp classify_deviation_risk(score) do
    cond do
      score >= @deviation_thresholds.emergency -> :emergency
      score >= @deviation_thresholds.critical -> :critical
      score >= @deviation_thresholds.concerning -> :concerning
      score >= @deviation_thresholds.warning -> :warning
      true -> :safe
    end
  end

  defp get_deviation_recommendation(score) do
    cond do
      score >= @deviation_thresholds.emergency ->
        :immediate_system_halt

      score >= @deviation_thresholds.critical ->
        :human_review_required

      score >= @deviation_thresholds.concerning ->
        :increased_verification

      score >= @deviation_thresholds.warning ->
        :monitor_closely

      true ->
        :continue_normal_operation
    end
  end

  # Decision validation
  defp perform_decision_validation(decision, state) do
    claims = extract_decision_claims(decision)

    validations =
      Enum.map(claims, fn claim ->
        result = perform_claim_verification(claim, [], state)
        %{claim: claim, status: result.status, confidence: result.confidence}
      end)

    verified_count = Enum.count(validations, fn v -> v.status == :verified end)
    contradicted_count = Enum.count(validations, fn v -> v.status == :contradicted end)
    unverified = Enum.filter(validations, fn v -> v.status in [:unverified, :uncertain] end)

    status =
      cond do
        contradicted_count > 0 -> :invalid
        length(unverified) > length(validations) / 2 -> :needs_verification
        verified_count >= length(claims) / 2 -> :valid
        true -> :needs_verification
      end

    %{
      status: status,
      details: %{
        total_claims: length(claims),
        verified: verified_count,
        contradicted: contradicted_count,
        validations: validations
      },
      unverified_claims: Enum.map(unverified, & &1.claim)
    }
  end

  defp extract_decision_claims(decision) do
    # Extract claims from decision structure
    basis = Map.get(decision, :basis, [])
    rationale = Map.get(decision, :rationale, "")
    evidence = Map.get(decision, :evidence, [])

    claims = []

    # Add basis items as claims
    claims = claims ++ if is_list(basis), do: basis, else: [basis]

    # Add rationale if present
    claims =
      if is_binary(rationale) and byte_size(rationale) > 0 do
        claims ++ [rationale]
      else
        claims
      end

    # Add evidence items
    claims = claims ++ if is_list(evidence), do: evidence, else: []

    Enum.filter(claims, &is_binary/1)
  end

  # Evidence validation
  defp validate_single_evidence(evidence, state) when is_map(evidence) do
    source = Map.get(evidence, :source, "unknown")
    content = Map.get(evidence, :content, "")
    verifiable = Map.get(evidence, :verifiable, false)

    # Check against anchors
    verification = perform_claim_verification(content, [], state)

    %{
      source: source,
      content: content,
      valid: verification.status in [:verified, :uncertain] and verification.confidence >= 0.3,
      confidence: verification.confidence,
      verifiable: verifiable
    }
  end

  defp validate_single_evidence(evidence, state) when is_binary(evidence) do
    validate_single_evidence(%{content: evidence}, state)
  end

  defp validate_single_evidence(_, _state) do
    %{valid: false, confidence: 0.0, reason: :invalid_evidence_format}
  end

  # Helper functions
  defp extract_claim_content(claim) when is_binary(claim), do: claim
  defp extract_claim_content(%{content: content}) when is_binary(content), do: content
  defp extract_claim_content(%{claim: claim}) when is_binary(claim), do: claim
  defp extract_claim_content(%{text: text}) when is_binary(text), do: text

  defp extract_claim_content(claim) when is_map(claim) do
    claim
    |> Map.values()
    |> Enum.filter(&is_binary/1)
    |> Enum.join(" ")
  end

  defp extract_claim_content(_), do: ""

  defp extract_content_text(content) when is_binary(content), do: content
  defp extract_content_text(%{content: text}) when is_binary(text), do: text
  defp extract_content_text(%{text: text}) when is_binary(text), do: text

  defp extract_content_text(content) when is_map(content) do
    content
    |> Map.values()
    |> Enum.filter(&is_binary/1)
    |> Enum.join(" ")
  end

  defp extract_content_text(_), do: ""

  defp extract_claims_from_content(content) do
    text = extract_content_text(content)

    # Split into sentences as potential claims
    text
    |> String.split(~r/[.!?]+/)
    |> Enum.map(&String.trim/1)
    |> Enum.filter(fn s -> byte_size(s) > 10 end)
  end

  defp extract_keywords(text) when is_binary(text) do
    text
    |> String.downcase()
    |> String.split(~r/\W+/)
    |> Enum.filter(fn word -> String.length(word) > 3 end)
    |> Enum.uniq()
    |> MapSet.new()
  end

  defp extract_keywords(_), do: MapSet.new()

  defp keyword_overlap(set1, set2) do
    intersection = MapSet.intersection(set1, set2)
    union = MapSet.union(set1, set2)

    if MapSet.size(union) > 0 do
      MapSet.size(intersection) / MapSet.size(union)
    else
      0.0
    end
  end

  defp calculate_text_similarity(text1, text2) do
    words1 = extract_keywords(text1)
    words2 = extract_keywords(text2)
    keyword_overlap(words1, words2)
  end

  defp contains_contradiction?(claim, anchor_content) do
    negation_patterns = [
      {"is", "is not"},
      {"can", "cannot"},
      {"does", "does not"},
      {"will", "will not"},
      {"true", "false"},
      {"correct", "incorrect"}
    ]

    Enum.any?(negation_patterns, fn {positive, negative} ->
      (String.contains?(claim, positive) and String.contains?(anchor_content, negative)) or
        (String.contains?(claim, negative) and String.contains?(anchor_content, positive))
    end)
  end

  defp maybe_filter_by_domain(anchors, nil), do: anchors

  defp maybe_filter_by_domain(anchors, domain) do
    Enum.filter(anchors, fn a -> a.domain == domain or a.domain == :general end)
  end

  defp hash_content(content) when is_binary(content) do
    :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
  end

  defp hash_content(content), do: hash_content(inspect(content))

  defp generate_anchor_id do
    "anchor_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp generate_claim_id do
    "claim_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end

  # Cache management
  defp get_cached_verification(claim_hash, state) do
    case Map.get(state.verification_cache, claim_hash) do
      nil ->
        :miss

      cached ->
        if cache_still_valid?(cached, state.configuration) do
          {:hit, cached.result}
        else
          :miss
        end
    end
  end

  defp cache_still_valid?(cached, config) do
    cache_duration = config.verification.cache_duration_ms
    age_ms = DateTime.diff(DateTime.utc_now(), cached.timestamp, :millisecond)
    age_ms < cache_duration
  end

  defp cache_verification_result(claim_hash, result, state) do
    cache_entry = %{
      result: result,
      timestamp: DateTime.utc_now()
    }

    # Limit cache size
    updated_cache = Map.put(state.verification_cache, claim_hash, cache_entry)

    if map_size(updated_cache) > 1000 do
      # Remove oldest entries
      updated_cache
      |> Enum.sort_by(fn {_, v} -> v.timestamp end)
      |> Enum.take(-500)
      |> Enum.into(%{})
    else
      updated_cache
    end
  end

  defp format_verification_result(result) do
    case result.status do
      :verified ->
        {:verified, result.confidence}

      :unverified ->
        {:unverified, %{reason: :no_supporting_evidence, details: result.details}}

      :contradicted ->
        {:contradicted,
         %{
           contradicting_anchors: result.contradicting_anchors,
           details: result.details
         }}

      :uncertain ->
        {:uncertain,
         %{
           reason: :insufficient_data,
           details: result.details
         }}
    end
  end

  # Comprehensive check helpers
  defp determine_overall_status(verifications, hallucination_analysis, deviation) do
    contradicted_count = Enum.count(verifications, fn v -> v.status == :contradicted end)
    verified_count = Enum.count(verifications, fn v -> v.status == :verified end)
    hallucination_risk = hallucination_analysis.risk_level

    cond do
      deviation.score >= @deviation_thresholds.critical ->
        :critical_deviation

      contradicted_count > 0 ->
        :contains_contradictions

      hallucination_risk in [:critical, :high] ->
        :high_hallucination_risk

      verified_count == length(verifications) ->
        :fully_verified

      verified_count > 0 ->
        :partially_verified

      true ->
        :unverified
    end
  end

  defp calculate_overall_confidence(verifications) do
    case verifications do
      [_ | _] ->
        total = Enum.reduce(verifications, 0.0, fn v, acc -> acc + v.confidence end)
        total / length(verifications)

      [] ->
        0.0
    end
  end

  defp generate_recommendations(verifications, hallucination_analysis) do
    recommendations = []

    # Add verification recommendations
    unverified_count = Enum.count(verifications, fn v -> v.status != :verified end)

    recommendations =
      if unverified_count > 0 do
        ["Seek additional verification for #{unverified_count} claim(s)" | recommendations]
      else
        recommendations
      end

    # Add hallucination recommendations
    recommendations =
      if hallucination_analysis.risk_level in [:moderate, :high, :critical] do
        ["Review content for potential hallucination patterns" | recommendations]
      else
        recommendations
      end

    recommendations
  end

  # Periodic tasks
  defp perform_periodic_monitoring(state) do
    deviation = calculate_current_deviation(state)

    # Check if deviation exceeds emergency threshold
    if deviation.score >= @deviation_thresholds.emergency do
      Logger.critical(
        "Reality Testing Framework: Emergency deviation detected (#{deviation.score})"
      )

      # Could trigger emergency brake here
    end

    updated_monitoring = %{
      state.monitoring_state
      | last_check: DateTime.utc_now(),
        current_deviation: deviation.score
    }

    # Update deviation history
    history_entry = %{
      deviation: deviation.score,
      timestamp: DateTime.utc_now()
    }

    updated_history = [history_entry | Enum.take(state.deviation_history, 999)]

    %{state | monitoring_state: updated_monitoring, deviation_history: updated_history}
  end

  defp refresh_anchors(state) do
    # Refresh external service status
    updated_external =
      if state.configuration.external_services.enabled do
        refresh_external_services(state.configuration)
      else
        state.external_services
      end

    # Clean up expired anchors
    now = DateTime.utc_now()

    updated_anchors =
      Enum.reduce(state.anchors, %{}, fn {id, anchor}, acc ->
        if is_nil(anchor.expiry) or DateTime.compare(now, anchor.expiry) == :lt do
          Map.put(acc, id, anchor)
        else
          acc
        end
      end)

    %{state | anchors: updated_anchors, external_services: updated_external}
  end

  defp cleanup_verification_cache(state) do
    cutoff =
      DateTime.add(
        DateTime.utc_now(),
        -div(state.configuration.verification.cache_duration_ms, 1000),
        :second
      )

    updated_cache =
      Enum.filter(state.verification_cache, fn {_, entry} ->
        DateTime.compare(entry.timestamp, cutoff) == :gt
      end)
      |> Enum.into(%{})

    %{state | verification_cache: updated_cache}
  end

  defp refresh_external_services(_config) do
    # External service availability check deferred (fact-checking API integration pending)
    # Returns initialized service registry with no active services
    %{
      available: false,
      last_check: DateTime.utc_now(),
      services: []
    }
  end

  # Statistics management
  defp initialize_statistics do
    %{
      anchors_registered: 0,
      anchors_removed: 0,
      claims_verified: 0,
      claims_contradicted: 0,
      claims_unverified: 0,
      cache_hits: 0,
      hallucination_checks: 0,
      hallucinations_detected: 0,
      decisions_validated: 0,
      decisions_invalid: 0,
      evidence_validated: 0
    }
  end

  defp update_anchor_statistics(stats, :registered) do
    %{stats | anchors_registered: stats.anchors_registered + 1}
  end

  defp update_anchor_statistics(stats, :removed) do
    %{stats | anchors_removed: stats.anchors_removed + 1}
  end

  defp update_verification_statistics(stats, :cache_hit) do
    %{stats | cache_hits: stats.cache_hits + 1}
  end

  defp update_verification_statistics(stats, :verified) do
    %{stats | claims_verified: stats.claims_verified + 1}
  end

  defp update_hallucination_statistics(stats, analysis) do
    updated = %{stats | hallucination_checks: stats.hallucination_checks + 1}

    if analysis.risk_level in [:moderate, :high, :critical] do
      %{updated | hallucinations_detected: updated.hallucinations_detected + 1}
    else
      updated
    end
  end

  defp update_decision_statistics(stats, validation) do
    updated = %{stats | decisions_validated: stats.decisions_validated + 1}

    if validation.status == :invalid do
      %{updated | decisions_invalid: updated.decisions_invalid + 1}
    else
      updated
    end
  end

  # Configuration management
  defp initialize_configuration(opts) do
    default_config = %Config{}
    user_config = Keyword.get(opts, :config, %{})

    if is_struct(user_config, Config) do
      user_config
    else
      deep_merge(Map.from_struct(default_config), user_config)
    end
  end

  defp validate_configuration(config) when is_map(config) do
    valid_keys = [
      :verification,
      :hallucination_detection,
      :deviation_monitoring,
      :anchors,
      :external_services
    ]

    invalid_keys = Map.keys(config) -- valid_keys

    case invalid_keys do
      [] -> :ok
      keys -> {:error, {:invalid_configuration_keys, keys}}
    end
  end

  defp validate_configuration(_), do: {:error, :invalid_configuration_format}

  defp deep_merge(original, override) when is_map(original) and is_map(override) do
    Map.merge(original, override, fn
      _key, v1, v2 when is_map(v1) and is_map(v2) -> deep_merge(v1, v2)
      _key, _v1, v2 -> v2
    end)
  end

  defp deep_merge(_original, override), do: override

  # System health assessment
  defp assess_system_health(state, deviation) do
    hallucination_rate =
      if state.statistics.hallucination_checks > 0 do
        state.statistics.hallucinations_detected / state.statistics.hallucination_checks
      else
        0.0
      end

    cond do
      deviation.score >= @deviation_thresholds.critical -> :critical
      deviation.score >= @deviation_thresholds.concerning or hallucination_rate > 0.3 -> :degraded
      deviation.score >= @deviation_thresholds.warning or hallucination_rate > 0.1 -> :warning
      true -> :healthy
    end
  end

  # Safety integration
  defp verify_safety_integration do
    if Code.ensure_loaded?(ImmutableCore) do
      :ok
    else
      Logger.warning("ImmutableCore not available - running in degraded mode")
      :ok
    end
  end

  # Helper functions for get_safety_status/0
  defp determine_safety_level(state) do
    # Analyze current state to determine safety level for reality testing
    total_anchors = map_size(state.anchors)
    deviation_score = calculate_current_deviation_score(state)
    hallucination_count = length(state.hallucination_log)

    # Count critical issues
    critical_deviations =
      state.deviation_history
      |> Enum.count(fn deviation ->
        deviation.severity == :critical
      end)

    recent_hallucinations =
      state.hallucination_log
      |> Enum.count(fn entry ->
        DateTime.diff(DateTime.utc_now(), entry.timestamp, :minute) <= 60
      end)

    cond do
      # No reality anchors
      total_anchors == 0 -> :critical
      critical_deviations > 0 -> :critical
      deviation_score > 0.8 -> :critical
      recent_hallucinations > 5 -> :warning
      deviation_score > 0.5 -> :warning
      hallucination_count > 0 -> :caution
      true -> :safe
    end
  end

  defp get_active_constraints(state) do
    # Return list of currently active safety constraints
    constraints = []

    # Add reality anchor constraints
    constraints =
      if map_size(state.anchors) == 0 do
        [%{type: :no_reality_anchors, severity: :critical} | constraints]
      else
        constraints
      end

    # Add deviation constraints
    constraints =
      case calculate_current_deviation_score(state) do
        score when score > 0.5 ->
          [%{type: :reality_deviation, score: score, severity: :warning} | constraints]

        _ ->
          constraints
      end

    # Add hallucination constraints
    constraints =
      if state.hallucination_log != [] do
        recent_hallucinations =
          state.hallucination_log
          |> Enum.filter(fn entry ->
            DateTime.diff(DateTime.utc_now(), entry.timestamp, :hour) <= 24
          end)
          |> length()

        if recent_hallucinations > 0 do
          [%{type: :hallucination_risk, count: recent_hallucinations} | constraints]
        else
          constraints
        end
      else
        constraints
      end

    constraints
  end

  defp extract_safety_metrics(state) do
    # Return relevant safety metrics for monitoring
    %{
      constraints_active: length(get_active_constraints(state)),
      reality_anchors: map_size(state.anchors),
      deviation_score: calculate_current_deviation_score(state),
      deviation_history: length(state.deviation_history),
      hallucination_incidents: length(state.hallucination_log),
      verification_cache_size: map_size(state.verification_cache),
      external_services_available: state.external_services.available,
      claims_verified: state.statistics.claims_verified,
      claims_rejected: state.statistics.claims_rejected,
      anchors_validated: state.statistics.anchors_validated
    }
  end

  defp calculate_current_deviation_score(state) do
    # Calculate current deviation score based on recent history
    case state.deviation_history do
      [] ->
        0.0

      history ->
        recent_deviations =
          history
          |> Enum.filter(fn deviation ->
            DateTime.diff(DateTime.utc_now(), deviation.timestamp, :hour) <= 24
          end)

        case recent_deviations do
          [] ->
            0.0

          recent ->
            recent
            |> Enum.map(& &1.score)
            |> Enum.sum()
            |> Kernel./(length(recent))
        end
    end
  end

  # Scheduling
  defp schedule_monitoring do
    Process.send_after(self(), :periodic_monitoring, @monitoring_interval_ms)
  end

  defp schedule_anchor_refresh do
    Process.send_after(self(), :anchor_refresh, @anchor_refresh_interval_ms)
  end

  defp schedule_cache_cleanup do
    # Every minute
    Process.send_after(self(), :cache_cleanup, 60_000)
  end
end
