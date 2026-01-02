defmodule PrismaticModalities.NonverbalCommunication.MirroringBehavior do
  @moduledoc """
  Mirroring Behavior Modality

  Unconscious mimicry of others postures

  Category: nonverbal_communication
  Driving Traits: empathy, social_attunement, rapport_building
  """

  use PrismaticModalities.ModalityBehaviour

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
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.NonverbalCommunication.MirroringBehavior.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.NonverbalCommunication.MirroringBehavior.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.NonverbalCommunication.MirroringBehavior.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
