defmodule PrismaticDd.Capital.FrameEngine do
  @moduledoc """
  Deterministic Capital Executive Frame generator.

  Accepts structured intake data and produces a fully deterministic
  executive frame. Same input always yields identical output.

  ## Scoring Model

  ### Structural Fragility (0..100)
  Base: 30
  - No stakeholders identified: +15
  - Jurisdiction unclear/unknown: +12
  - Urgency critical: +15, urgent: +10
  - Capital size over_100m: +10, range_50m_100m: +5
  - Transaction type :other: +8
  - Risk hypothesis under 80 chars: +10

  ### Reputational Instability (0..100)
  Base: 20
  - No stakeholders identified: +20
  - Risk hypothesis mentions "fraud/scandal/lawsuit/criminal": +15 each (capped +30)
  - Jurisdiction in high-risk list: +15
  - Confidentiality highly_restricted: +10
  - Transaction type :divestiture or :other: +5

  ### Recommendation
  - structural + reputational avg <= 40: :proceed
  - structural + reputational avg <= 65: :proceed_with_conditions
  - avg > 65: :halt

  ## OSINT Enhancement

  When OSINT findings are provided via `generate/3`, scores are adjusted
  deterministically based on finding categories, severity, and confidence.

  ### OSINT Structural Adjustments (capped at +40)
  - Legal findings: up to +24 (severity * confidence, capped)
  - Financial findings: up to +20
  - Relationships findings: up to +16
  - Activity findings: up to +12

  ### OSINT Reputational Adjustments (capped at +35)
  - Reputation findings: up to +30
  - Legal findings: up to +16
  - Critical severity bonus: up to +12
  """

  alias PrismaticDd.Capital.Frame

  # -- Scoring Version & Parameters --

  @engine_version "1.0.0"

  @high_risk_jurisdictions ~w(unknown n/a tbd offshore cayman bermuda bvi panama)

  @reputational_keywords ~w(fraud scandal lawsuit criminal indictment embezzlement corruption)

  @min_confidence_threshold 0.3
  @max_osint_structural_adjustment 40
  @max_osint_reputational_adjustment 35

  # Structural fragility base scores and weights
  @structural_base 30
  @structural_no_stakeholders 15
  @structural_jurisdiction_unclear 12
  @structural_urgency_critical 15
  @structural_urgency_urgent 10
  @structural_capital_over_100m 10
  @structural_capital_50m_100m 5
  @structural_transaction_other 8
  @structural_hypothesis_short 10

  # Reputational instability base scores and weights
  @reputational_base 20
  @reputational_no_stakeholders 20
  @reputational_keyword_per_match 15
  @reputational_keyword_cap 30
  @reputational_high_risk_jurisdiction 15
  @reputational_highly_restricted 10
  @reputational_divestiture_other 5

  # Recommendation thresholds
  @recommendation_proceed_threshold 40
  @recommendation_conditional_threshold 65

  # OSINT scoring weights (per-finding weight, category cap)
  @osint_legal_structural_weight 8
  @osint_legal_structural_cap 24
  @osint_financial_structural_weight 7
  @osint_financial_structural_cap 20
  @osint_relationships_structural_weight 6
  @osint_relationships_structural_cap 16
  @osint_activity_structural_weight 5
  @osint_activity_structural_cap 12
  @osint_reputation_reputational_weight 10
  @osint_reputation_reputational_cap 30
  @osint_legal_reputational_weight 6
  @osint_legal_reputational_cap 16
  @osint_critical_bonus_per_finding 4
  @osint_critical_bonus_cap 12

  # Severity multipliers
  @severity_critical 1.0
  @severity_high 0.8
  @severity_medium 0.5
  @severity_low 0.3

  # Hypothesis length threshold
  @hypothesis_min_length 80

  # Compile-time scoring hash computation
  # Covers ALL scoring parameters: bases, weights, thresholds, keyword lists, jurisdictions
  @scoring_parameters_canonical [
    {"engine_version", @engine_version},
    {"structural_base", @structural_base},
    {"structural_no_stakeholders", @structural_no_stakeholders},
    {"structural_jurisdiction_unclear", @structural_jurisdiction_unclear},
    {"structural_urgency_critical", @structural_urgency_critical},
    {"structural_urgency_urgent", @structural_urgency_urgent},
    {"structural_capital_over_100m", @structural_capital_over_100m},
    {"structural_capital_50m_100m", @structural_capital_50m_100m},
    {"structural_transaction_other", @structural_transaction_other},
    {"structural_hypothesis_short", @structural_hypothesis_short},
    {"reputational_base", @reputational_base},
    {"reputational_no_stakeholders", @reputational_no_stakeholders},
    {"reputational_keyword_per_match", @reputational_keyword_per_match},
    {"reputational_keyword_cap", @reputational_keyword_cap},
    {"reputational_high_risk_jurisdiction", @reputational_high_risk_jurisdiction},
    {"reputational_highly_restricted", @reputational_highly_restricted},
    {"reputational_divestiture_other", @reputational_divestiture_other},
    {"recommendation_proceed_threshold", @recommendation_proceed_threshold},
    {"recommendation_conditional_threshold", @recommendation_conditional_threshold},
    {"min_confidence_threshold", @min_confidence_threshold},
    {"max_osint_structural_adjustment", @max_osint_structural_adjustment},
    {"max_osint_reputational_adjustment", @max_osint_reputational_adjustment},
    {"osint_legal_structural", {@osint_legal_structural_weight, @osint_legal_structural_cap}},
    {"osint_financial_structural", {@osint_financial_structural_weight, @osint_financial_structural_cap}},
    {"osint_relationships_structural", {@osint_relationships_structural_weight, @osint_relationships_structural_cap}},
    {"osint_activity_structural", {@osint_activity_structural_weight, @osint_activity_structural_cap}},
    {"osint_reputation_reputational", {@osint_reputation_reputational_weight, @osint_reputation_reputational_cap}},
    {"osint_legal_reputational", {@osint_legal_reputational_weight, @osint_legal_reputational_cap}},
    {"osint_critical_bonus", {@osint_critical_bonus_per_finding, @osint_critical_bonus_cap}},
    {"severity_multipliers", {@severity_critical, @severity_high, @severity_medium, @severity_low}},
    {"hypothesis_min_length", @hypothesis_min_length},
    {"high_risk_jurisdictions", Enum.sort(@high_risk_jurisdictions)},
    {"reputational_keywords", Enum.sort(@reputational_keywords)}
  ]

  @scoring_hash @scoring_parameters_canonical
               |> :erlang.term_to_binary()
               |> then(&:crypto.hash(:sha256, &1))
               |> Base.hex_encode32(case: :lower, padding: false)

  @doc """
  Returns the current engine version (semantic versioning).
  """
  @spec engine_version() :: String.t()
  def engine_version, do: @engine_version

  @doc """
  Returns the compile-time scoring hash.

  This hash covers all scoring parameters: base scores, weights, thresholds,
  keyword lists, jurisdiction lists, OSINT adjustment parameters, and severity
  multipliers. Any change to scoring logic will produce a different hash.
  """
  @spec scoring_hash() :: String.t()
  def scoring_hash, do: @scoring_hash

  @doc """
  Returns the canonical scoring parameters used to compute the scoring hash.

  Useful for audit inspection to see exactly which parameters are versioned.
  """
  @spec scoring_parameters() :: [{String.t(), term()}]
  def scoring_parameters, do: @scoring_parameters_canonical

  @doc """
  Generates a deterministic capital frame from intake parameters.

  Returns a `%Frame{}` struct with all fields populated.
  If intake data is insufficient, sets `insufficiency: true` with reasons.
  Delegates to `generate/3` with an empty findings list.
  """
  @spec generate(String.t(), map()) :: Frame.t()
  def generate(case_id, intake) when is_map(intake) do
    generate(case_id, intake, [])
  end

  @doc """
  Generates a deterministic capital frame from intake parameters and OSINT findings.

  When `findings` is a non-empty list, OSINT-derived adjustments are applied
  to structural and reputational scores. The frame is marked as `osint_enhanced: true`
  and includes a `findings_hash` for audit trail.

  Findings below `@min_confidence_threshold` (0.3) are filtered out.
  """
  @spec generate(String.t(), map(), list()) :: Frame.t()
  def generate(case_id, intake, findings) when is_map(intake) and is_list(findings) do
    normalized = normalize(intake)
    hash = compute_inputs_hash(normalized)
    now = DateTime.truncate(DateTime.utc_now(), :second)

    {insufficient, reasons} = check_insufficiency(normalized)

    norm_findings = normalize_findings(findings)
    has_findings = norm_findings != []

    base_structural = compute_structural_fragility(normalized)
    base_reputational = compute_reputational_instability(normalized)

    {osint_structural, osint_reputational} =
      if has_findings do
        compute_osint_adjustments(norm_findings)
      else
        {0, 0}
      end

    structural = clamp(base_structural + osint_structural, 0, 100)
    reputational = clamp(base_reputational + osint_reputational, 0, 100)
    recommendation = derive_recommendation(structural, reputational)

    base_red_flags = build_red_flags(normalized)
    base_vectors = build_conflict_vectors(normalized)
    base_scenarios = build_scenarios(normalized)

    {red_flags, vectors, scenarios, summary} =
      if has_findings do
        osint_flags = build_osint_red_flags(norm_findings)
        osint_vectors = build_osint_conflict_vectors(norm_findings)
        osint_scenarios = build_osint_scenarios(normalized, norm_findings)
        osint_summary = build_osint_summary(norm_findings, osint_structural, osint_reputational)

        {base_red_flags ++ osint_flags,
         base_vectors ++ osint_vectors,
         base_scenarios ++ osint_scenarios,
         osint_summary}
      else
        {base_red_flags, base_vectors, base_scenarios, nil}
      end

    f_hash = if has_findings, do: compute_findings_hash(norm_findings), else: nil

    frame = %Frame{
      case_id: case_id,
      generated_at: now,
      engine_version: @engine_version,
      scoring_hash: @scoring_hash,
      inputs_hash: hash,
      structural_fragility_score: structural,
      reputational_instability_score: reputational,
      capital_exposure_summary: build_capital_exposure_summary(normalized, structural, reputational),
      conflict_vector_map: vectors,
      scenarios: scenarios,
      red_flags: red_flags,
      recommendation: recommendation,
      insufficiency: insufficient,
      insufficiency_reasons: reasons,
      osint_enhanced: has_findings,
      findings_hash: f_hash,
      osint_findings_summary: summary
    }

    :telemetry.execute(
      [:prismatic, :dd, :capital, :frame_generated],
      %{
        structural_fragility_score: structural,
        reputational_instability_score: reputational,
        red_flag_count: length(frame.red_flags)
      },
      %{
        case_id: case_id,
        engine_version: @engine_version,
        scoring_hash: @scoring_hash,
        inputs_hash: hash,
        recommendation: recommendation,
        insufficiency: insufficient,
        osint_enhanced: has_findings,
        findings_hash: f_hash
      }
    )

    frame
  end

  @doc """
  Computes the inputs hash for a given intake map.
  Normalizes first, then produces a stable SHA-256 hex digest.
  """
  @spec compute_inputs_hash(map()) :: String.t()
  def compute_inputs_hash(intake) do
    intake
    |> normalize()
    |> stable_encode()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.hex_encode32(case: :lower, padding: false)
  end

  @doc """
  Normalizes intake fields for deterministic processing.
  Trims strings, downcases jurisdiction, sorts stakeholders.
  """
  @spec normalize(map()) :: map()
  def normalize(intake) when is_map(intake) do
    %{
      transaction_type: get_field(intake, :transaction_type, :other),
      capital_size_range: get_field(intake, :capital_size_range, :under_1m),
      jurisdiction: intake |> get_field(:jurisdiction, "") |> to_string() |> String.trim() |> String.downcase(),
      target_entity: intake |> get_field(:target_entity, "") |> to_string() |> String.trim(),
      stakeholders: intake |> get_field(:stakeholders, []) |> normalize_stakeholders(),
      risk_hypothesis: intake |> get_field(:risk_hypothesis, "") |> to_string() |> String.trim(),
      urgency_level: get_field(intake, :urgency_level, :standard),
      confidentiality_level: get_field(intake, :confidentiality_level, :standard)
    }
  end

  # Scoring

  @doc """
  Computes structural fragility score (0..100).
  """
  @spec compute_structural_fragility(map()) :: non_neg_integer()
  def compute_structural_fragility(intake) do
    n = normalize(intake)

    adjustments = [
      if(stakeholders_missing?(n), do: @structural_no_stakeholders, else: 0),
      if(jurisdiction_unclear?(n), do: @structural_jurisdiction_unclear, else: 0),
      urgency_structural_adjustment(n),
      capital_size_structural_adjustment(n),
      if(n.transaction_type == :other, do: @structural_transaction_other, else: 0),
      if(hypothesis_short?(n), do: @structural_hypothesis_short, else: 0)
    ]

    clamp(@structural_base + Enum.sum(adjustments), 0, 100)
  end

  @doc """
  Computes reputational instability score (0..100).
  """
  @spec compute_reputational_instability(map()) :: non_neg_integer()
  def compute_reputational_instability(intake) do
    n = normalize(intake)

    adjustments = [
      if(stakeholders_missing?(n), do: @reputational_no_stakeholders, else: 0),
      reputational_keyword_adjustment(n),
      if(high_risk_jurisdiction?(n), do: @reputational_high_risk_jurisdiction, else: 0),
      if(n.confidentiality_level == :highly_restricted, do: @reputational_highly_restricted, else: 0),
      if(n.transaction_type in [:divestiture, :other], do: @reputational_divestiture_other, else: 0)
    ]

    clamp(@reputational_base + Enum.sum(adjustments), 0, 100)
  end

  # OSINT Enhancement Functions

  @doc """
  Normalizes OSINT findings for deterministic processing.

  Filters out findings below confidence threshold, sorts by category then title
  for stable ordering. Each finding is expected to be a map with at least
  `:title`, `:category`, `:confidence`, and optionally `:risk_level`, `:snippet`.
  """
  @spec normalize_findings(list() | any()) :: list()
  def normalize_findings(findings) when not is_list(findings), do: []

  def normalize_findings(findings) when is_list(findings) do
    findings
    |> Enum.filter(fn f ->
      conf = get_finding_field(f, :confidence, 0.0)
      is_number(conf) and conf >= @min_confidence_threshold
    end)
    |> Enum.sort_by(fn f ->
      {to_string(get_finding_field(f, :category, "")),
       to_string(get_finding_field(f, :title, ""))}
    end)
  end

  @doc """
  Computes a stable SHA-256 hex digest of normalized findings.
  Used as audit trail for OSINT-enhanced frames.
  """
  @spec compute_findings_hash(list()) :: String.t()
  def compute_findings_hash(findings) when is_list(findings) do
    findings
    |> normalize_findings()
    |> Enum.map_join("|", fn f ->
      cat = to_string(get_finding_field(f, :category, ""))
      title = to_string(get_finding_field(f, :title, ""))
      conf = to_string(get_finding_field(f, :confidence, 0.0))
      risk = to_string(get_finding_field(f, :risk_level, ""))
      "#{cat}:#{title}:#{conf}:#{risk}"
    end)
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.hex_encode32(case: :lower, padding: false)
  end

  @doc """
  Computes deterministic OSINT score adjustments from findings.

  Returns `{structural_adjustment, reputational_adjustment}` tuple.
  Both values are non-negative integers, capped at module-level maximums.
  """
  @spec compute_osint_adjustments(list()) :: {non_neg_integer(), non_neg_integer()}
  def compute_osint_adjustments(findings) when is_list(findings) do
    norm = normalize_findings(findings)
    structural = compute_osint_structural(norm)
    reputational = compute_osint_reputational(norm)
    {structural, reputational}
  end

  defp compute_osint_structural(findings) do
    legal = findings |> filter_by_category(:legal) |> score_findings(@osint_legal_structural_weight, @osint_legal_structural_cap)
    financial = findings |> filter_by_category(:financial) |> score_findings(@osint_financial_structural_weight, @osint_financial_structural_cap)
    relationships = findings |> filter_by_category(:relationships) |> score_findings(@osint_relationships_structural_weight, @osint_relationships_structural_cap)
    activity = findings |> filter_by_category(:activity) |> score_findings(@osint_activity_structural_weight, @osint_activity_structural_cap)

    min(legal + financial + relationships + activity, @max_osint_structural_adjustment)
  end

  defp compute_osint_reputational(findings) do
    reputation = findings |> filter_by_category(:reputation) |> score_findings(@osint_reputation_reputational_weight, @osint_reputation_reputational_cap)
    legal = findings |> filter_by_category(:legal) |> score_findings(@osint_legal_reputational_weight, @osint_legal_reputational_cap)

    critical_bonus =
      findings
      |> Enum.filter(fn f -> get_finding_field(f, :risk_level, :low) == :critical end)
      |> length()
      |> then(&min(&1 * @osint_critical_bonus_per_finding, @osint_critical_bonus_cap))

    min(reputation + legal + critical_bonus, @max_osint_reputational_adjustment)
  end

  defp filter_by_category(findings, category) do
    Enum.filter(findings, fn f ->
      get_finding_field(f, :category, nil) == category
    end)
  end

  defp score_findings(findings, per_finding_weight, cap) do
    findings
    |> Enum.map(fn f ->
      conf = get_finding_field(f, :confidence, 0.5)
      sev = severity_multiplier(get_finding_field(f, :risk_level, :low))
      round(per_finding_weight * conf * sev)
    end)
    |> Enum.sum()
    |> min(cap)
  end

  defp severity_multiplier(:critical), do: @severity_critical
  defp severity_multiplier(:high), do: @severity_high
  defp severity_multiplier(:medium), do: @severity_medium
  defp severity_multiplier(:low), do: @severity_low
  defp severity_multiplier(_), do: @severity_low

  defp build_osint_red_flags(findings) do
    findings
    |> Enum.filter(fn f ->
      risk = get_finding_field(f, :risk_level, :low)
      risk in [:high, :critical]
    end)
    |> Enum.map(fn f ->
      title = to_string(get_finding_field(f, :title, "Unknown OSINT Finding"))
      category = to_string(get_finding_field(f, :category, "unknown"))
      risk = get_finding_field(f, :risk_level, :high)
      conf = get_finding_field(f, :confidence, 0.0)
      snippet = to_string(get_finding_field(f, :snippet, ""))

      evidence =
        ["OSINT finding: #{title}", "category: #{category}", "confidence: #{conf}"] ++
          if(snippet != "", do: ["snippet: #{snippet}"], else: [])

      %{
        name: "OSINT: #{title}",
        severity: risk,
        evidence_refs: evidence
      }
    end)
  end

  defp build_osint_conflict_vectors(findings) do
    categories_present =
      findings
      |> Enum.map(&get_finding_field(&1, :category, nil))
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()

    vectors = []

    vectors =
      if :legal in categories_present do
        [
          %{
            source: "osint_legal",
            target: "regulatory_compliance",
            type: "osint_risk_signal",
            severity: max_severity_for_category(findings, :legal)
          }
          | vectors
        ]
      else
        vectors
      end

    vectors =
      if :financial in categories_present do
        [
          %{
            source: "osint_financial",
            target: "valuation_integrity",
            type: "osint_risk_signal",
            severity: max_severity_for_category(findings, :financial)
          }
          | vectors
        ]
      else
        vectors
      end

    vectors =
      if :reputation in categories_present do
        [
          %{
            source: "osint_reputation",
            target: "brand_stability",
            type: "osint_risk_signal",
            severity: max_severity_for_category(findings, :reputation)
          }
          | vectors
        ]
      else
        vectors
      end

    Enum.reverse(vectors)
  end

  defp max_severity_for_category(findings, category) do
    findings
    |> filter_by_category(category)
    |> Enum.map(&get_finding_field(&1, :risk_level, :low))
    |> Enum.max_by(&severity_rank/1, fn -> :low end)
  end

  defp severity_rank(:critical), do: 4
  defp severity_rank(:high), do: 3
  defp severity_rank(:medium), do: 2
  defp severity_rank(:low), do: 1
  defp severity_rank(_), do: 0

  defp build_osint_scenarios(normalized, findings) do
    target = if normalized.target_entity == "", do: "target entity", else: normalized.target_entity
    finding_count = length(findings)

    high_critical_count =
      Enum.count(findings, fn f ->
        get_finding_field(f, :risk_level, :low) in [:high, :critical]
      end)

    [
      %{
        type: :osint_assessment,
        title: "OSINT Intelligence Assessment",
        probability_hint: "Based on #{finding_count} verified OSINT findings",
        bullets: [
          "#{finding_count} OSINT findings analyzed for #{target}.",
          "#{high_critical_count} high/critical severity findings identified.",
          "OSINT intelligence integrated into structural and reputational scoring.",
          "Evidence-based risk adjustments applied to executive frame."
        ]
      }
    ]
  end

  defp build_osint_summary(findings, structural_adj, reputational_adj) do
    by_category =
      findings
      |> Enum.group_by(&get_finding_field(&1, :category, :unknown))
      |> Enum.map(fn {cat, items} -> {cat, length(items)} end)
      |> Enum.into(%{})

    by_risk =
      findings
      |> Enum.group_by(&get_finding_field(&1, :risk_level, :low))
      |> Enum.map(fn {risk, items} -> {risk, length(items)} end)
      |> Enum.into(%{})

    %{
      total_findings: length(findings),
      by_category: by_category,
      by_risk_level: by_risk,
      structural_adjustment: structural_adj,
      reputational_adjustment: reputational_adj,
      avg_confidence:
        if findings == [] do
          0.0
        else
          findings
          |> Enum.map(&get_finding_field(&1, :confidence, 0.0))
          |> Enum.sum()
          |> Kernel./(length(findings))
          |> Float.round(3)
        end
    }
  end

  defp get_finding_field(finding, key, default) when is_map(finding) do
    Map.get(finding, key) || Map.get(finding, to_string(key)) || default
  end

  defp get_finding_field(_finding, _key, default), do: default

  # Private

  defp derive_recommendation(structural, reputational) do
    avg = div(structural + reputational, 2)

    cond do
      avg <= @recommendation_proceed_threshold -> :proceed
      avg <= @recommendation_conditional_threshold -> :proceed_with_conditions
      true -> :halt
    end
  end

  defp check_insufficiency(normalized) do
    reasons = []

    reasons =
      if normalized.target_entity == "",
        do: ["Target entity not specified" | reasons],
        else: reasons

    reasons =
      if normalized.risk_hypothesis == "",
        do: ["Risk hypothesis not provided" | reasons],
        else: reasons

    reasons =
      if normalized.jurisdiction == "",
        do: ["Jurisdiction not specified" | reasons],
        else: reasons

    {reasons != [], Enum.reverse(reasons)}
  end

  defp build_capital_exposure_summary(n, structural, reputational) do
    target = if n.target_entity == "", do: "unspecified target", else: n.target_entity
    size = format_capital_size(n.capital_size_range)
    jurisdiction = if n.jurisdiction == "", do: "unspecified jurisdiction", else: n.jurisdiction
    tx_type = to_string(n.transaction_type)

    "#{String.capitalize(tx_type)} targeting #{target} in #{jurisdiction} " <>
      "at #{size} capital range. " <>
      "Structural fragility: #{structural}/100. " <>
      "Reputational instability: #{reputational}/100."
  end

  defp build_conflict_vectors(n) do
    vectors = []

    vectors =
      if stakeholders_missing?(n) do
        [
          %{
            source: "intake",
            target: "stakeholder_identification",
            type: "data_gap",
            severity: :high
          }
          | vectors
        ]
      else
        vectors
      end

    vectors =
      if jurisdiction_unclear?(n) do
        [
          %{
            source: "jurisdiction",
            target: "regulatory_framework",
            type: "ambiguity",
            severity: :medium
          }
          | vectors
        ]
      else
        vectors
      end

    vectors =
      if n.urgency_level in [:urgent, :critical] do
        [
          %{
            source: "timeline",
            target: "thoroughness",
            type: "resource_constraint",
            severity: if(n.urgency_level == :critical, do: :high, else: :medium)
          }
          | vectors
        ]
      else
        vectors
      end

    vectors =
      if n.confidentiality_level == :highly_restricted do
        [
          %{
            source: "confidentiality",
            target: "information_access",
            type: "access_constraint",
            severity: :medium
          }
          | vectors
        ]
      else
        vectors
      end

    Enum.reverse(vectors)
  end

  defp build_scenarios(n) do
    target = if n.target_entity == "", do: "target entity", else: n.target_entity
    jurisdiction = if n.jurisdiction == "", do: "specified jurisdiction", else: n.jurisdiction
    tx_type = to_string(n.transaction_type)
    size = format_capital_size(n.capital_size_range)

    [
      %{
        type: :conservative,
        title: "Conservative Projection",
        probability_hint: "Base case with standard risk assumptions",
        bullets: [
          "#{String.capitalize(tx_type)} of #{target} proceeds on standard terms at #{size} range.",
          "Due diligence reveals manageable risks within #{jurisdiction} regulatory framework.",
          "Integration timeline and costs align with initial estimates.",
          "No material adverse findings emerge from stakeholder review."
        ]
      },
      %{
        type: :realistic,
        title: "Realistic Projection",
        probability_hint: "Most probable outcome given current data",
        bullets: [
          "#{String.capitalize(tx_type)} proceeds with minor adjustments to terms.",
          "Regulatory review in #{jurisdiction} identifies addressable compliance gaps.",
          "Stakeholder dynamics require structured management transition.",
          "Timeline extends moderately to accommodate additional diligence."
        ]
      },
      %{
        type: :stress,
        title: "Stress Projection",
        probability_hint: "Adverse conditions scenario",
        bullets: [
          "Material undisclosed liabilities emerge during deep-dive analysis.",
          "Regulatory complications in #{jurisdiction} delay or block completion.",
          "Key stakeholder departures or disputes threaten deal rationale.",
          "Market deterioration impacts #{size} valuation range assumptions."
        ]
      }
    ]
  end

  defp build_red_flags(n) do
    flags = []

    flags =
      if stakeholders_missing?(n) do
        [
          %{
            name: "Unidentified Stakeholders",
            severity: :high,
            evidence_refs: ["intake.stakeholders is empty"]
          }
          | flags
        ]
      else
        flags
      end

    flags =
      if jurisdiction_unclear?(n) do
        [
          %{
            name: "Unclear Jurisdiction",
            severity: :medium,
            evidence_refs: ["intake.jurisdiction: '#{n.jurisdiction}'"]
          }
          | flags
        ]
      else
        flags
      end

    flags =
      if high_risk_jurisdiction?(n) do
        [
          %{
            name: "High-Risk Jurisdiction",
            severity: :high,
            evidence_refs: ["intake.jurisdiction: '#{n.jurisdiction}' matches high-risk list"]
          }
          | flags
        ]
      else
        flags
      end

    flags =
      if n.urgency_level in [:urgent, :critical] do
        [
          %{
            name: "Compressed Timeline",
            severity: if(n.urgency_level == :critical, do: :critical, else: :medium),
            evidence_refs: ["intake.urgency_level: #{n.urgency_level}"]
          }
          | flags
        ]
      else
        flags
      end

    flags =
      if hypothesis_short?(n) do
        [
          %{
            name: "Insufficient Risk Hypothesis",
            severity: :high,
            evidence_refs: ["intake.risk_hypothesis length: #{String.length(n.risk_hypothesis)} < 80"]
          }
          | flags
        ]
      else
        flags
      end

    flags =
      if reputational_keywords_present?(n) do
        found = find_reputational_keywords(n)

        [
          %{
            name: "Reputational Risk Indicators",
            severity: :high,
            evidence_refs: Enum.map(found, &"keyword '#{&1}' in risk_hypothesis")
          }
          | flags
        ]
      else
        flags
      end

    Enum.reverse(flags)
  end

  # Heuristic helpers

  defp stakeholders_missing?(n), do: n.stakeholders == []

  defp jurisdiction_unclear?(n) do
    n.jurisdiction in ["", "unknown", "n/a", "tbd"]
  end

  defp high_risk_jurisdiction?(n) do
    n.jurisdiction in @high_risk_jurisdictions
  end

  defp hypothesis_short?(n), do: String.length(n.risk_hypothesis) < @hypothesis_min_length

  defp urgency_structural_adjustment(n) do
    case n.urgency_level do
      :critical -> @structural_urgency_critical
      :urgent -> @structural_urgency_urgent
      _ -> 0
    end
  end

  defp capital_size_structural_adjustment(n) do
    case n.capital_size_range do
      :over_100m -> @structural_capital_over_100m
      :range_50m_100m -> @structural_capital_50m_100m
      _ -> 0
    end
  end

  defp reputational_keyword_adjustment(n) do
    count = length(find_reputational_keywords(n))
    min(count * @reputational_keyword_per_match, @reputational_keyword_cap)
  end

  defp reputational_keywords_present?(n), do: find_reputational_keywords(n) != []

  defp find_reputational_keywords(n) do
    hypothesis_lower = String.downcase(n.risk_hypothesis)
    Enum.filter(@reputational_keywords, &String.contains?(hypothesis_lower, &1))
  end

  defp normalize_stakeholders(stakeholders) when is_list(stakeholders) do
    stakeholders
    |> Enum.map(&String.trim(to_string(&1)))
    |> Enum.reject(&(&1 == ""))
    |> Enum.sort()
  end

  defp normalize_stakeholders(_), do: []

  defp get_field(map, key, default) when is_map(map) do
    Map.get(map, key) || Map.get(map, to_string(key)) || default
  end

  defp stable_encode(map) when is_map(map) do
    map
    |> Enum.sort_by(fn {k, _v} -> to_string(k) end)
    |> Enum.map_join("|", fn {k, v} -> "#{k}=#{stable_value(v)}" end)
  end

  defp stable_value(v) when is_list(v), do: Enum.join(Enum.sort(Enum.map(v, &to_string/1)), ",")
  defp stable_value(v) when is_atom(v), do: Atom.to_string(v)
  defp stable_value(v), do: to_string(v)

  defp format_capital_size(:under_1m), do: "under 1M"
  defp format_capital_size(:range_1m_10m), do: "1M-10M"
  defp format_capital_size(:range_10m_50m), do: "10M-50M"
  defp format_capital_size(:range_50m_100m), do: "50M-100M"
  defp format_capital_size(:over_100m), do: "100M+"
  defp format_capital_size(other), do: to_string(other)

  defp clamp(value, min_val, max_val) do
    value |> max(min_val) |> min(max_val)
  end
end
