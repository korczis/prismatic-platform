defmodule PrismaticModalities.EmotionalExpression.EmotionalContagionSusceptibility do
  @moduledoc """
  Emotional Contagion Susceptibility Modality

  Others emotions adoption tendency

  Category: emotional_expression
  Driving Traits: empathy, sensitivity, social_attunement
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Emotional Contagion Susceptibility"

  @impl true
  def category, do: :emotional_expression

  @impl true
  def description do
    "Others emotions adoption tendency"
  end

  @impl true
  def driving_traits do
    [:empathy, :sensitivity, :social_attunement]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
