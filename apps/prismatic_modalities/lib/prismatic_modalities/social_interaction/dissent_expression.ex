defmodule PrismaticModalities.SocialInteraction.DissentExpression do
  @moduledoc """
  Dissent Expression Modality

  Disagreement communication and advocacy

  Category: social_interaction
  Driving Traits: assertiveness, courage, independence
  """

  use PrismaticModalities.ModalityBehaviour,
    category: :lib

  @impl true
  def name, do: "Dissent Expression"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Disagreement communication and advocacy"
  end

  @impl true
  def driving_traits do
    [:assertiveness, :courage, :independence]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
