defmodule PrismaticModalities.LearningKnowledge.KnowledgeSharingGenerosity do
  @moduledoc """
  Knowledge Sharing Generosity Modality

  Information provision willingness

  Category: learning_knowledge
  Driving Traits: generosity, helpfulness, collaboration
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Knowledge Sharing Generosity"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Information provision willingness"
  end

  @impl true
  def driving_traits do
    [:generosity, :helpfulness, :collaboration]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
