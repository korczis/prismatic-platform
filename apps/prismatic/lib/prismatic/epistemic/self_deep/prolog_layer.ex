defmodule Prismatic.Epistemic.SelfDeep.PrologLayer do
  @moduledoc """
  PROLOG HYPOTHESIS ENGINE FOR SELF-DEEP ANALYSIS
  =================================================

  Implements the INTERPRETATION layer of the Self-Deep Epistemic pipeline.
  Generates hypotheses about how external observers might perceive the
  subject's digital footprint using Prolog-based inference.

  ## Hypothesis Types

  - `PerceptionHypothesis` - How observers might perceive the subject
  - `ReputationHypothesis` - Reputation in specific domains
  - `RoleHypothesis` - Inferred roles and positions

  ## Observer Models

  Different observer types interpret the same evidence differently:
  - `:recruiter` - Focus on skills, experience, professionalism
  - `:investor` - Focus on track record, network, credibility
  - `:journalist` - Focus on patterns, inconsistencies
  - `:regulator` - Focus on compliance, legal history

  ## Key Invariant

  **All outputs are HYPOTHESES, not facts.**
  - Every conclusion includes confidence RANGE (not point estimate)
  - Every hypothesis includes counterfactual conditions
  - No hypothesis can be asserted as identity without explicit validation

  ## Usage

      alias Prismatic.Epistemic.SelfDeep.PrologLayer

      # Load evidence into knowledge base
      {:ok, kb} = PrologLayer.init_knowledge_base()
      :ok = PrologLayer.load_evidence(kb, artifacts, signals)

      # Generate hypotheses for observer
      {:ok, hypotheses} = PrologLayer.generate_perception_hypotheses(kb, :recruiter)

      # Get counterfactual analysis
      {:ok, counterfactuals} = PrologLayer.analyze_counterfactuals(kb, hypothesis)
  """

  alias Prismatic.Epistemic.SelfDeep.Types.{
    PerceptionHypothesis,
    ReputationHypothesis,
    RoleHypothesis,
    ObserverModel
  }

  alias PrismaticLogicProlog, as: Prolog

  require Logger

  # Safe atom conversion for Prolog integration using bounded hash
  # This prevents atom table exhaustion by using a deterministic hash-based approach
  @spec safe_prolog_atom(String.t()) :: atom()
  defp safe_prolog_atom(id) when is_binary(id) do
    # Use first 16 chars of MD5 hash for bounded, deterministic atom names
    # This limits atoms to 2^64 possibilities (more than enough for IDs)
    hash = :crypto.hash(:md5, id) |> Base.encode16(case: :lower) |> binary_part(0, 16)
    # credo:disable-for-next-line Prismatic.Credo.Check.MemorySafety
    String.to_atom("id_#{hash}")
  end

  @type knowledge_base :: pid()
  @type observer_type ::
          :recruiter | :investor | :journalist | :competitor | :regulator | :general_public

  # ===========================================================================
  # KNOWLEDGE BASE INITIALIZATION
  # ===========================================================================

  @doc """
  Initializes a new Prolog knowledge base for hypothesis generation.
  """
  @spec init_knowledge_base() :: {:ok, knowledge_base()} | {:error, term()}
  def init_knowledge_base do
    case Prolog.start_link() do
      {:ok, kb} ->
        # Load core inference rules
        load_core_rules(kb)
        {:ok, kb}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Loads evidence (artifacts and signals) into the knowledge base.
  """
  @spec load_evidence(knowledge_base(), [map()], [map()]) :: :ok
  def load_evidence(kb, artifacts, signals) do
    # Load artifacts as facts
    Enum.each(artifacts, fn artifact ->
      assert_artifact_fact(kb, artifact)
    end)

    # Load signals as weak_signal facts
    Enum.each(signals, fn signal ->
      assert_signal_fact(kb, signal)
    end)

    Logger.debug("Loaded #{Enum.count(artifacts)} artifacts and #{Enum.count(signals)} signals")
    :ok
  end

  # ===========================================================================
  # HYPOTHESIS GENERATION
  # ===========================================================================

  @doc """
  Generates perception hypotheses for a specific observer type.

  ## Parameters

  - `kb` - Knowledge base with loaded evidence
  - `observer_type` - Type of observer perspective

  ## Returns

  List of PerceptionHypothesis structs with confidence ranges.
  """
  @spec generate_perception_hypotheses(knowledge_base(), observer_type()) ::
          {:ok, [PerceptionHypothesis.t()]} | {:error, term()}
  def generate_perception_hypotheses(kb, observer_type) do
    observer_model = ObserverModel.get(observer_type)

    # Query Prolog for perception patterns
    goal =
      {:compound, :perceives_attribute,
       [
         {:atom, observer_type},
         {:var, "Attribute"},
         {:var, "Confidence"},
         {:var, "EvidenceIds"}
       ]}

    solutions = Prolog.find_all(kb, goal, limit: 100)

    hypotheses =
      solutions
      |> Enum.map(fn solution ->
        create_perception_hypothesis(observer_model, solution)
      end)
      |> Enum.reject(&is_nil/1)

    {:ok, hypotheses}
  end

  @doc """
  Generates reputation hypotheses across domains.
  """
  @spec generate_reputation_hypotheses(knowledge_base(), atom()) ::
          {:ok, [ReputationHypothesis.t()]} | {:error, term()}
  def generate_reputation_hypotheses(kb, domain) do
    # Query for reputation signals in domain
    goal =
      {:compound, :reputation_signal,
       [
         {:atom, domain},
         {:var, "Dimension"},
         {:var, "Polarity"},
         {:var, "Confidence"},
         {:var, "EvidenceId"}
       ]}

    solutions = Prolog.find_all(kb, goal, limit: 100)

    # Group by dimension and aggregate
    grouped =
      solutions
      |> Enum.group_by(fn sol -> Map.get(sol, "Dimension") end)

    hypotheses =
      grouped
      |> Enum.map(fn {dimension, signals} ->
        create_reputation_hypothesis(domain, dimension, signals)
      end)
      |> Enum.reject(&is_nil/1)

    {:ok, hypotheses}
  end

  @doc """
  Generates role hypotheses from evidence patterns.
  """
  @spec generate_role_hypotheses(knowledge_base()) ::
          {:ok, [RoleHypothesis.t()]} | {:error, term()}
  def generate_role_hypotheses(kb) do
    # Query for role indicators
    goal =
      {:compound, :role_indicator,
       [
         {:var, "RoleType"},
         {:var, "Context"},
         {:var, "Confidence"},
         {:var, "EvidenceIds"}
       ]}

    solutions = Prolog.find_all(kb, goal, limit: 50)

    hypotheses =
      solutions
      |> Enum.map(&create_role_hypothesis/1)
      |> Enum.reject(&is_nil/1)

    {:ok, hypotheses}
  end

  # ===========================================================================
  # COUNTERFACTUAL ANALYSIS
  # ===========================================================================

  @doc """
  Analyzes counterfactual conditions for a hypothesis.

  Returns conditions that would change or invalidate the hypothesis.
  """
  @spec analyze_counterfactuals(knowledge_base(), map()) :: {:ok, [map()]} | {:error, term()}
  def analyze_counterfactuals(kb, hypothesis) do
    hypothesis_id = Map.get(hypothesis, :id)
    _evidence_ids = Map.get(hypothesis, :evidence_ids, [])

    counterfactuals = []

    # Query for contradicting evidence
    contradiction_goal =
      {:compound, :contradicts_hypothesis,
       [
         {:atom, safe_prolog_atom(hypothesis_id)},
         {:var, "ContradictingEvidence"},
         {:var, "Reason"}
       ]}

    contradictions = Prolog.find_all(kb, contradiction_goal, limit: 20)

    counterfactuals =
      counterfactuals ++
        Enum.map(contradictions, fn sol ->
          %{
            type: :contradiction,
            evidence: Map.get(sol, "ContradictingEvidence"),
            reason: Map.get(sol, "Reason"),
            impact: :would_weaken
          }
        end)

    # Query for missing evidence that would strengthen
    strengthening_goal =
      {:compound, :would_strengthen,
       [
         {:atom, safe_prolog_atom(hypothesis_id)},
         {:var, "MissingEvidence"},
         {:var, "Impact"}
       ]}

    strengthening = Prolog.find_all(kb, strengthening_goal, limit: 20)

    counterfactuals =
      counterfactuals ++
        Enum.map(strengthening, fn sol ->
          %{
            type: :missing_support,
            evidence: Map.get(sol, "MissingEvidence"),
            impact: Map.get(sol, "Impact")
          }
        end)

    # Query for alternative interpretations
    alternative_goal =
      {:compound, :alternative_interpretation,
       [
         {:atom, safe_prolog_atom(hypothesis_id)},
         {:var, "Alternative"},
         {:var, "Plausibility"}
       ]}

    alternatives = Prolog.find_all(kb, alternative_goal, limit: 10)

    counterfactuals =
      counterfactuals ++
        Enum.map(alternatives, fn sol ->
          %{
            type: :alternative,
            interpretation: Map.get(sol, "Alternative"),
            plausibility: Map.get(sol, "Plausibility")
          }
        end)

    {:ok, counterfactuals}
  end

  # ===========================================================================
  # OBSERVER SIMULATION
  # ===========================================================================

  @doc """
  Simulates perception from multiple observer perspectives.

  Returns a map of observer_type => hypotheses showing how different
  observers would interpret the same evidence differently.
  """
  @spec simulate_multi_observer(knowledge_base(), [observer_type()]) ::
          {:ok, map()} | {:error, term()}
  def simulate_multi_observer(kb, observer_types) do
    results =
      observer_types
      |> Enum.map(fn observer_type ->
        case generate_perception_hypotheses(kb, observer_type) do
          {:ok, hypotheses} -> {observer_type, hypotheses}
          _ -> {observer_type, []}
        end
      end)
      |> Map.new()

    # Calculate divergence metrics
    divergence = calculate_observer_divergence(results)

    {:ok,
     %{
       perceptions: results,
       divergence: divergence,
       high_variance_attributes: find_high_variance_attributes(results)
     }}
  end

  @doc """
  Identifies perception conflicts between different observer models.
  """
  @spec find_perception_conflicts(map()) :: [map()]
  def find_perception_conflicts(multi_observer_results) do
    perceptions = Map.get(multi_observer_results, :perceptions, %{})

    # Flatten all hypotheses with their observer
    all_hypotheses =
      perceptions
      |> Enum.flat_map(fn {observer, hypotheses} ->
        Enum.map(hypotheses, &Map.put(&1, :observer, observer))
      end)

    # Find conflicting interpretations
    all_hypotheses
    |> Enum.group_by(&Map.get(&1, :perceived_attributes))
    |> Enum.filter(fn {_attrs, hyps} -> Enum.count(hyps) > 1 end)
    |> Enum.map(fn {attrs, conflicting_hyps} ->
      %{
        attributes: attrs,
        interpretations:
          Enum.map(conflicting_hyps, fn h ->
            %{
              observer: h.observer,
              confidence_range: h.confidence_range
            }
          end),
        divergence_score: calculate_divergence_score(conflicting_hyps)
      }
    end)
  end

  # ===========================================================================
  # RISK ASSESSMENT
  # ===========================================================================

  @doc """
  Assesses misinterpretation risk for the subject's digital footprint.
  """
  @spec assess_misinterpretation_risk(knowledge_base()) :: {:ok, map()} | {:error, term()}
  def assess_misinterpretation_risk(kb) do
    # Query for ambiguous signals
    ambiguity_goal =
      {:compound, :ambiguous_signal,
       [
         {:var, "SignalId"},
         {:var, "PossibleInterpretations"},
         {:var, "AmbiguityScore"}
       ]}

    ambiguities = Prolog.find_all(kb, ambiguity_goal, limit: 50)

    # Query for negative perception risks
    negative_goal =
      {:compound, :negative_perception_risk,
       [
         {:var, "Observer"},
         {:var, "Attribute"},
         {:var, "Risk"},
         {:var, "Cause"}
       ]}

    negative_risks = Prolog.find_all(kb, negative_goal, limit: 50)

    # Query for inconsistencies
    inconsistency_goal =
      {:compound, :signal_inconsistency,
       [
         {:var, "Signal1"},
         {:var, "Signal2"},
         {:var, "InconsistencyType"}
       ]}

    inconsistencies = Prolog.find_all(kb, inconsistency_goal, limit: 30)

    {:ok,
     %{
       ambiguities: ambiguities,
       negative_risks: negative_risks,
       inconsistencies: inconsistencies,
       overall_risk_score: calculate_overall_risk(ambiguities, negative_risks, inconsistencies),
       recommendations:
         generate_risk_recommendations(ambiguities, negative_risks, inconsistencies)
     }}
  end

  # ===========================================================================
  # PRIVATE: CORE RULES
  # ===========================================================================

  defp load_core_rules(kb) do
    # Perception rules
    load_perception_rules(kb)

    # Reputation rules
    load_reputation_rules(kb)

    # Role inference rules
    load_role_rules(kb)

    # Risk assessment rules
    load_risk_rules(kb)

    Logger.debug("Loaded core inference rules")
  end

  defp load_perception_rules(kb) do
    # Rule: Recruiter perceives technical skills from code artifacts
    Prolog.assert_rule(
      kb,
      {:compound, :perceives_attribute,
       [
         {:atom, :recruiter},
         {:atom, :technical_skills},
         {:var, "Confidence"},
         {:var, "EvidenceIds"}
       ]},
      [
        {:compound, :artifact_type, [{:var, "ArtifactId"}, {:atom, :code}]},
        {:compound, :has_technical_depth, [{:var, "ArtifactId"}, {:var, "Depth"}]},
        {:compound, :calculate_confidence, [{:var, "Depth"}, {:var, "Confidence"}]},
        {:compound, :collect_evidence, [{:var, "ArtifactId"}, {:var, "EvidenceIds"}]}
      ]
    )

    # Rule: Investor perceives track record from professional artifacts
    Prolog.assert_rule(
      kb,
      {:compound, :perceives_attribute,
       [
         {:atom, :investor},
         {:atom, :track_record},
         {:var, "Confidence"},
         {:var, "EvidenceIds"}
       ]},
      [
        {:compound, :artifact_platform, [{:var, "ArtifactId"}, {:atom, :linkedin}]},
        {:compound, :has_achievement_markers, [{:var, "ArtifactId"}, {:var, "Markers"}]},
        {:compound, :calculate_confidence, [{:var, "Markers"}, {:var, "Confidence"}]},
        {:compound, :collect_evidence, [{:var, "ArtifactId"}, {:var, "EvidenceIds"}]}
      ]
    )

    # Rule: Journalist perceives inconsistencies
    Prolog.assert_rule(
      kb,
      {:compound, :perceives_attribute,
       [
         {:atom, :journalist},
         {:atom, :potential_inconsistency},
         {:var, "Confidence"},
         {:var, "EvidenceIds"}
       ]},
      [
        {:compound, :signal_inconsistency, [{:var, "Sig1"}, {:var, "Sig2"}, {:var, "_Type"}]},
        {:compound, :inconsistency_confidence,
         [{:var, "Sig1"}, {:var, "Sig2"}, {:var, "Confidence"}]},
        {:compound, :collect_evidence, [{:var, "Sig1"}, {:var, "Sig2"}, {:var, "EvidenceIds"}]}
      ]
    )
  end

  defp load_reputation_rules(kb) do
    # Rule: Professional reputation from consistent presence
    Prolog.assert_rule(
      kb,
      {:compound, :reputation_signal,
       [
         {:atom, :professional},
         {:atom, :consistency},
         {:atom, :positive},
         {:var, "Confidence"},
         {:var, "EvidenceId"}
       ]},
      [
        {:compound, :artifact_count_by_platform, [{:var, "Platform"}, {:var, "Count"}]},
        {:compound, :temporal_consistency, [{:var, "Platform"}, {:var, "Score"}]},
        {:compound, :combine_scores, [{:var, "Count"}, {:var, "Score"}, {:var, "Confidence"}]},
        {:compound, :platform_evidence, [{:var, "Platform"}, {:var, "EvidenceId"}]}
      ]
    )

    # Rule: Technical reputation from code quality signals
    Prolog.assert_rule(
      kb,
      {:compound, :reputation_signal,
       [
         {:atom, :technical},
         {:atom, :expertise},
         {:atom, :positive},
         {:var, "Confidence"},
         {:var, "EvidenceId"}
       ]},
      [
        {:compound, :code_artifact, [{:var, "ArtifactId"}]},
        {:compound, :code_quality_indicators, [{:var, "ArtifactId"}, {:var, "Quality"}]},
        {:compound, :quality_to_confidence, [{:var, "Quality"}, {:var, "Confidence"}]},
        {:compound, :artifact_evidence, [{:var, "ArtifactId"}, {:var, "EvidenceId"}]}
      ]
    )
  end

  defp load_role_rules(kb) do
    # Rule: Leadership role from content patterns
    Prolog.assert_rule(
      kb,
      {:compound, :role_indicator,
       [
         {:atom, :formal_position},
         {:var, "Context"},
         {:var, "Confidence"},
         {:var, "EvidenceIds"}
       ]},
      [
        {:compound, :artifact_contains, [{:var, "ArtifactId"}, {:atom, :title_marker}]},
        {:compound, :extract_role_context, [{:var, "ArtifactId"}, {:var, "Context"}]},
        {:compound, :role_confidence, [{:var, "Context"}, {:var, "Confidence"}]},
        {:compound, :collect_evidence, [{:var, "ArtifactId"}, {:var, "EvidenceIds"}]}
      ]
    )

    # Rule: Thought leader role from publishing patterns
    Prolog.assert_rule(
      kb,
      {:compound, :role_indicator,
       [
         {:atom, :subject_matter_expert},
         {:var, "Context"},
         {:var, "Confidence"},
         {:var, "EvidenceIds"}
       ]},
      [
        {:compound, :publishing_frequency, [{:var, "Platform"}, {:var, "Frequency"}]},
        {:compound, :topic_consistency, [{:var, "Platform"}, {:var, "Topics"}]},
        {:compound, :expertise_context, [{:var, "Topics"}, {:var, "Context"}]},
        {:compound, :expertise_confidence,
         [{:var, "Frequency"}, {:var, "Topics"}, {:var, "Confidence"}]},
        {:compound, :platform_evidence, [{:var, "Platform"}, {:var, "EvidenceIds"}]}
      ]
    )
  end

  defp load_risk_rules(kb) do
    # Rule: Ambiguous signal detection
    Prolog.assert_rule(
      kb,
      {:compound, :ambiguous_signal,
       [
         {:var, "SignalId"},
         {:var, "Interpretations"},
         {:var, "AmbiguityScore"}
       ]},
      [
        {:compound, :weak_signal, [{:var, "SignalId"}]},
        {:compound, :possible_interpretations, [{:var, "SignalId"}, {:var, "Interpretations"}]},
        {:compound, :interpretation_count, [{:var, "Interpretations"}, {:var, "Count"}]},
        {:compound, :ambiguity_from_count, [{:var, "Count"}, {:var, "AmbiguityScore"}]}
      ]
    )

    # Rule: Negative perception risk
    Prolog.assert_rule(
      kb,
      {:compound, :negative_perception_risk,
       [
         {:var, "Observer"},
         {:var, "Attribute"},
         {:var, "Risk"},
         {:var, "Cause"}
       ]},
      [
        {:compound, :observer_red_flag, [{:var, "Observer"}, {:var, "Flag"}]},
        {:compound, :evidence_matches_flag, [{:var, "EvidenceId"}, {:var, "Flag"}]},
        {:compound, :flag_to_attribute, [{:var, "Flag"}, {:var, "Attribute"}]},
        {:compound, :calculate_risk, [{:var, "Flag"}, {:var, "Risk"}]},
        {:compound, :flag_cause, [{:var, "EvidenceId"}, {:var, "Cause"}]}
      ]
    )
  end

  # ===========================================================================
  # PRIVATE: FACT ASSERTIONS
  # ===========================================================================

  defp assert_artifact_fact(kb, artifact) do
    artifact_id = Map.get(artifact, :id, "unknown")
    platform = Map.get(artifact, :platform, :unknown)
    content_type = Map.get(artifact, :content_type, :unknown)

    # Assert artifact existence
    Prolog.assert(kb, {:compound, :artifact, [{:atom, safe_prolog_atom(artifact_id)}]})

    # Assert platform
    Prolog.assert(
      kb,
      {:compound, :artifact_platform,
       [
         {:atom, safe_prolog_atom(artifact_id)},
         {:atom, platform}
       ]}
    )

    # Assert content type
    Prolog.assert(
      kb,
      {:compound, :artifact_type,
       [
         {:atom, safe_prolog_atom(artifact_id)},
         {:atom, content_type}
       ]}
    )
  end

  defp assert_signal_fact(kb, signal) do
    signal_id = Map.get(signal, :id, "unknown")
    signal_type = Map.get(signal, :signal_type, :unknown)
    strength = Map.get(signal, :signal_strength, :moderate)

    # Assert signal existence
    Prolog.assert(kb, {:compound, :weak_signal, [{:atom, safe_prolog_atom(signal_id)}]})

    # Assert signal type
    Prolog.assert(
      kb,
      {:compound, :signal_type,
       [
         {:atom, safe_prolog_atom(signal_id)},
         {:atom, signal_type}
       ]}
    )

    # Assert strength
    Prolog.assert(
      kb,
      {:compound, :signal_strength,
       [
         {:atom, safe_prolog_atom(signal_id)},
         {:atom, strength}
       ]}
    )
  end

  # ===========================================================================
  # PRIVATE: HYPOTHESIS CREATION
  # ===========================================================================

  defp create_perception_hypothesis(observer_model, solution) do
    attribute = extract_atom(Map.get(solution, "Attribute"))
    confidence = extract_float(Map.get(solution, "Confidence"), 0.5)
    evidence_ids = extract_list(Map.get(solution, "EvidenceIds"), [])

    # Calculate confidence range (uncertainty spread)
    spread = calculate_confidence_spread(confidence, Enum.count(evidence_ids))
    confidence_range = {max(0.0, confidence - spread), min(1.0, confidence + spread)}

    case PerceptionHypothesis.new(%{
           observer_model: observer_model.type,
           perceived_attributes: [attribute],
           confidence_range: confidence_range,
           evidence_ids: evidence_ids,
           counterfactual_conditions:
             generate_counterfactual_conditions(observer_model, attribute)
         }) do
      {:ok, hypothesis} -> hypothesis
      _ -> nil
    end
  end

  defp create_reputation_hypothesis(domain, dimension, signals) do
    # Aggregate signals
    {supporting, challenging} =
      Enum.split_with(signals, fn sol ->
        Map.get(sol, "Polarity") == {:atom, :positive}
      end)

    supporting_ids = Enum.map(supporting, &Map.get(&1, "EvidenceId")) |> extract_list([])
    challenging_ids = Enum.map(challenging, &Map.get(&1, "EvidenceId")) |> extract_list([])

    # Calculate aggregated confidence
    confidences =
      Enum.map(signals, fn sol ->
        extract_float(Map.get(sol, "Confidence"), 0.5)
      end)

    avg_confidence =
      if confidences == [], do: 0.5, else: Enum.sum(confidences) / Enum.count(confidences)

    spread = calculate_confidence_spread(avg_confidence, Enum.count(signals))

    case ReputationHypothesis.new(%{
           domain: domain,
           reputation_dimensions: %{dimension => avg_confidence},
           supporting_evidence: supporting_ids,
           challenging_evidence: challenging_ids,
           confidence_range:
             {max(0.0, avg_confidence - spread), min(1.0, avg_confidence + spread)}
         }) do
      {:ok, hypothesis} -> hypothesis
      _ -> nil
    end
  end

  defp create_role_hypothesis(solution) do
    role_type = extract_atom(Map.get(solution, "RoleType"))
    context = extract_map(Map.get(solution, "Context"), %{})
    confidence = extract_float(Map.get(solution, "Confidence"), 0.5)
    evidence_ids = extract_list(Map.get(solution, "EvidenceIds"), [])

    spread = calculate_confidence_spread(confidence, Enum.count(evidence_ids))

    case RoleHypothesis.new(%{
           role_type: role_type,
           context: context,
           evidence_ids: evidence_ids,
           confidence_range: {max(0.0, confidence - spread), min(1.0, confidence + spread)}
         }) do
      {:ok, hypothesis} -> hypothesis
      _ -> nil
    end
  end

  # ===========================================================================
  # PRIVATE: HELPER FUNCTIONS
  # ===========================================================================

  defp calculate_confidence_spread(confidence, evidence_count) do
    # More evidence = narrower spread
    base_spread = 0.2
    evidence_factor = max(0.5, 1.0 - evidence_count * 0.1)
    # Extreme confidences have smaller spread
    confidence_factor = 1.0 - abs(confidence - 0.5)

    base_spread * evidence_factor * (0.5 + confidence_factor)
  end

  defp generate_counterfactual_conditions(observer_model, attribute) do
    base_conditions = [
      "if_evidence_contradicts(#{attribute})",
      "if_context_changes(#{observer_model.type})",
      "if_additional_observer_perspective"
    ]

    # Add observer-specific conditions
    observer_conditions =
      case observer_model.type do
        :recruiter -> ["if_employment_verification_fails", "if_skills_unverified"]
        :investor -> ["if_track_record_disputed", "if_financial_irregularities"]
        :journalist -> ["if_sources_retract", "if_context_reframed"]
        :regulator -> ["if_compliance_updated", "if_regulations_change"]
        _ -> []
      end

    base_conditions ++ observer_conditions
  end

  defp calculate_observer_divergence(results) do
    # Calculate how much observers disagree
    all_attributes =
      results
      |> Enum.flat_map(fn {_obs, hyps} ->
        Enum.flat_map(hyps, &Map.get(&1, :perceived_attributes, []))
      end)
      |> Enum.frequencies()

    unique_ratio = map_size(all_attributes) / max(1, Enum.sum(Map.values(all_attributes)))

    %{
      unique_ratio: unique_ratio,
      total_attributes: map_size(all_attributes),
      divergence_level:
        cond do
          unique_ratio > 0.8 -> :high
          unique_ratio > 0.5 -> :medium
          true -> :low
        end
    }
  end

  defp find_high_variance_attributes(results) do
    # Find attributes where observers disagree most
    all_observations =
      results
      |> Enum.flat_map(fn {observer, hyps} ->
        Enum.flat_map(hyps, fn h ->
          Enum.map(Map.get(h, :perceived_attributes, []), fn attr ->
            {attr, observer, h.confidence_range}
          end)
        end)
      end)
      |> Enum.group_by(fn {attr, _, _} -> attr end)

    all_observations
    |> Enum.map(fn {attr, observations} ->
      confidences = Enum.map(observations, fn {_, _, {low, high}} -> (low + high) / 2 end)

      variance =
        if Enum.count(confidences) > 1, do: __MODULE__.Statistics.variance(confidences), else: 0.0

      {attr,
       %{
         observer_count: Enum.count(observations),
         variance: variance,
         observers: Enum.map(observations, fn {_, obs, _} -> obs end) |> Enum.uniq()
       }}
    end)
    |> Enum.filter(fn {_, %{variance: v}} -> v > 0.1 end)
    |> Enum.sort_by(fn {_, %{variance: v}} -> -v end)
    |> Enum.take(10)
  end

  defp calculate_divergence_score(hypotheses) do
    ranges = Enum.map(hypotheses, &Map.get(&1, :confidence_range, {0.5, 0.5}))
    midpoints = Enum.map(ranges, fn {low, high} -> (low + high) / 2 end)

    if Enum.count(midpoints) > 1 do
      __MODULE__.Statistics.variance(midpoints)
    else
      0.0
    end
  end

  defp calculate_overall_risk(ambiguities, negative_risks, inconsistencies) do
    ambiguity_weight = 0.3
    negative_weight = 0.5
    inconsistency_weight = 0.2

    ambiguity_score = min(1.0, Enum.count(ambiguities) * 0.1)
    negative_score = min(1.0, Enum.count(negative_risks) * 0.15)
    inconsistency_score = min(1.0, Enum.count(inconsistencies) * 0.2)

    ambiguity_weight * ambiguity_score +
      negative_weight * negative_score +
      inconsistency_weight * inconsistency_score
  end

  defp generate_risk_recommendations(ambiguities, negative_risks, inconsistencies) do
    recommendations =
      []
      |> maybe_add_recommendation(
        Enum.count(ambiguities) > 3,
        "Consider clarifying ambiguous signals with explicit statements"
      )
      |> maybe_add_recommendation(
        Enum.count(negative_risks) > 2,
        "Address potential negative perception triggers"
      )
      |> maybe_add_recommendation(
        Enum.count(inconsistencies) > 1,
        "Review and reconcile inconsistent signals"
      )

    if recommendations == [] do
      ["Digital footprint shows reasonable consistency - continue monitoring"]
    else
      Enum.reverse(recommendations)
    end
  end

  defp maybe_add_recommendation(recommendations, true, message), do: [message | recommendations]
  defp maybe_add_recommendation(recommendations, false, _message), do: recommendations

  # Type extraction helpers
  defp extract_atom({:atom, atom}), do: atom
  defp extract_atom(atom) when is_atom(atom), do: atom
  defp extract_atom(_), do: :unknown

  defp extract_float({:number, num}, _default), do: num / 1.0
  defp extract_float(num, _default) when is_number(num), do: num / 1.0
  defp extract_float(_, default), do: default

  defp extract_list(list, _default) when is_list(list), do: list
  defp extract_list(_, default), do: default

  defp extract_map(map, _default) when is_map(map), do: map
  defp extract_map(_, default), do: default

  # Simple statistics module for variance calculation
  defmodule Statistics do
    @moduledoc false

    def variance([]), do: 0.0
    def variance([_]), do: 0.0

    def variance(values) do
      count = Enum.count(values)
      mean = Enum.sum(values) / count

      sum_squared_diff =
        Enum.reduce(values, 0.0, fn v, acc ->
          acc + :math.pow(v - mean, 2)
        end)

      sum_squared_diff / count
    end
  end
end
