defmodule Prismatic.Epistemic.ObserverModels do
  @moduledoc """
  OBSERVER MODELS - PHASE 2 ALPINE TASK GRAPH
  ============================================

  Implements perspective-specific interpretation frameworks.

  ## Core Principle

  The same evidence can lead to DIFFERENT conclusions depending on
  who is observing. This is not a bug - it is fundamental to epistemic
  reasoning.

  ## Supported Observers

  1. **Recruiter** - Employment risk focus
     - Weights: Skills, experience, career trajectory, recommendations
     - Red flags: Employment gaps, inconsistencies, vague descriptions

  2. **Investor** - Financial risk focus
     - Weights: Track record, exits, network, domain expertise
     - Red flags: Failed ventures, legal issues, reputation controversies

  3. **Regulator** - Compliance focus
     - Weights: Licenses, disclosures, compliance history, audit reports
     - Red flags: Unreported incidents, compliance gaps, missing certifications

  4. **Adversarial Analyst** - Worst-case assumptions
     - Weights: Vulnerabilities, attack surface, security gaps
     - Applies maximum skepticism to all positive signals

  5. **Journalist** - Pattern and inconsistency focus
     - Weights: Contradictions, timelines, hidden connections
     - Red flags: Timeline gaps, contradictory statements

  6. **General Public** - First impression focus
     - Weights: Social proof, recent news, recognizable brands
     - Low context sensitivity

  ## Usage

      alias Prismatic.Epistemic.ObserverModels

      # Get full observer model
      model = ObserverModels.get(:recruiter)
      # => %ObserverModel{type: :recruiter, attention_focus: [...], ...}

      # Get weights for evidence evaluation
      weights = ObserverModels.get_weights(:investor)
      # => %{supporting: 1.0, contradicting: 1.2, track_record: 1.5, ...}

      # Generate multiple interpretations from same evidence
      evidence = load_evidence()
      interpretations = ObserverModels.generate_all_interpretations(evidence)
      # => [%{observer: :recruiter, conclusion: ...}, %{observer: :investor, ...}]
  """

  require Logger

  # ============================================================================
  # OBSERVER MODEL STRUCT
  # ============================================================================

  defmodule Model do
    @moduledoc "Observer model specification."

    @enforce_keys [:type, :attention_focus, :interpretation_bias]
    defstruct [
      :type,
      :attention_focus,
      :interpretation_bias,
      :trust_factors,
      :red_flags,
      :positive_signals,
      :context_sensitivity,
      :skepticism_level,
      :evidence_weights,
      :risk_tolerance,
      :metadata
    ]

    @type t :: %__MODULE__{
            type: atom(),
            attention_focus: [atom()],
            interpretation_bias: map(),
            trust_factors: [atom()] | nil,
            red_flags: [atom()] | nil,
            positive_signals: [atom()] | nil,
            context_sensitivity: float() | nil,
            skepticism_level: float() | nil,
            evidence_weights: map() | nil,
            risk_tolerance: float() | nil,
            metadata: map() | nil
          }
  end

  # ============================================================================
  # OBSERVER MODEL DEFINITIONS
  # ============================================================================

  @doc """
  Returns the full observer model for the given type.
  """
  @spec get(atom()) :: Model.t()
  def get(:recruiter) do
    %Model{
      type: :recruiter,
      attention_focus: [
        :skills,
        :experience,
        :education,
        :recommendations,
        :career_progression,
        :certifications,
        :publications
      ],
      interpretation_bias: %{
        weight_recent_experience: 0.8,
        weight_education: 0.5,
        weight_endorsements: 0.6,
        weight_tenure: 0.7,
        weight_promotions: 0.8
      },
      trust_factors: [
        :verified_employment,
        :mutual_connections,
        :detailed_descriptions,
        :recommendation_letters,
        :certification_verification
      ],
      red_flags: [
        :employment_gaps,
        :inconsistent_dates,
        :vague_descriptions,
        :no_recommendations,
        :frequent_job_changes,
        :missing_education_details
      ],
      positive_signals: [
        :promotions,
        :increasing_responsibility,
        :diverse_skills,
        :industry_recognition,
        :leadership_roles,
        :measurable_achievements
      ],
      context_sensitivity: 0.7,
      skepticism_level: 0.4,
      evidence_weights: %{
        supporting: 1.0,
        # Slightly more weight to negatives
        contradicting: 1.3,
        employment_verification: 1.5,
        skill_evidence: 1.2,
        recommendation: 1.1
      },
      # Low - hiring mistakes are costly
      risk_tolerance: 0.3,
      metadata: %{
        typical_decision_timeframe: "2-4 weeks",
        consequence_of_error: "bad hire, team disruption"
      }
    }
  end

  def get(:investor) do
    %Model{
      type: :investor,
      attention_focus: [
        :track_record,
        :network,
        :domain_expertise,
        :previous_exits,
        :board_positions,
        :capital_raised,
        :market_timing
      ],
      interpretation_bias: %{
        weight_exits: 0.9,
        weight_network: 0.8,
        weight_media_presence: 0.6,
        weight_technical_depth: 0.5,
        weight_market_experience: 0.9
      },
      trust_factors: [
        :verifiable_exits,
        :known_investors,
        :published_work,
        :sec_filings,
        :audited_financials
      ],
      red_flags: [
        :failed_ventures,
        :legal_issues,
        :reputation_controversies,
        :undisclosed_failures,
        :regulatory_problems,
        :questionable_claims
      ],
      positive_signals: [
        :successful_exits,
        :thought_leadership,
        :strong_network,
        :repeat_entrepreneurs,
        :domain_authority,
        :investor_confidence
      ],
      context_sensitivity: 0.8,
      # Higher skepticism - money at stake
      skepticism_level: 0.6,
      evidence_weights: %{
        supporting: 1.0,
        # Strong negative weight
        contradicting: 1.5,
        financial_verification: 2.0,
        track_record: 1.8,
        network_quality: 1.3
      },
      # Moderate - expects some risk
      risk_tolerance: 0.5,
      metadata: %{
        typical_decision_timeframe: "1-3 months",
        consequence_of_error: "capital loss, reputation damage"
      }
    }
  end

  def get(:regulator) do
    %Model{
      type: :regulator,
      attention_focus: [
        :compliance,
        :disclosures,
        :legal_history,
        :licenses,
        :certifications,
        :audit_reports,
        :regulatory_filings
      ],
      interpretation_bias: %{
        weight_violations: 0.95,
        weight_compliance_history: 0.9,
        weight_voluntary_disclosures: 0.7,
        weight_third_party_audits: 0.85,
        weight_self_reporting: 0.6
      },
      trust_factors: [
        :official_filings,
        :audit_reports,
        :certifications,
        :regulatory_approval,
        :compliance_attestations
      ],
      red_flags: [
        :unreported_incidents,
        :compliance_gaps,
        :missing_licenses,
        :audit_failures,
        :delayed_filings,
        :inconsistent_records
      ],
      positive_signals: [
        :proactive_compliance,
        :transparency,
        :clean_record,
        :voluntary_disclosure,
        :industry_best_practices
      ],
      # Highest - legal implications
      context_sensitivity: 0.95,
      # High skepticism - enforcement role
      skepticism_level: 0.8,
      evidence_weights: %{
        # Lower weight to positives
        supporting: 0.8,
        # High weight to negatives
        contradicting: 2.0,
        compliance_violation: 2.5,
        official_record: 1.5,
        third_party_verification: 1.3
      },
      # Very low - must be certain
      risk_tolerance: 0.1,
      metadata: %{
        typical_decision_timeframe: "months to years",
        consequence_of_error: "legal action, public safety"
      }
    }
  end

  def get(:adversarial_analyst) do
    %Model{
      type: :adversarial_analyst,
      attention_focus: [
        :vulnerabilities,
        :attack_surface,
        :security_gaps,
        :inconsistencies,
        :hidden_connections,
        :undisclosed_relationships,
        :behavioral_patterns
      ],
      interpretation_bias: %{
        # Heavily discount positives
        weight_positive_signals: 0.3,
        # Amplify negatives
        weight_negative_signals: 1.5,
        weight_absence_of_evidence: 0.8,
        weight_circumstantial: 0.7,
        weight_direct_evidence: 1.2
      },
      trust_factors: [
        :independent_verification,
        :multiple_sources,
        :adversarial_testing,
        :penetration_results
      ],
      red_flags: [
        :any_inconsistency,
        :unexplained_patterns,
        :missing_information,
        :defensive_responses,
        :changed_stories,
        :delayed_disclosure
      ],
      positive_signals: [
        :transparent_operations,
        :proactive_security,
        :third_party_audits,
        :vulnerability_disclosure_program
      ],
      context_sensitivity: 0.9,
      # Maximum skepticism
      skepticism_level: 0.95,
      evidence_weights: %{
        # Heavily discounted
        supporting: 0.5,
        # Heavily weighted
        contradicting: 2.0,
        security_vulnerability: 3.0,
        inconsistency: 2.5,
        unexplained_gap: 2.0
      },
      # Extremely low - assume worst case
      risk_tolerance: 0.05,
      metadata: %{
        typical_decision_timeframe: "ongoing",
        consequence_of_error: "security breach, compromise"
      }
    }
  end

  def get(:journalist) do
    %Model{
      type: :journalist,
      attention_focus: [
        :inconsistencies,
        :patterns,
        :public_statements,
        :connections,
        :timeline,
        :contradictions,
        :newsworthy_events
      ],
      interpretation_bias: %{
        weight_inconsistencies: 0.9,
        weight_public_record: 0.8,
        weight_anonymous_sources: 0.3,
        weight_official_statements: 0.6,
        weight_documentary_evidence: 0.9
      },
      trust_factors: [
        :official_records,
        :multiple_sources,
        :documented_evidence,
        :on_record_statements,
        :corroborating_witnesses
      ],
      red_flags: [
        :contradictions,
        :hidden_connections,
        :timeline_gaps,
        :evasive_responses,
        :deleted_content,
        :changed_narratives
      ],
      positive_signals: [
        :transparency,
        :consistent_narrative,
        :verified_claims,
        :accessible_for_comment,
        :documentary_support
      ],
      context_sensitivity: 0.85,
      skepticism_level: 0.7,
      evidence_weights: %{
        supporting: 0.9,
        contradicting: 1.4,
        public_record: 1.3,
        documentary: 1.5,
        anonymous_source: 0.4
      },
      # Low - reputation at stake
      risk_tolerance: 0.2,
      metadata: %{
        typical_decision_timeframe: "days to weeks",
        consequence_of_error: "defamation, retraction"
      }
    }
  end

  def get(:general_public) do
    %Model{
      type: :general_public,
      attention_focus: [
        :social_presence,
        :reviews,
        :media_coverage,
        :first_impressions,
        :brand_recognition
      ],
      interpretation_bias: %{
        weight_first_impression: 0.7,
        weight_recent_news: 0.8,
        weight_social_proof: 0.6,
        weight_expert_opinion: 0.5,
        weight_personal_experience: 0.9
      },
      trust_factors: [
        :recognizable_brands,
        :media_coverage,
        :social_proof,
        :celebrity_endorsement,
        :user_reviews
      ],
      red_flags: [
        :negative_news,
        :controversy,
        :poor_reviews,
        :lack_of_presence,
        :unfamiliar_brand
      ],
      positive_signals: [
        :positive_coverage,
        :community_involvement,
        :authenticity,
        :viral_content,
        :influencer_approval
      ],
      # Lower - less nuanced
      context_sensitivity: 0.4,
      # Lower - more trusting
      skepticism_level: 0.3,
      evidence_weights: %{
        # More weight to positives
        supporting: 1.2,
        contradicting: 1.0,
        social_proof: 1.5,
        media_coverage: 1.3,
        review: 1.4
      },
      # Higher - less at stake
      risk_tolerance: 0.6,
      metadata: %{
        typical_decision_timeframe: "seconds to minutes",
        consequence_of_error: "minor - easily reversed"
      }
    }
  end

  def get(type) do
    Logger.warning("Unknown observer type: #{inspect(type)}, using neutral model")

    %Model{
      type: type,
      attention_focus: [:general],
      interpretation_bias: %{},
      trust_factors: [],
      red_flags: [],
      positive_signals: [],
      context_sensitivity: 0.5,
      skepticism_level: 0.5,
      evidence_weights: %{
        supporting: 1.0,
        contradicting: 1.0
      },
      risk_tolerance: 0.5,
      metadata: %{note: "fallback neutral model"}
    }
  end

  # ============================================================================
  # WEIGHT ACCESS
  # ============================================================================

  @doc """
  Returns evidence weights for the observer type.
  """
  @spec get_weights(atom()) :: map()
  def get_weights(observer_type) do
    model = get(observer_type)
    model.evidence_weights || %{supporting: 1.0, contradicting: 1.0}
  end

  @doc """
  Returns the skepticism level for the observer type.
  """
  @spec get_skepticism(atom()) :: float()
  def get_skepticism(observer_type) do
    model = get(observer_type)
    model.skepticism_level || 0.5
  end

  @doc """
  Returns red flags for the observer type.
  """
  @spec get_red_flags(atom()) :: [atom()]
  def get_red_flags(observer_type) do
    model = get(observer_type)
    model.red_flags || []
  end

  # ============================================================================
  # MULTI-OBSERVER INTERPRETATION
  # ============================================================================

  @doc """
  Generates interpretations from all standard observers.

  This is the core function demonstrating that the same evidence
  leads to DIFFERENT conclusions - none of which is "truth".
  """
  @spec generate_all_interpretations(map()) :: [map()]
  def generate_all_interpretations(evidence) do
    standard_observers = [
      :recruiter,
      :investor,
      :regulator,
      :adversarial_analyst,
      :journalist,
      :general_public
    ]

    Enum.map(standard_observers, fn observer_type ->
      model = get(observer_type)
      interpretation = interpret_evidence(evidence, model)

      %{
        observer: observer_type,
        interpretation: interpretation,
        confidence: interpretation.confidence,
        risk_level: interpretation.risk_level,
        key_concerns: interpretation.key_concerns,
        key_positives: interpretation.key_positives,
        recommendation: interpretation.recommendation
      }
    end)
  end

  @doc """
  Interprets evidence from a specific observer's perspective.
  """
  @spec interpret_evidence(map(), Model.t()) :: map()
  def interpret_evidence(evidence, %Model{} = model) do
    # Calculate weighted scores
    supporting_score = calculate_supporting_score(evidence, model)
    contradicting_score = calculate_contradicting_score(evidence, model)

    # Apply skepticism
    adjusted_supporting = supporting_score * (1 - model.skepticism_level * 0.3)
    adjusted_contradicting = contradicting_score * (1 + model.skepticism_level * 0.2)

    # Net confidence
    net_score = adjusted_supporting - adjusted_contradicting
    confidence = sigmoid(net_score)

    # Risk assessment
    risk_level = calculate_risk_level(contradicting_score, model.risk_tolerance)

    # Find key concerns and positives
    key_concerns = find_matching_flags(evidence, model.red_flags)
    key_positives = find_matching_signals(evidence, model.positive_signals)

    # Generate recommendation
    recommendation = generate_recommendation(confidence, risk_level, model)

    %{
      confidence: Float.round(confidence, 3),
      risk_level: risk_level,
      key_concerns: key_concerns,
      key_positives: key_positives,
      supporting_score: Float.round(supporting_score, 3),
      contradicting_score: Float.round(contradicting_score, 3),
      recommendation: recommendation,
      observer_context: %{
        skepticism: model.skepticism_level,
        risk_tolerance: model.risk_tolerance,
        context_sensitivity: model.context_sensitivity
      }
    }
  end

  # ============================================================================
  # COUNTERFACTUAL INFERENCE
  # ============================================================================

  @doc """
  Generates counterfactual analysis: "What if evidence weighted differently?"

  This demonstrates that conclusions depend on weighting assumptions.
  """
  @spec counterfactual_analysis(map(), atom(), map()) :: map()
  def counterfactual_analysis(evidence, observer_type, weight_adjustments) do
    original_model = get(observer_type)
    original_interpretation = interpret_evidence(evidence, original_model)

    # Apply weight adjustments
    adjusted_weights = Map.merge(original_model.evidence_weights, weight_adjustments)
    adjusted_model = %{original_model | evidence_weights: adjusted_weights}
    adjusted_interpretation = interpret_evidence(evidence, adjusted_model)

    %{
      original: %{
        observer: observer_type,
        interpretation: original_interpretation
      },
      counterfactual: %{
        weight_adjustments: weight_adjustments,
        interpretation: adjusted_interpretation
      },
      delta: %{
        confidence_change:
          adjusted_interpretation.confidence - original_interpretation.confidence,
        risk_change:
          compare_risk(adjusted_interpretation.risk_level, original_interpretation.risk_level),
        recommendation_changed:
          adjusted_interpretation.recommendation != original_interpretation.recommendation
      },
      insight:
        generate_counterfactual_insight(
          original_interpretation,
          adjusted_interpretation,
          weight_adjustments
        )
    }
  end

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp calculate_supporting_score(evidence, model) do
    base_weight = Map.get(model.evidence_weights, :supporting, 1.0)

    evidence
    |> Map.get(:supporting_items, [])
    |> Enum.map(fn item ->
      item_weight = get_item_weight(item, model.evidence_weights)
      item.strength * item_weight * base_weight
    end)
    |> Enum.sum()
  end

  defp calculate_contradicting_score(evidence, model) do
    base_weight = Map.get(model.evidence_weights, :contradicting, 1.0)

    evidence
    |> Map.get(:contradicting_items, [])
    |> Enum.map(fn item ->
      item_weight = get_item_weight(item, model.evidence_weights)
      item.strength * item_weight * base_weight
    end)
    |> Enum.sum()
  end

  defp get_item_weight(item, weights) do
    item_type = Map.get(item, :type, :general)
    Map.get(weights, item_type, 1.0)
  end

  defp sigmoid(x) do
    1 / (1 + :math.exp(-x))
  end

  defp calculate_risk_level(contradicting_score, risk_tolerance) do
    cond do
      contradicting_score > 2.0 / risk_tolerance -> :critical
      contradicting_score > 1.5 / risk_tolerance -> :high
      contradicting_score > 1.0 / risk_tolerance -> :medium
      contradicting_score > 0.5 / risk_tolerance -> :low
      true -> :minimal
    end
  end

  defp find_matching_flags(evidence, red_flags) do
    evidence_flags = Map.get(evidence, :flags, [])

    red_flags
    |> Enum.filter(&(&1 in evidence_flags))
    |> Enum.take(5)
  end

  defp find_matching_signals(evidence, positive_signals) do
    evidence_signals = Map.get(evidence, :signals, [])

    positive_signals
    |> Enum.filter(&(&1 in evidence_signals))
    |> Enum.take(5)
  end

  defp generate_recommendation(confidence, risk_level, model) do
    cond do
      risk_level in [:critical, :high] and model.risk_tolerance < 0.3 ->
        :reject

      confidence < 0.3 ->
        :reject

      confidence < 0.5 or risk_level == :high ->
        :investigate_further

      confidence < 0.7 ->
        :proceed_with_caution

      confidence >= 0.7 and risk_level in [:minimal, :low] ->
        :accept

      true ->
        :undecidable
    end
  end

  defp compare_risk(new_level, old_level) do
    risk_order = [:minimal, :low, :medium, :high, :critical]
    new_idx = Enum.find_index(risk_order, &(&1 == new_level)) || 2
    old_idx = Enum.find_index(risk_order, &(&1 == old_level)) || 2

    cond do
      new_idx > old_idx -> :increased
      new_idx < old_idx -> :decreased
      true -> :unchanged
    end
  end

  defp generate_counterfactual_insight(original, adjusted, weight_adjustments) do
    if adjusted.confidence > original.confidence do
      "With adjusted weights #{inspect(weight_adjustments)}, confidence increases. " <>
        "This suggests the conclusion is sensitive to how we weight #{Map.keys(weight_adjustments) |> Enum.join(", ")}."
    else
      "With adjusted weights #{inspect(weight_adjustments)}, confidence decreases. " <>
        "The original weights may have been optimistic about #{Map.keys(weight_adjustments) |> Enum.join(", ")}."
    end
  end

  # ============================================================================
  # LISTING
  # ============================================================================

  @doc "Returns all standard observer types."
  @spec list_standard_observers() :: [atom()]
  def list_standard_observers do
    [:recruiter, :investor, :regulator, :adversarial_analyst, :journalist, :general_public]
  end
end
