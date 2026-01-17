defmodule PrismaticModalities.NonverbalCommunication.GestureFrequency do
  @moduledoc """
  Gesture Frequency Modality

  Hand and arm movement communication rate

  Category: nonverbal_communication
  Driving Traits: expressiveness, energy_level, communication_style
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Gesture Frequency"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Hand and arm movement communication rate"
  end

  @impl true
  def driving_traits do
    [:expressiveness, :energy_level, :communication_style]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
