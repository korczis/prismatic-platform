defmodule PrismaticModalities.CognitiveExpression.IntuitionIntegration do
  @moduledoc """
  Intuition Integration Modality

  Gut feeling acknowledgment and use

  Category: cognitive_expression
  Driving Traits: intuition, self_trust, holistic_thinking
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Intuition Integration"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Gut feeling acknowledgment and use"
  end

  @impl true
  def driving_traits do
    [:intuition, :self_trust, :holistic_thinking]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
