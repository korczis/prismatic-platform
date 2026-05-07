defmodule Prismatic.Contestability.Validator do
  @moduledoc """
  Pure-function validator for decision artifacts.

  Detects structural failures that make decisions harder to contest:
  - Missing dissent (no counter-position recorded)
  - Missing evidence lineage (ungrounded claims)
  - Missing accountability (nobody responsible)
  - Zero or absent uncertainty (false precision)
  - Overconfident outputs (high confidence without justification)
  - Absence of alternative hypotheses (collapsed reasoning)
  - Collapsed reasoning into single path (no alternatives considered)

  Returns a list of structured violations. Empty list = valid.
  There is no silent pass — every check runs, every failure is reported.

  ## WMD Failure Modes Detected

  Each validation maps to one or more of the 8 WMD failure modes:

  | Check | Failure Mode |
  |-------|-------------|
  | Missing dissent | Appeal Impossibility |
  | Missing evidence | Opaque Score Authority |
  | Missing accountability | Responsibility Dilution |
  | Zero uncertainty | False Neutrality |
  | Overconfidence | Proxy Target Corruption |
  | No alternatives | Feedback Loop Poisoning |
  | Single path | Audit Without Contestability |

  ## Examples

      iex> alias Prismatic.Contestability.{DecisionArtifact, Validator}
      iex> {:ok, artifact} = DecisionArtifact.new(%{
      ...>   claim: "Test", confidence: 0.99, uncertainty: "",
      ...>   evidence_lineage: [], dissent: [],
      ...>   alternative_hypotheses: [],
      ...>   accountability: %{producer: "", version: ""},
      ...>   decision_context: %{}
      ...> })
      iex> violations = Validator.validate(artifact)
      iex> not Enum.empty?(violations)
      true

  """

  alias Prismatic.Contestability.DecisionArtifact

  @type violation :: %{
          check: String.t(),
          failure_mode: atom(),
          message: String.t(),
          severity: :critical | :warning
        }

  @doc """
  Validates a decision artifact against all contestability checks.

  Returns a list of violations. Empty list means the artifact passes
  all contestability checks.

  Every check runs unconditionally. There is no short-circuit, no silent pass.

  ## Examples

      iex> alias Prismatic.Contestability.{DecisionArtifact, Validator}
      iex> {:ok, good} = DecisionArtifact.new(%{
      ...>   claim: "Entity is low-risk",
      ...>   confidence: 0.7,
      ...>   uncertainty: "3 of 5 sources checked",
      ...>   evidence_lineage: [%{source: "ares", ref: "ICO:123", retrieved_at: ~U[2026-01-01 00:00:00Z]}],
      ...>   dissent: [%{position: "Could be medium-risk", source: "manual_review"}],
      ...>   alternative_hypotheses: ["Medium-risk with monitoring"],
      ...>   accountability: %{producer: "risk-engine", version: "2.0.0"},
      ...>   decision_context: %{case_id: "c-1"}
      ...> })
      iex> Validator.validate(good)
      []

  """
  @spec validate(DecisionArtifact.t()) :: [violation()]
  def validate(%DecisionArtifact{} = artifact) do
    [
      &check_dissent/1,
      &check_evidence_lineage/1,
      &check_accountability/1,
      &check_uncertainty/1,
      &check_overconfidence/1,
      &check_alternative_hypotheses/1,
      &check_collapsed_reasoning/1
    ]
    |> Enum.flat_map(fn check -> check.(artifact) end)
  end

  @doc """
  Returns true if the artifact has zero violations.

  ## Examples

      iex> alias Prismatic.Contestability.{DecisionArtifact, Validator}
      iex> {:ok, artifact} = DecisionArtifact.new(%{
      ...>   claim: "Test", confidence: 0.6,
      ...>   uncertainty: "Limited data",
      ...>   evidence_lineage: [%{source: "s", ref: "r", retrieved_at: ~U[2026-01-01 00:00:00Z]}],
      ...>   dissent: [%{position: "Disagree", source: "reviewer"}],
      ...>   alternative_hypotheses: ["Alt"],
      ...>   accountability: %{producer: "agent-x", version: "1.0"},
      ...>   decision_context: %{case: "c1"}
      ...> })
      iex> Validator.valid?(artifact)
      true

  """
  @spec valid?(DecisionArtifact.t()) :: boolean()
  def valid?(%DecisionArtifact{} = artifact) do
    validate(artifact) == []
  end

  # --- Individual checks ---

  @spec check_dissent(DecisionArtifact.t()) :: [violation()]
  defp check_dissent(%DecisionArtifact{dissent: dissent}) do
    cond do
      not is_list(dissent) ->
        [
          violation(
            :critical,
            "missing_dissent",
            :appeal_impossibility,
            "Dissent field is not a list"
          )
        ]

      dissent == [] ->
        [
          violation(
            :critical,
            "empty_dissent",
            :appeal_impossibility,
            "No dissenting positions recorded. Every decision must have at least one counter-position."
          )
        ]

      Enum.any?(dissent, fn entry ->
        not is_map(entry) or blank?(Map.get(entry, :position))
      end) ->
        [
          violation(
            :warning,
            "hollow_dissent",
            :appeal_impossibility,
            "Dissent entry exists but has empty position. This is performative dissent."
          )
        ]

      true ->
        []
    end
  end

  @spec check_evidence_lineage(DecisionArtifact.t()) :: [violation()]
  defp check_evidence_lineage(%DecisionArtifact{evidence_lineage: lineage}) do
    cond do
      not is_list(lineage) ->
        [
          violation(
            :critical,
            "missing_evidence_lineage",
            :opaque_score_authority,
            "Evidence lineage is not a list"
          )
        ]

      lineage == [] ->
        [
          violation(
            :critical,
            "empty_evidence_lineage",
            :opaque_score_authority,
            "No evidence lineage. Decision has no traceable basis."
          )
        ]

      Enum.any?(lineage, fn entry ->
        not is_map(entry) or blank?(Map.get(entry, :source)) or blank?(Map.get(entry, :ref))
      end) ->
        [
          violation(
            :warning,
            "incomplete_evidence_ref",
            :opaque_score_authority,
            "Evidence reference missing source or ref. Traceability is broken."
          )
        ]

      true ->
        []
    end
  end

  @spec check_accountability(DecisionArtifact.t()) :: [violation()]
  defp check_accountability(%DecisionArtifact{accountability: acc}) do
    cond do
      not is_map(acc) ->
        [
          violation(
            :critical,
            "missing_accountability",
            :responsibility_dilution,
            "Accountability field is not a map"
          )
        ]

      blank?(Map.get(acc, :producer)) ->
        [
          violation(
            :critical,
            "anonymous_producer",
            :responsibility_dilution,
            "No producer identified. Nobody is accountable for this decision."
          )
        ]

      true ->
        []
    end
  end

  @spec check_uncertainty(DecisionArtifact.t()) :: [violation()]
  defp check_uncertainty(%DecisionArtifact{uncertainty: uncertainty}) do
    cond do
      not is_binary(uncertainty) ->
        [
          violation(
            :critical,
            "missing_uncertainty",
            :false_neutrality,
            "Uncertainty field is not a string"
          )
        ]

      blank?(uncertainty) ->
        [
          violation(
            :critical,
            "zero_uncertainty",
            :false_neutrality,
            "Uncertainty is empty. No decision has zero uncertainty. This is false precision."
          )
        ]

      true ->
        []
    end
  end

  @spec check_overconfidence(DecisionArtifact.t()) :: [violation()]
  defp check_overconfidence(%DecisionArtifact{confidence: confidence, evidence_lineage: lineage}) do
    evidence_count = if is_list(lineage), do: length(lineage), else: 0

    cond do
      not is_number(confidence) ->
        [
          violation(
            :critical,
            "invalid_confidence",
            :proxy_target_corruption,
            "Confidence is not a number"
          )
        ]

      confidence < 0.0 or confidence > 1.0 ->
        [
          violation(
            :critical,
            "confidence_out_of_range",
            :proxy_target_corruption,
            "Confidence #{confidence} is outside [0.0, 1.0]"
          )
        ]

      confidence > 0.95 and evidence_count < 3 ->
        [
          violation(
            :warning,
            "overconfident_thin_evidence",
            :proxy_target_corruption,
            "Confidence #{confidence} with only #{evidence_count} evidence sources. " <>
              "High confidence requires substantial evidence."
          )
        ]

      confidence > 0.9 and evidence_count < 2 ->
        [
          violation(
            :warning,
            "overconfident_minimal_evidence",
            :proxy_target_corruption,
            "Confidence #{confidence} with only #{evidence_count} evidence source(s). " <>
              "This confidence level is not justified by the evidence base."
          )
        ]

      true ->
        []
    end
  end

  @spec check_alternative_hypotheses(DecisionArtifact.t()) :: [violation()]
  defp check_alternative_hypotheses(%DecisionArtifact{
         alternative_hypotheses: alts,
         confidence: confidence
       }) do
    cond do
      not is_list(alts) ->
        [
          violation(
            :critical,
            "missing_alternatives",
            :feedback_loop_poisoning,
            "Alternative hypotheses field is not a list"
          )
        ]

      alts == [] and is_number(confidence) and confidence > 0.8 ->
        [
          violation(
            :warning,
            "no_alternatives_high_confidence",
            :feedback_loop_poisoning,
            "High confidence (#{confidence}) with no alternative hypotheses considered. " <>
              "This suggests the reasoning collapsed into a single path without exploring alternatives."
          )
        ]

      true ->
        []
    end
  end

  @spec check_collapsed_reasoning(DecisionArtifact.t()) :: [violation()]
  defp check_collapsed_reasoning(%DecisionArtifact{
         dissent: dissent,
         alternative_hypotheses: alts,
         evidence_lineage: lineage
       }) do
    dissent_count = if is_list(dissent), do: length(dissent), else: 0
    alt_count = if is_list(alts), do: length(alts), else: 0
    evidence_count = if is_list(lineage), do: length(lineage), else: 0

    if dissent_count == 0 and alt_count == 0 and evidence_count <= 1 do
      [
        violation(
          :critical,
          "collapsed_reasoning",
          :audit_without_contestability,
          "Decision has no dissent, no alternatives, and minimal evidence. " <>
            "This is a rubber-stamp, not a decision. It cannot be meaningfully contested."
        )
      ]
    else
      []
    end
  end

  # --- Helpers ---

  @spec violation(atom(), String.t(), atom(), String.t()) :: violation()
  defp violation(severity, check, failure_mode, message) do
    %{
      check: check,
      failure_mode: failure_mode,
      message: message,
      severity: severity
    }
  end

  @spec blank?(any()) :: boolean()
  defp blank?(nil), do: true
  defp blank?(""), do: true
  defp blank?(s) when is_binary(s), do: String.trim(s) == ""
  defp blank?(_), do: false
end
