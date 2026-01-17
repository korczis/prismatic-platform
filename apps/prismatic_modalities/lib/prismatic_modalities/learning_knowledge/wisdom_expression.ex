defmodule PrismaticModalities.LearningKnowledge.WisdomExpression do
  @moduledoc """
  Wisdom Expression Modality

  Deep insight and understanding manifestation

  Category: learning_knowledge
  Driving Traits: wisdom, experience, perspective
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Wisdom Expression"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Deep insight and understanding manifestation"
  end

  @impl true
  def driving_traits do
    [:wisdom, :experience, :perspective]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
