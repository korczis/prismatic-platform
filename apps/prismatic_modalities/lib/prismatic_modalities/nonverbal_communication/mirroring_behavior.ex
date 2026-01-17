defmodule PrismaticModalities.NonverbalCommunication.MirroringBehavior do
  @moduledoc """
  Mirroring Behavior Modality

  Unconscious mimicry of others postures

  Category: nonverbal_communication
  Driving Traits: empathy, social_attunement, rapport_building
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Mirroring Behavior"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Unconscious mimicry of others postures"
  end

  @impl true
  def driving_traits do
    [:empathy, :social_attunement, :rapport_building]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
