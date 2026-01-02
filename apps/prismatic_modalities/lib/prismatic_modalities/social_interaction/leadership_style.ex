defmodule PrismaticModalities.SocialInteraction.LeadershipStyle do
  @moduledoc """
  Leadership Style Modality

  Group guidance and direction approach

  Category: social_interaction
  Driving Traits: leadership, confidence, vision
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Leadership Style"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Group guidance and direction approach"
  end

  @impl true
  def driving_traits do
    [:leadership, :confidence, :vision]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.SocialInteraction.LeadershipStyle.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.SocialInteraction.LeadershipStyle.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.SocialInteraction.LeadershipStyle.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
