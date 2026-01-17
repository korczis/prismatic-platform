defmodule PrismaticModalities.LearningKnowledge.LearningErrorTolerance do
  @moduledoc """
  Learning Error Tolerance Modality

  Mistake acceptance during acquisition

  Category: learning_knowledge
  Driving Traits: growth_mindset, resilience, self_compassion
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Learning Error Tolerance"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Mistake acceptance during acquisition"
  end

  @impl true
  def driving_traits do
    [:growth_mindset, :resilience, :self_compassion]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
