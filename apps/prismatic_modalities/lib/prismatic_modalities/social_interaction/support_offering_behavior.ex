defmodule PrismaticModalities.SocialInteraction.SupportOfferingBehavior do
  @moduledoc """
  Support Offering Behavior Modality

  Help and assistance provision patterns

  Category: social_interaction
  Driving Traits: compassion, helpfulness, social_awareness
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Support Offering Behavior"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Help and assistance provision patterns"
  end

  @impl true
  def driving_traits do
    [:compassion, :helpfulness, :social_awareness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
