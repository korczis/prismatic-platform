defmodule PrismaticWeb.DD.CapitalFrameEngine do
  @moduledoc """
  Deterministic executive frame generator for capital due diligence.

  This engine produces consistent, repeatable executive frames based on
  structured intake data and findings. No randomness, no AI generation -
  purely algorithmic risk assessment.
  """

  alias PrismaticWeb.DD.Capital.CapitalCase
  alias PrismaticWeb.DD.Capital.CapitalFrame
  alias PrismaticWeb.DD.Capital.CapitalIntake

  require Logger

  @doc """
  Generates deterministic executive frame from capital case.

  The frame generation follows strict heuristic rules:
  - Risk score starts at 50 baseline
  - Heuristics add/subtract points based on intake data
  - Scenarios generated from templates with intake variables
  - Red flags triggered by specific risk conditions

  Returns the same frame for identical inputs (deterministic).
  """
  @spec generate(CapitalCase.t()) :: {:ok, CapitalFrame.t()} | {:error, String.t()}
  def generate(%CapitalCase{intake: intake} = case) do
    inputs_hash = compute_inputs_hash(intake)

    # Compute risk scores using deterministic heuristics
    {structural_score, structural_reasons} = compute_structural_fragility(intake)
    {reputational_score, reputational_reasons} = compute_reputational_instability(intake)

    # Generate conflict vectors and red flags
    conflict_vectors = generate_conflict_vectors(intake)
    red_flags = generate_red_flags(intake, structural_score, reputational_score)

    # Generate scenarios based on risk profiles
    scenarios = generate_scenarios(intake, structural_score, reputational_score)

    # Determine recommendation based on overall risk
    recommendation = determine_recommendation(structural_score, reputational_score, red_flags)

    # Check for insufficient data
    {insufficiency, insufficiency_reasons} = check_insufficiency(intake, structural_reasons ++ reputational_reasons)

    frame = %CapitalFrame{
      case_id: case.id,
      generated_at: DateTime.utc_now(),
      inputs_hash: inputs_hash,
      structural_fragility_score: clamp_score(structural_score),
      reputational_instability_score: clamp_score(reputational_score),
      conflict_vector_map: conflict_vectors,
      scenarios: scenarios,
      red_flags: red_flags,
      recommendation: recommendation,
      insufficiency: insufficiency,
      insufficiency_reasons: insufficiency_reasons
    }

    {:ok, frame}
  rescue
    error ->
      Logger.error("Frame generation failed: #{inspect(error)}")
      {:error, "Frame generation failed: #{Exception.message(error)}"}
  end

  # Private implementation functions

  defp compute_inputs_hash(%CapitalIntake{} = intake) do
    # Create deterministic hash of all relevant intake fields
    normalized_intake = %{
      deal_type: intake.deal_type,
      deal_size_range: intake.deal_size_range,
      jurisdiction: String.downcase(String.trim(intake.jurisdiction)),
      target_entity: String.downcase(String.trim(intake.target_entity)),
      key_people: intake.key_people |> Enum.map(&String.downcase(String.trim(&1))) |> Enum.sort(),
      risk_hypothesis: String.trim(intake.risk_hypothesis),
      urgency_level: intake.urgency_level
    }

    :sha256
    |> :crypto.hash(:erlang.term_to_binary(normalized_intake))
    |> Base.encode16(case: :lower)
  end

  defp compute_structural_fragility(%CapitalIntake{} = intake) do
    base_score = 50
    reasons = []

    {score, reasons} =
      case intake.key_people do
        [] -> {base_score + 15, ["No key people identified" | reasons]}
        people when length(people) == 1 -> {base_score + 10, ["Single key person dependency" | reasons]}
        _ -> {base_score, reasons}
      end

    {score, reasons} =
      case String.length(intake.jurisdiction) do
        len when len < 3 -> {score + 12, ["Unclear jurisdiction" | reasons]}
        _ -> {score, reasons}
      end

    {score, reasons} =
      case intake.deal_size_range do
        :over_50m -> {score + 8, ["High complexity due to deal size" | reasons]}
        _ -> {score, reasons}
      end

    {score, reasons} =
      case intake.urgency_level do
        :critical -> {score + 12, ["Critical urgency indicates structural pressure" | reasons]}
        :high -> {score + 6, ["High urgency suggests time constraints" | reasons]}
        _ -> {score, reasons}
      end

    {score, reasons} =
      case String.length(intake.risk_hypothesis) do
        len when len < 120 -> {score + 8, ["Insufficient risk analysis depth" | reasons]}
        _ -> {score, reasons}
      end

    {score, Enum.reverse(reasons)}
  end

  defp compute_reputational_instability(%CapitalIntake{} = intake) do
    base_score = 45
    reasons = []

    {score, reasons} =
      case intake.deal_type do
        :other -> {base_score + 10, ["Undefined transaction type increases reputational risk" | reasons]}
        _ -> {base_score, reasons}
      end

    {score, reasons} =
      if String.contains?(String.downcase(intake.risk_hypothesis), ["reputation", "public", "media", "scandal"]) do
        {score + 15, ["Explicit reputational concerns mentioned" | reasons]}
      else
        {score, reasons}
      end

    {score, reasons} =
      case intake.jurisdiction do
        jurisdiction when jurisdiction in ["", "unknown", "unclear", "tbd"] ->
          {score + 12, ["Unclear jurisdiction creates compliance risk" | reasons]}

        jurisdiction ->
          # Add heuristic for high-risk jurisdictions (simplified)
          if String.contains?(String.downcase(jurisdiction), ["offshore", "tax haven"]) do
            {score + 18, ["High-risk jurisdiction identified" | reasons]}
          else
            {score, reasons}
          end
      end

    {score, Enum.reverse(reasons)}
  end

  defp generate_conflict_vectors(%CapitalIntake{} = intake) do
    vectors = %{}

    # Stakeholder conflict potential
    vectors =
      case length(intake.key_people) do
        0 -> Map.put(vectors, :stakeholder_opacity, "high")
        1 -> Map.put(vectors, :single_point_failure, "medium")
        n when n > 5 -> Map.put(vectors, :stakeholder_complexity, "high")
        _ -> vectors
      end

    # Jurisdictional complexity
    vectors =
      if String.contains?(String.downcase(intake.jurisdiction), ["cross-border", "multi", "international"]) do
        Map.put(vectors, :jurisdictional_complexity, "high")
      else
        vectors
      end

    # Deal structure complexity
    vectors =
      case {intake.deal_type, intake.deal_size_range} do
        {:acquisition, :over_50m} -> Map.put(vectors, :integration_complexity, "high")
        {:partnership, _} -> Map.put(vectors, :control_ambiguity, "medium")
        _ -> vectors
      end

    vectors
  end

  defp generate_red_flags(%CapitalIntake{} = intake, structural_score, reputational_score) do
    flags = []

    # High-severity flags
    flags =
      if structural_score > 75 do
        [%{name: "Critical Structural Risk", severity: 5, evidence_refs: ["intake:structural_analysis"]} | flags]
      else
        flags
      end

    flags =
      if reputational_score > 75 do
        [%{name: "Critical Reputational Risk", severity: 5, evidence_refs: ["intake:reputational_analysis"]} | flags]
      else
        flags
      end

    # Medium-severity flags
    flags =
      if intake.urgency_level == :critical do
        [%{name: "Compressed Due Diligence Timeline", severity: 4, evidence_refs: ["intake:urgency_level"]} | flags]
      else
        flags
      end

    flags =
      case intake.key_people do
        [] -> [%{name: "Key Personnel Not Identified", severity: 4, evidence_refs: ["intake:key_people"]} | flags]
        _ -> flags
      end

    # Low-severity flags
    flags =
      if String.length(intake.risk_hypothesis) < 120 do
        [%{name: "Insufficient Risk Hypothesis Detail", severity: 2, evidence_refs: ["intake:risk_hypothesis"]} | flags]
      else
        flags
      end

    Enum.reverse(flags)
  end

  defp generate_scenarios(%CapitalIntake{} = intake, structural_score, reputational_score) do
    deal_type_label =
      case intake.deal_type do
        :acquisition -> "acquisition"
        :investment -> "investment"
        :partnership -> "partnership"
        :other -> "transaction"
      end

    deal_size_label =
      case intake.deal_size_range do
        :under_1m -> "sub-€1M"
        :range_1_10m -> "€1-10M"
        :range_10_50m -> "€10-50M"
        :over_50m -> "€50M+"
      end

    jurisdiction = intake.jurisdiction

    [
      # Conservative scenario
      %{
        type: :conservative,
        title: "Base Case: Standard #{deal_type_label} Process",
        bullets: [
          "#{String.capitalize(deal_type_label)} proceeds with extended due diligence period",
          "Standard #{deal_size_label} transaction timeline with additional risk mitigation",
          "#{jurisdiction} regulatory compliance fully verified before closing",
          "All stakeholder concerns addressed through structured process"
        ],
        probability_hint: "60-70% likelihood given current risk profile"
      },

      # Realistic scenario
      %{
        type: :realistic,
        title: "Expected Case: Managed Risk Execution",
        bullets:
          Enum.filter(
            [
              "#{String.capitalize(deal_type_label)} executed with identified risk factors managed",
              "#{deal_size_label} valuation adjusted for structural and reputational considerations",
              "#{jurisdiction} compliance requirements met with specialized legal support",
              "Key personnel retention and integration planning prioritized",
              if(structural_score > 60, do: "Structural weaknesses addressed through deal terms"),
              if(reputational_score > 60, do: "Reputational risk managed through communication strategy")
            ],
            &(&1 != nil)
          ),
        probability_hint: "40-50% likelihood based on current assessment"
      },

      # Stress scenario
      %{
        type: :stress,
        title: "Downside Case: Material Risk Realization",
        bullets: [
          "#{String.capitalize(deal_type_label)} faces significant execution challenges",
          "#{deal_size_label} transaction value impacted by undisclosed liabilities",
          "#{jurisdiction} regulatory complications create material delays",
          "Stakeholder conflicts emerge during integration phase",
          if(structural_score > 70,
            do: "Structural dependencies cause operational disruption",
            else: "Structural challenges require significant management attention"
          ),
          if(reputational_score > 70,
            do: "Reputational issues create public relations crisis",
            else: "Reputational concerns affect stakeholder confidence"
          )
        ],
        probability_hint: "15-25% likelihood without additional risk mitigation"
      }
    ]
  end

  defp determine_recommendation(structural_score, reputational_score, red_flags) do
    max_score = max(structural_score, reputational_score)
    critical_flags = Enum.count(red_flags, &(&1.severity >= 4))

    cond do
      max_score > 80 or critical_flags >= 2 -> :halt
      max_score > 65 or critical_flags >= 1 -> :proceed_with_conditions
      true -> :proceed
    end
  end

  defp check_insufficiency(%CapitalIntake{} = intake, existing_reasons) do
    insufficient_reasons = []

    insufficient_reasons =
      case intake.key_people do
        [] -> ["No key stakeholders identified for comprehensive assessment" | insufficient_reasons]
        _ -> insufficient_reasons
      end

    insufficient_reasons =
      if String.length(intake.risk_hypothesis) < 100 do
        ["Risk hypothesis lacks sufficient detail for thorough analysis" | insufficient_reasons]
      else
        insufficient_reasons
      end

    insufficient_reasons =
      if String.trim(intake.jurisdiction) in ["", "TBD", "Unknown"] do
        ["Jurisdiction not specified - regulatory risk assessment incomplete" | insufficient_reasons]
      else
        insufficient_reasons
      end

    all_reasons = existing_reasons ++ Enum.reverse(insufficient_reasons)
    insufficiency = length(insufficient_reasons) > 0

    {insufficiency, all_reasons}
  end

  defp clamp_score(score) when score < 0, do: 0
  defp clamp_score(score) when score > 100, do: 100
  defp clamp_score(score), do: score
end
