defmodule PrismaticModalities.CreativeExpressive.SynthesisCreativity do
  @moduledoc """
  Synthesis Creativity Modality

  Combination and recombination skill

  Category: creative_expressive
  Driving Traits: integration, creativity, connections
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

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
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
