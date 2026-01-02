defmodule PrismaticModalities.SocialInteraction.ConversationMaintenance do
  @moduledoc """
  Conversation Maintenance Modality

  Dialogue continuation and engagement

  Category: social_interaction
  Driving Traits: social_skills, interest, communication_ability
  """

  use PrismaticModalities.ModalityBehaviour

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
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.SocialInteraction.ConversationMaintenance.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.SocialInteraction.ConversationMaintenance.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.SocialInteraction.ConversationMaintenance.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
