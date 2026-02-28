defmodule PrismaticModalities.LearningKnowledge.LearningSourcePreferences do
  @moduledoc """
  Learning Source Preferences Modality

  Information channel selection patterns

  Category: learning_knowledge
  Driving Traits: learning_style, preferences, adaptability
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Learning Source Preferences"

  @impl true
  def category, do: :learning_knowledge

  @impl true
  def description do
    "Information channel selection patterns"
  end

  @impl true
  def driving_traits do
    [:learning_style, :preferences, :adaptability]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
