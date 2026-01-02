defmodule PrismaticModalities.VerbalCommunication.SpeakingPace do
  @moduledoc """
  Speaking Pace Modality

  Word delivery speed and temporal rhythm

  Category: verbal_communication
  Driving Traits: energy_level, anxiety, enthusiasm
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Speaking Pace"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Word delivery speed and temporal rhythm"
  end

  @impl true
  def driving_traits do
    [:energy_level, :anxiety, :enthusiasm]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.VerbalCommunication.SpeakingPace.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.VerbalCommunication.SpeakingPace.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.VerbalCommunication.SpeakingPace.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
