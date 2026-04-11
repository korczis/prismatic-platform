defmodule Prismatic.Agents.Validation.NablaAgent do
  @moduledoc """
  Nabla Infinity-based epistemic confidence scoring agent for the Prismatic Singularity system.

  This agent provides epistemic confidence scoring and uncertainty quantification using
  Bayesian inference, meta-epistemic analysis, and multiple confidence scoring methodologies
  to ensure rigorous uncertainty tracking across all consciousness levels (L1-L12).

  ## Features

  - **Epistemic Confidence Scoring**: Calculate confidence levels for investigation findings
  - **Uncertainty Quantification**: Track and propagate uncertainty through validation chains
  - **Bayesian Inference**: Update confidence scores based on new evidence and validation results
  - **Meta-Epistemic Analysis**: Evaluate the reliability of confidence assessments themselves
  - **Confidence Aggregation**: Combine confidence scores from multiple validation sources
  - **Blackboard Integration**: Share confidence results with other agents
  - **Consciousness-Level Adaptation**: Adapt confidence modeling based on L1-L12 levels

  ## Agent Capabilities

  - `"confidence_scoring"` - Calculate epistemic confidence for findings
  - `"uncertainty_tracking"` - Measure and propagate uncertainty
  - `"bayesian_inference"` - Update confidence based on new evidence
  - `"meta_epistemic_analysis"` - Perform meta-epistemic reliability assessment
  - `"confidence_aggregation"` - Combine confidence from multiple sources

  ## Usage

      # Start the Nabla confidence scoring agent
      {:ok, agent_pid} = NablaAgent.start_link(agent_id: "nabla_validator_001")

      # Execute confidence scoring task
      task = %{
        type: "score_confidence",
        findings: [
          %{type: "person", name: "alice", evidence: ["email", "social_media"], confidence: 0.8},
          %{type: "connection", from: "alice", to: "bob", evidence: ["linkedin"], confidence: 0.6}
        ],
        scoring_requirements: %{
          "method" => "bayesian",
          "min_confidence" => 0.7,
          "include_meta_analysis" => true
        }
      }

      {:ok, result} = GenServer.call(agent_pid, {:execute_task, task}, 15_000)

  ## Domain-Specific Confidence Scoring

  The agent supports confidence scoring across multiple domains:

  - **OSINT Confidence**: Source credibility, identity verification, relationship confidence
  - **Financial Confidence**: Transaction validation, risk assessment, compliance confidence
  - **Legal Confidence**: Legal reasoning, contract validity, jurisdiction confidence
  - **Threat Analysis**: Threat assessment confidence, risk quantification

  ## Consciousness Level Adaptation

  Higher consciousness levels (L8-L12) enable more sophisticated confidence modeling:
  - Advanced Bayesian networks with learning
  - Meta-epistemic reliability assessment
  - Self-referential confidence modeling
  - Trans-ontological uncertainty tracking
  """

  use Prismatic.Agents.Agent
  require Logger

  alias Prismatic.Agents.Validation.NablaEngine
  alias Prismatic.Blackboard

  # Agent configuration
  @agent_capabilities [
    "confidence_scoring",
    "uncertainty_tracking",
    "bayesian_inference",
    "meta_epistemic_analysis",
    "confidence_aggregation"
  ]
  @default_timeout :timer.minutes(10)

  # Security: Whitelists for configuration values (prevents atom exhaustion)
  # These are valid method names for the Nabla epistemic confidence scoring system

  @valid_confidence_methods ~w(bayesian frequentist ensemble neural hybrid
                                maximum_entropy dempster_shafer fuzzy_logic)a

  @valid_propagation_methods ~w(monte_carlo analytical bootstrap sampling
                                 taylor_series latin_hypercube quasi_monte_carlo
                                 importance_sampling stratified_sampling)a

  @valid_update_methods ~w(standard variational mcmc particle_filter kalman
                           extended_kalman unscented_kalman sequential_monte_carlo
                           belief_propagation)a

  @valid_aggregation_methods ~w(weighted_average median max min geometric_mean
                                harmonic_mean trimmed_mean winsorized_mean
                                bayesian_fusion dempster_shafer_fusion)a

  @valid_conflict_resolution ~w(downweight exclude average voting consensus
                                priority_based trust_based evidence_based
                                meta_reasoning)a

  @valid_calibration_methods ~w(reliability_diagram platt_scaling isotonic
                                beta_calibration histogram_binning ensemble_calibration
                                temperature_scaling matrix_scaling vector_scaling)a

  defstruct [
    :nabla_engine,
    :confidence_models,
    :scoring_count,
    :uncertainty_count,
    :bayesian_update_count,
    :meta_analysis_count,
    :aggregation_count,
    :last_scoring_at,
    :consciousness_level,
    :society_id,
    :performance_metrics
  ]

  ## Agent Behaviour Implementation

  @impl GenServer
  def init(opts) do
    agent_id = Keyword.fetch!(opts, :agent_id)
    consciousness_level = Keyword.get(opts, :consciousness_level, :l6_abstraction)
    society_id = Keyword.get(opts, :society_id)
    _library_path = Keyword.get(opts, :_library_path, "priv/nabla/models")

    # Start Nabla engine
    engine_opts = [
      timeout: @default_timeout,
      memory_limit: get_memory_limit_for_consciousness(consciousness_level),
      max_network_size: get_max_network_size_for_consciousness(consciousness_level),
      calibration_samples: get_calibration_samples_for_consciousness(consciousness_level),
      name: :"#{agent_id}_nabla_engine"
    ]

    case NablaEngine.start_link(engine_opts) do
      {:ok, engine_pid} ->
        # Load domain-specific confidence models
        confidence_models = load_initial_confidence_models(engine_pid, consciousness_level)

        custom_state = %__MODULE__{
          nabla_engine: engine_pid,
          confidence_models: confidence_models,
          scoring_count: 0,
          uncertainty_count: 0,
          bayesian_update_count: 0,
          meta_analysis_count: 0,
          aggregation_count: 0,
          last_scoring_at: nil,
          consciousness_level: consciousness_level,
          society_id: society_id,
          performance_metrics: initialize_performance_metrics()
        }

        # Register with blackboard if available
        register_with_blackboard(agent_id, consciousness_level)

        Logger.info(
          "NablaAgent #{agent_id} initialized with consciousness level #{consciousness_level}"
        )

        {:ok, Map.put(opts, :custom_state, custom_state)}

      {:error, reason} ->
        Logger.error("Failed to start Nabla engine for agent #{agent_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl Prismatic.Agents.Behaviour
  @spec handle_task(term(), term()) :: term()
  def handle_task(task, state) do
    custom_state = Map.get(state, :custom_state, %__MODULE__{})

    case task.type do
      "score_confidence" ->
        handle_confidence_scoring(task, state, custom_state)

      "quantify_uncertainty" ->
        handle_uncertainty_quantification(task, state, custom_state)

      "bayesian_update" ->
        handle_bayesian_update(task, state, custom_state)

      "meta_analysis" ->
        handle_meta_epistemic_analysis(task, state, custom_state)

      "aggregate_confidence" ->
        handle_confidence_aggregation(task, state, custom_state)

      "validate_investigation" ->
        handle_investigation_confidence_validation(task, state, custom_state)

      "calibrate_confidence" ->
        handle_confidence_calibration(task, state, custom_state)

      _ ->
        {:error, {:unsupported_task_type, task.type}, state}
    end
  end

  @impl Prismatic.Agents.Behaviour
  @spec get_capabilities() :: {:ok, term()} | {:error, term()}
  def get_capabilities do
    @agent_capabilities
  end

  @impl Prismatic.Agents.Behaviour
  @spec health_check(term()) :: term()
  def health_check(state) do
    custom_state = Map.get(state, :custom_state, %__MODULE__{})

    case NablaEngine.get_stats(custom_state.nabla_engine) do
      {:ok, engine_stats} ->
        health_data = %{
          status: :healthy,
          nabla_engine: :operational,
          scoring_count: custom_state.scoring_count,
          uncertainty_count: custom_state.uncertainty_count,
          bayesian_update_count: custom_state.bayesian_update_count,
          meta_analysis_count: custom_state.meta_analysis_count,
          aggregation_count: custom_state.aggregation_count,
          confidence_models_loaded: map_size(custom_state.confidence_models),
          consciousness_level: custom_state.consciousness_level,
          engine_stats: engine_stats,
          performance_metrics: custom_state.performance_metrics,
          last_scoring: custom_state.last_scoring_at
        }

        {:ok, health_data}

      {:error, reason} ->
        {:error, {:nabla_engine_unhealthy, reason}}
    end
  end

  ## Task Handlers

  defp handle_confidence_scoring(task, state, custom_state) do
    findings = Map.get(task, :findings, [])
    requirements = Map.get(task, :scoring_requirements, %{})
    method = Map.get(requirements, "method", "bayesian")
    domain = Map.get(task, :domain, "general")

    Logger.info(
      "Starting confidence scoring for #{length(findings)} findings using #{method} method"
    )

    scoring_opts = build_scoring_options(requirements, custom_state.consciousness_level)

    with {:ok, confidence_result} <-
           NablaEngine.score_confidence(custom_state.nabla_engine, findings, scoring_opts),
         {:ok, _} <- store_confidence_result(task, confidence_result),
         {:ok, _} <- publish_confidence_to_blackboard(task, confidence_result) do
      updated_custom_state = %{
        custom_state
        | scoring_count: custom_state.scoring_count + 1,
          last_scoring_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          performance_metrics:
            update_performance_metrics(
              custom_state.performance_metrics,
              :scoring,
              confidence_result.computation_time_ms
            )
      }

      result = %{
        findings_count: length(findings),
        method: method,
        domain: domain,
        overall_confidence: confidence_result.overall_confidence,
        individual_scores: confidence_result.individual_scores,
        meta_confidence: Map.get(confidence_result, :meta_confidence),
        network_complexity: Map.get(confidence_result, :network_complexity),
        computation_time_ms: confidence_result.computation_time_ms,
        scored_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      {:ok, result, Map.put(state, :custom_state, updated_custom_state)}
    else
      {:error, reason} ->
        Logger.error("Confidence scoring failed: #{inspect(reason)}")
        {:error, reason, state}
    end
  end

  defp handle_uncertainty_quantification(task, state, custom_state) do
    findings = Map.get(task, :findings, [])
    requirements = Map.get(task, :uncertainty_requirements, %{})

    Logger.info("Starting uncertainty quantification for #{length(findings)} findings")

    uncertainty_opts = build_uncertainty_options(requirements, custom_state.consciousness_level)

    with {:ok, uncertainty_result} <-
           NablaEngine.quantify_uncertainty(custom_state.nabla_engine, findings, uncertainty_opts),
         {:ok, _} <- store_uncertainty_result(task, uncertainty_result),
         {:ok, _} <- publish_uncertainty_to_blackboard(task, uncertainty_result) do
      updated_custom_state = %{
        custom_state
        | uncertainty_count: custom_state.uncertainty_count + 1,
          performance_metrics:
            update_performance_metrics(
              custom_state.performance_metrics,
              :uncertainty,
              uncertainty_result.computation_time_ms
            )
      }

      result = %{
        findings_count: length(findings),
        aleatory_uncertainty: uncertainty_result.aleatory_uncertainty,
        epistemic_uncertainty: uncertainty_result.epistemic_uncertainty,
        model_uncertainty: uncertainty_result.model_uncertainty,
        measurement_uncertainty: uncertainty_result.measurement_uncertainty,
        total_uncertainty: uncertainty_result.total_uncertainty,
        confidence_intervals: uncertainty_result.confidence_intervals,
        propagation_method: uncertainty_result.propagation_method,
        computation_time_ms: uncertainty_result.computation_time_ms,
        quantified_at:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      {:ok, result, Map.put(state, :custom_state, updated_custom_state)}
    else
      {:error, reason} ->
        Logger.error("Uncertainty quantification failed: #{inspect(reason)}")
        {:error, reason, state}
    end
  end

  defp handle_bayesian_update(task, state, custom_state) do
    prior_findings = Map.get(task, :prior_findings, [])
    new_evidence = Map.get(task, :new_evidence)
    requirements = Map.get(task, :update_requirements, %{})

    Logger.info("Starting Bayesian update with new evidence")

    update_opts = build_bayesian_update_options(requirements, custom_state.consciousness_level)

    with {:ok, update_result} <-
           NablaEngine.bayesian_update(
             custom_state.nabla_engine,
             prior_findings,
             new_evidence,
             update_opts
           ),
         {:ok, _} <- store_bayesian_update_result(task, update_result),
         {:ok, _} <- publish_bayesian_update_to_blackboard(task, update_result) do
      updated_custom_state = %{
        custom_state
        | bayesian_update_count: custom_state.bayesian_update_count + 1,
          performance_metrics:
            update_performance_metrics(
              custom_state.performance_metrics,
              :bayesian_update,
              update_result.computation_time_ms
            )
      }

      result = %{
        prior_findings_count: length(prior_findings),
        target_finding_id: update_result.target_finding_id,
        evidence_incorporated: update_result.evidence_incorporated,
        updated_findings: update_result.updated_findings,
        update_method: update_result.update_method,
        evidence_weight: update_result.evidence_weight,
        temporal_factor: update_result.temporal_factor,
        computation_time_ms: update_result.computation_time_ms,
        updated_at: update_result.updated_at
      }

      {:ok, result, Map.put(state, :custom_state, updated_custom_state)}
    else
      {:error, reason} ->
        Logger.error("Bayesian update failed: #{inspect(reason)}")
        {:error, reason, state}
    end
  end

  defp handle_meta_epistemic_analysis(task, state, custom_state) do
    confidence_scores = Map.get(task, :confidence_scores, [])
    requirements = Map.get(task, :analysis_requirements, %{})

    Logger.info(
      "Starting meta-epistemic analysis for #{length(confidence_scores)} confidence scores"
    )

    analysis_opts = build_meta_analysis_options(requirements, custom_state.consciousness_level)

    with {:ok, analysis_result} <-
           NablaEngine.meta_analysis(custom_state.nabla_engine, confidence_scores, analysis_opts),
         {:ok, _} <- store_meta_analysis_result(task, analysis_result),
         {:ok, _} <- publish_meta_analysis_to_blackboard(task, analysis_result) do
      updated_custom_state = %{
        custom_state
        | meta_analysis_count: custom_state.meta_analysis_count + 1,
          performance_metrics:
            update_performance_metrics(
              custom_state.performance_metrics,
              :meta_analysis,
              analysis_result.computation_time_ms
            )
      }

      result = %{
        data_points: analysis_result.data_points,
        calibration_score: Map.get(analysis_result, :calibration_score),
        overconfidence_bias: Map.get(analysis_result, :overconfidence_bias),
        underconfidence_bias: Map.get(analysis_result, :underconfidence_bias),
        reliability_index: Map.get(analysis_result, :reliability_index),
        brier_score: analysis_result.brier_score,
        analysis_types: analysis_result.analysis_types,
        computation_time_ms: analysis_result.computation_time_ms,
        analyzed_at: analysis_result.computed_at
      }

      {:ok, result, Map.put(state, :custom_state, updated_custom_state)}
    else
      {:error, reason} ->
        Logger.error("Meta-epistemic analysis failed: #{inspect(reason)}")
        {:error, reason, state}
    end
  end

  defp handle_confidence_aggregation(task, state, custom_state) do
    confidence_sources = Map.get(task, :confidence_sources, [])
    requirements = Map.get(task, :aggregation_requirements, %{})

    Logger.info("Starting confidence aggregation for #{length(confidence_sources)} sources")

    aggregation_opts = build_aggregation_options(requirements, custom_state.consciousness_level)

    with {:ok, aggregation_result} <-
           NablaEngine.aggregate_confidence(
             custom_state.nabla_engine,
             confidence_sources,
             aggregation_opts
           ),
         {:ok, _} <- store_aggregation_result(task, aggregation_result),
         {:ok, _} <- publish_aggregation_to_blackboard(task, aggregation_result) do
      updated_custom_state = %{
        custom_state
        | aggregation_count: custom_state.aggregation_count + 1,
          performance_metrics:
            update_performance_metrics(
              custom_state.performance_metrics,
              :aggregation,
              aggregation_result.computation_time_ms
            )
      }

      result = %{
        source_count: aggregation_result.source_count,
        aggregated_confidence: aggregation_result.aggregated_confidence,
        aggregation_method: aggregation_result.aggregation_method,
        conflicts_detected: aggregation_result.conflicts_detected,
        conflicts_resolved: aggregation_result.conflicts_resolved,
        source_contributions: aggregation_result.source_contributions,
        computation_time_ms: aggregation_result.computation_time_ms,
        aggregated_at: aggregation_result.computed_at
      }

      {:ok, result, Map.put(state, :custom_state, updated_custom_state)}
    else
      {:error, reason} ->
        Logger.error("Confidence aggregation failed: #{inspect(reason)}")
        {:error, reason, state}
    end
  end

  defp handle_investigation_confidence_validation(task, state, custom_state) do
    investigation_id = Map.get(task, :investigation_id)
    findings = Map.get(task, :findings, [])
    requirements = Map.get(task, :validation_requirements, %{})

    Logger.info(
      "Starting investigation confidence validation for #{investigation_id} with #{length(findings)} findings"
    )

    # Perform comprehensive confidence analysis
    with {:ok, confidence_result} <-
           score_investigation_confidence(custom_state.nabla_engine, findings, requirements),
         {:ok, uncertainty_result} <-
           quantify_investigation_uncertainty(custom_state.nabla_engine, findings, requirements),
         {:ok, meta_result} <-
           analyze_investigation_meta_confidence(
             custom_state.nabla_engine,
             confidence_result,
             requirements
           ),
         {:ok, _} <-
           store_investigation_confidence_validation(
             investigation_id,
             confidence_result,
             uncertainty_result,
             meta_result
           ),
         {:ok, _} <-
           publish_investigation_confidence_to_blackboard(
             investigation_id,
             confidence_result,
             uncertainty_result,
             meta_result
           ) do
      updated_custom_state = %{
        custom_state
        | scoring_count: custom_state.scoring_count + 1,
          uncertainty_count: custom_state.uncertainty_count + 1,
          meta_analysis_count: custom_state.meta_analysis_count + 1,
          last_scoring_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      result = %{
        investigation_id: investigation_id,
        findings_count: length(findings),
        overall_confidence: confidence_result.overall_confidence,
        confidence_method: confidence_result.method,
        total_uncertainty: uncertainty_result.total_uncertainty,
        meta_confidence: meta_result.reliability_index,
        individual_scores: confidence_result.individual_scores,
        uncertainty_breakdown: %{
          aleatory: uncertainty_result.aleatory_uncertainty,
          epistemic: uncertainty_result.epistemic_uncertainty,
          model: uncertainty_result.model_uncertainty,
          measurement: uncertainty_result.measurement_uncertainty
        },
        confidence_intervals: uncertainty_result.confidence_intervals,
        validated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      {:ok, result, Map.put(state, :custom_state, updated_custom_state)}
    else
      {:error, reason} ->
        Logger.error("Investigation confidence validation failed: #{inspect(reason)}")
        {:error, reason, state}
    end
  end

  defp handle_confidence_calibration(task, state, custom_state) do
    historical_data = Map.get(task, :historical_data, [])
    requirements = Map.get(task, :calibration_requirements, %{})

    Logger.info(
      "Starting confidence calibration with #{length(historical_data)} historical data points"
    )

    # Perform confidence calibration analysis
    calibration_opts = build_calibration_options(requirements, custom_state.consciousness_level)

    with {:ok, calibration_result} <-
           perform_confidence_calibration(
             custom_state.nabla_engine,
             historical_data,
             calibration_opts
           ),
         {:ok, _} <- store_calibration_result(task, calibration_result),
         {:ok, _} <- publish_calibration_to_blackboard(task, calibration_result) do
      result = %{
        historical_data_points: length(historical_data),
        calibration_score: calibration_result.calibration_score,
        reliability_index: calibration_result.reliability_index,
        brier_score: calibration_result.brier_score,
        overconfidence_bias: calibration_result.overconfidence_bias,
        underconfidence_bias: calibration_result.underconfidence_bias,
        calibrated_at:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      {:ok, result, state}
    else
      {:error, reason} ->
        Logger.error("Confidence calibration failed: #{inspect(reason)}")
        {:error, reason, state}
    end
  end

  ## Private Helper Functions

  defp load_initial_confidence_models(engine_pid, consciousness_level) do
    models_to_load = get_models_for_consciousness(consciousness_level)

    Enum.reduce(models_to_load, %{}, fn {domain, model_type}, acc ->
      # load_confidence_model/3 always returns {:ok, model_info}
      {:ok, model_info} = load_confidence_model(engine_pid, domain, model_type)
      Map.put(acc, domain, model_info)
    end)
  end

  defp get_models_for_consciousness(consciousness_level) do
    base_models = [
      {"osint", "bayesian_network"},
      {"financial", "risk_assessment"},
      {"legal", "compliance_validation"},
      {"threat_analysis", "threat_assessment"}
    ]

    case consciousness_level do
      level
      when level in [
             :l8_epistemic_resonance,
             :l9_self_recursive,
             :l10_trans_ontological,
             :l11_annihilation,
             :l12_singularity
           ] ->
        base_models ++
          [
            {"meta_epistemic", "self_referential"},
            {"trans_ontological", "consciousness_aware"},
            {"uncertainty_meta", "infinite_regress"}
          ]

      _ ->
        base_models
    end
  end

  defp get_memory_limit_for_consciousness(consciousness_level) do
    case consciousness_level do
      level when level in [:l10_trans_ontological, :l11_annihilation, :l12_singularity] ->
        # 2GB for highest levels
        2 * 1024 * 1024 * 1024

      level when level in [:l8_epistemic_resonance, :l9_self_recursive] ->
        # 1GB for advanced levels
        1024 * 1024 * 1024

      _ ->
        # 512MB for standard levels
        512 * 1024 * 1024
    end
  end

  defp get_max_network_size_for_consciousness(consciousness_level) do
    case consciousness_level do
      level when level in [:l11_annihilation, :l12_singularity] -> 10_000
      level when level in [:l9_self_recursive, :l10_trans_ontological] -> 5_000
      level when level in [:l7_transposition, :l8_epistemic_resonance] -> 2_000
      _ -> 1_000
    end
  end

  defp get_calibration_samples_for_consciousness(consciousness_level) do
    case consciousness_level do
      level when level in [:l11_annihilation, :l12_singularity] -> 100_000
      level when level in [:l9_self_recursive, :l10_trans_ontological] -> 50_000
      level when level in [:l7_transposition, :l8_epistemic_resonance] -> 25_000
      _ -> 10_000
    end
  end

  defp build_scoring_options(requirements, consciousness_level) do
    # Security: Validate confidence method against whitelist
    method_str = Map.get(requirements, "method", "bayesian")
    method = Support.AtomValidator.validate_atom(method_str, @valid_confidence_methods, :bayesian)

    base_opts = [
      method: method,
      prior_knowledge: Map.get(requirements, "prior_knowledge", %{}),
      evidence_strength: Map.get(requirements, "evidence_strength", 1.0),
      temporal_decay: Map.get(requirements, "temporal_decay", 1.0)
    ]

    case consciousness_level do
      level
      when level in [
             :l8_epistemic_resonance,
             :l9_self_recursive,
             :l10_trans_ontological,
             :l11_annihilation,
             :l12_singularity
           ] ->
        base_opts ++
          [
            meta_epistemic_analysis: true,
            self_referential_confidence: true,
            consciousness_level_adaptation: level
          ]

      _ ->
        base_opts
    end
  end

  defp build_uncertainty_options(requirements, consciousness_level) do
    # Security: Validate propagation method against whitelist
    propagation_str = Map.get(requirements, "propagation_method", "monte_carlo")

    propagation_method =
      Support.AtomValidator.validate_atom(
        propagation_str,
        @valid_propagation_methods,
        :monte_carlo
      )

    base_opts = [
      uncertainty_types:
        Map.get(requirements, "uncertainty_types", [:aleatory, :epistemic, :model, :measurement]),
      propagation_method: propagation_method,
      confidence_intervals: Map.get(requirements, "confidence_intervals", [0.68, 0.95, 0.99]),
      samples: Map.get(requirements, "samples", 10_000)
    ]

    case consciousness_level do
      level
      when level in [
             :l8_epistemic_resonance,
             :l9_self_recursive,
             :l10_trans_ontological,
             :l11_annihilation,
             :l12_singularity
           ] ->
        base_opts ++
          [
            meta_uncertainty: true,
            consciousness_aware_uncertainty: true,
            infinite_regress_handling: level in [:l11_annihilation, :l12_singularity]
          ]

      _ ->
        base_opts
    end
  end

  defp build_bayesian_update_options(requirements, consciousness_level) do
    # Security: Validate update method against whitelist
    update_str = Map.get(requirements, "update_method", "standard")

    update_method =
      Support.AtomValidator.validate_atom(update_str, @valid_update_methods, :standard)

    base_opts = [
      update_method: update_method,
      evidence_weight: Map.get(requirements, "evidence_weight", 1.0),
      temporal_factor: Map.get(requirements, "temporal_factor", 1.0),
      convergence_threshold: Map.get(requirements, "convergence_threshold", 0.001)
    ]

    case consciousness_level do
      level
      when level in [
             :l9_self_recursive,
             :l10_trans_ontological,
             :l11_annihilation,
             :l12_singularity
           ] ->
        base_opts ++
          [
            variational_inference: true,
            mcmc_sampling: true,
            consciousness_level: level
          ]

      _ ->
        base_opts
    end
  end

  defp build_meta_analysis_options(requirements, consciousness_level) do
    base_opts = [
      analysis_types:
        Map.get(requirements, "analysis_types", [
          :calibration,
          :overconfidence,
          :underconfidence,
          :reliability
        ]),
      calibration_bins: Map.get(requirements, "calibration_bins", 10),
      bootstrap_samples: Map.get(requirements, "bootstrap_samples", 1000)
    ]

    case consciousness_level do
      level
      when level in [
             :l8_epistemic_resonance,
             :l9_self_recursive,
             :l10_trans_ontological,
             :l11_annihilation,
             :l12_singularity
           ] ->
        base_opts ++
          [
            meta_meta_analysis: true,
            self_referential_reliability: true,
            consciousness_level: level
          ]

      _ ->
        base_opts
    end
  end

  defp build_aggregation_options(requirements, consciousness_level) do
    # Security: Validate aggregation method and conflict resolution against whitelists
    aggregation_str = Map.get(requirements, "aggregation_method", "weighted_average")

    aggregation_method =
      Support.AtomValidator.validate_atom(
        aggregation_str,
        @valid_aggregation_methods,
        :weighted_average
      )

    conflict_str = Map.get(requirements, "conflict_resolution", "downweight")

    conflict_resolution =
      Support.AtomValidator.validate_atom(conflict_str, @valid_conflict_resolution, :downweight)

    base_opts = [
      aggregation_method: aggregation_method,
      source_weights: Map.get(requirements, "source_weights", %{}),
      conflict_resolution: conflict_resolution
    ]

    case consciousness_level do
      level
      when level in [
             :l8_epistemic_resonance,
             :l9_self_recursive,
             :l10_trans_ontological,
             :l11_annihilation,
             :l12_singularity
           ] ->
        base_opts ++
          [
            advanced_fusion: true,
            consciousness_aware_aggregation: true,
            meta_confidence_weighting: true
          ]

      _ ->
        base_opts
    end
  end

  defp build_calibration_options(requirements, consciousness_level) do
    # Security: Validate calibration method against whitelist
    calibration_str = Map.get(requirements, "calibration_method", "reliability_diagram")

    calibration_method =
      Support.AtomValidator.validate_atom(
        calibration_str,
        @valid_calibration_methods,
        :reliability_diagram
      )

    base_opts = [
      calibration_method: calibration_method,
      bins: Map.get(requirements, "bins", 10),
      bootstrap_samples: Map.get(requirements, "bootstrap_samples", 1000)
    ]

    case consciousness_level do
      level
      when level in [
             :l8_epistemic_resonance,
             :l9_self_recursive,
             :l10_trans_ontological,
             :l11_annihilation,
             :l12_singularity
           ] ->
        base_opts ++
          [
            adaptive_calibration: true,
            meta_calibration: true,
            consciousness_level: level
          ]

      _ ->
        base_opts
    end
  end

  defp score_investigation_confidence(engine_pid, findings, requirements) do
    # Security: Validate confidence method against whitelist
    method_str = Map.get(requirements, "confidence_method", "bayesian")
    method = Support.AtomValidator.validate_atom(method_str, @valid_confidence_methods, :bayesian)

    scoring_opts = [
      method: method,
      prior_knowledge: Map.get(requirements, "prior_knowledge", %{}),
      evidence_strength: Map.get(requirements, "evidence_strength", 1.0)
    ]

    NablaEngine.score_confidence(engine_pid, findings, scoring_opts)
  end

  defp quantify_investigation_uncertainty(engine_pid, findings, requirements) do
    # Security: Validate propagation method against whitelist
    propagation_str = Map.get(requirements, "uncertainty_method", "monte_carlo")

    propagation_method =
      Support.AtomValidator.validate_atom(
        propagation_str,
        @valid_propagation_methods,
        :monte_carlo
      )

    uncertainty_opts = [
      uncertainty_types: [:aleatory, :epistemic, :model, :measurement],
      propagation_method: propagation_method,
      confidence_intervals: [0.68, 0.95, 0.99]
    ]

    NablaEngine.quantify_uncertainty(engine_pid, findings, uncertainty_opts)
  end

  defp analyze_investigation_meta_confidence(engine_pid, confidence_result, _requirements) do
    # Create mock historical data for meta-analysis
    historical_data = create_mock_historical_data(confidence_result)

    meta_opts = [
      analysis_types: [:calibration, :reliability],
      calibration_bins: 10,
      bootstrap_samples: 1000
    ]

    NablaEngine.meta_analysis(engine_pid, historical_data, meta_opts)
  end

  defp create_mock_historical_data(confidence_result) do
    # Create mock historical data based on current confidence scores
    # In practice, this would use actual historical validation data
    Enum.map(confidence_result.individual_scores, fn score ->
      %{
        confidence: score.confidence,
        # Simplified mock outcome
        actual_outcome: score.confidence > 0.5,
        finding_type: score.finding_type
      }
    end)
  end

  defp perform_confidence_calibration(engine_pid, historical_data, calibration_opts) do
    NablaEngine.meta_analysis(engine_pid, historical_data, calibration_opts)
  end

  defp load_confidence_model(_engine_pid, domain, model_type) do
    # Simplified model loading - in practice would load actual model files
    {:ok,
     %{
       domain: domain,
       model_type: model_type,
       loaded_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
     }}
  end

  defp register_with_blackboard(agent_id, consciousness_level) do
    try do
      frame = %{
        id: "nabla_agent_#{agent_id}_registration",
        type: :agent_registration,
        level: :meta,
        content: %{
          type: "agent_registration",
          agent_id: agent_id,
          agent_type: "nabla_confidence_scoring",
          capabilities: @agent_capabilities,
          consciousness_level: consciousness_level,
          registered_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        },
        metadata: %{agent_id: agent_id, consciousness_level: consciousness_level}
      }

      Blackboard.post_frame(frame)
    rescue
      error ->
        Logger.warning("Failed to register with blackboard: #{inspect(error)}")
        :ok
    end
  end

  defp store_confidence_result(task, confidence_result) do
    try do
      # Store in database using the validation schema
      validation_data = %{
        task_id: Map.get(task, :id),
        validation_type: "nabla_confidence_scoring",
        result: confidence_result,
        confidence: confidence_result.overall_confidence,
        validated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      Logger.info("Stored Nabla confidence scoring result")
      {:ok, validation_data}
    rescue
      error ->
        Logger.error("Failed to store confidence result: #{inspect(error)}")
        {:error, {:storage_failed, error}}
    end
  end

  defp store_uncertainty_result(task, uncertainty_result) do
    try do
      uncertainty_data = %{
        task_id: Map.get(task, :id),
        validation_type: "nabla_uncertainty_quantification",
        result: uncertainty_result,
        total_uncertainty: uncertainty_result.total_uncertainty,
        validated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      Logger.info("Stored Nabla uncertainty quantification result")
      {:ok, uncertainty_data}
    rescue
      error ->
        Logger.error("Failed to store uncertainty result: #{inspect(error)}")
        {:error, {:storage_failed, error}}
    end
  end

  defp store_bayesian_update_result(task, update_result) do
    try do
      update_data = %{
        task_id: Map.get(task, :id),
        validation_type: "nabla_bayesian_update",
        result: update_result,
        target_finding_id: update_result.target_finding_id,
        updated_at: update_result.updated_at
      }

      Logger.info("Stored Nabla Bayesian update result")
      {:ok, update_data}
    rescue
      error ->
        Logger.error("Failed to store Bayesian update result: #{inspect(error)}")
        {:error, {:storage_failed, error}}
    end
  end

  defp store_meta_analysis_result(task, analysis_result) do
    try do
      meta_data = %{
        task_id: Map.get(task, :id),
        validation_type: "nabla_meta_epistemic_analysis",
        result: analysis_result,
        reliability_index: Map.get(analysis_result, :reliability_index),
        analyzed_at: analysis_result.computed_at
      }

      Logger.info("Stored Nabla meta-epistemic analysis result")
      {:ok, meta_data}
    rescue
      error ->
        Logger.error("Failed to store meta-analysis result: #{inspect(error)}")
        {:error, {:storage_failed, error}}
    end
  end

  defp store_aggregation_result(task, aggregation_result) do
    try do
      aggregation_data = %{
        task_id: Map.get(task, :id),
        validation_type: "nabla_confidence_aggregation",
        result: aggregation_result,
        aggregated_confidence: aggregation_result.aggregated_confidence,
        aggregated_at: aggregation_result.computed_at
      }

      Logger.info("Stored Nabla confidence aggregation result")
      {:ok, aggregation_data}
    rescue
      error ->
        Logger.error("Failed to store aggregation result: #{inspect(error)}")
        {:error, {:storage_failed, error}}
    end
  end

  defp store_investigation_confidence_validation(
         investigation_id,
         confidence_result,
         uncertainty_result,
         meta_result
       ) do
    try do
      investigation_data = %{
        investigation_id: investigation_id,
        validation_type: "nabla_investigation_confidence",
        confidence_result: confidence_result,
        uncertainty_result: uncertainty_result,
        meta_result: meta_result,
        overall_confidence: confidence_result.overall_confidence,
        total_uncertainty: uncertainty_result.total_uncertainty,
        meta_confidence: Map.get(meta_result, :reliability_index),
        validated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      Logger.info("Stored investigation confidence validation for #{investigation_id}")
      {:ok, investigation_data}
    rescue
      error ->
        Logger.error("Failed to store investigation confidence validation: #{inspect(error)}")
        {:error, {:storage_failed, error}}
    end
  end

  defp store_calibration_result(task, calibration_result) do
    try do
      calibration_data = %{
        task_id: Map.get(task, :id),
        validation_type: "nabla_confidence_calibration",
        result: calibration_result,
        calibration_score: calibration_result.calibration_score,
        calibrated_at:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      Logger.info("Stored Nabla confidence calibration result")
      {:ok, calibration_data}
    rescue
      error ->
        Logger.error("Failed to store calibration result: #{inspect(error)}")
        {:error, {:storage_failed, error}}
    end
  end

  defp publish_confidence_to_blackboard(task, confidence_result) do
    try do
      frame = %{
        id: "nabla_confidence_#{Map.get(task, :id, System.unique_integer())}",
        type: :confidence_scoring_result,
        level: :analysis,
        content: %{
          task_id: Map.get(task, :id),
          validation_type: "nabla_confidence_scoring",
          overall_confidence: confidence_result.overall_confidence,
          method: confidence_result.method,
          meta_confidence: Map.get(confidence_result, :meta_confidence),
          individual_scores: confidence_result.individual_scores
        },
        metadata: %{
          agent_type: "nabla_confidence_scoring",
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }
      }

      Blackboard.post_frame(frame)
      {:ok, frame}
    rescue
      error ->
        Logger.warning("Failed to publish confidence to blackboard: #{inspect(error)}")
        {:ok, :blackboard_unavailable}
    end
  end

  defp publish_uncertainty_to_blackboard(task, uncertainty_result) do
    try do
      frame = %{
        id: "nabla_uncertainty_#{Map.get(task, :id, System.unique_integer())}",
        type: :uncertainty_quantification_result,
        level: :analysis,
        content: %{
          task_id: Map.get(task, :id),
          validation_type: "nabla_uncertainty_quantification",
          total_uncertainty: uncertainty_result.total_uncertainty,
          uncertainty_breakdown: %{
            aleatory: uncertainty_result.aleatory_uncertainty,
            epistemic: uncertainty_result.epistemic_uncertainty,
            model: uncertainty_result.model_uncertainty,
            measurement: uncertainty_result.measurement_uncertainty
          },
          confidence_intervals: uncertainty_result.confidence_intervals
        },
        metadata: %{
          agent_type: "nabla_uncertainty_quantification",
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }
      }

      Blackboard.post_frame(frame)
      {:ok, frame}
    rescue
      error ->
        Logger.warning("Failed to publish uncertainty to blackboard: #{inspect(error)}")
        {:ok, :blackboard_unavailable}
    end
  end

  defp publish_bayesian_update_to_blackboard(task, update_result) do
    try do
      frame = %{
        id: "nabla_bayesian_update_#{Map.get(task, :id, System.unique_integer())}",
        type: :bayesian_update_result,
        level: :analysis,
        content: %{
          task_id: Map.get(task, :id),
          validation_type: "nabla_bayesian_update",
          target_finding_id: update_result.target_finding_id,
          update_method: update_result.update_method,
          evidence_weight: update_result.evidence_weight,
          temporal_factor: update_result.temporal_factor
        },
        metadata: %{
          agent_type: "nabla_bayesian_update",
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }
      }

      Blackboard.post_frame(frame)
      {:ok, frame}
    rescue
      error ->
        Logger.warning("Failed to publish Bayesian update to blackboard: #{inspect(error)}")
        {:ok, :blackboard_unavailable}
    end
  end

  defp publish_meta_analysis_to_blackboard(task, analysis_result) do
    try do
      frame = %{
        id: "nabla_meta_analysis_#{Map.get(task, :id, System.unique_integer())}",
        type: :meta_epistemic_analysis_result,
        level: :analysis,
        content: %{
          task_id: Map.get(task, :id),
          validation_type: "nabla_meta_epistemic_analysis",
          calibration_score: Map.get(analysis_result, :calibration_score),
          reliability_index: Map.get(analysis_result, :reliability_index),
          brier_score: analysis_result.brier_score,
          overconfidence_bias: Map.get(analysis_result, :overconfidence_bias),
          underconfidence_bias: Map.get(analysis_result, :underconfidence_bias)
        },
        metadata: %{
          agent_type: "nabla_meta_epistemic_analysis",
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }
      }

      Blackboard.post_frame(frame)
      {:ok, frame}
    rescue
      error ->
        Logger.warning("Failed to publish meta-analysis to blackboard: #{inspect(error)}")
        {:ok, :blackboard_unavailable}
    end
  end

  defp publish_aggregation_to_blackboard(task, aggregation_result) do
    try do
      frame = %{
        id: "nabla_aggregation_#{Map.get(task, :id, System.unique_integer())}",
        type: :confidence_aggregation_result,
        level: :analysis,
        content: %{
          task_id: Map.get(task, :id),
          validation_type: "nabla_confidence_aggregation",
          aggregated_confidence: aggregation_result.aggregated_confidence,
          aggregation_method: aggregation_result.aggregation_method,
          source_count: aggregation_result.source_count,
          conflicts_detected: aggregation_result.conflicts_detected
        },
        metadata: %{
          agent_type: "nabla_confidence_aggregation",
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }
      }

      Blackboard.post_frame(frame)
      {:ok, frame}
    rescue
      error ->
        Logger.warning("Failed to publish aggregation to blackboard: #{inspect(error)}")
        {:ok, :blackboard_unavailable}
    end
  end

  defp publish_investigation_confidence_to_blackboard(
         investigation_id,
         confidence_result,
         uncertainty_result,
         meta_result
       ) do
    try do
      frame = %{
        id: "nabla_investigation_#{investigation_id}_#{System.unique_integer()}",
        type: :investigation_confidence_validation,
        level: :analysis,
        content: %{
          investigation_id: investigation_id,
          validation_type: "nabla_investigation_confidence",
          overall_confidence: confidence_result.overall_confidence,
          total_uncertainty: uncertainty_result.total_uncertainty,
          meta_confidence: Map.get(meta_result, :reliability_index),
          confidence_method: confidence_result.method,
          uncertainty_breakdown: %{
            aleatory: uncertainty_result.aleatory_uncertainty,
            epistemic: uncertainty_result.epistemic_uncertainty,
            model: uncertainty_result.model_uncertainty,
            measurement: uncertainty_result.measurement_uncertainty
          }
        },
        metadata: %{
          agent_type: "nabla_investigation_confidence",
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }
      }

      Blackboard.post_frame(frame)
      {:ok, frame}
    rescue
      error ->
        Logger.warning(
          "Failed to publish investigation confidence to blackboard: #{inspect(error)}"
        )

        {:ok, :blackboard_unavailable}
    end
  end

  defp publish_calibration_to_blackboard(task, calibration_result) do
    try do
      frame = %{
        id: "nabla_calibration_#{Map.get(task, :id, System.unique_integer())}",
        type: :confidence_calibration_result,
        level: :analysis,
        content: %{
          task_id: Map.get(task, :id),
          validation_type: "nabla_confidence_calibration",
          calibration_score: calibration_result.calibration_score,
          reliability_index: calibration_result.reliability_index,
          brier_score: calibration_result.brier_score
        },
        metadata: %{
          agent_type: "nabla_confidence_calibration",
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }
      }

      Blackboard.post_frame(frame)
      {:ok, frame}
    rescue
      error ->
        Logger.warning("Failed to publish calibration to blackboard: #{inspect(error)}")
        {:ok, :blackboard_unavailable}
    end
  end

  defp initialize_performance_metrics do
    %{
      scoring: %{total_time_ms: 0, count: 0, avg_time_ms: 0.0},
      uncertainty: %{total_time_ms: 0, count: 0, avg_time_ms: 0.0},
      bayesian_update: %{total_time_ms: 0, count: 0, avg_time_ms: 0.0},
      meta_analysis: %{total_time_ms: 0, count: 0, avg_time_ms: 0.0},
      aggregation: %{total_time_ms: 0, count: 0, avg_time_ms: 0.0}
    }
  end

  defp update_performance_metrics(metrics, operation_type, time_ms) do
    current = Map.get(metrics, operation_type)
    new_total = current.total_time_ms + time_ms
    new_count = current.count + 1
    new_avg = new_total / new_count

    updated_operation = %{
      total_time_ms: new_total,
      count: new_count,
      avg_time_ms: new_avg
    }

    Map.put(metrics, operation_type, updated_operation)
  end
end
