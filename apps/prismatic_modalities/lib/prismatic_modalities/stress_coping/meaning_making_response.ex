defmodule PrismaticModalities.StressCoping.MeaningMakingResponse do
  @moduledoc """
  Meaning Making Response Modality

  Significance finding in adversity

  Category: stress_coping
  Driving Traits: meaning_seeking, resilience, perspective
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Meaning Making Response"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Significance finding in adversity"
  end

  @impl true
  def driving_traits do
    [:meaning_seeking, :resilience, :perspective]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.StressCoping.MeaningMakingResponse.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.StressCoping.MeaningMakingResponse.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.StressCoping.MeaningMakingResponse.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
