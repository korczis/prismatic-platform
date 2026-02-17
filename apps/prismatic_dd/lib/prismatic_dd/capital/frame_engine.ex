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
  """

  alias PrismaticDd.Capital.Frame

  @high_risk_jurisdictions ~w(unknown n/a tbd offshore cayman bermuda bvi panama)

  @reputational_keywords ~w(fraud scandal lawsuit criminal indictment embezzlement corruption)

  @doc """
  Generates a deterministic capital frame from intake parameters.

  Returns a `%Frame{}` struct with all fields populated.
  If intake data is insufficient, sets `insufficiency: true` with reasons.
  """
  @spec generate(String.t(), map()) :: Frame.t()
  def generate(case_id, intake) when is_map(intake) do
    normalized = normalize(intake)
    hash = compute_inputs_hash(normalized)
    now = DateTime.truncate(DateTime.utc_now(), :second)

    {insufficient, reasons} = check_insufficiency(normalized)

    structural = compute_structural_fragility(normalized)
    reputational = compute_reputational_instability(normalized)
    recommendation = derive_recommendation(structural, reputational)

    frame = %Frame{
      case_id: case_id,
      generated_at: now,
      inputs_hash: hash,
      structural_fragility_score: structural,
      reputational_instability_score: reputational,
      capital_exposure_summary: build_capital_exposure_summary(normalized, structural, reputational),
      conflict_vector_map: build_conflict_vectors(normalized),
      scenarios: build_scenarios(normalized),
      red_flags: build_red_flags(normalized),
      recommendation: recommendation,
      insufficiency: insufficient,
      insufficiency_reasons: reasons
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
        inputs_hash: hash,
        recommendation: recommendation,
        insufficiency: insufficient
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
    base = 30

    adjustments = [
      if(stakeholders_missing?(n), do: 15, else: 0),
      if(jurisdiction_unclear?(n), do: 12, else: 0),
      urgency_structural_adjustment(n),
      capital_size_structural_adjustment(n),
      if(n.transaction_type == :other, do: 8, else: 0),
      if(hypothesis_short?(n), do: 10, else: 0)
    ]

    clamp(base + Enum.sum(adjustments), 0, 100)
  end

  @doc """
  Computes reputational instability score (0..100).
  """
  @spec compute_reputational_instability(map()) :: non_neg_integer()
  def compute_reputational_instability(intake) do
    n = normalize(intake)
    base = 20

    adjustments = [
      if(stakeholders_missing?(n), do: 20, else: 0),
      reputational_keyword_adjustment(n),
      if(high_risk_jurisdiction?(n), do: 15, else: 0),
      if(n.confidentiality_level == :highly_restricted, do: 10, else: 0),
      if(n.transaction_type in [:divestiture, :other], do: 5, else: 0)
    ]

    clamp(base + Enum.sum(adjustments), 0, 100)
  end

  # Private

  defp derive_recommendation(structural, reputational) do
    avg = div(structural + reputational, 2)

    cond do
      avg <= 40 -> :proceed
      avg <= 65 -> :proceed_with_conditions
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

  defp hypothesis_short?(n), do: String.length(n.risk_hypothesis) < 80

  defp urgency_structural_adjustment(n) do
    case n.urgency_level do
      :critical -> 15
      :urgent -> 10
      _ -> 0
    end
  end

  defp capital_size_structural_adjustment(n) do
    case n.capital_size_range do
      :over_100m -> 10
      :range_50m_100m -> 5
      _ -> 0
    end
  end

  defp reputational_keyword_adjustment(n) do
    count = length(find_reputational_keywords(n))
    min(count * 15, 30)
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
