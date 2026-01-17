defmodule PrismaticModalities.EmotionalExpression.AngerExpressionStyle do
  @moduledoc """
  Anger Expression Style Modality

  Frustration and hostility manifestation

  Category: emotional_expression
  Driving Traits: assertiveness, emotional_control, temperament
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Anger Expression Style"

  @impl true
  def category, do: :emotional_expression

  @impl true
  def description do
    "Frustration and hostility manifestation"
  end

  @impl true
  def driving_traits do
    [:assertiveness, :emotional_control, :temperament]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
