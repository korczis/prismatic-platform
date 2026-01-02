defmodule PrismaticModalities.VerbalCommunication.FormalityCalibration do
  @moduledoc """
  Formality Calibration Modality

  Register adjustment for social context

  Category: verbal_communication
  Driving Traits: social_awareness, adaptability, conscientiousness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Formality Calibration"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Register adjustment for social context"
  end

  @impl true
  def driving_traits do
    [:social_awareness, :adaptability, :conscientiousness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.VerbalCommunication.FormalityCalibration.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.VerbalCommunication.FormalityCalibration.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.VerbalCommunication.FormalityCalibration.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
