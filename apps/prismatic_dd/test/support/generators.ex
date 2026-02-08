defmodule PrismaticDd.TestGenerators do
  @moduledoc """
  StreamData generators for all 5 DD schemas.

  Uses StreamData functional API (bind/map) instead of `gen all` macro,
  since this is a plain module, not a test module with `use ExUnitProperties`.
  """

  # ---------------------------------------------------------------------------
  # Shared helpers
  # ---------------------------------------------------------------------------

  @all_domains [:financial, :legal, :technical, :operational, :reputational, :regulatory]

  @spec scope_for_depth(atom()) :: [atom()]
  def scope_for_depth(:light), do: [:financial]
  def scope_for_depth(:standard), do: [:financial, :legal]
  def scope_for_depth(:deep), do: [:financial, :legal, :operational]
  def scope_for_depth(:forensic), do: @all_domains

  @spec authority_for_depth_and_scope(atom(), [atom()]) :: atom()
  def authority_for_depth_and_scope(depth, scope) do
    base =
      case depth do
        :light -> :system_recommendation
        :standard -> :analyst_review
        :deep -> :senior_approval
        :forensic -> :board_decision
      end

    if :legal in scope or :regulatory in scope do
      case base do
        :system_recommendation -> :analyst_review
        :analyst_review -> :senior_approval
        other -> other
      end
    else
      base
    end
  end

  @spec build_valid_methodology() :: String.t()
  def build_valid_methodology do
    "Each signal was weighted by source reliability and recency. " <>
      "We aggregate domain-level risk scores using a Bayesian confidence " <>
      "model that accounts for contradictory evidence and data gaps. " <>
      "Final confidence is derived from signal plurality and cross-verification."
  end

  @spec confidence_for_recommendation(atom()) :: float()
  def confidence_for_recommendation(:proceed), do: 0.75
  def confidence_for_recommendation(:proceed_with_conditions), do: 0.72
  def confidence_for_recommendation(:hold), do: 0.5
  def confidence_for_recommendation(:reject), do: 0.65

  @spec rationale_for_recommendation(atom()) :: String.t()
  def rationale_for_recommendation(:proceed) do
    "After comprehensive risk analysis the benefit-to-risk ratio is favourable. " <>
      "We recommend to proceed based on verified financial indicators, strong " <>
      "operational track record and acceptable residual risk profile across all domains."
  end

  def rationale_for_recommendation(:proceed_with_conditions) do
    "The overall risk profile is manageable provided specific condition items " <>
      "are enforced. Mitigation steps must be implemented before engagement to " <>
      "reduce identified risk exposures to acceptable thresholds across all domains."
  end

  def rationale_for_recommendation(:hold) do
    "Current data is uncertain and additional evidence is required before a " <>
      "definitive recommendation can be issued. Key data gaps exist in financial " <>
      "and operational domains that must be resolved before proceeding further."
  end

  def rationale_for_recommendation(:reject) do
    "The identified risk factors are unacceptable and we recommend to reject " <>
      "this opportunity. Multiple domains exhibit elevated risk levels that cannot " <>
      "be adequately mitigated given current constraints and evidence available."
  end

  # ---------------------------------------------------------------------------
  # 1. Signal generator
  # ---------------------------------------------------------------------------

  @spec signal_attrs_gen() :: StreamData.t(map())
  def signal_attrs_gen do
    StreamData.tuple({
      StreamData.member_of(@all_domains),
      StreamData.member_of([
        :document, :metric, :interview, :observation,
        :external_report, :analysis_output
      ]),
      StreamData.float(min: 0.1, max: 0.85),
      StreamData.positive_integer(),
      StreamData.positive_integer(),
      StreamData.string(:alphanumeric, min_length: 20, max_length: 200)
    })
    |> StreamData.map(fn {domain, type, confidence, source_suffix, collector_suffix, content_suffix} ->
      now = DateTime.utc_now()
      observed_at = DateTime.add(now, -Enum.random(1..30), :day)

      %{
        context_id: Ecto.UUID.generate(),
        domain: domain,
        type: type,
        source: "source-#{source_suffix}",
        source_type: :primary,
        content: "Signal content #{content_suffix}",
        confidence: Float.round(confidence, 4),
        observed_at: DateTime.truncate(observed_at, :second),
        collector_id: "collector-#{collector_suffix}",
        collection_method: "automated_scan",
        provenance: %{
          "source_url" => "https://example.com/data/#{source_suffix}",
          "access_method" => "api",
          "jurisdiction" => "CZ"
        },
        source_reliability: :good,
        information_quality: :verified,
        tags: ["auto-generated"]
      }
    end)
  end

  # ---------------------------------------------------------------------------
  # 2. DueDiligenceContext generator
  # ---------------------------------------------------------------------------

  @spec context_attrs_gen() :: StreamData.t(map())
  def context_attrs_gen do
    StreamData.tuple({
      StreamData.member_of([:light, :standard, :deep, :forensic]),
      StreamData.positive_integer(),
      StreamData.member_of([:company, :person, :project, :domain, :asset]),
      StreamData.member_of([:express, :standard, :comprehensive])
    })
    |> StreamData.map(fn {depth, entity_suffix, entity_type, timeframe} ->
      scope = scope_for_depth(depth)
      authority = authority_for_depth_and_scope(depth, scope)

      %{
        entity_id: "entity-#{entity_suffix}",
        entity_type: entity_type,
        entity_name: "Test Entity #{entity_suffix}",
        scope: scope,
        timeframe: timeframe,
        dd_depth: depth,
        created_by: "test-user",
        authority_level: authority,
        assumptions: [
          "Entity operates under Czech jurisdiction with standard regulatory framework",
          "Financial statements have been independently audited within the last year"
        ],
        constraints: ["Time-limited investigation window"],
        exclusions: []
      }
    end)
  end

  # ---------------------------------------------------------------------------
  # 3. Evaluation generator
  # ---------------------------------------------------------------------------

  @spec evaluation_attrs_gen() :: StreamData.t(map())
  def evaluation_attrs_gen do
    StreamData.tuple({
      StreamData.member_of([:surface, :standard]),
      StreamData.member_of([:minimal, :low, :moderate, :high, :critical]),
      StreamData.float(min: 0.3, max: 0.7)
    })
    |> StreamData.map(fn {depth, risk, confidence} ->
      confidence = Float.round(confidence, 4)

      min_uncertainties =
        case depth do
          :surface -> 2
          :standard -> 3
        end

      uncertainties =
        Enum.map(1..min_uncertainties, fn i ->
          "Uncertainty item #{i}: limited data coverage in sampled domain"
        end)

      signal_id = Ecto.UUID.generate()

      %{
        context_id: Ecto.UUID.generate(),
        overall_risk: risk,
        confidence: confidence,
        confidence_interval: [Float.round(confidence - 0.15, 4), Float.round(confidence + 0.15, 4)],
        methodology: build_valid_methodology(),
        aggregation_method: :weighted_average,
        evaluator_id: "evaluator-test",
        evaluation_depth: depth,
        source_signal_ids: [signal_id],
        contradictory_signal_ids: [],
        excluded_signal_ids: [],
        uncertainties: uncertainties,
        assumptions: ["Standard market conditions apply"],
        data_gaps: ["Gap: incomplete historical records for comparison"]
      }
    end)
  end

  # ---------------------------------------------------------------------------
  # 4. DecisionDraft generator
  # ---------------------------------------------------------------------------

  @spec decision_draft_attrs_gen() :: StreamData.t(map())
  def decision_draft_attrs_gen do
    StreamData.member_of([:proceed, :proceed_with_conditions, :hold, :reject])
    |> StreamData.map(fn recommendation ->
      confidence = confidence_for_recommendation(recommendation)
      rationale = rationale_for_recommendation(recommendation)

      authority =
        case recommendation do
          :proceed -> :analyst_review
          :proceed_with_conditions -> :analyst_review
          :hold -> :system_recommendation
          :reject -> :senior_approval
        end

      evidence_id = Ecto.UUID.generate()

      conditions =
        case recommendation do
          :proceed_with_conditions ->
            ["Quarterly financial review required", "Legal compliance audit within 30 days"]

          :proceed ->
            # proceed with <0.80 confidence requires conditions or mitigation
            ["Standard due diligence monitoring required"]

          _ ->
            []
        end

      risk_mitigation_steps =
        case recommendation do
          :proceed_with_conditions ->
            ["Implement enhanced monitoring", "Establish escrow mechanism"]

          :proceed ->
            ["Continuous monitoring of key risk indicators"]

          _ ->
            []
        end

      regulatory_implications =
        if authority in [:senior_approval, :board_decision] do
          ["Subject to NIS2 Directive reporting requirements"]
        else
          []
        end

      compliance_requirements =
        if authority in [:senior_approval, :board_decision] do
          ["Annual compliance audit", "Quarterly risk reassessment"]
        else
          []
        end

      %{
        context_id: Ecto.UUID.generate(),
        evaluation_id: Ecto.UUID.generate(),
        recommendation: recommendation,
        confidence: confidence,
        rationale: rationale,
        decision_authority_level: authority,
        decision_maker_id: "decision-maker-test",
        conditions: conditions,
        risk_mitigation_steps: risk_mitigation_steps,
        supporting_evidence_ids: [evidence_id],
        key_evidence_summary:
          "Comprehensive evidence review covering financial, legal and operational " <>
            "domains with cross-verified data sources.",
        blind_spots: ["Limited historical data for emerging market segment"],
        regulatory_implications: regulatory_implications,
        compliance_requirements: compliance_requirements
      }
    end)
  end

  # ---------------------------------------------------------------------------
  # 5. AuditEvent generator
  # ---------------------------------------------------------------------------

  @spec audit_event_attrs_gen() :: StreamData.t(map())
  def audit_event_attrs_gen do
    StreamData.tuple({
      StreamData.positive_integer(),
      StreamData.positive_integer()
    })
    |> StreamData.map(fn {resource_suffix, actor_suffix} ->
      now = DateTime.utc_now()
      event_timestamp = DateTime.truncate(now, :microsecond)
      resource_id = Ecto.UUID.generate()

      %{
        event_type: :signal_created,
        event_category: :creation,
        actor_id: "actor-#{actor_suffix}",
        actor_type: :system_service,
        resource_type: "Signal",
        resource_id: resource_id,
        action_taken: "Created Signal",
        after_state: %{"id" => resource_id, "status" => "active"},
        change_summary: "New Signal created with ID #{resource_id} by automated process",
        event_timestamp: event_timestamp,
        regulatory_significance: :routine,
        metadata: %{"source" => "test-generator-#{resource_suffix}"}
      }
    end)
  end
end
