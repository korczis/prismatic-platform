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
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
