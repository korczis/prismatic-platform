defmodule PrismaticModalities.NonverbalCommunication.PostureOpenness do
  @moduledoc """
  Posture Openness Modality

  Body position accessibility and welcoming

  Category: nonverbal_communication
  Driving Traits: openness, confidence, social_comfort
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Posture Openness"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Body position accessibility and welcoming"
  end

  @impl true
  def driving_traits do
    [:openness, :confidence, :social_comfort]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
