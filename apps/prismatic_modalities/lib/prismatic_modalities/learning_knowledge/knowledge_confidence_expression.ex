defmodule PrismaticModalities.LearningKnowledge.KnowledgeConfidenceExpression do
  @moduledoc """
  Knowledge Confidence Expression Modality

  Certainty communication about facts

  Category: learning_knowledge
  Driving Traits: confidence, precision, epistemic_humility
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Knowledge Confidence Expression"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Certainty communication about facts"
  end

  @impl true
  def driving_traits do
    [:confidence, :precision, :epistemic_humility]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
