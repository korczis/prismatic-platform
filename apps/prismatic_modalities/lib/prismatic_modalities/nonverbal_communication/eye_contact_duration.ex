defmodule PrismaticModalities.NonverbalCommunication.EyeContactDuration do
  @moduledoc """
  Eye Contact Duration Modality

  Gaze maintenance and connection intensity

  Category: nonverbal_communication
  Driving Traits: confidence, social_engagement, assertiveness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Eye Contact Duration"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Gaze maintenance and connection intensity"
  end

  @impl true
  def driving_traits do
    [:confidence, :social_engagement, :assertiveness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.NonverbalCommunication.EyeContactDuration.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.NonverbalCommunication.EyeContactDuration.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.NonverbalCommunication.EyeContactDuration.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
