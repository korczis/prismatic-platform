defmodule PrismaticModalities.SocialInteraction.SocialInfluenceTactics do
  @moduledoc """
  Social Influence Tactics Modality

  Persuasion and motivation approaches

  Category: social_interaction
  Driving Traits: influence, communication_skills, strategic_thinking
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Social Influence Tactics"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Persuasion and motivation approaches"
  end

  @impl true
  def driving_traits do
    [:influence, :communication_skills, :strategic_thinking]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.SocialInteraction.SocialInfluenceTactics.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.SocialInteraction.SocialInfluenceTactics.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.SocialInteraction.SocialInfluenceTactics.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
