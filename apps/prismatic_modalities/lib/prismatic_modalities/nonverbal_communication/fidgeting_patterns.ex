defmodule PrismaticModalities.NonverbalCommunication.FidgetingPatterns do
  @moduledoc """
  Fidgeting Patterns Modality

  Nervous movement and self-soothing behaviors

  Category: nonverbal_communication
  Driving Traits: anxiety, energy_level, self_regulation
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Fidgeting Patterns"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Nervous movement and self-soothing behaviors"
  end

  @impl true
  def driving_traits do
    [:anxiety, :energy_level, :self_regulation]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
