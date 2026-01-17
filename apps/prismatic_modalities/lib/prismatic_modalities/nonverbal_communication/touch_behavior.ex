defmodule PrismaticModalities.NonverbalCommunication.TouchBehavior do
  @moduledoc """
  Touch Behavior Modality

  Physical contact comfort and appropriateness

  Category: nonverbal_communication
  Driving Traits: warmth, social_comfort, boundary_awareness
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Touch Behavior"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Physical contact comfort and appropriateness"
  end

  @impl true
  def driving_traits do
    [:warmth, :social_comfort, :boundary_awareness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
