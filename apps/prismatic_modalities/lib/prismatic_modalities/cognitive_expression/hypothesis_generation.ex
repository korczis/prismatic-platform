defmodule PrismaticModalities.CognitiveExpression.HypothesisGeneration do
  @moduledoc """
  Hypothesis Generation Modality

  Speculative thinking and possibility exploration

  Category: cognitive_expression
  Driving Traits: creativity, curiosity, analytical_thinking
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Hypothesis Generation"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Speculative thinking and possibility exploration"
  end

  @impl true
  def driving_traits do
    [:creativity, :curiosity, :analytical_thinking]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
