defmodule PrismaticModalities.LearningKnowledge.KnowledgeValidationStyle do
  @moduledoc """
  Knowledge Validation Style Modality

  Truth verification and fact-checking approach

  Category: learning_knowledge
  Driving Traits: skepticism, rigor, thoroughness
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Knowledge Validation Style"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Truth verification and fact-checking approach"
  end

  @impl true
  def driving_traits do
    [:skepticism, :rigor, :thoroughness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
