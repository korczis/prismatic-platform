defmodule PrismaticModalities.CognitiveExpression.PatternRecognitionExpression do
  @moduledoc """
  Pattern Recognition Expression Modality

  Abstract connection identification

  Category: cognitive_expression
  Driving Traits: pattern_recognition, abstract_thinking, insight
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Pattern Recognition Expression"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Abstract connection identification"
  end

  @impl true
  def driving_traits do
    [:pattern_recognition, :abstract_thinking, :insight]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
