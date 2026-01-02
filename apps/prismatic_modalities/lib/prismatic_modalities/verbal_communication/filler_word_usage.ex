defmodule PrismaticModalities.VerbalCommunication.FillerWordUsage do
  @moduledoc """
  Filler Word Usage Modality

  Hesitation marker frequency in speech

  Category: verbal_communication
  Driving Traits: anxiety, verbal_fluency, confidence
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Filler Word Usage"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Hesitation marker frequency in speech"
  end

  @impl true
  def driving_traits do
    [:anxiety, :verbal_fluency, :confidence]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.VerbalCommunication.FillerWordUsage.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.VerbalCommunication.FillerWordUsage.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.VerbalCommunication.FillerWordUsage.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
