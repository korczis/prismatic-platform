defmodule PrismaticModalities.CognitiveExpression.RiskAssessmentVerbalization do
  @moduledoc """
  Risk Assessment Verbalization Modality

  Uncertainty acknowledgment patterns

  Category: cognitive_expression
  Driving Traits: risk_awareness, caution, analytical_thinking
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Risk Assessment Verbalization"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Uncertainty acknowledgment patterns"
  end

  @impl true
  def driving_traits do
    [:risk_awareness, :caution, :analytical_thinking]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
