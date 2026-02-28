defmodule PrismaticModalities.LearningKnowledge.SpecializedKnowledgeIntegration do
  @moduledoc """
  Specialized Knowledge Integration Modality

  Expert domain incorporation

  Category: learning_knowledge
  Driving Traits: depth, focus, expertise
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Specialized Knowledge Integration"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Expert domain incorporation"
  end

  @impl true
  def driving_traits do
    [:depth, :focus, :expertise]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
