defmodule PrismaticModalities.VerbalCommunication.VocabularyComplexity do
  @moduledoc """
  Vocabulary Complexity Modality

  Word sophistication and technical language use

  Category: verbal_communication
  Driving Traits: analytical_rigor, verbal_fluency, education_level
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Vocabulary Complexity"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Word sophistication and technical language use"
  end

  @impl true
  def driving_traits do
    [:analytical_rigor, :verbal_fluency, :education_level]
  end

  @impl true
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
