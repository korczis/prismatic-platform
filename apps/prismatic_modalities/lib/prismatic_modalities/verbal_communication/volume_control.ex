defmodule PrismaticModalities.VerbalCommunication.VolumeControl do
  @moduledoc """
  Volume Control Modality

  Voice loudness modulation and appropriateness

  Category: verbal_communication
  Driving Traits: social_awareness, assertiveness, emotional_regulation
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Volume Control"

  @impl true
  def category, do: :verbal_communication

  @impl true
  def description do
    "Voice loudness modulation and appropriateness"
  end

  @impl true
  def driving_traits do
    [:social_awareness, :assertiveness, :emotional_regulation]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.VerbalCommunication.VolumeControl.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.VerbalCommunication.VolumeControl.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.VerbalCommunication.VolumeControl.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
