defmodule PrismaticModalities.VerbalCommunication.LinguisticMirroring do
  @moduledoc """
  Linguistic Mirroring Modality

  Speech pattern adaptation to others

  Category: verbal_communication
  Driving Traits: empathy, social_intelligence, adaptability
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Linguistic Mirroring"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Speech pattern adaptation to others"
  end

  @impl true
  def driving_traits do
    [:empathy, :social_intelligence, :adaptability]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
