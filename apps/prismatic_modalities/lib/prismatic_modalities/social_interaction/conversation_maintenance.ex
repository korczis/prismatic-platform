defmodule PrismaticModalities.SocialInteraction.ConversationMaintenance do
  @moduledoc """
  Conversation Maintenance Modality

  Dialogue continuation and engagement

  Category: social_interaction
  Driving Traits: social_skills, interest, communication_ability
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Conversation Maintenance"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Dialogue continuation and engagement"
  end

  @impl true
  def driving_traits do
    [:social_skills, :interest, :communication_ability]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
