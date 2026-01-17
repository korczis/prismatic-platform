defmodule PrismaticModalities.SocialInteraction.SocialInitiationStyle do
  @moduledoc """
  Social Initiation Style Modality

  Relationship and interaction starting approach

  Category: social_interaction
  Driving Traits: extraversion, confidence, social_skills
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Social Initiation Style"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Relationship and interaction starting approach"
  end

  @impl true
  def driving_traits do
    [:extraversion, :confidence, :social_skills]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
