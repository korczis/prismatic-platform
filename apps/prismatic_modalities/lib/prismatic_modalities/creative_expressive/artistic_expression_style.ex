defmodule PrismaticModalities.CreativeExpressive.ArtisticExpressionStyle do
  @moduledoc """
  Artistic Expression Style Modality

  Creative outlet preference and approach

  Category: creative_expressive
  Driving Traits: creativity, aesthetics, expression
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Artistic Expression Style"

  @impl true
  def category, do: :creative_expressive

  @impl true
  def description do
    "Creative outlet preference and approach"
  end

  @impl true
  def driving_traits do
    [:creativity, :aesthetics, :expression]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
