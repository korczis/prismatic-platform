defmodule PrismaticModalities.CognitiveExpression.InformationSeekingBehavior do
  @moduledoc """
  Information Seeking Behavior Modality

  Additional data gathering patterns

  Category: cognitive_expression
  Driving Traits: curiosity, thoroughness, uncertainty_tolerance
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Information Seeking Behavior"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Additional data gathering patterns"
  end

  @impl true
  def driving_traits do
    [:curiosity, :thoroughness, :uncertainty_tolerance]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
