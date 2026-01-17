defmodule PrismaticModalities.EmotionalExpression.EmotionalRecoverySpeed do
  @moduledoc """
  Emotional Recovery Speed Modality

  Return to baseline after activation

  Category: emotional_expression
  Driving Traits: resilience, emotional_regulation, adaptability
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Emotional Recovery Speed"

  @impl true
  def category, do: :emotional_expression

  @impl true
  def description do
    "Return to baseline after activation"
  end

  @impl true
  def driving_traits do
    [:resilience, :emotional_regulation, :adaptability]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
