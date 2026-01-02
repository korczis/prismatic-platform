defmodule PrismaticModalities.CreativeExpressive.AestheticAppreciation do
  @moduledoc """
  Aesthetic Appreciation Modality

  Beauty recognition and evaluation

  Category: creative_expressive
  Driving Traits: aesthetics, sensitivity, appreciation
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Aesthetic Appreciation"

  @impl true
  def category, do: :creative_expressive

  @impl true
  def description do
    "Beauty recognition and evaluation"
  end

  @impl true
  def driving_traits do
    [:aesthetics, :sensitivity, :appreciation]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.CreativeExpressive.AestheticAppreciation.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.CreativeExpressive.AestheticAppreciation.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.CreativeExpressive.AestheticAppreciation.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
