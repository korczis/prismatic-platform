defmodule PrismaticModalities.SocialInteraction.GroupContributionStyle do
  @moduledoc """
  Group Contribution Style Modality

  Team participation and value addition

  Category: social_interaction
  Driving Traits: collaboration, initiative, team_orientation
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Group Contribution Style"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Team participation and value addition"
  end

  @impl true
  def driving_traits do
    [:collaboration, :initiative, :team_orientation]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.SocialInteraction.GroupContributionStyle.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.SocialInteraction.GroupContributionStyle.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.SocialInteraction.GroupContributionStyle.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
