defmodule PrismaticModalities.CreativeExpressive.InspirationSources do
  @moduledoc """
  Inspiration Sources Modality

  Creative motivation recognition and use

  Category: creative_expressive
  Driving Traits: openness, awareness, receptivity
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Inspiration Sources"

  @impl true
  def category, do: :creative_expressive

  @impl true
  def description do
    "Creative motivation recognition and use"
  end

  @impl true
  def driving_traits do
    [:openness, :awareness, :receptivity]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
