defmodule PrismaticModalities.SocialInteraction.SocialRoleAdaptability do
  @moduledoc """
  Social Role Adaptability Modality

  Context-appropriate behavior shifting

  Category: social_interaction
  Driving Traits: adaptability, social_intelligence, flexibility
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Social Role Adaptability"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Context-appropriate behavior shifting"
  end

  @impl true
  def driving_traits do
    [:adaptability, :social_intelligence, :flexibility]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
