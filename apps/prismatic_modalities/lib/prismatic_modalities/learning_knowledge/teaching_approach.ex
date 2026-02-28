defmodule PrismaticModalities.LearningKnowledge.TeachingApproach do
  @moduledoc """
  Teaching Approach Modality

  Knowledge transmission and sharing style

  Category: learning_knowledge
  Driving Traits: communication, patience, generosity
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Teaching Approach"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Knowledge transmission and sharing style"
  end

  @impl true
  def driving_traits do
    [:communication, :patience, :generosity]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
