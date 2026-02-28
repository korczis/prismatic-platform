defmodule PrismaticModalities.VerbalCommunication.HumorIntegration do
  @moduledoc """
  Humor Integration Modality

  Comedy timing, wit, and playful language

  Category: verbal_communication
  Driving Traits: creativity, social_intelligence, emotional_intelligence
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Humor Integration"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Comedy timing, wit, and playful language"
  end

  @impl true
  def driving_traits do
    [:creativity, :social_intelligence, :emotional_intelligence]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
