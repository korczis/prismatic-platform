defmodule PrismaticModalities.EmotionalExpression.EmotionalLeakage do
  @moduledoc """
  Emotional Leakage Modality

  Unintended feeling spillover manifestation

  Category: emotional_expression
  Driving Traits: emotional_control, self_awareness, stress_level
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Emotional Leakage"

  @impl true
  def category, do: :emotional_expression

  @impl true
  def description do
    "Unintended feeling spillover manifestation"
  end

  @impl true
  def driving_traits do
    [:emotional_control, :self_awareness, :stress_level]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
