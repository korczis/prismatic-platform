defmodule PrismaticDd.Decision.RuntimePipeline do
  @moduledoc """
  Production-grade Decision Engine runtime pipeline.

  Chains 10 stages into a single atomic execution with telemetry at every stage:

  1. **normalize** - InputNormalizer: raw input to canonical form
  2. **analyze_signals** - Signal/noise/coherence/manipulation scoring
  3. **assess_sources** - Source reliability + agreement + anomaly flags
  4. **detect_anomalies** - AnomalyIntegration: pattern/temporal/conflict detection
  5. **profile_actors** - Actor trait/driver/fear inference from evidence
  6. **score** - ScoringEngine: multi-dimension risk scoring
  7. **estimate_uncertainty** - UncertaintyEstimator: epistemic/aleatoric decomposition
  8. **evaluate_hypotheses** - HypothesisEngine: Bayesian hypothesis evaluation
  9. **recommend** - RecommendationEngine: verdict + risk level derivation
  10. **explain** - Explanation: traceable reasoning chain

  ## Pipeline Contract

  Input: Raw multi-source data + actor descriptors + case metadata
  Output: DecisionOutput with confidence, uncertainty, risk, rationale trace

  Every stage receives the accumulated context from prior stages.
  Any stage failure halts the pipeline with a diagnostic error.

  ## Telemetry Events

  Each stage emits `[:prismatic, :dd, :runtime_pipeline, <stage>]` with:
  - `:duration` - stage execution time in microseconds
  - `:input_count` - number of items processed
  - `:output_summary` - key metrics from stage output

  ## Calibration Integration

  The pipeline output includes calibration metadata that feeds back into
  the OutcomeProcessor when actual outcomes are recorded, enabling:
  - Brier score tracking
  - Overconfidence detection
  - Weight adaptation via WeightUpdater
  """

  require Logger

  alias PrismaticDd.Decision.{
    AnomalyIntegration,
    BehavioralModel,
    Explanation,
    HypothesisEngine,
    InputNormalizer,
    RecommendationEngine,
    ScoringEngine,
    SignalAnalyzer,
    SourceReliability,
    UncertaintyEstimator
  }

  alias PrismaticDd.Schemas.{DecisionCase, HypothesisRecord, Recommendation, ScoreCard}

  @type pipeline_input :: %{
          raw_inputs: list(map()),
          actors: list(map()),
          case_metadata: map(),
          options: keyword()
        }

  @type pipeline_output :: %{
          normalized_inputs: list(map()),
          signal_analysis: map(),
          source_assessment: map(),
          anomaly_result: map(),
          actor_profiles: list(map()),
          scorecard: map(),
          uncertainty: map(),
          hypotheses: list(map()),
          recommendation: map(),
          explanation: map(),
          decision_confidence: float(),
          uncertainty_classification: map(),
          risk_factors: list(map()),
          reasoning_trace: list(map()),
          telemetry: %{
            total_duration_us: non_neg_integer(),
            stage_durations: %{atom() => non_neg_integer()}
          }
        }

  @ordered_stages [
    :normalize,
    :analyze_signals,
    :assess_sources,
    :detect_anomalies,
    :profile_actors,
    :score,
    :estimate_uncertainty,
    :evaluate_hypotheses,
    :recommend,
    :explain
  ]

  @doc """
  Returns the ordered list of pipeline stage names.

  ## Examples

      iex> stages = PrismaticDd.Decision.RuntimePipeline.stages()
      iex> length(stages)
      10
      iex> hd(stages)
      :normalize

  """
  @spec stages() :: [atom()]
  def stages, do: @ordered_stages

  @doc """
  Validates the pipeline input structure.

  Checks that required keys are present and have correct types.

  ## Examples

      iex> input = %{raw_inputs: [%{type: :text, content: "test"}], actors: [], case_metadata: %{subject_type: "company"}, options: []}
      iex> PrismaticDd.Decision.RuntimePipeline.validate_input(input)
      :ok

      iex> PrismaticDd.Decision.RuntimePipeline.validate_input(%{})
      {:error, ["Missing required key: :raw_inputs", "Missing required key: :actors", "Missing required key: :case_metadata"]}

  """
  @spec validate_input(pipeline_input()) :: :ok | {:error, [String.t()]}
  def validate_input(input) when is_map(input) do
    errors =
      []
      |> validate_key(input, :raw_inputs, &is_list/1, "must be a list")
      |> validate_key(input, :actors, &is_list/1, "must be a list")
      |> validate_key(input, :case_metadata, &is_map/1, "must be a map")

    if errors == [], do: :ok, else: {:error, Enum.reverse(errors)}
  end

  def validate_input(_), do: {:error, ["Input must be a map"]}

  @doc """
  Runs the complete 10-stage Decision Engine runtime pipeline.

  Takes a pipeline input containing raw evidence, actor descriptors, and case
  metadata. Executes all stages sequentially, accumulating context. Returns
  a comprehensive decision output with confidence, uncertainty, risk factors,
  and a complete reasoning trace.

  ## Options

  - `:threshold` - Anomaly detection threshold (default: 0.5)
  - `:amplification_factor` - Anomaly weight amplification (default: 1.5)
  - `:expected_categories` - Expected evidence categories for missing detection
  - `:scoring_opts` - Options passed to ScoringEngine
  - `:skip_explanation` - Skip the explain stage (default: false)

  ## Examples

      iex> input = %{
      ...>   raw_inputs: [
      ...>     %{type: :text, content: "Company has clean legal record.", origin: "report"},
      ...>     %{type: :structured, content: %{"revenue" => 1_000_000}, origin: "financials"}
      ...>   ],
      ...>   actors: [%{id: "ceo", name: "John Doe", type: "executive"}],
      ...>   case_metadata: %{subject_type: "company", subject_id: "comp_123", subject_name: "ACME Corp"},
      ...>   options: []
      ...> }
      iex> {:ok, output} = PrismaticDd.Decision.RuntimePipeline.run(input)
      iex> is_float(output.decision_confidence)
      true
      iex> is_map(output.telemetry)
      true

  """
  @spec run(pipeline_input(), keyword()) :: {:ok, pipeline_output()} | {:error, {atom(), term()}}
  def run(input, opts \\ []) do
    pipeline_start = System.monotonic_time(:microsecond)

    with :ok <- validate_input(input),
         {:ok, acc} <- execute_stage(:normalize, %{raw_inputs: input.raw_inputs}, opts),
         {:ok, acc} <- execute_stage(:analyze_signals, acc, opts),
         {:ok, acc} <- execute_stage(:assess_sources, acc, opts),
         {:ok, acc} <- execute_stage(:detect_anomalies, acc, opts),
         {:ok, acc} <- execute_stage(:profile_actors, Map.put(acc, :actors, input.actors), opts),
         {:ok, acc} <- execute_stage(:score, Map.put(acc, :case_metadata, input.case_metadata), opts),
         {:ok, acc} <- execute_stage(:estimate_uncertainty, acc, opts),
         {:ok, acc} <-
           execute_stage(:evaluate_hypotheses, Map.put(acc, :case_metadata, input.case_metadata), opts),
         {:ok, acc} <- execute_stage(:recommend, acc, opts),
         {:ok, acc} <- execute_stage(:explain, Map.put(acc, :case_metadata, input.case_metadata), opts) do
      total_duration = System.monotonic_time(:microsecond) - pipeline_start

      stage_durations = Map.get(acc, :stage_durations, %{})

      telemetry_data = %{
        total_duration_us: total_duration,
        stage_durations: stage_durations
      }

      emit_pipeline_complete_telemetry(acc, telemetry_data, input)

      {:ok, build_output(acc, telemetry_data)}
    end
  end

  @doc """
  Executes a single pipeline stage in isolation for testing and debugging.

  Takes a stage name, the accumulated context map, and options.
  Returns `{:ok, updated_context}` or `{:error, reason}`.

  ## Examples

      iex> {:ok, acc} = PrismaticDd.Decision.RuntimePipeline.run_stage(
      ...>   :normalize,
      ...>   %{raw_inputs: [%{type: :text, content: "test data", origin: "test"}]},
      ...>   []
      ...> )
      iex> is_list(acc.normalized_inputs)
      true

  """
  @spec run_stage(atom(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def run_stage(stage, context, opts \\ []) do
    if stage in @ordered_stages do
      execute_stage(stage, context, opts)
    else
      {:error, {:unknown_stage, stage}}
    end
  end

  # ---------------------------------------------------------------------------
  # Stage Execution with Telemetry
  # ---------------------------------------------------------------------------

  defp execute_stage(stage_name, acc, opts) do
    start = System.monotonic_time(:microsecond)

    result =
      try do
        run_stage_impl(stage_name, acc, opts)
      rescue
        e in [ArgumentError, FunctionClauseError, KeyError, MatchError] ->
          {:error, {stage_name, Exception.message(e)}}
      end

    duration = System.monotonic_time(:microsecond) - start

    :telemetry.execute(
      [:prismatic, :dd, :runtime_pipeline, stage_name],
      %{duration: duration},
      %{stage: stage_name, success: match?({:ok, _}, result)}
    )

    case result do
      {:ok, stage_result} when is_map(stage_result) ->
        updated =
          acc
          |> Map.merge(stage_result)
          |> Map.update(:stage_durations, %{stage_name => duration}, fn durations ->
            Map.put(durations, stage_name, duration)
          end)

        {:ok, updated}

      {:ok, _other} ->
        {:error, {stage_name, "stage must return a map"}}

      {:error, reason} ->
        {:error, {stage_name, reason}}
    end
  end

  # ---------------------------------------------------------------------------
  # Stage 1: Normalize
  # ---------------------------------------------------------------------------

  defp run_stage_impl(:normalize, acc, opts) do
    raw_inputs = Map.get(acc, :raw_inputs, [])

    case InputNormalizer.normalize(raw_inputs, opts) do
      {:ok, normalized} ->
        {:ok, %{normalized_inputs: normalized}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ---------------------------------------------------------------------------
  # Stage 2: Analyze Signals
  # ---------------------------------------------------------------------------

  defp run_stage_impl(:analyze_signals, acc, opts) do
    normalized = Map.get(acc, :normalized_inputs, [])

    case SignalAnalyzer.analyze(normalized, opts) do
      {:ok, analysis} ->
        {:ok, %{signal_analysis: analysis}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ---------------------------------------------------------------------------
  # Stage 3: Assess Sources
  # ---------------------------------------------------------------------------

  defp run_stage_impl(:assess_sources, acc, opts) do
    normalized = Map.get(acc, :normalized_inputs, [])

    case SourceReliability.assess(normalized, opts) do
      {:ok, assessment} ->
        {:ok, %{source_assessment: assessment}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ---------------------------------------------------------------------------
  # Stage 4: Detect Anomalies
  # ---------------------------------------------------------------------------

  defp run_stage_impl(:detect_anomalies, acc, opts) do
    # Convert normalized inputs to evidence-like maps for anomaly detection
    normalized = Map.get(acc, :normalized_inputs, [])

    evidence_like =
      Enum.map(normalized, fn input ->
        %{
          id: input.id,
          category: Map.get(input.structured_data, "evidence_type", input.original_type |> to_string()),
          direction: infer_direction(input),
          reliability: get_in(input, [:source_metadata, :reliability_hint]) || 0.5,
          source_id: get_in(input, [:source_metadata, :origin]) || "unknown",
          timestamp: input.temporal_marker,
          scores: extract_scores(input),
          topic: Map.get(input.structured_data, "title", nil),
          title: Map.get(input.structured_data, "title", input.normalized_text)
        }
      end)

    anomaly_opts = [
      threshold: Keyword.get(opts, :threshold, 0.5),
      amplification_factor: Keyword.get(opts, :amplification_factor, 1.5),
      expected_categories: Keyword.get(opts, :expected_categories, [])
    ]

    case AnomalyIntegration.detect(evidence_like, anomaly_opts) do
      {:ok, result} ->
        {:ok, %{anomaly_result: result, anomaly_adjusted_evidence: result.adjusted_evidence}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ---------------------------------------------------------------------------
  # Stage 5: Profile Actors
  # ---------------------------------------------------------------------------

  defp run_stage_impl(:profile_actors, acc, _opts) do
    actors = Map.get(acc, :actors, [])
    normalized = Map.get(acc, :normalized_inputs, [])

    case BehavioralModel.profile_actors(actors, normalized) do
      {:ok, profiles} ->
        {:ok, %{actor_profiles: profiles}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ---------------------------------------------------------------------------
  # Stage 6: Score
  # ---------------------------------------------------------------------------

  defp run_stage_impl(:score, acc, opts) do
    # Convert to ScoringEngine-compatible evidence items
    normalized = Map.get(acc, :normalized_inputs, [])
    anomaly_adjusted = Map.get(acc, :anomaly_adjusted_evidence, [])
    case_metadata = Map.get(acc, :case_metadata, %{})

    # Prefer anomaly-adjusted evidence if available, fall back to normalized
    source_evidence = if anomaly_adjusted != [], do: anomaly_adjusted, else: normalized

    evidence_items = convert_to_evidence_items(source_evidence, case_metadata)

    scoring_opts = Keyword.get(opts, :scoring_opts, [])
    scorecard = ScoringEngine.compute(evidence_items, scoring_opts)

    {:ok, %{scorecard: scorecard, evidence_items: evidence_items}}
  end

  # ---------------------------------------------------------------------------
  # Stage 7: Estimate Uncertainty
  # ---------------------------------------------------------------------------

  defp run_stage_impl(:estimate_uncertainty, acc, _opts) do
    evidence_items = Map.get(acc, :evidence_items, [])
    scorecard = Map.get(acc, :scorecard, %{})
    anomaly_result = Map.get(acc, :anomaly_result, %{uncertainty_increase: 0.0})

    base_uncertainty = UncertaintyEstimator.estimate(evidence_items, scorecard)

    # Add anomaly-driven uncertainty
    anomaly_uncertainty_increase = Map.get(anomaly_result, :uncertainty_increase, 0.0)

    adjusted_uncertainty = %{
      base_uncertainty
      | epistemic:
          Float.round(
            clamp(base_uncertainty.epistemic + anomaly_uncertainty_increase * 0.6, 0.0, 1.0),
            4
          ),
        total:
          Float.round(
            clamp(base_uncertainty.total + anomaly_uncertainty_increase, 0.0, 1.0),
            4
          )
    }

    {:ok, %{uncertainty: adjusted_uncertainty}}
  end

  # ---------------------------------------------------------------------------
  # Stage 8: Evaluate Hypotheses
  # ---------------------------------------------------------------------------

  defp run_stage_impl(:evaluate_hypotheses, acc, _opts) do
    evidence_items = Map.get(acc, :evidence_items, [])
    case_metadata = Map.get(acc, :case_metadata, %{})

    subject_type = Map.get(case_metadata, :subject_type) || Map.get(case_metadata, "subject_type", "company")
    # Generate a deterministic case ID from metadata for hypothesis generation
    case_id = Map.get(case_metadata, :subject_id) || Map.get(case_metadata, "subject_id", "runtime_case")

    # Generate standard hypotheses
    hypothesis_maps = HypothesisEngine.generate_standard(subject_type, case_id)

    # Convert to structs for evaluation, then evaluate
    hypothesis_structs =
      Enum.map(hypothesis_maps, fn h ->
        struct(HypothesisRecord, Map.put(h, :id, generate_hypothesis_id(h)))
      end)

    evaluated_tuples = HypothesisEngine.evaluate(hypothesis_structs, evidence_items)

    # Apply updates back to hypothesis maps
    updates_map = Map.new(evaluated_tuples)

    evaluated =
      Enum.map(hypothesis_structs, fn h ->
        case Map.get(updates_map, h.id) do
          nil ->
            Map.from_struct(h)

          updates ->
            h
            |> Map.from_struct()
            |> Map.merge(updates)
        end
      end)

    {:ok, %{hypotheses: evaluated}}
  end

  # ---------------------------------------------------------------------------
  # Stage 9: Recommend
  # ---------------------------------------------------------------------------

  defp run_stage_impl(:recommend, acc, _opts) do
    scorecard_map = Map.get(acc, :scorecard, %{})
    hypotheses = Map.get(acc, :hypotheses, [])
    evidence_items = Map.get(acc, :evidence_items, [])

    # Build ScoreCard struct for RecommendationEngine
    sc_struct = struct(ScoreCard, scorecard_map)
    hyp_structs = Enum.map(hypotheses, &struct(HypothesisRecord, &1))

    recommendation = RecommendationEngine.generate(sc_struct, hyp_structs, evidence_items)

    {:ok, %{recommendation: recommendation}}
  end

  # ---------------------------------------------------------------------------
  # Stage 10: Explain
  # ---------------------------------------------------------------------------

  defp run_stage_impl(:explain, acc, opts) do
    if Keyword.get(opts, :skip_explanation, false) do
      {:ok, %{explanation: %{summary: "Explanation skipped", generated_at: DateTime.utc_now()}}}
    else
      case_metadata = Map.get(acc, :case_metadata, %{})
      scorecard_map = Map.get(acc, :scorecard, %{})
      recommendation_map = Map.get(acc, :recommendation, %{})
      evidence_items = Map.get(acc, :evidence_items, [])
      hypotheses = Map.get(acc, :hypotheses, [])

      subject_name =
        Map.get(case_metadata, :subject_name) ||
          Map.get(case_metadata, "subject_name", "Unknown Subject")

      subject_type =
        Map.get(case_metadata, :subject_type) ||
          Map.get(case_metadata, "subject_type", "company")

      subject_id =
        Map.get(case_metadata, :subject_id) ||
          Map.get(case_metadata, "subject_id", "runtime")

      dc = struct(DecisionCase, %{
        id: subject_id,
        subject_name: subject_name,
        subject_type: subject_type
      })

      sc_struct = struct(ScoreCard, scorecard_map)
      rec_struct = struct(Recommendation, recommendation_map)
      hyp_structs = Enum.map(hypotheses, &struct(HypothesisRecord, &1))

      # Convert evidence_items (plain maps) to something Explanation can handle
      evidence_structs = ensure_evidence_structs(evidence_items)

      explanation = Explanation.explain(dc, sc_struct, rec_struct, evidence_structs, hyp_structs)

      {:ok, %{explanation: explanation}}
    end
  end

  # ---------------------------------------------------------------------------
  # Output Builder
  # ---------------------------------------------------------------------------

  defp build_output(acc, telemetry_data) do
    scorecard = Map.get(acc, :scorecard, %{})
    uncertainty = Map.get(acc, :uncertainty, %{epistemic: 0.0})
    signal_analysis = Map.get(acc, :signal_analysis, %{signal_strength: 0.0})
    recommendation = Map.get(acc, :recommendation, %{})
    anomaly_result = Map.get(acc, :anomaly_result, %{})
    source_assessment = Map.get(acc, :source_assessment, %{})
    actor_profiles = Map.get(acc, :actor_profiles, [])

    # Compute calibrated decision confidence
    rec_confidence = Map.get(recommendation, :confidence, 0.5)
    epistemic = Map.get(uncertainty, :epistemic, 0.0)
    signal_strength = Map.get(signal_analysis, :signal_strength, 0.5)

    decision_confidence =
      Float.round(
        clamp(rec_confidence * (1.0 - epistemic) * max(signal_strength, 0.1), 0.0, 1.0),
        4
      )

    # Classify uncertainty
    uncertainty_classification = classify_uncertainty(uncertainty, anomaly_result, source_assessment)

    # Compile risk factors
    risk_factors = compile_risk_factors(anomaly_result, source_assessment, signal_analysis, actor_profiles)

    # Build reasoning trace
    reasoning_trace = build_reasoning_trace(acc)

    %{
      normalized_inputs: Map.get(acc, :normalized_inputs, []),
      signal_analysis: signal_analysis,
      source_assessment: source_assessment,
      anomaly_result: anomaly_result,
      actor_profiles: actor_profiles,
      scorecard: scorecard,
      uncertainty: uncertainty,
      hypotheses: Map.get(acc, :hypotheses, []),
      recommendation: recommendation,
      explanation: Map.get(acc, :explanation, %{}),
      decision_confidence: decision_confidence,
      uncertainty_classification: uncertainty_classification,
      risk_factors: risk_factors,
      reasoning_trace: reasoning_trace,
      telemetry: telemetry_data
    }
  end

  # ---------------------------------------------------------------------------
  # Signal Analysis Helpers (Stage 2)
  # ---------------------------------------------------------------------------

  # Stages 2 (analyze_signals), 3 (assess_sources), and 5 (profile_actors)
  # delegate to SignalAnalyzer, SourceReliability, and BehavioralModel respectively.

  # ---------------------------------------------------------------------------
  # Evidence Conversion Helpers
  # ---------------------------------------------------------------------------

  defp convert_to_evidence_items(source_data, _case_metadata) do
    Enum.map(source_data, fn item ->
      category = infer_category(item)
      direction = infer_direction_from_item(item)
      reliability = Map.get(item, :reliability) || get_in_path(item, [:source_metadata, :reliability_hint]) || 0.5
      title = Map.get(item, :title) || Map.get(item, :normalized_text, "Evidence item") || "Evidence item"
      description = Map.get(item, :description) || Map.get(item, :normalized_text, "")

      %{
        id: Map.get(item, :id, "ev_#{:erlang.phash2(item)}"),
        category: category,
        direction: direction,
        reliability: reliability,
        title: String.slice(to_string(title), 0, 200),
        description: to_string(description)
      }
    end)
  end

  defp infer_category(item) do
    # Try direct category field first
    cat = Map.get(item, :category) || Map.get(item, "category")
    if cat, do: to_string(cat), else: infer_category_from_content(item)
  end

  defp infer_category_from_content(item) do
    text =
      (Map.get(item, :normalized_text, "") || "") <>
        " " <> (Map.get(item, :title, "") || "")

    text_lower = String.downcase(text)

    cond do
      String.contains?(text_lower, ["legal", "court", "lawsuit", "compliance", "regulation"]) ->
        "legal"

      String.contains?(text_lower, ["revenue", "profit", "financial", "debt", "balance"]) ->
        "financial"

      String.contains?(text_lower, ["integrity", "transparency", "ethics", "conflict"]) ->
        "integrity"

      String.contains?(text_lower, ["reputation", "review", "rating", "public"]) ->
        "reputation"

      String.contains?(text_lower, ["technical", "infrastructure", "system", "security"]) ->
        "technical"

      String.contains?(text_lower, ["relationship", "connection", "network", "partner"]) ->
        "relationships"

      true ->
        "general"
    end
  end

  defp infer_direction(item) do
    dir = Map.get(item, :direction) || Map.get(item, "direction")
    if dir, do: to_string(dir), else: "neutral"
  end

  defp infer_direction_from_item(item) do
    dir = Map.get(item, :direction) || Map.get(item, "direction")

    if dir do
      to_string(dir)
    else
      text = String.downcase(Map.get(item, :normalized_text, "") || "")

      negative_terms = ["risk", "concern", "violation", "penalty", "loss", "fraud", "warning", "failure"]
      positive_terms = ["clean", "approved", "compliant", "strong", "growth", "profitable", "healthy"]

      neg_count = Enum.count(negative_terms, &String.contains?(text, &1))
      pos_count = Enum.count(positive_terms, &String.contains?(text, &1))

      cond do
        neg_count > pos_count -> "negative"
        pos_count > neg_count -> "positive"
        true -> "neutral"
      end
    end
  end

  defp extract_scores(input) do
    structured = Map.get(input, :structured_data, %{})

    # Extract numeric values from structured data as score dimensions
    structured
    |> Enum.filter(fn {_k, v} -> is_number(v) end)
    |> Map.new()
  end

  defp ensure_evidence_structs(items) do
    Enum.map(items, fn item ->
      # Ensure items have the fields Explanation.explain expects
      %{
        id: Map.get(item, :id),
        title: Map.get(item, :title, "Evidence"),
        category: Map.get(item, :category, "general"),
        direction: Map.get(item, :direction, "neutral"),
        reliability: Map.get(item, :reliability, 0.5)
      }
    end)
  end

  defp get_in_path(map, keys) when is_map(map) do
    Enum.reduce_while(keys, map, fn key, acc ->
      case Map.get(acc, key) do
        nil -> {:halt, nil}
        val -> {:cont, val}
      end
    end)
  end

  defp get_in_path(_, _), do: nil

  # ---------------------------------------------------------------------------
  # Uncertainty Classification
  # ---------------------------------------------------------------------------

  defp classify_uncertainty(uncertainty, anomaly_result, source_assessment) do
    missing_regions = Map.get(source_assessment, :missing_data_regions, [])
    anomaly_uncertainty = Map.get(anomaly_result, :uncertainty_increase, 0.0)

    structured_uncertainty =
      if missing_regions != [] do
        %{
          type: "structured",
          description: "Known gaps from missing data regions",
          sources: missing_regions,
          magnitude: Float.round(Map.get(uncertainty, :epistemic, 0.0), 4)
        }
      else
        nil
      end

    unstructured_uncertainty =
      if anomaly_uncertainty > 0.05 do
        %{
          type: "unstructured",
          description: "Unknown-unknowns from anomaly-driven uncertainty",
          anomaly_contribution: Float.round(anomaly_uncertainty, 4),
          magnitude: Float.round(anomaly_uncertainty, 4)
        }
      else
        nil
      end

    %{
      structured: structured_uncertainty,
      unstructured: unstructured_uncertainty,
      total_epistemic: Float.round(Map.get(uncertainty, :epistemic, 0.0), 4),
      total_aleatoric: Float.round(Map.get(uncertainty, :aleatoric, 0.0), 4),
      reducibility: Float.round(Map.get(uncertainty, :reducibility, 0.0), 4)
    }
  end

  # ---------------------------------------------------------------------------
  # Risk Factor Compilation
  # ---------------------------------------------------------------------------

  defp compile_risk_factors(anomaly_result, source_assessment, signal_analysis, actor_profiles) do
    factors = []

    # High anomaly scores
    anomaly_score = Map.get(anomaly_result, :anomaly_score, 0.0)

    factors =
      if anomaly_score > 0.5 do
        [
          %{
            factor: "high_anomaly_score",
            severity: Float.round(anomaly_score, 3),
            description: "Aggregate anomaly score #{Float.round(anomaly_score * 100, 1)}% exceeds threshold"
          }
          | factors
        ]
      else
        factors
      end

    # Low source reliability
    overall_reliability = Map.get(source_assessment, :overall_reliability, 0.5)

    factors =
      if overall_reliability < 0.4 do
        [
          %{
            factor: "low_source_reliability",
            severity: Float.round(1.0 - overall_reliability, 3),
            description: "Average source reliability #{Float.round(overall_reliability * 100, 1)}%"
          }
          | factors
        ]
      else
        factors
      end

    # High manipulation probability
    manipulation_prob = Map.get(signal_analysis, :manipulation_probability, 0.0)

    factors =
      if manipulation_prob > 0.3 do
        [
          %{
            factor: "manipulation_risk",
            severity: Float.round(manipulation_prob, 3),
            description: "Manipulation probability #{Float.round(manipulation_prob * 100, 1)}%"
          }
          | factors
        ]
      else
        factors
      end

    # Actor volatility
    volatile_actors =
      actor_profiles
      |> Enum.filter(fn p -> Map.get(p, :volatility, 0.0) > 0.5 end)

    factors =
      if volatile_actors != [] do
        actor_names = Enum.map(volatile_actors, &Map.get(&1, :name, "Unknown"))

        [
          %{
            factor: "actor_volatility",
            severity: Float.round(volatile_actors |> Enum.map(&Map.get(&1, :volatility, 0.0)) |> Enum.max(), 3),
            description: "High volatility actors: #{Enum.join(actor_names, ", ")}"
          }
          | factors
        ]
      else
        factors
      end

    Enum.sort_by(factors, &Map.get(&1, :severity, 0.0), :desc)
  end

  # ---------------------------------------------------------------------------
  # Reasoning Trace
  # ---------------------------------------------------------------------------

  defp build_reasoning_trace(acc) do
    stages_with_data = [
      {:normalize, "Normalized #{length(Map.get(acc, :normalized_inputs, []))} inputs"},
      {:analyze_signals, signal_trace(Map.get(acc, :signal_analysis, %{}))},
      {:assess_sources, source_trace(Map.get(acc, :source_assessment, %{}))},
      {:detect_anomalies, anomaly_trace(Map.get(acc, :anomaly_result, %{}))},
      {:profile_actors, "Profiled #{length(Map.get(acc, :actor_profiles, []))} actors"},
      {:score, score_trace(Map.get(acc, :scorecard, %{}))},
      {:estimate_uncertainty, uncertainty_trace(Map.get(acc, :uncertainty, %{}))},
      {:evaluate_hypotheses, "Evaluated #{length(Map.get(acc, :hypotheses, []))} hypotheses"},
      {:recommend, recommend_trace(Map.get(acc, :recommendation, %{}))},
      {:explain, "Generated structured explanation"}
    ]

    stage_durations = Map.get(acc, :stage_durations, %{})

    Enum.map(stages_with_data, fn {stage, summary} ->
      %{
        stage: stage,
        summary: summary,
        duration_us: Map.get(stage_durations, stage, 0)
      }
    end)
  end

  defp signal_trace(sa) do
    "Strength: #{Float.round(Map.get(sa, :signal_strength, 0.0) * 100, 1)}%, " <>
      "noise: #{Float.round(Map.get(sa, :noise_contamination, 0.0) * 100, 1)}%, " <>
      "coherence: #{Float.round(Map.get(sa, :narrative_coherence, 0.0) * 100, 1)}%"
  end

  defp source_trace(sa) do
    source_count = sa |> Map.get(:source_scores, %{}) |> map_size()

    "Sources: #{source_count}, " <>
      "reliability: #{Float.round(Map.get(sa, :overall_reliability, 0.0) * 100, 1)}%"
  end

  defp anomaly_trace(ar) do
    anomalies = Map.get(ar, :anomalies, [])

    "Anomalies: #{length(anomalies)}, " <>
      "score: #{Float.round(Map.get(ar, :anomaly_score, 0.0) * 100, 1)}%"
  end

  defp score_trace(sc) do
    "Overall: #{Map.get(sc, :overall_score, 0)}/100, " <>
      "confidence: #{Float.round(Map.get(sc, :confidence, 0.0) * 100, 1)}%"
  end

  defp uncertainty_trace(u) do
    "Epistemic: #{Float.round(Map.get(u, :epistemic, 0.0) * 100, 1)}%, " <>
      "aleatoric: #{Float.round(Map.get(u, :aleatoric, 0.0) * 100, 1)}%"
  end

  defp recommend_trace(r) do
    "Verdict: #{Map.get(r, :verdict, "pending")}, " <>
      "risk: #{Map.get(r, :risk_level, "unknown")}"
  end

  # ---------------------------------------------------------------------------
  # Telemetry
  # ---------------------------------------------------------------------------

  defp emit_pipeline_complete_telemetry(acc, telemetry_data, input) do
    scorecard = Map.get(acc, :scorecard, %{})
    recommendation = Map.get(acc, :recommendation, %{})
    case_metadata = Map.get(input, :case_metadata, %{})

    :telemetry.execute(
      [:prismatic, :dd, :runtime_pipeline, :completed],
      %{
        total_duration_us: telemetry_data.total_duration_us,
        overall_score: Map.get(scorecard, :overall_score, 0),
        confidence: Map.get(scorecard, :confidence, 0.0)
      },
      %{
        subject_type: Map.get(case_metadata, :subject_type, "unknown"),
        verdict: Map.get(recommendation, :verdict, "pending"),
        risk_level: Map.get(recommendation, :risk_level, "unknown"),
        evidence_count: length(Map.get(acc, :evidence_items, [])),
        stage_count: length(@ordered_stages)
      }
    )
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp validate_key(errors, input, key, validator, message) do
    case Map.get(input, key) do
      nil -> ["Missing required key: :#{key}" | errors]
      value -> if validator.(value), do: errors, else: [":#{key} #{message}" | errors]
    end
  end

  defp generate_hypothesis_id(hypothesis) do
    label = Map.get(hypothesis, :label, "")
    category = Map.get(hypothesis, :category, "")
    hash = :erlang.phash2({label, category})
    "hyp_#{hash}"
  end

  defp clamp(value, min_val, max_val), do: value |> max(min_val) |> min(max_val)
end
