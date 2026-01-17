defmodule PrismaticModalities.StressCoping.StressExpressionStyle do
  @moduledoc """
  Stress Expression Style Modality

  Tension manifestation and communication

  Category: stress_coping
  Driving Traits: emotional_expression, openness, vulnerability
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Stress Expression Style"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Tension manifestation and communication"
  end

  @impl true
  def driving_traits do
    [:emotional_expression, :openness, :vulnerability]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
