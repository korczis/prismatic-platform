defmodule PrismaticModalities.CreativeExpressive.ProblemReframingAbility do
  @moduledoc """
  Problem Reframing Ability Modality

  Alternative perspective generation

  Category: creative_expressive
  Driving Traits: creativity, flexibility, insight
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Problem Reframing Ability"

  @impl true
  def category, do: :creative_expressive

  @impl true
  def description do
    "Alternative perspective generation"
  end

  @impl true
  def driving_traits do
    [:creativity, :flexibility, :insight]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.CreativeExpressive.ProblemReframingAbility.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.CreativeExpressive.ProblemReframingAbility.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.CreativeExpressive.ProblemReframingAbility.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
