defmodule PrismaticModalities.SocialInteraction.ConsensusBuilding do
  @moduledoc """
  Consensus Building Modality

  Agreement facilitation and harmony promotion

  Category: social_interaction
  Driving Traits: diplomacy, patience, social_skills
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Consensus Building"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Agreement facilitation and harmony promotion"
  end

  @impl true
  def driving_traits do
    [:diplomacy, :patience, :social_skills]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.SocialInteraction.ConsensusBuilding.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.SocialInteraction.ConsensusBuilding.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.SocialInteraction.ConsensusBuilding.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
