defmodule PrismaticModalities.NonverbalCommunication.DominanceSignaling do
  @moduledoc """
  Dominance Signaling Modality

  Power and authority physical expression

  Category: nonverbal_communication
  Driving Traits: assertiveness, confidence, leadership
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Dominance Signaling"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Power and authority physical expression"
  end

  @impl true
  def driving_traits do
    [:assertiveness, :confidence, :leadership]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.NonverbalCommunication.DominanceSignaling.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.NonverbalCommunication.DominanceSignaling.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.NonverbalCommunication.DominanceSignaling.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
