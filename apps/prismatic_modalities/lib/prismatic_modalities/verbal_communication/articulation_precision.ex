defmodule PrismaticModalities.VerbalCommunication.ArticulationPrecision do
  @moduledoc """
  Articulation Precision Modality

  Clear pronunciation and enunciation

  Category: verbal_communication
  Driving Traits: attention_to_detail, conscientiousness, communication_skills
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Articulation Precision"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Clear pronunciation and enunciation"
  end

  @impl true
  def driving_traits do
    [:attention_to_detail, :conscientiousness, :communication_skills]
  end

  @impl true
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
