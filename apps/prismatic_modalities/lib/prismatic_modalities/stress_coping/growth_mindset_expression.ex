defmodule PrismaticModalities.StressCoping.GrowthMindsetExpression do
  @moduledoc """
  Growth Mindset Expression Modality

  Challenge reframing and opportunity focus

  Category: stress_coping
  Driving Traits: growth_mindset, optimism, resilience
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Growth Mindset Expression"

  @impl true
  def category, do: :stress_coping

  @impl true
  def description do
    "Challenge reframing and opportunity focus"
  end

  @impl true
  def driving_traits do
    [:growth_mindset, :optimism, :resilience]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
