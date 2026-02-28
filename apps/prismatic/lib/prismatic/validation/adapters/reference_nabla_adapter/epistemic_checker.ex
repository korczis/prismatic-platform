defmodule Prismatic.Validation.Adapters.ReferenceNablaAdapter.EpistemicChecker do
  @moduledoc """
  Epistemic checker for knowledge claims.

  Validates epistemic claims based on modality, evidence, and justification.
  """

  @type claim :: {subject :: String.t(), modality :: atom(), proposition :: String.t()}
  @type check_result :: %{
          valid: boolean(),
          justified: boolean(),
          evidence_quality: :high | :medium | :low | :none,
          modality: atom(),
          errors: [String.t()]
        }

  @doc """
  Check if an epistemic claim is valid.

  ## Examples

      iex> check_claim({"Alice", :knows, "P"}, ["evidence1", "evidence2"], 0.95, "strong")
      %{
        valid: true,
        justified: true,
        evidence_quality: :high,
        modality: :knows,
        errors: []
      }

      iex> check_claim({"Bob", :knows, "Q"}, [], 0.5, "none")
      %{
        valid: false,
        justified: false,
        evidence_quality: :none,
        modality: :knows,
        errors: ["Knowledge claim requires high evidence quality"]
      }
  """
  @spec check_claim(claim(), [String.t()], float(), String.t()) :: check_result()
  def check_claim({_subject, modality, _proposition}, evidence, belief_strength, justification) do
    evidence_quality = assess_evidence_quality(evidence)
    justified = assess_justification(justification)

    errors =
      validate_epistemic_requirements(modality, evidence_quality, belief_strength, justified)

    %{
      valid: Enum.empty?(errors),
      justified: justified,
      evidence_quality: evidence_quality,
      modality: modality,
      errors: errors
    }
  end

  ## Private Helpers

  defp assess_evidence_quality(evidence) when is_list(evidence) do
    count = length(evidence)

    cond do
      count >= 3 -> :high
      count == 2 -> :medium
      count == 1 -> :low
      true -> :none
    end
  end

  defp assess_justification(justification) when is_binary(justification) do
    justification in ["strong", "moderate", "adequate"]
  end

  defp validate_epistemic_requirements(modality, evidence_quality, belief_strength, justified) do
    []
    |> validate_knowledge_requirements(modality, evidence_quality, belief_strength, justified)
    |> validate_belief_requirements(modality, belief_strength)
    |> validate_doubt_requirements(modality, belief_strength)
  end

  defp validate_knowledge_requirements(
         errors,
         :knows,
         evidence_quality,
         belief_strength,
         justified
       ) do
    errors
    |> add_error_if(
      evidence_quality not in [:high, :medium],
      "Knowledge claim requires high evidence quality"
    )
    |> add_error_if(
      belief_strength < 0.8,
      "Knowledge claim requires belief strength >= 0.8"
    )
    |> add_error_if(
      !justified,
      "Knowledge claim requires proper justification"
    )
  end

  defp validate_knowledge_requirements(
         errors,
         _modality,
         _evidence_quality,
         _belief_strength,
         _justified
       ),
       do: errors

  defp validate_belief_requirements(errors, :believes, belief_strength) do
    add_error_if(
      errors,
      belief_strength < 0.5,
      "Belief claim requires belief strength >= 0.5"
    )
  end

  defp validate_belief_requirements(errors, _modality, _belief_strength), do: errors

  defp validate_doubt_requirements(errors, :doubts, belief_strength) do
    add_error_if(
      errors,
      belief_strength > 0.5,
      "Doubt claim requires belief strength <= 0.5"
    )
  end

  defp validate_doubt_requirements(errors, _modality, _belief_strength), do: errors

  defp add_error_if(errors, condition, message) do
    if condition do
      errors ++ [message]
    else
      errors
    end
  end
end
