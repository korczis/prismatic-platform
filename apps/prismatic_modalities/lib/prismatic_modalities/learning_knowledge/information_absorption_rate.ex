defmodule PrismaticModalities.LearningKnowledge.InformationAbsorptionRate do
  @moduledoc """
  Information Absorption Rate Modality

  Learning speed and efficiency display

  Category: learning_knowledge
  Driving Traits: learning_speed, attention, cognitive_capacity
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Information Absorption Rate"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Learning speed and efficiency display"
  end

  @impl true
  def driving_traits do
    [:learning_speed, :attention, :cognitive_capacity]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
