defmodule PrismaticModalities.LearningKnowledge.ExpertiseDemonstration do
  @moduledoc """
  Expertise Demonstration Modality

  Knowledge and skill display patterns

  Category: learning_knowledge
  Driving Traits: confidence, competence, communication
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Expertise Demonstration"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Knowledge and skill display patterns"
  end

  @impl true
  def driving_traits do
    [:confidence, :competence, :communication]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
