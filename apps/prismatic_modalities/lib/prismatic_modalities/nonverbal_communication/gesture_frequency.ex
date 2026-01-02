defmodule PrismaticModalities.NonverbalCommunication.GestureFrequency do
  @moduledoc """
  Gesture Frequency Modality

  Hand and arm movement communication rate

  Category: nonverbal_communication
  Driving Traits: expressiveness, energy_level, communication_style
  """

  use PrismaticModalities.ModalityBehaviour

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
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.NonverbalCommunication.GestureFrequency.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.NonverbalCommunication.GestureFrequency.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.NonverbalCommunication.GestureFrequency.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
