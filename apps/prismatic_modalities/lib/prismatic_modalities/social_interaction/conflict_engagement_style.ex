defmodule PrismaticModalities.SocialInteraction.ConflictEngagementStyle do
  @moduledoc """
  Conflict Engagement Style Modality

  Disagreement approach and handling

  Category: social_interaction
  Driving Traits: assertiveness, conflict_tolerance, diplomacy
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Conflict Engagement Style"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Disagreement approach and handling"
  end

  @impl true
  def driving_traits do
    [:assertiveness, :conflict_tolerance, :diplomacy]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
