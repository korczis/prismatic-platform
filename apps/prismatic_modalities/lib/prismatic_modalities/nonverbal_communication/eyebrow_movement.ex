defmodule PrismaticModalities.NonverbalCommunication.EyebrowMovement do
  @moduledoc """
  Eyebrow Movement Modality

  Expressive eyebrow gestures and emphasis

  Category: nonverbal_communication
  Driving Traits: emotional_expression, communication_emphasis, engagement
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Eyebrow Movement"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Expressive eyebrow gestures and emphasis"
  end

  @impl true
  def driving_traits do
    [:emotional_expression, :communication_emphasis, :engagement]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
