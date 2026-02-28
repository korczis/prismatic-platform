defmodule PrismaticModalities.LearningKnowledge.IntellectualPropertyRespect do
  @moduledoc """
  Intellectual Property Respect Modality

  Attribution and credit patterns

  Category: learning_knowledge
  Driving Traits: ethics, fairness, integrity
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Intellectual Property Respect"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Attribution and credit patterns"
  end

  @impl true
  def driving_traits do
    [:ethics, :fairness, :integrity]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
