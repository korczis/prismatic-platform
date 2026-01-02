defmodule PrismaticModalities.NonverbalCommunication.FacialMuscleTension do
  @moduledoc """
  Facial Muscle Tension Modality

  Stress and emotion physical manifestation

  Category: nonverbal_communication
  Driving Traits: stress_level, emotional_regulation, anxiety
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Facial Muscle Tension"

  @impl true
  def category, do: :nonverbal_communication

  @impl true
  def description do
    "Stress and emotion physical manifestation"
  end

  @impl true
  def driving_traits do
    [:stress_level, :emotional_regulation, :anxiety]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.NonverbalCommunication.FacialMuscleTension.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.NonverbalCommunication.FacialMuscleTension.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.NonverbalCommunication.FacialMuscleTension.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
