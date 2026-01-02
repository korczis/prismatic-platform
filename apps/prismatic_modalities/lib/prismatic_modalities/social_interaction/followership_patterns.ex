defmodule PrismaticModalities.SocialInteraction.FollowershipPatterns do
  @moduledoc """
  Followership Patterns Modality

  Deference and support behavior

  Category: social_interaction
  Driving Traits: agreeableness, humility, collaboration
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Followership Patterns"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Deference and support behavior"
  end

  @impl true
  def driving_traits do
    [:agreeableness, :humility, :collaboration]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.SocialInteraction.FollowershipPatterns.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.SocialInteraction.FollowershipPatterns.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.SocialInteraction.FollowershipPatterns.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
