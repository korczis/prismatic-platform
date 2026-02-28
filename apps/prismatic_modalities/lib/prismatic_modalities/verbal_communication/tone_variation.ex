defmodule PrismaticModalities.VerbalCommunication.ToneVariation do
  @moduledoc """
  Tone Variation Modality

  Pitch changes for emphasis and emotion

  Category: verbal_communication
  Driving Traits: emotional_expression, empathy, communication_skills
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Tone Variation"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Pitch changes for emphasis and emotion"
  end

  @impl true
  def driving_traits do
    [:emotional_expression, :empathy, :communication_skills]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
