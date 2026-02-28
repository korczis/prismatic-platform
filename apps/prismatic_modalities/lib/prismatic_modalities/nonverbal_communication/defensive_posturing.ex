defmodule PrismaticModalities.NonverbalCommunication.DefensivePosturing do
  @moduledoc """
  Defensive Posturing Modality

  Closed body language under stress

  Category: nonverbal_communication
  Driving Traits: anxiety, defensiveness, stress_response
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Defensive Posturing"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Closed body language under stress"
  end

  @impl true
  def driving_traits do
    [:anxiety, :defensiveness, :stress_response]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
