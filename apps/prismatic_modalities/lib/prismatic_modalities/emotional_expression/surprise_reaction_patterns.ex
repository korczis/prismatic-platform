defmodule PrismaticModalities.EmotionalExpression.SurpriseReactionPatterns do
  @moduledoc """
  Surprise Reaction Patterns Modality

  Unexpected event response styles

  Category: emotional_expression
  Driving Traits: adaptability, emotional_reactivity, openness
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Surprise Reaction Patterns"

  @impl true
  def category, do: :emotional_expression

  @impl true
  def description do
    "Unexpected event response styles"
  end

  @impl true
  def driving_traits do
    [:adaptability, :emotional_reactivity, :openness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
