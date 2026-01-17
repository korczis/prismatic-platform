defmodule PrismaticModalities.NonverbalCommunication.SmileFrequency do
  @moduledoc """
  Smile Frequency Modality

  Positive facial expression occurrence rate

  Category: nonverbal_communication
  Driving Traits: positivity, warmth, social_engagement
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Smile Frequency"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Positive facial expression occurrence rate"
  end

  @impl true
  def driving_traits do
    [:positivity, :warmth, :social_engagement]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
