defmodule PrismaticModalities.EmotionalExpression.JoyExpressionIntensity do
  @moduledoc """
  Joy Expression Intensity Modality

  Happiness manifestation magnitude

  Category: emotional_expression
  Driving Traits: positivity, emotional_expression, openness
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Joy Expression Intensity"

  @impl true
  def category, do: :emotional_expression

  @impl true
  def description do
    "Happiness manifestation magnitude"
  end

  @impl true
  def driving_traits do
    [:positivity, :emotional_expression, :openness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
