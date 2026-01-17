defmodule PrismaticModalities.EmotionalExpression.EmotionalAuthenticity do
  @moduledoc """
  Emotional Authenticity Modality

  Genuine vs strategic emotion display

  Category: emotional_expression
  Driving Traits: authenticity, integrity, social_awareness
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Emotional Authenticity"

  @impl true
  def category, do: :emotional_expression

  @impl true
  def description do
    "Genuine vs strategic emotion display"
  end

  @impl true
  def driving_traits do
    [:authenticity, :integrity, :social_awareness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
