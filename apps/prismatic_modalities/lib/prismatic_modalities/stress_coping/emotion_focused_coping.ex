defmodule PrismaticModalities.StressCoping.EmotionFocusedCoping do
  @moduledoc """
  Emotion Focused Coping Modality

  Feeling regulation and management

  Category: stress_coping
  Driving Traits: emotional_intelligence, self_regulation, awareness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Emotion Focused Coping"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Feeling regulation and management"
  end

  @impl true
  def driving_traits do
    [:emotional_intelligence, :self_regulation, :awareness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.StressCoping.EmotionFocusedCoping.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.StressCoping.EmotionFocusedCoping.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.StressCoping.EmotionFocusedCoping.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
