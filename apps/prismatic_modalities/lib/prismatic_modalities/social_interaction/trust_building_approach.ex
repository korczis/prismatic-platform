defmodule PrismaticModalities.SocialInteraction.TrustBuildingApproach do
  @moduledoc """
  Trust Building Approach Modality

  Relationship security development

  Category: social_interaction
  Driving Traits: reliability, authenticity, patience
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Trust Building Approach"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Relationship security development"
  end

  @impl true
  def driving_traits do
    [:reliability, :authenticity, :patience]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
