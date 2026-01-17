defmodule PrismaticModalities.CognitiveExpression.CommitmentLevelDisplay do
  @moduledoc """
  Commitment Level Display Modality

  Decision finality and flexibility

  Category: cognitive_expression
  Driving Traits: decisiveness, flexibility, commitment
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Commitment Level Display"

  @impl true
  def category, do: :cognitive_expression

  @impl true
  def description do
    "Decision finality and flexibility"
  end

  @impl true
  def driving_traits do
    [:decisiveness, :flexibility, :commitment]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
