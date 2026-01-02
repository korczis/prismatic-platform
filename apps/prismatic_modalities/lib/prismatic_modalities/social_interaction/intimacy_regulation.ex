defmodule PrismaticModalities.SocialInteraction.IntimacyRegulation do
  @moduledoc """
  Intimacy Regulation Modality

  Closeness comfort and management

  Category: social_interaction
  Driving Traits: attachment_style, vulnerability, boundary_awareness
  """

  use PrismaticModalities.ModalityBehaviour

  @impl true
  def name, do: "Intimacy Regulation"

  @impl true
  def category, do: :social_interaction

  @impl true
  def description do
    "Closeness comfort and management"
  end

  @impl true
  def driving_traits do
    [:attachment_style, :vulnerability, :boundary_awareness]
  end

  @impl true
  @spec translate_traits(term(), String.t()) :: term()
  @doc """
  Executes translate traits.

    iex> PrismaticModalities.SocialInteraction.IntimacyRegulation.translate_traits(arg_1, arg_1)
    result

    iex> PrismaticModalities.SocialInteraction.IntimacyRegulation.translate_traits(arg_2, arg_2)
    result

    iex> PrismaticModalities.SocialInteraction.IntimacyRegulation.translate_traits(arg_3, arg_3)
    result
  """
  def translate_traits(trait_profile, context) do
    base_level = calculate_weighted_traits(trait_profile)
    apply_context_modifier(base_level, context)
  end
end
