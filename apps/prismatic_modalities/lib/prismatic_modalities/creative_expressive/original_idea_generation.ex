defmodule PrismaticModalities.CreativeExpressive.OriginalIdeaGeneration do
  @moduledoc """
  Original Idea Generation Modality

  Innovation and novelty creation

  Category: creative_expressive
  Driving Traits: creativity, originality, divergent_thinking
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Original Idea Generation"

  @impl true
  def category, do: :creative_expressive

  @impl true
  def description do
    "Innovation and novelty creation"
  end

  @impl true
  def driving_traits do
    [:creativity, :originality, :divergent_thinking]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.CreativeExpressive.OriginalIdeaGeneration.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.CreativeExpressive.OriginalIdeaGeneration.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.CreativeExpressive.OriginalIdeaGeneration.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
