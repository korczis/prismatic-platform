defmodule PrismaticModalities.CreativeExpressive.SynthesisCreativity do
  @moduledoc """
  Synthesis Creativity Modality

  Combination and recombination skill

  Category: creative_expressive
  Driving Traits: integration, creativity, connections
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Synthesis Creativity"

  @impl true
  def category, do: :creative_expressive

  @impl true
  def description do
    "Combination and recombination skill"
  end

  @impl true
  def driving_traits do
    [:integration, :creativity, :connections]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.CreativeExpressive.SynthesisCreativity.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.CreativeExpressive.SynthesisCreativity.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.CreativeExpressive.SynthesisCreativity.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
