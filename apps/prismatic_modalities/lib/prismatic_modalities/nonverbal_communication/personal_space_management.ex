defmodule PrismaticModalities.NonverbalCommunication.PersonalSpaceManagement do
  @moduledoc """
  Personal Space Management Modality

  Proximity preferences and boundaries

  Category: nonverbal_communication
  Driving Traits: boundary_awareness, social_comfort, cultural_sensitivity
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Personal Space Management"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Proximity preferences and boundaries"
  end

  @impl true
  def driving_traits do
    [:boundary_awareness, :social_comfort, :cultural_sensitivity]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.NonverbalCommunication.PersonalSpaceManagement.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.NonverbalCommunication.PersonalSpaceManagement.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.NonverbalCommunication.PersonalSpaceManagement.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
