defmodule PrismaticModalities.StressCoping.StressRecognitionSpeed do
  @moduledoc """
  Stress Recognition Speed Modality

  Pressure awareness and identification

  Category: stress_coping
  Driving Traits: self_awareness, sensitivity, introspection
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Stress Recognition Speed"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Pressure awareness and identification"
  end

  @impl true
  def driving_traits do
    [:self_awareness, :sensitivity, :introspection]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.StressCoping.StressRecognitionSpeed.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.StressCoping.StressRecognitionSpeed.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.StressCoping.StressRecognitionSpeed.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
