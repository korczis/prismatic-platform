defmodule PrismaticModalities.CognitiveExpression.ProcessingSpeedDisplay do
  @moduledoc """
  Processing Speed Display Modality

  Response timing and deliberation patterns

  Category: cognitive_expression
  Driving Traits: processing_speed, confidence, analytical_depth
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Processing Speed Display"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Response timing and deliberation patterns"
  end

  @impl true
  def driving_traits do
    [:processing_speed, :confidence, :analytical_depth]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
