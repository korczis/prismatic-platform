defmodule PrismaticModalities.SocialInteraction.SocialInitiationStyle do
  @moduledoc """
  Social Initiation Style Modality

  Relationship and interaction starting approach

  Category: social_interaction
  Driving Traits: extraversion, confidence, social_skills
  """

  use PrismaticModalities.ModalityBehaviour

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
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.SocialInteraction.SocialInitiationStyle.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.SocialInteraction.SocialInitiationStyle.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.SocialInteraction.SocialInitiationStyle.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
