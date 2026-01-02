defmodule PrismaticModalities.NonverbalCommunication.EnergyLevelDisplay do
  @moduledoc """
  Energy Level Display Modality

  Physical vitality and engagement manifestation

  Category: nonverbal_communication
  Driving Traits: energy_level, enthusiasm, engagement
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Energy Level Display"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Physical vitality and engagement manifestation"
  end

  @impl true
  def driving_traits do
    [:energy_level, :enthusiasm, :engagement]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.NonverbalCommunication.EnergyLevelDisplay.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.NonverbalCommunication.EnergyLevelDisplay.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.NonverbalCommunication.EnergyLevelDisplay.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
